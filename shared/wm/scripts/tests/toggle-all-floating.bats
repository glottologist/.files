#!/usr/bin/env bats

setup() {
  TEST_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")" && pwd)"
  SCRIPT="$TEST_DIR/../toggle-all-floating.sh"
  export HYPRCTL="$BATS_TEST_TMPDIR/hyprctl"
  export HYPRCTL_LOG="$BATS_TEST_TMPDIR/hyprctl.log"
  export FAKE_WORKSPACE='{"id":3,"name":"3"}'

  cat >"$HYPRCTL" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
case "$*" in
  "-j activeworkspace") printf '%s\n' "$FAKE_WORKSPACE" ;;
  "-j clients") printf '%s\n' "$FAKE_CLIENTS" ;;
  --batch\ *) printf '%s\n' "$2" >>"$HYPRCTL_LOG" ;;
  *) echo "unexpected hyprctl: $*" >&2; exit 90 ;;
esac
SH
  chmod +x "$HYPRCTL"
}

client() {
  printf '{"address":"%s","mapped":%s,"hidden":%s,"floating":%s,"workspace":{"id":%s}}' "$@"
}

@test "floats every visible window on the workspace when one is tiled" {
  export FAKE_CLIENTS="[$(client 0xa true false false 3),$(client 0xb true false true 3),$(client 0xc true true false 3),$(client 0xd true false false 4),$(client 0xe false false false 3)]"

  run bash "$SCRIPT"

  [ "$status" -eq 0 ]
  [ "$(cat "$HYPRCTL_LOG")" = "dispatch setfloating address:0xa ; dispatch setfloating address:0xb" ]
}

@test "tiles every window again when all are floating" {
  export FAKE_CLIENTS="[$(client 0xa true false true 3),$(client 0xb true false true 3)]"

  run bash "$SCRIPT"

  [ "$status" -eq 0 ]
  [ "$(cat "$HYPRCTL_LOG")" = "dispatch settiled address:0xa ; dispatch settiled address:0xb" ]
}

@test "dispatches nothing on an empty workspace" {
  export FAKE_CLIENTS="[$(client 0xd true false false 4)]"

  run bash "$SCRIPT"

  [ "$status" -eq 0 ]
  [ ! -e "$HYPRCTL_LOG" ]
}
