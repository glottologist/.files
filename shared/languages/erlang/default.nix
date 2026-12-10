{pkgs, ...}: {
  home.packages = with pkgs; [
    beam27Packages.erlang
    erlang-language-platform
    rebar3
  ];
}
