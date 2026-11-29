{ ... }: {
  imports = [
    ./nix.nix
    ./locale.nix
    ./desktop.nix

    ./tailscale.nix
    ./wireguard.nix
    ./syncthing.nix
  ];
}
