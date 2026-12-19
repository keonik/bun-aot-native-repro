# Repro: bun build --compile --aot embeds duplicate dylibs on macOS

**Title:** `bun build --compile --aot` on macOS: bundling onnxruntime-node embeds both identical dylibs and raises idle RSS ~3.7x vs JIT (+45 MB per embedded dylib)

## Environment

- Bun 1.5.0+9749a871a (`bun --revision`)
- macOS 26 (Darwin 25.6.0), arm64 (Apple Silicon). Also checked Linux arm64 in Docker (`oven/bun:1.5.0`).
- onnxruntime-node 1.31.1, sharp 0.35.6

## Steps

```sh
bun install            # onnxruntime-node 1.31.1 (the darwin package ships two identical 45 MB dylibs)
bun build --compile server-control.ts --outfile dist/control-jit
bun build --compile --aot server-control.ts --outfile dist/control-aot
bun build --compile server-onnx.ts --outfile dist/onnx-jit
bun build --compile --aot server-onnx.ts --outfile dist/onnx-aot
```

`server-onnx.ts` only does `import * as ort from "onnxruntime-node"` and starts a `Bun.serve` returning `ok`. `server-control.ts` is the same without the import. No InferenceSession is created. Measure with `./measure.sh dist/<bin>` (starts the binary, waits 3 s for idle RSS via `ps`, runs `oha -z 10s -c 50` on `/health`, reads RSS again). `run-all.sh` interleaves the binaries over several rounds.

Note: the JIT onnx binary is not self-contained on macOS (or Linux). It embeds only the `.node` and fails with `Library not loaded: @rpath/libonnxruntime.1.dylib` unless the dylib is present in `$TMPDIR` (the Dockerfile in the real app copies it next to the binary). I placed the dylib in `$TMPDIR` for the JIT runs. The `--aot` binary works with no sidecar.

## Expected

`--aot` memory and size comparable to or lower than JIT, as for apps without native add-ons (control: 53.6 MB vs 139.5 MB binary, same idle RSS, same throughput). Each shared library embedded once.

## Actual (macOS arm64, 5 interleaved rounds, values identical across rounds to +-1 MB)

| binary | size | idle RSS | RSS after `oha -z 10s -c 50` | req/s (noisy) |
|---|---|---|---|---|
| control JIT | 139.5 MB | 11 MB | 23 MB | ~100-120k |
| control AOT | 53.6 MB | 12 MB | 21 MB | ~100-120k |
| onnx JIT (dylib sidecar in `$TMPDIR`) | 139.9 MB | 33 MB | 45 MB | ~105-118k |
| onnx AOT | 154.1 MB | 121 MB | 129 MB | ~99-120k |
| onnx AOT, one of the two dylibs deleted before build | 108.4 MB | 78 MB | 86 MB | ~96-120k |
| sharp AOT (libvips 18 MB dylib; JIT build does not load libvips at all) | 83.1 MB | 60 MB | 68-69 MB | ~90-120k |

Caveat: load average on the machine was 6-13 (other work running), not <4. RSS and size are deterministic here; throughput varies and should not be read as a difference.

Linux arm64 (Docker `oven/bun:1.5.0`, idle only, `.so` sidecar in `/tmp` for JIT): control JIT 144.6 MB / 14.7 MB, control AOT 66.0 MB / 17.7 MB, onnx JIT 145.2 MB / 26.8 MB, onnx AOT 100.4 MB / 29.3 MB. No RSS regression on Linux, and AOT is smaller. So the problem is macOS-specific.

## Duplicate dylib evidence

`node_modules/onnxruntime-node/bin/napi-v6/darwin/arm64/` contains two byte-identical files (different inodes, `cmp` says identical):

```
45331560 libonnxruntime.1.31.1.dylib
45331560 libonnxruntime.1.dylib
  323512 onnxruntime_binding.node
```

Counting Mach-O arm64 headers (`xxd -p bin | tr -d '\n' | grep -o cffaedfe0c000001 | wc -l`): control JIT 1, control AOT 1, onnx JIT 2 (bun + .node), onnx AOT 4 (bun + .node + 2 dylibs). `onnx-aot` is 45.7 MB larger than `onnx-aot-dedup`, which has the `libonnxruntime.1.31.1.dylib` removed before building. At runtime, `lsof` on the AOT process shows the binding and `libonnxruntime.1.dylib` mapped from `$TMPDIR/.bun-<uid>-<hash>/$bunfs/root/node_modules/onnxruntime-node/bin/napi-v6/darwin/arm64/`.

## What this suggests

1. Both identical dylibs are embedded even though only `libonnxruntime.1.dylib` is referenced by the `.node` (`@rpath/libonnxruntime.1.dylib`). Content-dedup or only embedding referenced libraries would drop 45 MB of size.
2. Idle RSS rises by roughly the size of each embedded dylib (121 - 12 = ~109 MB with two, 78 - 12 = ~66 MB with one, vs 33 - 11 = 22 MB for JIT loading the same dylib from disk). That looks like the embedded dylib bytes being made resident (copied out to the temp dir) rather than paged lazily. I did not profile why.
3. It is not onnxruntime-specific: sharp (a `.node` plus a bundled libvips dylib) also shows +48 MB idle RSS under `--aot` on macOS. I could not compare against JIT for sharp because the JIT binary fails to load the libvips dylib. better-sqlite3 was not a valid test: Bun answers `require("better-sqlite3")` with its own sqlite, so no `.node` was involved.

## Files

`package.json`, `server-*.ts` (control, onnx, sharp), `measure.sh`, `run-all.sh`, `Dockerfile.linux`, `linux-check.sh`, `results.txt`. Found in a production app ( idle RSS 144 vs 61 MB, loaded 162 vs 93 MB, binary 14% larger, same throughput).
