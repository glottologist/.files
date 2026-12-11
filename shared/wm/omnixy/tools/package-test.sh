#!/usr/bin/env bash
set -uo pipefail
fail() { echo "FAIL $1"; exit 1; }
out=$(nix build --no-link --print-out-paths --impure --expr '
  let pkgs = import <nixpkgs> {};
  in pkgs.callPackage ./shared/wm/omnixy/package.nix { codexbar = pkgs.hello; }' 2>&1 | tail -1)
[ -d "$out/bin" ] || fail "build failed: $out"
[ -x "$out/bin/omnixy-theme-set" ] || fail "omnixy-theme-set missing"
[ -x "$out/bin/omnixy-pkg-present" ] || fail "pkg-present resolver missing"
[ -x "$out/bin/omnixy-update-available" ] || fail "update-available missing"
[ -x "$out/bin/omnixy-plymouth-set" ] || fail "plymouth stub missing"
grep -q "not changed at runtime" "$out/bin/omnixy-plymouth-set" || fail "plymouth is not a stub"
[ -x "$out/bin/uwsm-app" ] || fail "uwsm-app missing"
[ -x "$out/bin/ttfx" ] || fail "ttfx shim missing"
"$out/bin/ttfx" --version 2>&1 | grep -q "TerminalTextEffects" || fail "ttfx shim does not run"
[ -x "$out/bin/omnixy-network-speedtest-record" ] || fail "speedtest recorder missing"
[ -n "$(XDG_STATE_HOME=$(mktemp -d) "$out/bin/omnixy-network-speedtest-record" --history 2>&1)" ] \
  && fail "speedtest recorder reports something with no history"
XDG_STATE_HOME=$(mktemp -d) "$out/bin/omnixy-network-speedtest-record" --nonsense 2>/dev/null \
  && fail "speedtest recorder accepts an unknown argument"
[ -x "$out/bin/omnixy-source-control-record" ] || fail "source-control recorder missing"
"$out/bin/omnixy-source-control-record" --nonsense 2>/dev/null \
  && fail "source-control recorder accepts an argument"
[ -f "$out/shell/plugins/panels/source-control/Panel.qml" ] || fail "source-control panel missing"
[ -f "$out/shell/plugins/panels/media-radio/Panel.qml" ] || fail "media-radio panel missing"
[ -f "$out/shell/plugins/panels/media-radio/Service.qml" ] || fail "media-radio service missing"
[ -f "$out/shell/plugins/panels/media-radio/Spotify.qml" ] || fail "media-radio Spotify source missing"
[ -f "$out/shell/plugins/panels/media-radio/Plex.qml" ] || fail "media-radio Plex source missing"
[ -f "$out/shell/plugins/panels/media-radio/Local.qml" ] || fail "media-radio local source missing"
[ -x "$out/bin/omnixy-plex-auth" ] || fail "plex link tool missing"
"$out/bin/omnixy-plex-auth" --help | grep -q -- "--server" || fail "plex link tool does not run"
grep -q "$(nix eval --raw --impure --expr '(import <nixpkgs> {}).hello')/bin/codexbar" "$out/bin/omnixy-agent-usage-grok" || fail "codexbar not substituted"
grep -q '@codexbar@' "$out/bin/omnixy-agent-usage-grok" && fail "placeholder survived"
head -1 "$out/bin/omnixy-menu" | grep -q '^#!/nix/store' || fail "shebangs not patched"
[ -f "$out/config/omnixy/shell.json" ] || fail "shell.json missing"
[ -f "$out/default/omnixy/omnixy-menu.jsonc" ] || fail "menu missing"
runtime=$(nix eval --impure --expr 'let pkgs = import <nixpkgs> {}; in (pkgs.callPackage ./shared/wm/omnixy/package.nix { codexbar = pkgs.hello; }).runtimePath' --raw)
grep -q vips <<<"$runtime" || fail "runtimePath lacks vips"
grep -q socat <<<"$runtime" || fail "runtimePath lacks socat, which carries mpv's IPC"
grep -q spotify-player <<<"$runtime" || fail "runtimePath lacks spotify-player"
grep -q hyprlock <<<"$runtime" || fail "runtimePath lacks hyprlock"
[ ! -e "$out/shell/plugins/lock" ] || fail "shell lock plugin was not removed"
grep -q 'exec_cmd("hyprlock")' "$out/bin/omnixy-system-lock" || fail "omnixy-system-lock does not launch hyprlock"
grep -q -- '--recover' "$out/bin/omnixy-system-lock" || fail "omnixy-system-lock lacks --recover"
grep -q 'pgrep -x hyprlock' "$out/bin/omnixy-system-sleep-lock" || fail "omnixy-system-sleep-lock does not check hyprlock"
grep -q 'pgrep -x hyprlock' "$out/shell/plugins/services/idle/Service.qml" || fail "idle service still queries shell lock"
[ -f "$out/shell/Commons/Colors.qml" ] || fail "Colors.qml missing"
[ ! -e "$out/shell/Commons/Color.qml" ] || fail "Color.qml still present"
grep -q 'singleton Colors 1.0 Colors.qml' "$out/shell/Commons/qmldir" || fail "qmldir does not export Colors"
grep -rnE '(^|[^.[:alnum:]_])Color\.' "$out/shell" --include='*.qml' && fail "unrenamed Color. reference survived in shell QML"
echo PASS
