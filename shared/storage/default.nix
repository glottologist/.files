{
  config,
  lib,
  pkgs,
  stdenv,
  ...
}: {
  home.packages = with pkgs; [
    xivlauncher
    libmtp
  ];
  imports = [
  ];
}
