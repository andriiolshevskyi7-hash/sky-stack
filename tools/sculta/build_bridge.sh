#!/bin/sh
# Builds the west crossing's stone viaduct (whole and ruined) with Sculta
# (https://github.com/wrong-nebula/sculta, npm package sculta-3d):
#   sh tools/sculta/build_bridge.sh
set -e
cd "$(dirname "$0")/../.."
SRC=tools/sculta/stone_viaduct.sculta
OUT=assets/models
mkdir -p "$OUT"
# (the last part a script names is the one exported)
{ cat "$SRC"; echo "whole = viaduct"; } | npx -y sculta-3d eval --strict --out "$OUT/stone_viaduct.glb" -
npx -y sculta-3d eval --strict --out "$OUT/stone_viaduct_ruined.glb" "$SRC"
