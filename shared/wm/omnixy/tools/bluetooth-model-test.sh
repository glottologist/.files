#!/usr/bin/env bash
# Pairing-state classification in the Bluetooth panel's Model.js and
# omnixy-bluetooth-device.
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
model="$root/desktop/shell/plugins/panels/bluetooth/Model.js"
script="$root/desktop/bin/omnixy-bluetooth-device"
fail() { echo "FAIL $1"; exit 1; }
[ -f "$model" ] || fail "Model.js missing"
[ -x "$script" ] || fail "omnixy-bluetooth-device missing"

node --input-type=commonjs - "$model" <<'JS' || fail "Model.js assertions"
const assert = require("assert")
const Model = require(process.argv[2])

const halfPaired = { address: "D6:75:12:99:A7:41", name: "Mobi Fold", paired: false, bonded: false, trusted: true, connected: false }
const pairedOnly = { address: "D1:96:D5:48:E1:A4", name: "YOGA Mouse", paired: true, bonded: false, trusted: false, connected: false }
const bondedOnly = { address: "F1:0B:54:F7:2A:36", name: "Rachel", paired: false, bonded: true, trusted: false, connected: false }
const connected = { address: "AC:80:0A:A4:47:2E", name: "WF-1000XM5", paired: true, bonded: true, trusted: true, connected: true }

assert.strictEqual(Model.isPairedDevice(halfPaired), false)
assert.strictEqual(Model.isPairedDevice(pairedOnly), true)
assert.strictEqual(Model.isPairedDevice(bondedOnly), true)
assert.strictEqual(Model.isPairedDevice(null), false)

assert.strictEqual(Model.connectAction(halfPaired), "pair")
assert.strictEqual(Model.connectAction(pairedOnly), "connect")
assert.strictEqual(Model.connectAction(bondedOnly), "connect")

const groups = Model.deviceLists([halfPaired, pairedOnly, bondedOnly, connected])
assert.deepStrictEqual(groups.connected.map(d => d.name), ["WF-1000XM5"])
assert.deepStrictEqual(groups.known.map(d => d.name), ["Rachel", "YOGA Mouse"])
assert.deepStrictEqual(groups.discovered.map(d => d.name), ["Mobi Fold"])
JS

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

cat > "$tmp/bluetoothctl" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$BT_LOG"
case "$1" in
  show)
    printf 'Powered: yes\n'
    ;;
  info)
    if [[ -f "$BT_PAIRED_FLAG" ]]; then
      printf 'Paired: yes\nBonded: yes\n'
    else
      printf 'Paired: no\nBonded: no\n'
    fi
    ;;
  pair)
    if [[ "$BT_PAIR_MODE" == "succeed" ]]; then
      touch "$BT_PAIRED_FLAG"
      exit 0
    fi
    exit 1
    ;;
  trust|connect|disconnect|remove)
    exit 0
    ;;
esac
STUB
chmod +x "$tmp/bluetoothctl"

addr="D6:75:12:99:A7:41"

# Failed pair must exit non-zero without trusting or connecting.
log="$tmp/fail.log"
if PATH="$tmp:$PATH" BT_LOG="$log" BT_PAIRED_FLAG="$tmp/paired-fail" BT_PAIR_MODE="fail" \
    bash "$script" pair "$addr"; then
  fail "pair succeeded when bluetoothctl pair failed"
fi
grep -qx "pair $addr" "$log" || fail "failed pair did not attempt bluetoothctl pair"
grep -qx "trust $addr" "$log" && fail "failed pair trusted device"
grep -qx "connect $addr" "$log" && fail "failed pair connected device"

# Successful pair trusts and connects.
log="$tmp/ok.log"
PATH="$tmp:$PATH" BT_LOG="$log" BT_PAIRED_FLAG="$tmp/paired-ok" BT_PAIR_MODE="succeed" \
  bash "$script" pair "$addr" || fail "successful pair exited non-zero"
grep -qx "pair $addr" "$log" || fail "successful pair did not run bluetoothctl pair"
grep -qx "trust $addr" "$log" || fail "successful pair did not trust device"
grep -qx "connect $addr" "$log" || fail "successful pair did not connect device"

# Connect on an unpaired device must not trust it.
log="$tmp/connect-unpaired.log"
PATH="$tmp:$PATH" BT_LOG="$log" BT_PAIRED_FLAG="$tmp/paired-none" BT_PAIR_MODE="fail" \
  bash "$script" connect "$addr" || fail "connect on unpaired device failed"
grep -qx "trust $addr" "$log" && fail "connect trusted unpaired device"
grep -qx "connect $addr" "$log" || fail "connect did not run bluetoothctl connect"

echo "ok"
