#!/usr/bin/env bash
set -euo pipefail

WORKSPACE="${WORKSPACE:-/workspace}"
REPO_DIR="${WORKSPACE}/mengine"
MODEL_DIR="${WORKSPACE}/models/glimmer-nvfp4"
DFLASH_DIR="${WORKSPACE}/models/glimmer-dflash"
PORT="${PORT:-8000}"
NVCC="${NVCC:-/opt/cuda/bin/nvcc}"

for cmd in git cmake ninja python3 nvidia-smi; do
  command -v "$cmd" >/dev/null || { echo "Missing: $cmd" >&2; exit 1; }
done
[ -x "$NVCC" ] || { echo "No nvcc at $NVCC (needs CUDA 13.4+)" >&2; exit 1; }

if [ -d "$REPO_DIR/.git" ]; then
  git -C "$REPO_DIR" pull --ff-only
else
  git clone https://github.com/satellitedown/mengine "$REPO_DIR"
fi
cd "$REPO_DIR"
git log -1 --oneline

cmake --preset release -DCMAKE_CUDA_COMPILER="$NVCC"
cmake --build --preset release -j

command -v hf >/dev/null || python3 -m pip install -q huggingface_hub
hf download meta-models/Muse-Glimmer-1.5-30B-NVFP4 --local-dir "$MODEL_DIR"
hf download meta-models/Muse-Glimmer-1.5-30B-NVFP4-assistant --local-dir "$DFLASH_DIR"

exec ./build/apps/mengine-serve \
  --model-dir "$MODEL_DIR" \
  --dflash-dir "$DFLASH_DIR" \
  --host 127.0.0.1 --port "$PORT" --ctx auto
