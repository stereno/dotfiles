{ pkgs, ... }:

let
  vpsPubkey = "cqlF7aWlNcfapy/3fxPUwHm2F8exZ1PMj6Gh6n39lls=";
in
{
  networking.wireguard.interfaces.wg0 = {
    ips = [ "10.100.0.2/24" ];
    privateKeyFile = "/etc/wireguard/wg0-private";
    generatePrivateKeyFile = true;
    peers = [
      {
        publicKey = vpsPubkey;
        allowedIPs = [ "10.100.0.0/24" ];
        persistentKeepalive = 25;
      }
    ];
    # The hub endpoint is host-local state (kept out of this public repo):
    # it lives in /etc/wireguard/vps-endpoint as "ip:port" and is applied at
    # interface setup. Without the file the tunnel simply stays down.
    postSetup = ''
      if [ -f /etc/wireguard/vps-endpoint ]; then
        ${pkgs.wireguard-tools}/bin/wg set wg0 peer ${vpsPubkey} endpoint "$(cat /etc/wireguard/vps-endpoint)"
      fi
    '';
  };

  networking.firewall.trustedInterfaces = [ "wg0" ];
}
