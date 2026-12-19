{
  config,
  pkgs,
  ...
}: let
  inherit (import ./variables.nix) username;
  syncthingSecrets = import ../../secrets/syncthing.nix;
  hosts = import ../../secrets/hosts.nix;
  shopixConfig = import ../../secrets/shopix.nix;
  shopixToml = (pkgs.formats.toml {}).generate "shopix.toml" shopixConfig.settings;

  # Both Hyprland configurations live in ~/.config/hypr; Hyprland prefers
  # hyprland.lua when run bare, so each session names its file explicitly.
  # --config resolves symlinks at startup and retains store paths that Home
  # Manager can replace; HYPRLAND_CONFIG preserves the stable filename.
  hyprlandWith = configFile:
    pkgs.writeShellScript "hyprland-${configFile}" ''
      export HYPRLAND_CONFIG="$HOME/.config/hypr/${configFile}"
      exec ${config.programs.hyprland.package}/bin/Hyprland
    '';
  # The Omnixy session needs OMNIXY_PATH before Hyprland parses its Lua, and
  # the quickshell process and every omnixy-* script inherit the PATH. dunst
  # is Type=dbus on org.freedesktop.Notifications: exporting OMNIXY_PATH into
  # the user manager ahead of Hyprland triggers dunst.service's
  # ConditionEnvironment=!OMNIXY_PATH so it cannot bus-activate ahead of the
  # shell's own notification server.
  omnixySession =
    pkgs.writeShellScript "hyprland-omnixy-session" ''
      export OMNIXY_PATH="${pkgs.omnixy-desktop}"
      export PATH="${pkgs.omnixy-desktop}/bin:${pkgs.omnixy-desktop.runtimePath}:$PATH"
      # Stop any already-running dunst (classic -> Omnixy in one user session).
      # session.lua starts omnixy-session.target and Hyprland 0.57+ starts
      # hyprland-session.target; tear both down on exit so session services do
      # not outlive this session.
      release() {
        systemctl --user stop omnixy-session.target hyprland-session.target 2>/dev/null || true
        systemctl --user unset-environment OMNIXY_PATH 2>/dev/null || true
      }
      trap release EXIT INT TERM
      systemctl --user set-environment OMNIXY_PATH="$OMNIXY_PATH" 2>/dev/null || true
      systemctl --user stop dunst.service 2>/dev/null || true
      export HYPRLAND_CONFIG="$HOME/.config/hypr/omnixy.lua"
      ${config.programs.hyprland.package}/bin/Hyprland
    '';
  hyprlandSessions =
    pkgs.runCommand "hyprland-sessions" {
      passthru.providedSessions = ["hyprland-classic" "hyprland-caelestia" "hyprland-omnixy"];
    } ''
      mkdir -p $out/share/wayland-sessions
      cat > $out/share/wayland-sessions/hyprland-classic.desktop <<EOF
      [Desktop Entry]
      Type=Application
      Name=2. Hyprland (Classic)
      Comment=Hyprland with the waybar, rofi and dunst stack
      Exec=${hyprlandWith "hyprland.conf"}
      DesktopNames=Hyprland
      EOF
      cat > $out/share/wayland-sessions/hyprland-caelestia.desktop <<EOF
      [Desktop Entry]
      Type=Application
      Name=3. Hyprland (Caelestia)
      Comment=Hyprland with the caelestia shell
      Exec=${hyprlandWith "hyprland.lua"}
      DesktopNames=Hyprland
      EOF
      cat > $out/share/wayland-sessions/hyprland-omnixy.desktop <<EOF
      [Desktop Entry]
      Type=Application
      Name=1. Hyprland (Omnixy)
      Comment=Hyprland with the Omnixy quickshell desktop
      Exec=${omnixySession}
      DesktopNames=Hyprland
      EOF
    '';
  # programs.hyprland adds hyprland.desktop and hyprland-uwsm.desktop to the
  # session list; bare Hyprland now resolves to the Lua config, so hide them.
  greeterSessions =
    pkgs.runCommand "greeter-sessions" {} ''
      mkdir -p $out
      for f in ${config.services.displayManager.sessionData.desktops}/share/wayland-sessions/*.desktop; do
        case "$(basename "$f")" in
          hyprland.desktop | hyprland-uwsm.desktop) continue ;;
        esac
        ln -s "$f" "$out/"
      done
    '';
in {
  environment.etc."shopix/shopix.toml".source = shopixToml;

  environment.systemPackages = with pkgs; [
    cura-appimage
    decepticon
    espeak-ng
    folio
    gtk-meshtastic-client
    meshcore-cli
    pdf-downloader
    rex
    shopix
    systemdgenie
    systemctl-tui
    t3code
    wisecrow-desktop
  ];
  services = {
    chrony = {
      enable = true;
      extraConfig = "makestep 1 -1";
    };
    shopix = {
      enable = true;
      inherit (shopixConfig) schedule randomizedDelaySec;
      configFile = shopixToml;
    };
    syncthing = {
      enable = true;
      openDefaultPorts = true;
      user = "${username}";
      dataDir = "/home/${username}/syncthing";
      configDir = "/home/${username}/syncthing/.config/syncthing";
      settings = {
        gui = {
          user = "${username}";
          password = "syncthing";
        };
        # Tailnet members are dialled on their Headscale address first;
        # dynamic discovery still finds LAN and public routes when the
        # tailnet is down. Calypso and Circe are not on the tailnet.
        devices = {
          "CALYPSO" = {
            id = syncthingSecrets.CALYPSO_ID;
            addresses = ["tcp://${hosts.calypso}:22000" "dynamic"];
          };
          "MARAUDER" = {
            id = syncthingSecrets.MARAUDER_ID;
            addresses = ["tcp://100.64.0.13:22000" "dynamic"];
          };
          "CORVUS" = {
            id = syncthingSecrets.CORVUS_ID;
            addresses = ["tcp://100.64.0.2:22000" "dynamic"];
          };
          "RAPTOR" = {
            id = syncthingSecrets.RAPTOR_ID;
            addresses = ["tcp://100.64.0.4:22000" "dynamic"];
          };
          "CIRCE" = {
            id = syncthingSecrets.CIRCE_ID;
            addresses = ["tcp://${hosts.circe}:22000" "dynamic"];
          };
          "DEFIANT" = {
            id = syncthingSecrets.DEFIANT_ID;
            addresses = ["tcp://100.64.0.7:22000" "dynamic"];
          };
          "RELIANT" = {
            id = syncthingSecrets.RELIANT_ID;
            addresses = ["tcp://100.64.0.6:22000" "dynamic"];
          };
        };
        folders = {
          "BEBOP" = {
            path = "/home/${username}/syncthing/BEBOP";
            devices = ["CALYPSO"];
          };
          "MARAUDER" = {
            path = "/home/${username}/syncthing/MARAUDER";
            devices = ["MARAUDER"];
          };
          "CORVUS" = {
            path = "/home/${username}/syncthing/CORVUS";
            devices = ["CORVUS"];
          };
          "RAPTOR" = {
            path = "/home/${username}/syncthing/RAPTOR";
            devices = ["RAPTOR"];
          };
          "CIRCE" = {
            path = "/home/${username}/syncthing/CIRCE";
            devices = ["CIRCE"];
          };
          "DEFIANT" = {
            path = "/home/${username}/syncthing/DEFIANT";
            devices = ["DEFIANT"];
          };
          "RELIANT" = {
            path = "/home/${username}/syncthing/RELIANT";
            devices = ["RELIANT"];
          };
          "circe" = {
            id = "2rhrs-g2dmh";
            path = "/home/${username}/circe";
            devices = ["CIRCE"];
          };
          "BEBOP_BACKUP" = {
            id = "7rcyx-qs5iz";
            path = "/home/${username}/BEBOP_BACKUP";
            devices = ["CALYPSO"];
          };
          "TRANSFER" = {
            id = "aekzk-4jpel";
            path = "/home/${username}/TRANSFER";
            devices = ["MARAUDER" "CALYPSO"];
          };
          # Two-way with Corvus's /mnt/storage/BOOKS. Corvus keeps a 30-day
          # trashcan of anything deleted or replaced from this side.
          "BOOKS" = {
            path = "/home/${username}/Documents/Books";
            devices = ["CORVUS"];
          };
          "MUSIC" = {
            id = "uyzdd-sd4rg";
            path = "/home/${username}/Music";
            devices = ["CORVUS"];
          };
        };
      };
    };
    dbus.enable = true;
    displayManager = {
      sddm = {
        enable = true;
        wayland.enable = true;
      };
      defaultSession = "hyprland-omnixy";
      sessionPackages = [hyprlandSessions];
    };
    desktopManager.plasma6.enable = true;
    pulseaudio.enable = false;
    printing.enable = true;
    libinput.enable = true;
    fstrim.enable = true;
    gvfs.enable = true;
    openssh.enable = true;
    flatpak.enable = true;
    blueman.enable = true;
    gnome.gnome-keyring.enable = true;
    mullvad-vpn = {
      enable = true;
      gui.enable = true;
    };
    avahi = {
      enable = true;
      nssmdns4 = true;
      openFirewall = true;
    };

    smartd = {
      enable = false;
      autodetect = true;
    };

    xserver = {
      enable = true;
      xkb = {
        layout = "gb";
        variant = "";
      };
      videoDrivers = ["amdgpu"];
      displayManager.sessionCommands = ''
        eval $(gnome-keyring-daemon --start --daemonize --components=ssh,secrets)
        export SSH_AUTH_SOCK
      '';
    };
    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };
    greetd = {
      enable = true;
      settings = {
        default_session = {
          user = "${username}";
          # F2 opens the session menu: both Hyprland profiles and Plasma.
          # --sessions replaces tuigreet's XDG_DATA_DIRS fallback (the source
          # of the identically-named "Hyprland" entries), so only the named
          # sessions appear. --cmd makes the Omnixy profile the default
          # until a session is remembered. tuigreet sorts the menu by the
          # desktop entry Name, so the Hyprland names carry an order prefix.
          command = "${pkgs.tuigreet}/bin/tuigreet --time --remember-session --sessions ${greeterSessions} --cmd ${omnixySession}";
        };
      };
    };
  };
  programs.ssh.extraConfig = ''
    Include ${pkgs.rex}/share/rex/ssh_config.d/50-rex.conf
  '';
  systemd.services = {
    flatpak-repo = {
      wantedBy = ["multi-user.target"];
      path = [pkgs.flatpak];
      script = ''
        flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
      '';
    };
    syncthing.environment.STNODEFAULTFOLDER = "true";
  };
}
