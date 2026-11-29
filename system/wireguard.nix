{ pkgs, ... }:

let
  vpsPubkey = "cqlF7aWlNcfapy/3fxPUwHm2F8exZ1PMj6Gh6n39lls=";
  windowsPubkey = "rfCbVLkp+wCP65KQNea/pVKHQptixwNz+ZW/gL3NmG4=";
in
{
  networking.firewall.allowedUDPPorts = [ 51820 ];
  networking.firewall.extraCommands = ''
    iptables -A nixos-fw -i wg0 -s 10.100.0.3 -p tcp --dport 22 -j nixos-fw-accept
  '';
  networking.wireguard.interfaces.wg0 = {
    ips = [ "10.100.0.2/24" ];
    listenPort = 51820;
    privateKeyFile = "/etc/wireguard/wg0-private";
    generatePrivateKeyFile = true;
    peers = [
      {
        publicKey = vpsPubkey;
        allowedIPs = [ "10.100.0.1/32" ];
        persistentKeepalive = 25;
      }
      {
        publicKey = windowsPubkey;
        allowedIPs = [ "10.100.0.3/32" ];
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
}
