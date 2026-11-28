{ config, ... }:
{
  services.syncthing = {
    enable = true;
    user = "user";
    dataDir = config.users.users.user.home;
    guiAddress = "127.0.0.1:8384";
    openDefaultPorts = true;

    settings.options = {
      globalAnnounceEnabled = false;
      localAnnounceEnabled = true;
      relaysEnabled = false;
      natEnabled = false;
      urAccepted = -1;
    };

    # peer と folder は GUI で手動登録し、device ID を公開リポジトリに置かない。
    # この state は config.xml に残る。true に戻すと手動登録がすべて消える。
    overrideDevices = false;
    overrideFolders = false;
  };
}
