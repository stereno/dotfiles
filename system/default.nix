{ ... }: {
  imports = [
    ./nix.nix
    ./locale.nix
    ./desktop.nix

    ./tailscale.nix
    ./syncthing.nix
  ];
}
