{
  username,
  config,
  pkgs,
  ...
}: let
  inherit
    (import ../../../homes/${username}/variables.nix)
    extraMonitorSettings
    keyboardLayout
    stylixImage
    wallpapers
    ;
in {
  home.packages = with pkgs; [
    hyprland-autoname-workspaces
    awww
    grim
    slurp
    wl-clipboard
    cliphist
    wlr-randr
    swappy
    ydotool
    hyprpolkitagent
  ];
  # Place Files Inside Home Directory
  home.file = {
    "Pictures/Wallpapers" = {
      source = ../../../secrets/wallpapers/${wallpapers};
      recursive = true;
    };
    "Pictures/Common" = {
      source = ../../../secrets/wallpapers/common;
      recursive = true;
    };
    ".face.icon".source = ../../../secrets/wallpapers/common/face.png;
    ".config/face.png".source = ../../../secrets/wallpapers/common/face.png;
  };
  wayland.windowManager.hyprland = {
    enable = true;
    package = pkgs.hyprland;
    # HM 26.05 defaults configType to "lua" at stateVersion >= 26.05, which
    # writes hyprland.lua and pastes extraConfig verbatim — but extraConfig
    # below is hyprlang syntax (monitor=, #comments), invalid as Lua. Pin to
    # the pre-26.05 generator so hyprland.conf is written as before.
    configType = "hyprlang";
    # Hyprland 0.57+ unconditionally starts hyprland-session.target on every
    # launch (including Omnixy and Caelestia). Disable Home Manager's built-in
    # hyprland-session.target wiring and start hyprland-classic-session.target
    # from hyprland.conf instead so the classic stack stays isolated.
    systemd.enable = false;
    xwayland = {
      enable = true;
    };
    settings = {
      # Declare at the top level so the generator emits it before any bind=
      # line. HM 26.05's toHyprconf treats every list (including bind) as a
      # section, ordered alphabetically ahead of the general block. A $modifier
      # nested in general is therefore written after its first use, which
      # Hyprland rejects with "Invalid mod". Top-level $-vars are emitted first.
      "$modifier" = "SUPER";

      exec-once = [
        "${pkgs.dbus}/bin/dbus-update-activation-environment --systemd --all && systemctl --user stop hyprland-classic-session.target && systemctl --user start hyprland-classic-session.target"
        "wl-paste --type text --watch cliphist store # Stores only text data"
        "wl-paste --type image --watch cliphist store # Stores only image data"
        "dbus-update-activation-environment --all --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP"
        "systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP"
        "systemctl --user start hyprpolkitagent"
        "killall -q awww-daemon;sleep .5 && awww-daemon &"
        # waybar is started by its home-manager systemd user service.
        "killall -q swaync;sleep .5 && swaync"
        "nm-applet --indicator"
        "pypr &"
        "sleep 2 && wallsetter &"
      ];

      exec-shutdown = [
        "systemctl --user stop hyprland-classic-session.target"
      ];

      input = {
        kb_layout = "${keyboardLayout}";
        kb_options = [
          "grp:alt_caps_toggle"
          "caps:super"
        ];
        numlock_by_default = true;
        repeat_delay = 300;
        follow_mouse = 1;
        float_switch_override_focus = 0;
        sensitivity = 0;
        touchpad = {
          natural_scroll = true;
          disable_while_typing = true;
          scroll_factor = 0.8;
        };
      };

      gestures = {
        gesture = "3, horizontal, workspace";
        workspace_swipe_distance = 500;
        workspace_swipe_invert = false;
        workspace_swipe_min_speed_to_force = 30;
        workspace_swipe_cancel_ratio = 0.5;
        workspace_swipe_create_new = true;
        workspace_swipe_forever = true;
      };

      general = {
        layout = "dwindle";
        gaps_in = 6;
        gaps_out = 8;
        border_size = 2;
        resize_on_border = true;
        "col.active_border" = "rgb(${config.lib.stylix.colors.base08}) rgb(${config.lib.stylix.colors.base0C}) 45deg";
        "col.inactive_border" = "rgb(${config.lib.stylix.colors.base01})";
      };

      misc = {
        layers_hog_keyboard_focus = true;
        initial_workspace_tracking = 0;
        mouse_move_enables_dpms = true;
        key_press_enables_dpms = false;
        disable_hyprland_logo = true;
        disable_splash_rendering = true;
        enable_swallow = false;
        vrr = 0; # Disabled - was causing freezes on AMD Strix Point
        # Screen flashing to black momentarily or going black when app is fullscreen
        # Try setting vrr to 0

        #  Application not responding (ANR) settings
        enable_anr_dialog = true;
        anr_missed_pings = 20;
      };

      # vfr (Variable Frame Rate) moved from misc: to debug: in Hyprland 0.55.
      # On by default; kept explicit to preserve intent.
      debug = {
        vfr = true; # Variable Frame Rate
      };

      dwindle = {
        preserve_split = true;
        force_split = 2;
      };

      decoration = {
        rounding = 10;
        blur = {
          enabled = true;
          size = 5;
          passes = 3;
          ignore_opacity = false;
          new_optimizations = true;
        };
        shadow = {
          enabled = true;
          range = 4;
          render_power = 3;
          color = "rgba(1a1a1aee)";
        };
      };

      ecosystem = {
        no_donation_nag = true;
        no_update_news = true;
      };

      cursor = {
        sync_gsettings_theme = true;
        no_hardware_cursors = 1; # Disabled - can cause freezes on AMD
        enable_hyprcursor = false;
        warp_on_change_workspace = 2;
        no_warps = true;
      };

      render = {
        direct_scanout = 0;
      };

      master = {
        new_status = "master";
        new_on_top = 1;
        mfact = 0.5;
      };
    };

    extraConfig = "
      monitor=,preferred,auto,auto
      monitor=Virtual-1,1920x1080@60,auto,1
      ${extraMonitorSettings}
      # To enable blur on waybar uncomment the line below
      # Thanks to SchotjeChrisman
      #layerrule = blur,waybar
    ";
  };
}
