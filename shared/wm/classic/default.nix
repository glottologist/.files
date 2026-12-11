{username, ...}: let
  inherit (import ../../../homes/${username}/variables.nix) waybarChoice;
in {
  imports = [
    waybarChoice
    ../hyprland/default.nix
    ../rofi/default.nix
    ../scripts/default.nix
    ../wlogout/default.nix
  ];

  # waybar, hypridle, foot and dunst default to graphical-session.target (which
  # Plasma reaches) and Hyprland 0.57+ now starts hyprland-session.target on
  # every launch (Omnixy and Caelestia included). Keep the classic stack on its
  # own target, started only by hyprland.conf.
  wayland.systemd.target = "hyprland-classic-session.target";

  systemd.user.targets.hyprland-classic-session.Unit = {
    Description = "Hyprland Classic compositor session";
    Documentation = [ "man:systemd.special(7)" ];
    BindsTo = [ "graphical-session.target" ];
    Wants = [
      "graphical-session-pre.target"
      "xdg-desktop-autostart.target"
    ];
    After = [ "graphical-session-pre.target" ];
    Before = [ "xdg-desktop-autostart.target" ];
    PropagatesStopTo = [ "graphical-session.target" ];
  };
}
