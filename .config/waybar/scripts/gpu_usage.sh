#!/bin/bash
# GPU utilisation for waybar. Always prints a bare number, never driver text.
#
# Why the paranoid parsing: on a partial driver upgrade nvidia-smi prints
# "Failed to initialize NVML: Driver/library version mismatch" to *stdout* and
# exits 18. The old `nvidia-smi ... 2>/dev/null | tr -d ' ' || echo 0` pipeline
# took tr's exit code (0), so the fallback never fired and waybar rendered the
# error string. `tr -dc '0-9'` + a numeric sanity check makes that impossible.
#
# Legacy NVML fallback: after a userspace upgrade with the old kernel module
# still loaded, the matching libnvidia-ml.so lives in ~/.local/lib/nvidia610.

num() { tr -dc '0-9'; }

util=""
if command -v nvidia-smi >/dev/null 2>&1; then
    util=$(nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits \
            2>/dev/null | head -n1 | num)

    legacy="$HOME/.local/lib/nvidia610"
    if [ -z "$util" ] && [ -e "$legacy/libnvidia-ml.so.1" ]; then
        util=$(LD_LIBRARY_PATH="$legacy" nvidia-smi \
                --query-gpu=utilization.gpu --format=csv,noheader,nounits \
                2>/dev/null | head -n1 | num)
    fi
fi

if [ -z "$util" ] && command -v nvtop >/dev/null 2>&1; then
    util=$(timeout 3 nvtop -s 2>/dev/null | jq -r '.[0].gpu_util' 2>/dev/null | num)
fi

printf '%s\n' "${util:-0}"
