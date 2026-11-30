{username, ...}: {
  programs.hyprlock = {
    enable = true;
    settings = {
      # hyprlock 0.9 has no loading bar, takes grace and no-fade-in as command
      # flags (hypridle.nix passes --grace), and moved fail_timeout here from
      # input-field; the old fail_transition is the inputFieldColors animation.
      general = {
        hide_cursor = true;
        fail_timeout = 2000; # 2 seconds
      };
      animations = {
        animation = [
          "inputFieldColors, 1, 3, linear" # speed is in tenths of a second
        ];
      };
      background = [
        {
          path = "/home/${username}/Pictures/Common/${username}.png";
          blur_passes = 3;
          blur_size = 8;
        }
      ];
      image = [
        {
          path = "/home/${username}/.config/face.png";
          size = 150;
          border_size = 4;
          border_color = "rgb(30, 102, 245)"; # Catppuccin Latte Blue (#1e66f5)
          rounding = -1; # Negative means circle
          position = "0, 200";
          halign = "center";
          valign = "center";
        }
      ];
      input-field = [
        {
          size = "300, 60";
          position = "0, -80";
          monitor = "";
          dots_center = true;
          fade_on_empty = false;
          font_color = "rgb(76, 79, 105)"; # Catppuccin Latte Text (#4c4f69)
          inner_color = "rgb(239, 241, 245)"; # Catppuccin Latte Base (#eff1f5)
          outer_color = "rgb(220, 224, 232)"; # Catppuccin Latte Crust (#dce0e8)
          outline_thickness = 3;
          placeholder_text = "Enter Password...";
          shadow_passes = 2;
          shadow_color = "rgb(188, 192, 204)"; # Catppuccin Latte Surface1 (#bcc0cc)

          # Password-only authentication
          hide_input = false;
          dots_spacing = 0.15;
          dots_rounding = -1; # Circle dots

          # Enhanced styling for light theme
          check_color = "rgb(64, 160, 43)"; # Catppuccin Latte Green (#40a02b)
          fail_color = "rgb(210, 15, 57)"; # Catppuccin Latte Red (#d20f39)
          capslock_color = "rgb(254, 100, 11)"; # Catppuccin Latte Peach (#fe640b)
          numlock_color = "rgb(136, 57, 239)"; # Catppuccin Latte Mauve (#8839ef)

          # Positioning and behavior
          halign = "center";
          valign = "center";

          # Input field behavior
          fail_text = "Authentication Failed";
        }
      ];

      # Optional: Add a label for better UX
      label = [
        {
          text = "Welcome back, ${username}";
          color = "rgb(17, 17, 27)"; # Catppuccin Mocha Crust (darkest)
          font_size = 25;
          font_family = "JetBrainsMono Nerd Font";
          position = "0, 500";
          halign = "center";
          valign = "center";
        }
        {
          text = "$TIME";
          color = "rgb(17, 17, 27)"; # Catppuccin Mocha Crust (darkest)
          font_size = 55;
          font_family = "JetBrainsMono Nerd Font";
          position = "0, 400";
          halign = "center";
          valign = "center";
        }
      ];
    };
  };
}
