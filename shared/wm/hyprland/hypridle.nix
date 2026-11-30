{ config, pkgs, ... }:

let
  # The unit carries no PATH of its own (the system drop-in that used to supply
  # one went with programs.hyprlock), so the commands name their binaries.
  hyprlock = "${config.programs.hyprlock.package}/bin/hyprlock";
  hyprctl = "${pkgs.hyprland}/bin/hyprctl";
in
{
  services = {
    hypridle = {
      enable = true;
      settings = {
        general = {
          after_sleep_cmd = "${hyprctl} dispatch dpms on";
          ignore_dbus_inhibit = false;
          lock_cmd = hyprlock;
          };
        listener = [
          {
            timeout = 3600;
            # hyprlock 0.9 moved grace from its config file to this flag.
            on-timeout = "${hyprlock} --grace 5";
          }
          {
            timeout = 3900;
            on-timeout = "${hyprctl} dispatch dpms off";
            on-resume = "${hyprctl} dispatch dpms on";
          }
        ];
      };
    };
  };
}
