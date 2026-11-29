{
  lib,
  pkgs,
  inputs,
  ...
}:
let
  hermesPackages = inputs.hermes-agent.packages.${pkgs.stdenv.hostPlatform.system};

  # Hermes applies a newer patch to nixpkgs' bootstrap patchelf. The
  # unstable patchelf already contains that fix.
  hermesPmPackages = lib.mapAttrs' (
    name: package:
    lib.nameValuePair (lib.removePrefix "pm-" name) (
      package.overrideAttrs (old: {
        nativeBuildInputs = map (
          dep: if lib.getName dep == "patchelf" then pkgs.patchelfUnstable else dep
        ) old.nativeBuildInputs;
      })
    )
  ) (lib.filterAttrs (name: _: lib.hasPrefix "pm-" name) hermesPackages);

  # Upstream Hermes still uses deprecated stdenv platform aliases. Build its
  # minimal package with equivalent current attributes and the full feature set.
  compatStdenv = pkgs.stdenv // {
    isLinux = pkgs.stdenv.hostPlatform.isLinux;
    isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  };
  hermesAgent = hermesPackages.minimal.override {
    pmPackages = hermesPmPackages;
    stdenv = compatStdenv;
    extraDependencyGroups = [
      "anthropic"
      "azure-identity"
      "bedrock"
      "daytona"
      "dingtalk"
      "edge-tts"
      "exa"
      "fal"
      "feishu"
      "firecrawl"
      "messaging"
      "modal"
      "parallel-web"
      "tts-premium"
      "voice"
    ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [ "matrix" ];
  };
in
{
  home.packages = with pkgs; [
    btop
    bat
    fd
    jq
    eza
    claude-code
    codex
    devin-cli
    herdr # agent-aware terminal multiplexer
    hermesAgent
    nodejs_22
    proton-pass-cli
    tree
    ghq
  ];

  xdg.configFile."herdr/config.toml".text = ''
    [keys]
    next_agent = "alt+j"
    previous_agent = "alt+k"
    navigate_workspace_up = "k"
    navigate_workspace_down = "j"
  '';

  programs.yazi = {
    enable = true;
    enableFishIntegration = true;
    shellWrapperName = "y";
    extraPackages = with pkgs; [
      fd
      ripgrep
      fzf
      zoxide
    ];
  };

  programs.lazygit = {
    enable = true;
    enableFishIntegration = true;
    settings.git.pagers = [
      {
        colorArg = "always";
        pager = "delta --dark --paging=never";
      }
    ];
  };
}
