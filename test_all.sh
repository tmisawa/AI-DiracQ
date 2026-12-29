#!/bin/sh
# Copyright (C) 2026 Takahiro Misawa
# SPDX-License-Identifier: GPL-2.0-only

set -eu
cd "$(dirname "$0")"
wolfram=${WOLFRAMSCRIPT:-wolframscript}

# Require every suite to return a passing summary. A missing file or an
# unevaluated Get must not be mistaken for a successful test run.
# $AIDiracQExitOnFailure is a Wolfram symbol. Pass it to the kernel literally.
# shellcheck disable=SC2016
"$wolfram" -local -code '
    $AIDiracQExitOnFailure = False;
    Get["AI_DiracQV1.m"];
    Do[
        report = Get[file];
        If[!AssociationQ[report] || report["status"] =!= "passed" ||
            !TrueQ[report["passCount"] > 0],
            Print["Test suite failed or incomplete: ", file];
            Exit[1]
        ],
        {file, {"test_basic.wl", "test_examples.wl", "test_usage.wl"}}
    ]'

# The two bond examples check their own results. The Majorana example is
# a runner input, so compare its printed anticommutator matrix here.
"$wolfram" -local -file examples/kitaev.wl
"$wolfram" -local -file examples/heisenberg.wl
matrix=$("$wolfram" -local -file scripts/run.wl examples/majorana.wl)
printf 'Majorana anticommutators: %s\n' "$matrix"
test "$matrix" = '{{2, 0}, {0, 2}}'

sh test_runner.sh
