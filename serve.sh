#!/usr/bin/env bash
set -euo pipefail

WORKSPACE="${WORKSPACE:-/workspace}"
REPO_DIR="${WORKSPACE}/basalt"
MODEL_REPO="jesdga/Qwen4-35B-A3B-Basalt"
MODEL_FILE="Qwen4-35B-A3B-NVFP4.basalt"
LOG_FILE="${WORKSPACE}/basalt-server-$(date +%Y%m%d-%H%M%S).log"

mkdir -p "${WORKSPACE}"
cd "${WORKSPACE}"

if [ ! -d "${REPO_DIR}/.git" ]; then
  git clone https://github.com/jesdga95/basalt "${REPO_DIR}"
fi

cd "${REPO_DIR}"

cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j

cd "${REPO_DIR}"
if ! command -v hf >/dev/null 2>&1; then
  python3 -m pip install -q huggingface_hub
fi
hf download "${MODEL_REPO}" "${MODEL_FILE}" --local-dir models

nohup build/bin/basalt serve \
  --model "models/${MODEL_FILE}" \
  --alias Qwen4-35B-A3B-Spark \
  --host 127.0.0.1 \
  --port 8000 \
  --kv int8 \
  --max-context 131072 \
  --reasoning-effort xhigh \
  > "${LOG_FILE}" 2>&1 < /dev/null &

if [ -f basalt_config.json ]; then
  cp basalt_config.json basalt_config.json.bak
fi

cat << 'EOF' > basalt_config.json
{
  "version": 2,
  "models": [
    {
      "model": "models/Qwen4-35B-A3B-NVFP4.basalt",
      "alias": "qwen4",
      "gpu": "0",
      "max-context": 262144,
      "kv": "nvfp4",
      "vision": "dynamic",
      "max-running": 24,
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
    "host": "127.0.0.1",
    "port": 8080
  }
}
EOF

python3 -m json.tool basalt_config.json > /dev/null
echo "OK: basalt_config.json updated and valid"

# Note: Stop the background process on port 8000 first if you want this foreground server to bind to 8000.
build/bin/basalt serve --config basalt_config.json --port 8000
