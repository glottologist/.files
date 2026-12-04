#!/usr/bin/env bash
# Floats every visible window on the active workspace, or tiles them all again
# when none is tiled. It stands in for `workspaceopt allfloat`, which Hyprland
# 0.55 deprecated; unlike that option, windows opened afterwards still tile.
# The dispatchers are hyprlang ones, so this serves the classic session; the
# Lua sessions run the same toggle from binding-loader.lua.
set -euo pipefail

HYPRCTL="${HYPRCTL:-hyprctl}"

workspace="$("$HYPRCTL" -j activeworkspace | jq -r '.id')"
clients="$("$HYPRCTL" -j clients | jq -c --argjson workspace "$workspace" \
  '[.[] | select(.mapped and (.hidden | not) and .workspace.id == $workspace)]')"

if jq -e 'any(.[]; .floating | not)' <<<"$clients" >/dev/null; then
  dispatcher=setfloating
else
  dispatcher=settiled
fi

batch="$(jq -r --arg dispatcher "$dispatcher" \
  '[.[] | "dispatch \($dispatcher) address:\(.address)"] | join(" ; ")' <<<"$clients")"

if [[ -n "$batch" ]]; then
  "$HYPRCTL" --batch "$batch" >/dev/null
fi
