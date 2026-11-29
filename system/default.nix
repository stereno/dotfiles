{ ... }: {
  imports = [
    ./nix.nix
    ./locale.nix
    ./desktop.nix

    ./tailscale.nix
    ./openssh.nix
    ./wireguard.nix
    ./syncthing.nix
  ];
}
