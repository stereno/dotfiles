{ modulesPath, ... }:

{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
    ../../modules/root-ssh-key.nix
    ./disko.nix
  ];

  boot.loader.grub = {
    enable = true;
    efiSupport = true;
    efiInstallAsRemovable = true;
    devices = [ "/dev/vda" ];
  };

  networking.hostName = "vps";
  # ConoHa has no DHCP, and the static network values are host-local state
  # (not committed): they live in /etc/systemd/network on the machine itself,
  # injected at install time. networkd picks them up from there.
  networking.useDHCP = false;
  systemd.network.enable = true;
  networking.firewall.allowedUDPPorts = [ 51820 ];
  networking.firewall.interfaces.wg0.allowedTCPPorts = [ 22 ];

  networking.wireguard.interfaces.wg0 = {
    ips = [ "10.100.0.1/24" ];
    listenPort = 51820;
    privateKeyFile = "/etc/wireguard/wg0-private";
    generatePrivateKeyFile = true;
    peers = [
      {
        # dev
        publicKey = "6d2PWKCxMKuqs/6xfhl8EevftSq2wioOTxnioUWuZxo=";
        allowedIPs = [ "10.100.0.2/32" ];
      }
    ];
  };

  services.openssh = {
    enable = true;
    openFirewall = false;
    settings.PasswordAuthentication = false;
    settings.PermitRootLogin = "prohibit-password";
    settings.KbdInteractiveAuthentication = false;
    settings.AllowUsers = [ "root" ];
  };

  zramSwap.enable = true;

  system.stateVersion = "25.11";
}
