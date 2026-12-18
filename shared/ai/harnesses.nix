# Shared agent CLI derivations so Home Manager (shared/ai/default.nix) and
# NixOS system profiles (hosts/common/ennio-node.nix) produce identical store
# paths without duplicating overrides.
{
  pkgs,
  lib,
  claude-code-nix,
  codex-cli-nix,
  llm-agents-nix,
  forgecode,
}:
let
  system = pkgs.stdenv.hostPlatform.system;

  # codex 0.158 starts a background app-server daemon, which it will only do
  # from a vendored package layout: a codex-package.json manifest beside
  # bin/codex, codex-path/rg and codex-resources/. The upstream flake installs
  # the bare release binary, so every invocation dies with "this CLI has no
  # complete local package". --no-daemon is codex's own supported fallback and
  # is a global flag, so it holds for subcommands too.
  codex = (codex-cli-nix.packages.${system}.default).overrideAttrs (old: {
    postInstall = (old.postInstall or "") + ''
      wrapProgram $out/bin/codex --add-flags --no-daemon
    '';
  });

  # Replace upstream buildInputs to add oniguruma (for onig_sys) without
  # forcing upstream's deprecated pkgs.stdenv.isLinux / isDarwin lookups.
  forge = forgecode.packages.${system}.default.overrideAttrs (_: {
    buildInputs =
      [ pkgs.sqlite ]
      ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
        pkgs.libxkbcommon
        pkgs.libx11
        pkgs.libxext
        pkgs.libxfixes
        pkgs.libxcb
        pkgs.wayland
      ]
      ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
        pkgs.libiconv
        pkgs.apple-sdk
      ]
      ++ [ pkgs.oniguruma ];
  });

  # Prebuilt Grok CLI; see ./grok-build.nix for the artifact source and update.
  grok = pkgs.callPackage ./grok-build.nix { };
  claude = claude-code-nix.packages.${system}.default;
  pi = pkgs.pi-coding-agent;
  agy = llm-agents-nix.packages.${system}.antigravity-cli;
  coderabbit = llm-agents-nix.packages.${system}.coderabbit-cli;
  inherit (pkgs) bubblewrap;
in
{
  inherit
    claude
    codex
    grok
    pi
    agy
    coderabbit
    forge
    bubblewrap
    ;
  all = [
    claude
    codex
    grok
    pi
    agy
    coderabbit
    forge
    bubblewrap
  ];
}
