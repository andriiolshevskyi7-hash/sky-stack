#!/bin/bash
# Bakes the Winter Front map: heightmap (erosion), lighting and colours.
# Takes ~4 minutes; the results in assets/maps/winter are committed, so the
# game and CI never run this. Needs: python3 with numpy, numba, pillow; godot.
set -e
cd "$(dirname "$0")/../.."
python3 tools/bake/winter_terrain.py "$@"
godot --headless --script res://tools/bake/pack_height.gd -- winter
godot --headless --import >/dev/null 2>&1 || true
ls -la assets/maps/winter
