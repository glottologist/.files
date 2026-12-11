{
  pkgs,
  config,
  lib,
  ...
}:
let
  inherit (import ./variables.nix) username;
  # Detect current session

  homeDirectory = "/home/${username}";
  configHome = "${homeDirectory}/.config";

  openai_api_key = pkgs.lib.removeSuffix "\n" (builtins.readFile ../../secrets/openai-api-key.txt);

  grok_api_key = pkgs.lib.removeSuffix "\n" (builtins.readFile ../../secrets/grok-api-key.txt);

  openrouter_api_key = pkgs.lib.removeSuffix "\n" (
    builtins.readFile ../../secrets/openrouter-api-key.txt
  );

  # Bebop only. shared/browsers is also imported by the jason and jrt homes.
  orivon = pkgs.callPackage ../../shared/browsers/orivon.nix { };

  defaultPkgs = with pkgs; [
    any-nix-shell # fish support for nix shell
    qpdf
    stripe-cli # Stripe API, webhook forwarding and event triggers from the terminal
  ];
in
{
  programs.home-manager = {
    enable = true;
  };

  programs.rex = {
    enable = true;
    # ~/.ssh/config is managed outside Home Manager; hosts/bebop/services.nix
    # installs the system-wide ssh guard in /etc/ssh/ssh_config instead.
    sshGuard = false;
  };
  services.rex.enable = true;

  home.enableNixpkgsReleaseCheck = false;

  # The graphical shell can start without the API keys exported at shell login.
  xdg.configFile."omnixy/agents/openrouter.key".source = config.lib.file.mkOutOfStoreSymlink
    "${homeDirectory}/development/glottologist/.files/secrets/openrouter-api-key.txt";
  xdg.configFile."omnixy/agents/ollama.key" = lib.mkIf (builtins.pathExists ../../secrets/ollama-api-key.txt) {
    source = config.lib.file.mkOutOfStoreSymlink "${homeDirectory}/development/glottologist/.files/secrets/ollama-api-key.txt";
  };
  # Conditional systemd targets based on session
  systemd.user.targets = {
    tray = {
      Unit = {
        Description = "Home Manager System Tray";
        Requires = [ "graphical-session-pre.target" ];
      };
    };
  };

  qt.platformTheme = "gtk2";

  imports = [
    ./keybase.nix
    ../../secrets/accounts.nix
    ../../shared/ai/default.nix
    ../../shared/alerts/default.nix
    ../../shared/android/default.nix
    ../../shared/blockchain/default.nix
    ../../shared/browsers/default.nix
    ../../shared/cloud/default.nix
    ../../shared/comics/default.nix
    ../../shared/communication/default.nix
    ../../shared/dashboard/default.nix
    ../../shared/database/default.nix
    ../../shared/desktop/default.nix
    ../../shared/development/default.nix
    ../../shared/disk/default.nix
    ../../shared/documentation/default.nix
    ../../shared/embedded/default.nix
    ../../shared/fonts/default.nix
    ../../shared/keyboards/default.nix
    ../../shared/languages/default.nix
    ../../shared/learning/default.nix
    ../../shared/media/default.nix
    ../../shared/network/default.nix
    ../../shared/osint/default.nix
    ../../shared/pentesting/default.nix
    ../../shared/pictures/default.nix
    ../../shared/productivity/default.nix
    ../../shared/security/default.nix
    ../../shared/storage/default.nix
    ../../shared/terminal/default.nix
    ../../shared/trading/default.nix
    ../../shared/virtualization/default.nix
    ../../shared/wm/default.nix
  ];

  xdg = {
    inherit configHome;
    enable = true;
    configFile."fish/functions/pdf_unlock.fish".source =
      ../../shared/terminal/fish/functions/pdf_unlock.fish;
  };

  home = {
    inherit username homeDirectory;

    packages = defaultPkgs ++ [ orivon ];

    activation.installNod =
      let
        flatpak = lib.getExe pkgs.flatpak;
        version = "0.10.6";
        commit = "930ba88ae129fb0e10b74dc74270803f5ad5f308a215c0b4dace004da9ed32b1";
        bundle = pkgs.fetchurl {
          url = "https://github.com/n8n-io/nod/releases/download/nod-v${version}/nod-linux-x64.flatpak";
          hash = "sha256-yaCN8bgFkGB+eoJ4yAbvs9t+wrVG+T2slrRTm1CclMM=";
        };
      in
      lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        if [[ "$(${flatpak} info --user --show-commit io.n8n.Nod 2>/dev/null)" != ${commit} ]]; then
          run ${flatpak} remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
          run ${flatpak} install --user --noninteractive --or-update --bundle ${bundle}
        fi
      '';

    sessionPath = [
      "$HOME/.local/bin"
    ];

    sessionVariables = {
      DISPLAY = ":0";
      EDITOR = "vim";
      BROWSER = "brave";
      TERMINAL = "foot";
      # ANTHROPIC_API_KEY intentionally not exported — Claude Code uses Max OAuth.
      OPENAI_API_KEY = openai_api_key;
      GROK_API_KEY = grok_api_key;
      XAI_API_KEY = grok_api_key;
      OPENROUTER_API_KEY = openrouter_api_key;
    };
    pointerCursor = {
      enable = true;
      gtk.enable = true;
      package = pkgs.bibata-cursors;
      name = "Bibata-Modern-Ice";
      size = 22;
    };
    stateVersion = "26.05";
  };

  # Make home manager news silent
  news.display = "silent";
}
