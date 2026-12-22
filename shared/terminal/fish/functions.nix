{
  config,
  lib,
  pkgs,
  stdenv,
  ...
}: {
  xdg.configFile."fish/functions/agp.fish".source = ./functions/agp.fish;
  xdg.configFile."fish/functions/agw.fish".source = ./functions/agw.fish;
  xdg.configFile."fish/functions/airplane_mode_toggle.fish".source = ./functions/airplane_mode_toggle.fish;
  xdg.configFile."fish/functions/alert.fish".source = ./functions/alert.fish;
  xdg.configFile."fish/functions/bluetooth_toggle.fish".source = ./functions/bluetooth_toggle.fish;
  xdg.configFile."fish/functions/cargo_clean_repos.fish".source = ./functions/cargo_clean_repos.fish;
  xdg.configFile."fish/functions/ccp.fish".source = ./functions/ccp.fish;
  xdg.configFile."fish/functions/ccw.fish".source = ./functions/ccw.fish;
  xdg.configFile."fish/functions/cxp.fish".source = ./functions/cxp.fish;
  xdg.configFile."fish/functions/cxw.fish".source = ./functions/cxw.fish;
  xdg.configFile."fish/functions/check_airplane_mode.fish".source = ./functions/check_airplane_mode.fish;
  xdg.configFile."fish/functions/dunst_pause.fish".source = ./functions/dunst_pause.fish;
  xdg.configFile."fish/functions/env2fish.fish".source = ./functions/env2fish.fish;
  xdg.configFile."fish/functions/fish_greeting.fish".source = ./functions/fish_greeting.fish;
  xdg.configFile."fish/functions/git_worktree_create.fish".source = ./functions/git_worktree_create.fish;
  xdg.configFile."fish/functions/gkp.fish".source = ./functions/gkp.fish;
  xdg.configFile."fish/functions/gkw.fish".source = ./functions/gkw.fish;
  xdg.configFile."fish/functions/issue.fish".source = ./functions/issue.fish;
  xdg.configFile."fish/functions/git_worktree_remove_matching.fish".source = ./functions/git_worktree_remove_matching.fish;
  xdg.configFile."fish/functions/jj_track_bookmark.fish".source = ./functions/jj_track_bookmark.fish;
  xdg.configFile."fish/functions/pad_mp4.fish".source = ./functions/pad_mp4.fish;
  xdg.configFile."fish/functions/pdf_unlock.fish".source = ./functions/pdf_unlock.fish;
  xdg.configFile."fish/functions/pdf2epub.fish".source = ./functions/pdf2epub.fish;
  xdg.configFile."fish/functions/pdf2epub_layout.py".source = ./functions/pdf2epub_layout.py;
  xdg.configFile."fish/functions/prepare-books.fish".text = ''
    function prepare-books --description "Remove given filename prefixes and create missing EPUBs with pdf2epub"
        ${pkgs.python3.interpreter} ${./functions/prepare-books.py} $argv
    end
  '';
  xdg.configFile."fish/functions/pr_worktree.fish".source = ./functions/pr_worktree.fish;
  xdg.configFile."fish/functions/rgmatch.fish".source = ./functions/rgmatch.fish;
  xdg.configFile."fish/functions/sync_directories.fish".source = ./functions/sync_directories.fish;
  xdg.configFile."fish/functions/tks.fish".source = ./functions/tks.fish;
  xdg.configFile."fish/functions/uz.fish".source = ./functions/uz.fish;
  xdg.configFile."fish/functions/value_study.fish".source = ./functions/value_study.fish;
  xdg.configFile."fish/functions/wifi_monitor.fish".source = ./functions/wifi_monitor.fish;
  xdg.configFile."fish/functions/wifi_toggle.fish".source = ./functions/wifi_toggle.fish;
  xdg.configFile."fish/functions/wifi_watch.fish".source = ./functions/wifi_watch.fish;
}
