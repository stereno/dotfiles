_: {
  services.openssh = {
    enable = true;
    openFirewall = false;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      AllowUsers = [ "user" ];
    };
  };
  users.users.user.openssh.authorizedKeys.keyFiles = [ ../keys/yubikey.pub ];
}
