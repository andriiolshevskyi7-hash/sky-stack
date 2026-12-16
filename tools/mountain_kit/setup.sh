#!/usr/bin/env bash
# Один раз: бібліотеки й дві моделі (разом ~120 МБ, плюс PyTorch).
set -euo pipefail
cd "$(dirname "$0")"
python3 -m venv .venv
. .venv/bin/activate
pip install -q torch --index-url https://download.pytorch.org/whl/cpu || pip install -q torch
pip install -q -r requirements.txt
mkdir -p models
get() { [ -f "models/$1" ] || curl -fSL --retry 3 -o "models/$1" "$2"; echo "$3  models/$1" | sha256sum -c -; }
get depth_anything_v2_vits.onnx https://github.com/fabio-sim/Depth-Anything-ONNX/releases/download/v2.0.0/depth_anything_v2_vits.onnx d2b11a11c1d4a12b47608fa65a17ee9a4c605b55ee1730c8e3b526304f2562be
get RealESRGAN_x4plus_anime_6B.pth https://github.com/xinntao/Real-ESRGAN/releases/download/v0.2.2.4/RealESRGAN_x4plus_anime_6B.pth f872d837d3c90ed2e05227bed711af5671a6fd1c9f7d7e91c911a61f155e99da
echo "Готово. Далі: . .venv/bin/activate && python3 make_mountain.py --help"
