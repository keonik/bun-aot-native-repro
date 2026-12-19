#!/usr/bin/env bash
# sizes, idle RSS, and signature counts for each binary (no load test; add oha if wanted)
# onnx-jit is not self-contained: the .so must sit in $TMPDIR (/tmp) as a sidecar, as a real app's Dockerfile does
cp node_modules/onnxruntime-node/bin/napi-v6/linux/$(uname -m | sed "s/x86_64/x64/;s/aarch64/arm64/")/libonnxruntime.so.1 /tmp/
for b in control-jit control-aot onnx-jit onnx-aot; do
  PORT=3999 dist/$b >/tmp/$b.log 2>&1 & pid=$!
  for i in $(seq 1 50); do curl -sf localhost:3999/health >/dev/null && break; sleep 0.2; done
  sleep 2
  echo "$b size=$(stat -c%s dist/$b) rss_kb=$(ps -o rss= -p $pid) health=$(curl -s -m2 localhost:3999/health) elf_so_sig=$(grep -a -o -c 'libonnxruntime.so.1' dist/$b)"
  kill $pid; wait $pid 2>/dev/null
done
