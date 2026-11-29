#!/usr/bin/env bash
# vault-backup.sh — back up wireguard keys and endpoint into the Proton
# Pass vault, so a machine replacement can restore its identity.
#
# Run as the operator in a personal pass-cli session:
#   VPS_IP=<vps-ipv4> scripts/vault-backup.sh
#
# Secret values are never printed nor passed as command arguments;
# they travel through pipes only. pass-cli requires a reason for agent
# sessions, but personal sessions do not.
set -euo pipefail

VAULT=dev
FOLDER=wireguard

die() { echo "error: $*" >&2; exit 1; }

command -v pass-cli >/dev/null || die "pass-cli not found"
pass-cli info >/dev/null 2>&1 || die "no active pass-cli session (run pass-cli login)"
[[ -n "${VPS_IP:-}" ]] || die "VPS_IP is not set"

folder_id() {
  pass-cli folder list --vault-name "$VAULT" --output json |
    jq -r --arg n "$FOLDER" '.[]? | select(.content.name == $n) | .id' | head -1
}

fid=$(folder_id)
if [[ -z "$fid" ]]; then
  pass-cli folder create --vault-name "$VAULT" --name "$FOLDER" >/dev/null
  fid=$(folder_id)
fi
[[ -n "$fid" ]] || die "could not create folder $FOLDER in vault $VAULT"

item_exists() {
  pass-cli item list --vault-name "$VAULT" --output json |
    jq -e --arg t "$1" '.items[]? | select((.title // "") == $t)' >/dev/null 2>&1
}

# Reads secret material on stdin; stores it as a note item unless one
# with the same title already exists.
store_secret() {
  local title=$1
  if item_exists "$title"; then
    echo "skip: $title already exists (delete it in the vault first if you are rotating)"
    return 0
  fi
  jq -Rs --arg t "$title" '{title: $t, note: ., extra_fields: []}' |
    pass-cli item create note --vault-name "$VAULT" --folder-id "$fid" --from-template - >/dev/null
  echo "stored: $title"
}

echo "backing up the vps wireguard key over ssh"
ssh -o BatchMode=yes "root@$VPS_IP" 'cat /etc/wireguard/wg0-private' | store_secret wg-key-vps

echo "backing up the dev wireguard key (sudo will ask)"
sudo cat /etc/wireguard/wg0-private | store_secret wg-key-dev

echo "backing up the vps endpoint"
cat /etc/wireguard/vps-endpoint | store_secret wg-endpoint-vps

echo "done. Verify in the vault that the three items look right."
