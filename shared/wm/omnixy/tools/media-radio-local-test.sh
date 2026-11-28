#!/usr/bin/env bash
# Exercise the real Local.qml: browse a fixture ~/Music, search it, and play a
# track and a folder into a stand-in for the mpv daemon. find, sh and sort are
# the real ones; systemctl and socat are stubs that record what they are given.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
radio_source=${RADIO_SOURCE:-"$here/../desktop/shell/plugins/panels/media-radio"}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/runtime" "$work/home/Music/Artist A/Album 1" "$work/home/Music/.stfolder"
chmod 700 "$work/runtime"
cp "$radio_source/Model.js" "$radio_source/Local.qml" "$work/"
export LOCAL_TEST_DIR="$work"

touch "$work/home/Music/Artist A/Album 1/01 One.mp3" "$work/home/Music/Artist A/Album 1/02 Two.flac" \
      "$work/home/Music/Artist A/Album 1/10 Ten.mp3" "$work/home/Music/Artist A/Album 1/cover.jpg" \
      "$work/home/Music/.stfolder/hidden.mp3"
mkdir "$work/home/Music/Artist B"

cat > "$work/bin/systemctl" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
[[ "$*" == "--user start omnixy-local.service" ]]
echo start >> "$LOCAL_TEST_DIR/starts"
SH

# Readiness is a connection with nothing to send; a command batch arrives on
# stdin. The player counts as up once the unit has been started.
cat > "$work/bin/socat" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
if [[ "$1" == "-u" ]]; then
  [[ -f "$LOCAL_TEST_DIR/starts" ]]
  exit 0
fi
cat >> "$LOCAL_TEST_DIR/payloads"
SH
chmod +x "$work/bin/systemctl" "$work/bin/socat"

cat > "$work/shell.qml" <<'QML'
import QtQuick
import Quickshell

ShellRoot {
  id: test
  property int ticks: 0
  property int step: 0

  function fail(message) {
    console.error("FAIL " + message)
    Qt.quit()
  }

  Local { id: local }

  Component.onCompleted: local.refresh()

  Timer {
    interval: 100
    repeat: true
    running: true
    onTriggered: {
      test.ticks++
      if (local.error) {
        test.fail(local.error)
        return
      }
      if (test.ticks >= 80) {
        test.fail("stuck at step " + test.step)
        return
      }
      if (test.step === 0 && !local.loading) {
        var top = local.listing.folders.map(function(f) { return f.path }).join("|")
        if (top !== "Artist A|Artist B") { test.fail("root listing was " + top); return }
        local.open("Artist A/Album 1")
        test.step = 1
      } else if (test.step === 1 && !local.loading) {
        var names = local.listing.tracks.map(function(t) { return t.name }).join("|")
        if (names !== "01 One|02 Two|10 Ten") { test.fail("album listing was " + names); return }
        local.play(local.listing.tracks[0], false)
        test.step = 2
      } else if (test.step === 2 && local.running && !local.busy) {
        local.queue({ kind: "localFolder", path: "Artist A/Album 1" })
        test.step = 3
      } else if (test.step === 3 && !local.busy) {
        local.search("one")
        test.step = 4
      } else if (test.step === 4 && !local.searching) {
        if (local.results.tracks.length !== 1 || local.results.tracks[0].path !== "Artist A/Album 1/01 One.mp3") {
          test.fail("search found " + JSON.stringify(local.results))
          return
        }
        local.up()
        test.step = 5
      } else if (test.step === 5 && !local.loading) {
        if (local.path !== "Artist A" || local.listing.folders.length !== 1) { test.fail("up went to " + local.path); return }
        console.log("PASS media-radio local")
        Qt.quit()
      }
    }
  }
}
QML

if ! PATH="$work/bin:$PATH" HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" XDG_CACHE_HOME="$work/cache" \
  QT_QPA_PLATFORM=offscreen QT_QPA_PLATFORMTHEME=generic \
  timeout 15 "${QUICKSHELL:-quickshell}" --no-color -p "$work" > "$work/log" 2>&1; then
  cat "$work/log"
  exit 1
fi
if ! grep -q 'PASS media-radio local' "$work/log" || grep -Eq 'FAIL|TypeError|ReferenceError' "$work/log"; then
  cat "$work/log"
  exit 1
fi
[[ $(wc -l < "$work/starts") -eq 1 ]] || { echo "FAIL the player was started more than once"; exit 1; }
music="$work/home/Music"
expected=$(printf '%s\n' \
  "{\"command\":[\"loadfile\",\"$music/Artist A/Album 1/01 One.mp3\",\"replace\"]}" \
  "{\"command\":[\"loadlist\",\"$work/runtime/omnixy-local.m3u\",\"append-play\"]}")
[[ $(<"$work/payloads") == "$expected" ]] || { echo "FAIL mpv was sent:"; cat "$work/payloads"; exit 1; }
expected=$(printf '%s\n' "$music/Artist A/Album 1/01 One.mp3" "$music/Artist A/Album 1/02 Two.flac" \
  "$music/Artist A/Album 1/10 Ten.mp3")
[[ $(<"$work/runtime/omnixy-local.m3u") == "$expected" ]] || { echo "FAIL the playlist held:"; cat "$work/runtime/omnixy-local.m3u"; exit 1; }
echo "PASS media-radio local"
