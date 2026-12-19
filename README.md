# bun-aot-native

Minimal repro of a Bun 1.5.0 `--compile --aot` memory/size regression with native add-ons on macOS. See `ISSUE.md`. Run: `bun install`, build as in ISSUE.md, `./run-all.sh 5 control-jit control-aot onnx-jit onnx-aot` (copy `libonnxruntime.1.dylib` into `$TMPDIR` first so the JIT build can run). Linux: `Dockerfile.linux`.
