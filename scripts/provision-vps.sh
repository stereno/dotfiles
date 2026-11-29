#!/usr/bin/env bash
# provision-vps.sh — ConoHa VPS (Ver.3.0 API) glue around nixos-anywhere.
#
# This is the one imperative, provider-specific piece of the provisioning
# flow. Everything inside the machine is managed by Nix; this script only
# presses the outside buttons: upload the installer ISO, rescue-boot the
# VPS from it, and later eject the ISO so the VPS boots its own disk.
#
# Usage:
#   provision-vps.sh rescue <installer.iso>   upload ISO and rescue-boot
#   provision-vps.sh unrescue                 eject ISO, boot from disk, delete ISO image
#
# Required environment (source ~/.config/conoha/env, never committed):
#   CONOHA_API_USER_ID   API user ID (not the username) from the ConoHa panel
#   CONOHA_API_PASSWORD  API user password
#   CONOHA_TENANT_ID     tenant ID
#   CONOHA_REGION        region key, e.g. c3j1
#   VPS_IP               public IPv4 address of the target VPS
#
# Idempotency: if an active image named nixos-installer already exists,
# rescue reuses it instead of re-uploading (a full successful cycle ends
# with unrescue deleting it). If you rebuilt the ISO after an interrupted
# run, delete the image in the panel or run unrescue first.
set -euo pipefail

IMAGE_NAME="nixos-installer"

die() { echo "error: $*" >&2; exit 1; }

need_env() {
  local missing=()
  for v in CONOHA_API_USER_ID CONOHA_API_PASSWORD CONOHA_TENANT_ID CONOHA_REGION VPS_IP; do
    [[ -n "${!v:-}" ]] || missing+=("$v")
  done
  ((${#missing[@]} == 0)) || die "missing environment: ${missing[*]} (source ~/.config/conoha/env)"
}

identity_url() { echo "https://identity.$CONOHA_REGION.conoha.io"; }
image_url() { echo "https://image-service.$CONOHA_REGION.conoha.io"; }
compute_url() { echo "https://compute.$CONOHA_REGION.conoha.io"; }

# The token is kept in a variable only and never printed. The password
# travels through a pipe rather than the command line so it does not
# appear in the process list.
get_token() {
  local json resp
  json=$(jq -n \
    --arg uid "$CONOHA_API_USER_ID" \
    --arg pw "$CONOHA_API_PASSWORD" \
    --arg tenant "$CONOHA_TENANT_ID" \
    '{auth: {identity: {methods: ["password"], password: {user: {id: $uid, password: $pw}}}, scope: {project: {id: $tenant}}}}')
  resp=$(printf '%s' "$json" | curl -sS -i -X POST \
    -H "Accept: application/json" \
    -H "Content-Type: application/json" \
    --data @- \
    "$(identity_url)/v3/auth/tokens") || die "token request failed"
  TOKEN=$(printf '%s' "$resp" | awk 'tolower($1) == "x-subject-token:" {print $2}' | tr -d '\r')
  [[ -n "$TOKEN" ]] || die "no x-subject-token in response (check credentials, tenant, region)"
}

server_id() {
  curl -sS -H "X-Auth-Token: $TOKEN" "$(compute_url)/v2.1/servers/detail" |
    jq -r --arg ip "$VPS_IP" '[.servers[] | select([.addresses[][]?.addr] | index($ip))] | if length == 1 then .[0].id else empty end'
}

server_status() {
  curl -sS -H "X-Auth-Token: $TOKEN" "$(compute_url)/v2.1/servers/$1" |
    jq -r '.server.status // empty'
}

server_action() {
  local sid=$1 body=$2
  printf '%s' "$body" | curl -sS -o /dev/null -w '%{http_code}' -X POST \
    -H "Accept: application/json" \
    -H "Content-Type: application/json" \
    -H "X-Auth-Token: $TOKEN" \
    --data @- \
    "$(compute_url)/v2.1/servers/$sid/action"
}

wait_status() {
  local sid=$1 want=$2 deadline=$((SECONDS + ${3:-300}))
  while ((SECONDS < deadline)); do
    local st
    st=$(server_status "$sid")
    [[ "$st" == "$want" ]] && return 0
    sleep 5
  done
  die "server did not reach status $want within ${3:-300}s"
}

# Prints "id status" of the first image with our name, if any.
image_by_name() {
  curl -sS -H "X-Auth-Token: $TOKEN" "$(image_url)/v2/images" |
    jq -r --arg n "$IMAGE_NAME" '[.images[] | select(.name == $n)] | if length > 0 then "\(.[0].id) \(.[0].status)" else empty end'
}

delete_image() {
  curl -sS -o /dev/null -X DELETE -H "X-Auth-Token: $TOKEN" "$(image_url)/v2/images/$1" || true
}

wait_image_active() {
  local id=$1 deadline=$((SECONDS + 600))
  while ((SECONDS < deadline)); do
    local st
    st=$(curl -sS -H "X-Auth-Token: $TOKEN" "$(image_url)/v2/images/$id" | jq -r '.status // empty')
    case "$st" in
      active) return 0 ;;
      killed | deleted | deactivated) die "image entered status $st" ;;
    esac
    sleep 5
  done
  die "image did not become active within 600s"
}

cmd_rescue() {
  local iso=${1:-}
  [[ -n "$iso" && -r "$iso" ]] || die "usage: provision-vps.sh rescue <installer.iso>"
  need_env
  get_token

  local sid
  sid=$(server_id)
  [[ -n "$sid" ]] || die "no unique server with address $VPS_IP (check VPS_IP)"
  echo "server: $sid"

  local iid="" found
  found=$(image_by_name)
  if [[ -n "$found" ]]; then
    local fst
    iid=${found%% *}
    fst=${found#* }
    if [[ "$fst" == "active" ]]; then
      echo "reusing existing active image $iid (delete it first if you rebuilt the ISO)"
    else
      echo "discarding leftover image $iid in status $fst"
      delete_image "$iid"
      iid=""
    fi
  fi
  if [[ -z "$iid" ]]; then
    echo "creating image entry"
    iid=$(jq -n '{name: "nixos-installer", disk_format: "iso", hw_rescue_bus: "ide", hw_rescue_device: "cdrom", container_format: "bare"}' |
      curl -sS -X POST \
        -H "Accept: application/json" \
        -H "Content-Type: application/json" \
        -H "X-Auth-Token: $TOKEN" \
        --data @- \
        "$(image_url)/v2/images" | jq -r '.id // empty')
    [[ -n "$iid" ]] || die "image creation failed"
    echo "uploading $iso as image $iid (this is the slow part)"
    curl -sS -X PUT \
      -H "Accept: application/json" \
      -H "Content-Type: application/octet-stream" \
      -H "X-Auth-Token: $TOKEN" \
      -T "$iso" \
      "$(image_url)/v2/images/$iid/file" >/dev/null || die "upload failed"
    wait_image_active "$iid"
    echo "image active"
  fi

  local st
  st=$(server_status "$sid")
  if [[ "$st" != "SHUTOFF" && "$st" != "RESCUE" ]]; then
    echo "stopping server (current: $st)"
    [[ $(server_action "$sid" '{"os-stop": null}') == 202 ]] || die "stop action rejected"
    wait_status "$sid" SHUTOFF
  fi

  echo "entering rescue mode with the installer ISO"
  local body code
  body=$(jq -n --arg img "$iid" '{rescue: {rescue_image_ref: $img}}')
  code=$(server_action "$sid" "$body")
  [[ "$code" == 200 ]] || die "rescue action failed with HTTP $code"
  wait_status "$sid" RESCUE 600
  cat <<EOF
rescue mode entered; the VPS is booting the installer ISO.
Give it a few minutes, then verify ssh:
  ssh root@$VPS_IP
EOF
}

cmd_unrescue() {
  need_env
  get_token

  local sid
  sid=$(server_id)
  [[ -n "$sid" ]] || die "no unique server with address $VPS_IP"
  echo "server: $sid"

  echo "leaving rescue mode; the VPS will boot from its own disk"
  local code
  code=$(server_action "$sid" '{"unrescue": null}')
  [[ "$code" == 200 || "$code" == 202 ]] || die "unrescue failed with HTTP $code"
  wait_status "$sid" ACTIVE 600

  local found
  found=$(image_by_name)
  if [[ -n "$found" ]]; then
    delete_image "${found%% *}"
    echo "deleted image ${found%% *}"
  fi
  cat <<EOF
done. Verify the installed system:
  ssh root@$VPS_IP
EOF
}

case "${1:-}" in
  rescue)
    shift
    cmd_rescue "$@"
    ;;
  unrescue) cmd_unrescue ;;
  *) die "usage: provision-vps.sh {rescue <installer.iso>|unrescue}" ;;
esac
