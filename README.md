```
git clone https://github.com/mihai-ufy/bslt-serve-q4.git
chmod +x bslt-serve-q4/serve.sh

./bslt-serve-q4/serve.sh

QUANT=NVFP4 ./bslt-serve-q4/serve.sh


## muse
chmod +x bslt-serve-q4/serve-muse.sh
./bslt-serve-q4/serve-muse.sh
```


Port fowarding
```
while true
      ssh -N -o ExitOnForwardFailure=yes -o ServerAliveInterval=15 -o ServerAliveCountMax=6 -o TCPKeepAlive=yes -o ConnectTimeout=15 -i ~/.ssh/id_ed25519_fastai -p <id> -L 127.0.0.1:8000:127.0.0.1:8000 root@<ip>
      echo "Disconnected (exit=$status), retrying in 3s..."
      sleep 3
  end
```
