#!/bin/sh
# Copyright (C) 2026 Takahiro Misawa
# SPDX-License-Identifier: GPL-2.0-only

# Check the exit status of the runner in fresh local Wolfram kernels.
set -eu
cd "$(dirname "$0")"
wolfram=${WOLFRAMSCRIPT:-wolframscript}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/ai-diracq.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
unset AI_DIRACQ_TIMEOUT

check_status() {
    expected=$1
    label=$2
    input=$3
    status=0
    "$wolfram" -local -file scripts/run.wl "$input" >"$tmp/output" 2>&1 || status=$?
    if [ "$status" -ne "$expected" ]; then
        printf 'FAIL %s (expected exit %s, got %s)\n' "$label" "$expected" "$status" >&2
        cat "$tmp/output" >&2
        exit 1
    fi
    printf 'PASS %s (exit %s)\n' "$label" "$status"
}

printf '%s\n' 'Commutator[\[Sigma][1,x], \[Sigma][2,y]]' >"$tmp/zero.wl"
printf '%s\n' '1 + 1;' >"$tmp/null.wl"
printf '%s\n' '1 + ]' >"$tmp/syntax.wl"
printf '%s\n' "\$TimedOut" >"$tmp/timed-out-value.wl"
# Bound the test even if the runner loses its timeout.
printf '%s\n' 'stop = AbsoluteTime[] + 4; While[AbsoluteTime[] < stop]; 1' >"$tmp/slow.wl"

check_status 0 "zero result" "$tmp/zero.wl"
grep -qx '0' "$tmp/output" || { cat "$tmp/output" >&2; exit 1; }
check_status 1 "missing result" "$tmp/null.wl"
check_status 1 "syntax error" "$tmp/syntax.wl"
check_status 1 "timeout value returned by input" "$tmp/timed-out-value.wl"
check_status 2 "missing file" "$tmp/missing.wl"
export AI_DIRACQ_TIMEOUT=0
check_status 2 "zero timeout" "$tmp/zero.wl"
export AI_DIRACQ_TIMEOUT=abc
check_status 2 "invalid timeout" "$tmp/zero.wl"
export AI_DIRACQ_TIMEOUT=1
check_status 3 "time limit exceeded" "$tmp/slow.wl"
