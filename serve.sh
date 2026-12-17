#!/usr/bin/env bash
set -euo pipefail

WORKSPACE="${WORKSPACE:-/workspace}"
REPO_DIR="${WORKSPACE}/basalt"
MODEL_REPO="jesdga/Qwen4-35B-A3B-Basalt"

# Default: MXFP8 (~57.6 GiB, higher accuracy). Override with QUANT=NVFP4 if you want more headroom/speed.
QUANT="${QUANT:-MXFP8}"
case "${QUANT}" in
  MXFP8|mxfp8)
    MODEL_FILE="Qwen4-35B-A3B-MXFP8.basalt"
    ALIAS="qwen4-mxfp8"
    ;;
  NVFP4|nvfp4)
    MODEL_FILE="Qwen4-35B-A3B-NVFP4.basalt"
    ALIAS="qwen4-nvfp4"
    ;;
  *)
    echo "Unsupported QUANT='${QUANT}'. Use MXFP8 or NVFP4." >&2
    exit 1
    ;;
esac

HOST="${HOST:-127.0.0.1}"
PORT="${PORT:-8000}"           # Matches your SSH tunnel: -L 127.0.0.1:8000:127.0.0.1:8000
MAX_CONTEXT="${MAX_CONTEXT:-524288}"
MAX_RUNNING="${MAX_RUNNING:-2}"
KV_TYPE="${KV_TYPE:-nvfp4}"

mkdir -p "${WORKSPACE}"
cd "${WORKSPACE}"

if [ ! -d "${REPO_DIR}/.git" ]; then
  git clone https://github.com/jesdga95/basalt "${REPO_DIR}"
fi

cd "${REPO_DIR}"

cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j

if ! command -v hf >/dev/null 2>&1; then
  python3 -m pip install -q huggingface_hub
fi

hf download "${MODEL_REPO}" "${MODEL_FILE}" --local-dir models

if [ -f basalt_config.json ]; then
  cp basalt_config.json "basalt_config.json.bak.$(date +%Y%m%d-%H%M%S)"
fi

cat << EOF > basalt_config.json
{
  "version": 2,
  "models": [
    {
      "model": "models/${MODEL_FILE}",
      "alias": "${ALIAS}",
      "gpu": "0",
      "max-context": ${MAX_CONTEXT},
      "kv": "${KV_TYPE}",
      "vision": "dynamic",
      "max-running": ${MAX_RUNNING},
      "answer-room": 16384,
      "reasoning-effort": "xhigh",
      "relaxed-drafting": 0.5
    }
  ],
  "engine": {
    "resident-experts": true,
    "vram-reserve-mib": 700
  },
  "server": {
    "host": "${HOST}",
    "port": ${PORT}
  }
}
EOF

python3 -m json.tool basalt_config.json > /dev/null
echo "OK: basalt_config.json updated (${MODEL_FILE}, max-context=${MAX_CONTEXT}, max-running=${MAX_RUNNING} on ${HOST}:${PORT})"

exec build/bin/basalt serve --config basalt_config.json
