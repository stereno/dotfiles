_: {
  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIG+1mO5mDN2XwlWmE1sNpYAuQTxImpLqHyaOYXwdTtFy user@dev"
  ];
  users.users.root.openssh.authorizedKeys.keyFiles = [ ../keys/yubikey.pub ];
}
