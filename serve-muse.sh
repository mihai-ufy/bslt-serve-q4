#!/usr/bin/env bash
set -euo pipefail

WORKSPACE="${WORKSPACE:-/workspace}"
REPO_DIR="${WORKSPACE}/basalt"
BASALT_REPO="${BASALT_REPO:-https://github.com/jesdga95/basalt}"

# Default: NVFP4 (best fit for Blackwell 32 GB). Override with QUANT=INT4.
QUANT="${QUANT:-NVFP4}"
case "${QUANT}" in
  NVFP4|nvfp4)
    MODEL_REPO="meta-models/Muse-Glimmer-1.5-30B-NVFP4"
    DRAFT_REPO="meta-models/Muse-Glimmer-1.5-30B-NVFP4-assistant"
    ALIAS="muse-glimmer-1.5-nvfp4"
    KV_DEFAULT="nvfp4"
    ;;
  INT4|int4)
    MODEL_REPO="meta-models/Muse-Glimmer-1.5-30B-INT4"
    DRAFT_REPO="meta-models/Muse-Glimmer-1.5-30B-INT4-assistant"
    ALIAS="muse-glimmer-1.5-int4"
    KV_DEFAULT="fp8"
    ;;
  *)
    echo "Unsupported QUANT='${QUANT}'. Use NVFP4 or INT4." >&2
    exit 1
    ;;
esac

HOST="${HOST:-127.0.0.1}"
PORT="${PORT:-8000}"              # Matches SSH tunnel: -L 127.0.0.1:8000:127.0.0.1:8000
MAX_CONTEXT="${MAX_CONTEXT:-262144}" # 32 GB safe default; raise only if KV stays inside VRAM
MAX_RUNNING="${MAX_RUNNING:-4}"      # Lower than Qwen MoE to protect 32 GB VRAM with DFlash2
KV_TYPE="${KV_TYPE:-${KV_DEFAULT}}"
VRAM_RESERVE_MIB="${VRAM_RESERVE_MIB:-1536}"
ENABLE_VISION="${ENABLE_VISION:-true}"
ENABLE_DFLASH="${ENABLE_DFLASH:-true}"

mkdir -p "${WORKSPACE}"
cd "${WORKSPACE}"

if [ ! -d "${REPO_DIR}/.git" ]; then
  git clone "${BASALT_REPO}" "${REPO_DIR}"
fi

cd "${REPO_DIR}"

cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j

if ! command -v hf >/dev/null 2>&1; then
  python3 -m pip install -q huggingface_hub
fi

MODEL_DIR="models/${ALIAS}"
DRAFT_DIR="models/${ALIAS}-dflash2"
mkdir -p "${MODEL_DIR}"

hf download "${MODEL_REPO}" --local-dir "${MODEL_DIR}"

DRAFT_JSON_SNIPPET=""
if [ "${ENABLE_DFLASH}" = "true" ]; then
  mkdir -p "${DRAFT_DIR}"
  hf download "${DRAFT_REPO}" --local-dir "${DRAFT_DIR}"
  DRAFT_JSON_SNIPPET=$(cat << 'EOF'
      "speculative": {
        "type": "dflash2",
        "draft-model": "DRAFT_DIR_PLACEHOLDER",
        "relaxed-drafting": 0.5
      },
EOF
)
  DRAFT_JSON_SNIPPET="${DRAFT_JSON_SNIPPET//DRAFT_DIR_PLACEHOLDER/${DRAFT_DIR}}"
fi

VISION_MODE="dynamic"
if [ "${ENABLE_VISION}" != "true" ]; then
  VISION_MODE="off"
fi

if [ -f basalt_config.json ]; then
  cp basalt_config.json "basalt_config.json.bak.$(date +%Y%m%d-%H%M%S)"
fi

cat << EOF > basalt_config.json
{
  "version": 2,
  "models": [
    {
      "model": "${MODEL_DIR}",
      "alias": "${ALIAS}",
      "gpu": "0",
      "max-context": ${MAX_CONTEXT},
      "kv": "${KV_TYPE}",
      "vision": "${VISION_MODE}",
      "max-running": ${MAX_RUNNING},
      "answer-room": 16384,
      "reasoning-effort": "xhigh"
${DRAFT_JSON_SNIPPET%$'\n'}
    }
  ],
  "engine": {
    "vram-reserve-mib": ${VRAM_RESERVE_MIB}
  },
  "server": {
    "host": "${HOST}",
    "port": ${PORT}
  }
}
EOF

python3 -m json.tool basalt_config.json > /dev/null
echo "OK: basalt_config.json updated (${MODEL_REPO}, dflash2=${ENABLE_DFLASH}, max-context=${MAX_CONTEXT}, max-running=${MAX_RUNNING} on ${HOST}:${PORT})"

exec bin/basalt serve --config basalt_config.json
