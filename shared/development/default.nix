{
  pkgs,
  neovim-flake,
  ...
}:
let
  system = pkgs.stdenv.hostPlatform.system;
  neovimPkgs = neovim-flake.legacyPackages.${system};
  neovimDeveloper =
    (neovim-flake.overlays.default neovimPkgs (neovimPkgs // { inherit system; })).neovim-developer;
in
{
  imports = [
    ./git/default.nix
    ./jj/default.nix
    ./vscode/default.nix
  ];

  home.packages = with pkgs; [
    devbox # Dev envs
    difftastic # A syntax-aware diff
    earthbuild # Community fork of Earthly (build automation)
    exercism # A Go based command line tool for exercism.io
    git-filter-repo # Rewrite git repository history

    helix # A post-modern modal text editor
    jupyter # The Jupyter HTML notebook is a web-based notebook environment for interactive computing
    (vimPlugins.LazyVim.overrideAttrs (old: {
      installPhase = old.installPhase + ''
        rm -f $out/LICENSE
      '';
    }))
    leetcode-cli # A command-line tool for LeetCode
    leetgo # A command-line tool for LeetCode
    logkeys # A GNU/Linux keylogger that works!
    netlify-cli # CLI to manage netlify deployments
    newman # A command line runner for Postman
    neovimDeveloper
    opencommit # AI-powered commit message generator
    poedit # Cross-platform gettext catalogs (.po files) editor
    remarshal # Convert between TOML, YAML and JSON
    screenkey # A screencast tool to display your keys inspired by Screenflick
    silver-searcher-ng # Ack like searcher focused on code
    universal-ctags # A maintained ctags implementation
    usbutils # USb Utlities
    wakatime-cli # Wakatime dev stats command line
    watchexec # Universal watcher
    devin-desktop # Agentic IDE (rebranded from Windsurf)
    lftp # File transfer program supporting a number of network protocols
    filezilla # Graphical FTP, FTPS and SFTP client
  ];

  programs = {
    gh.enable = true;
  };

  services = {
    lorri.enable = true;
  };
}
