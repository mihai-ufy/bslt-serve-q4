# bslt-serve-q4

```mermaid
flowchart LR
    subgraph Client["Local Machine"]
        SSH["SSH Tunnel\n127.0.0.1:8000"]
    end

    subgraph Server["Remote GPU Host"]
        subgraph Stack["bslt-serve-q4"]
            Q4["Qwen 4\n(serve.sh / NVFP4)"]
            MUSE["Muse\n(run-megine-muse.sh / serve-muse.sh)"]
        end
        CUDA["CUDA Runtime\n(/opt/cuda -> cuda-13.2)"]
    end

    Client <-->|Port Forwarding| Server
    Q4 <-->|Draft / Context| MUSE
    Q4 --> CUDA
    MUSE --> CUDA
```

## Setup

```bash
git clone [https://github.com/mihai-ufy/bslt-serve-q4.git](https://github.com/mihai-ufy/bslt-serve-q4.git)
chmod +x bslt-serve-q4/serve.sh
./bslt-serve-q4/serve.sh
```

To run with NVFP4 quantization:

```bash
QUANT=NVFP4 ./bslt-serve-q4/serve.sh
```

## Run Variants

### Muse DFlash

```bash
chmod +x bslt-serve-q4/run-megine-muse.sh
./bslt-serve-q4/run-megine-muse.sh
```

### Muse Glimmer Basalt

```bash
chmod +x bslt-serve-q4/serve.sh
./bslt-serve-q4/serve-muse.sh
```

## Port Forwarding

Keep an SSH tunnel open on port `8000` with automatic reconnects:

```fish
while true
    ssh -N -o ExitOnForwardFailure=yes -o ServerAliveInterval=15 -o ServerAliveCountMax=6 -o TCPKeepAlive=yes -o ConnectTimeout=15 -i ~/.ssh/id_ed25519_fastai -p <id> -L 127.0.0.1:8000:127.0.0.1:8000 root@<ip>
    set -l status $pipestatus[1]
    echo "Disconnected (exit=$status), retrying in 3s..."
    sleep 3
end
```

## Troubleshooting

### CUDA Version Mismatch

If a script requires a newer CUDA version (for example, `13.4`) than the default symlink provides:

```bash
ln -s /usr/local/cuda-13.2 /opt/cuda
./run-megine-muse.sh
```
