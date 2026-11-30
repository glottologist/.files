{
  config,
  lib,
  pkgs,
  modulesPath,
  ...
}: {
  # /etc/nixos/configuration.nix
  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [zlib];
  environment.systemPackages = with pkgs; [
    amfora # Fancy Terminal Browser For Gemini Protocol
    android-tools # Android Platform Tools Including adb And fastboot
    appimage-run # Needed For AppImage Support
    brave
    tor # The Overlay Netwrok
    tor-browser # TOR web browser
    onionshare # Securely and anonymously send and receive files
    onionshare-gui # GUI for Onionshare
    brightnessctl # For Screen Brightness Control
    cmatrix # Matrix Movie Effect In Terminal
    cowsay # Great Fun Terminal Program
    curl
    duf # Utility For Viewing Disk Usage In Terminal
    eza # Beautiful ls Replacement
    ffmpeg # Terminal Video / Audio Editing
    file-roller # Archive Manager
    gnome-text-editor # Simple Graphical Text Editor
    gimp # Great Photo Editor
    git
    git-crypt
    gnome-keyring
    tuigreet # The Login Manager (Sometimes Referred To As Display Manager)
    htop # Simple Terminal Based System Monitor
    hyprpicker
    imv
    inxi
    jq
    kdePackages.kate
    kdePackages.dolphin
    kdePackages.kio-fuse
    kdePackages.kio-extras
    killall
    libnotify
    libvirt
    lm_sensors
    lolcat
    lshw
    lxqt.lxqt-policykit
    meson
    mpv
    ncdu
    nemo-with-extensions
    ninja
    nixfmt
    pavucontrol
    pciutils
    picard
    pkg-config
    playerctl
    ripgrep
    termius # Modern cross device SSH Terminal
    socat
    unzip
    usbutils
    v4l-utils
    vim
    virt-viewer
    wget
    ytmdl
    hyprlock
  ];

  # programs.hyprlock would also enable services.hypridle, whose system unit is
  # wanted by graphical-session.target and so runs classic's idle lock in every
  # graphical session, Omnixy included, where it fights the shell's own lock.
  # Home Manager starts hypridle for the classic profile alone, so the system
  # needs only the package and the PAM service.
  security.pam.services.hyprlock = { };

  programs = {
    ssh.askPassword = lib.mkForce "${pkgs.seahorse}/libexec/seahorse/ssh-askpass";
    firefox.enable = true;
    fish.enable = true;
    gnupg.agent = {
      enable = true;
      enableSSHSupport = true; # This handles the SSH_AUTH_SOCK setup
    };
    dconf.enable = true;
    hyprland.enable = true;
    seahorse.enable = true;
    gpu-screen-recorder.enable = true;
    fuse.userAllowOther = true;
    virt-manager.enable = true;
    mtr.enable = true;
    thunar = {
      enable = true;
      plugins = with pkgs; [
        thunar-archive-plugin
        thunar-volman
        thunar-dropbox-plugin
        thunar-media-tags-plugin
        thunar-archive-plugin
      ];
    };
  };
}
