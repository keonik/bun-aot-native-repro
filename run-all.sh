#!/usr/bin/env bash
# interleaved rounds; usage: run-all.sh ROUNDS bin...
rounds=$1; shift
echo "round name size_bytes idle_mb loaded_mb rps loadavg"
for r in $(seq 1 $rounds); do for b in "$@"; do echo "$r $(./measure.sh dist/$b)"; done; done
