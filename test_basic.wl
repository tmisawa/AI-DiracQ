(* Copyright (C) 2026 Takahiro Misawa
   SPDX-License-Identifier: GPL-2.0-only *)

(* test_basic.wl — Assertion-based tests for AI_DiracQV1.m *)
(* Run after loading AI_DiracQV1.m into the kernel *)
(* By default, exit code is 0 if all pass, 1 if any fail. *)
(* Set $AIDiracQExitOnFailure = False before Get[] to return a summary instead. *)

If[!ValueQ[$AIDiracQExitOnFailure],
    $AIDiracQExitOnFailure = True
];

passCount = 0;
failCount = 0;
skipCount = 0;

SetAttributes[AssertEqual, HoldFirst];
AssertEqual[expr_, expected_, label_String] := Module[{result},
    result = expr;
    If[result === expected,
        passCount++;
        Print["PASS: ", label],
        failCount++;
        Print["FAIL: ", label];
        Print["  Expected: ", expected];
        Print["  Got:      ", result]
    ]
];

Print["=== AI-DiracQ Basic Tests ===\n"];

(* --- Preflight: symbol ownership --- *)
(* Defense in depth against Commutator / AntiCommutator falling back to
   System` / Global`. Uses AssertEqual so that the summary Association contract
   (required by $AIDiracQExitOnFailure = False) is preserved. *)
Print["--- Preflight Tests ---"];
AssertEqual[Context[Commutator], "DiracQ`", "preflight: Commutator in DiracQ`"];
AssertEqual[Context[AntiCommutator], "DiracQ`", "preflight: AntiCommutator in DiracQ`"];

(* --- Initialization state --- *)
Print["--- Initialization Tests ---"];
AssertEqual[Operators, {b, b\[Dagger], f, f\[Dagger], X, \[Sigma], Bra, Ket}, "Operators initialized"];
AssertEqual[SecondaryOperators, {Subscript[n, b], Subscript[n, f], \[Sigma]^Plus, \[Sigma]^Minus}, "SecondaryOperators initialized"];
AssertEqual[ApplyDefinition, True, "ApplyDefinition initialized"];
AssertEqual[Decomposition, CommutatorRule, "Decomposition initialized"];

(* --- Pauli commutation relations --- *)
Print["\n--- Pauli Commutator Tests ---"];
AssertEqual[
    Commutator[\[Sigma][1, x], \[Sigma][1, y]],
    2 I \[Sigma][1, z],
    "[σ(1,x), σ(1,y)] = 2i σ(1,z)"
];
AssertEqual[
    Commutator[\[Sigma][1, y], \[Sigma][1, z]],
    2 I \[Sigma][1, x],
    "[σ(1,y), σ(1,z)] = 2i σ(1,x)"
];
AssertEqual[
    Commutator[\[Sigma][1, z], \[Sigma][1, x]],
    2 I \[Sigma][1, y],
    "[σ(1,z), σ(1,x)] = 2i σ(1,y)"
];
AssertEqual[
    Commutator[\[Sigma][1, x], \[Sigma][1, x]],
    0,
    "[σ(1,x), σ(1,x)] = 0"
];
AssertEqual[
    Commutator[\[Sigma][1, x], \[Sigma][2, y]],
    0,
    "[σ(1,x), σ(2,y)] = 0 (different sites)"
];

(* --- Pauli operator product --- *)
Print["\n--- Pauli Product Tests ---"];
AssertEqual[
    SimplifyQ[\[Sigma][1, x] \[CircleTimes] \[Sigma][1, y]],
    I \[Sigma][1, z],
    "SimplifyQ[σ(1,x) ⊗ σ(1,y)] = i σ(1,z)"
];
AssertEqual[
    SimplifyQ[\[Sigma][1, x] \[CircleTimes] \[Sigma][1, x]],
    1,
    "SimplifyQ[σ(1,x) ⊗ σ(1,x)] = 1"
];

(* --- 3-arg Pauli --- *)
Print["\n--- 3-arg Pauli Tests ---"];
AssertEqual[
    Commutator[\[Sigma][1, x, a], \[Sigma][1, y, a]],
    2 I \[Sigma][1, z, a],
    "[σ(1,x,a), σ(1,y,a)] = 2i σ(1,z,a)"
];

Print["\n--- Boson Commutator Tests ---"];
AssertEqual[
    Commutator[b[1], b\[Dagger][1]],
    1,
    "[b(1), b†(1)] = 1"
];
AssertEqual[
    Commutator[b[1], b\[Dagger][2]],
    0,
    "[b(1), b†(2)] = 0 (different sites)"
];
AssertEqual[
    Commutator[b[1], b[1]],
    0,
    "[b(1), b(1)] = 0"
];
AssertEqual[
    AntiCommutator[b[1], b\[Dagger][1]],
    1 + 2 Defer[Subscript[n, b][1]],
    "{b(1), b†(1)} = 1 + 2 n_b(1)"
];
AssertEqual[
    Commutator[b[1, up], b\[Dagger][1, up]],
    1,
    "[b(1,up), b†(1,up)] = 1"
];
AssertEqual[
    Commutator[b[1, up], b\[Dagger][1, down]],
    \[Delta][down, up],
    "[b(1,up), b†(1,down)] = δ(up,down)"
];

(* --- Hubbard operator tests --- *)
Print["\n--- Hubbard X Operator Tests ---"];
AssertEqual[
    SimplifyQ[X[1, up, down] \[CircleTimes] X[1, down, hole]],
    X[1, up, hole],
    "X(1,up,down) X(1,down,hole) = X(1,up,hole)"
];
AssertEqual[
    SimplifyQ[X[1, up, down] \[CircleTimes] X[1, hole, up]],
    \[Delta][down, hole] ** X[1, up, up],
    "X same-site product keeps symbolic delta"
];
AssertEqual[
    Commutator[X[1, up, down], X[1, down, hole]],
    -\[Delta][hole, up] ** X[1, down, down] + X[1, up, hole],
    "Hubbard X same-site commutator closure"
];
AssertEqual[
    Commutator[X[1, 0, 1], X[2, 0, 1]],
    2 X[1, 0, 1] ** X[2, 0, 1],
    "Hubbard X cross-site parity rule"
];

(* --- Fermion anticommutation relations --- *)
Print["\n--- Fermion AntiCommutator Tests ---"];
AssertEqual[
    AntiCommutator[f\[Dagger][1], f[1]],
    1,
    "{f†(1), f(1)} = 1"
];
AssertEqual[
    AntiCommutator[f[1], f[1]],
    0,
    "{f(1), f(1)} = 0"
];
AssertEqual[
    AntiCommutator[f\[Dagger][1], f\[Dagger][1]],
    0,
    "{f†(1), f†(1)} = 0"
];
AssertEqual[
    AntiCommutator[f\[Dagger][1], f[2]],
    0,
    "{f†(1), f(2)} = 0 (different sites)"
];
AssertEqual[
    AntiCommutator[f\[Dagger][i], f[j]],
    \[Delta][i, j],
    "{f†(i), f(j)} keeps the symbolic site delta"
];

(* --- 2-index Fermion --- *)
Print["\n--- 2-index Fermion Tests ---"];
AssertEqual[
    AntiCommutator[f\[Dagger][1, up], f[1, up]],
    1,
    "{f†(1,up), f(1,up)} = 1"
];
AssertEqual[
    AntiCommutator[f\[Dagger][1, up], f[1, down]],
    \[Delta][down, up],
    "{f†(1,up), f(1,down)} = δ(up,down)"
];

(* --- Fermion commutation relations --- *)
Print["\n--- Fermion Commutator Tests ---"];
(* Note: result form depends on StandardOrderQ behavior *)
AssertEqual[
    Commutator[f[1], f\[Dagger][1]],
    1 - 2 Defer[Subscript[n, f][1]],
    "[f(1), f†(1)] = 1 - 2 n_f(1)"
];
AssertEqual[
    Commutator[f[1, up], f\[Dagger][1, up]],
    1 - 2 Defer[Subscript[n, f][1, up]],
    "[f(1,up), f†(1,up)] = 1 - 2 n_f(1,up)"
];

(* --- Number operator via SimplifyQ (regression guard) --- *)
(* These inputs used to hang: Organize could not strip a top-level Defer[...]
   (Position returns {}, which Extract/ReplacePart read as an empty position
   list), so SimplifyQ looped forever on Defer[Subscript[n,...][...]]. *)
Print["\n--- Number Operator SimplifyQ Tests (hang regression guard) ---"];
AssertEqual[
    SimplifyQ[b\[Dagger][1] \[CircleTimes] b[1]],
    Defer[Subscript[n, b][1]],
    "SimplifyQ[b†(1) ⊗ b(1)] = n_b(1) (no hang)"
];
AssertEqual[
    SimplifyQ[b[1] \[CircleTimes] b\[Dagger][1]],
    1 + Defer[Subscript[n, b][1]],
    "SimplifyQ[b(1) ⊗ b†(1)] = 1 + n_b(1)"
];
AssertEqual[
    SimplifyQ[f\[Dagger][1] \[CircleTimes] f[1]],
    Defer[Subscript[n, f][1]],
    "SimplifyQ[f†(1) ⊗ f(1)] = n_f(1) (no hang)"
];
AssertEqual[
    SimplifyQ[f\[Dagger][1, up] \[CircleTimes] f[1, up]],
    Defer[Subscript[n, f][1, up]],
    "SimplifyQ[f†(1,up) ⊗ f(1,up)] = n_f(1,up)"
];
AssertEqual[
    SimplifyQ[Subscript[n, b][1]],
    Defer[Subscript[n, b][1]],
    "SimplifyQ[n_b(1)] is idempotent (no hang)"
];
AssertEqual[
    SimplifyQ[SimplifyQ[b\[Dagger][1] \[CircleTimes] b[1]]],
    Defer[Subscript[n, b][1]],
    "SimplifyQ roundtrip on Defer[n_b] is stable"
];
AssertEqual[
    SimplifyQ[1 + 2 (b\[Dagger][1] \[CircleTimes] b[1])],
    1 + 2 Defer[Subscript[n, b][1]],
    "SimplifyQ[1 + 2 n_b] keeps sum form"
];

(* --- Mixed operator tests --- *)
Print["\n--- Mixed Operator Tests ---"];
AssertEqual[
    Commutator[\[Sigma][1, x], f[1]],
    0,
    "[σ(1,x), f(1)] = 0 (different species)"
];
AssertEqual[
    AntiCommutator[\[Sigma][1, x], f[1]],
    2 f[1] ** \[Sigma][1, x],
    "{σ(1,x), f(1)} = 2 f(1)·σ(1,x) (different species)"
];

(* --- OrganizedExpression option --- *)
Print["\n--- OrganizedExpression Option Tests ---"];
Module[{org1, result},
    org1 = Organize[\[Sigma][1, x] ** \[Sigma][1, y]];
    result = SimplifyQ[org1, OrganizedExpression -> True];
    (* OrganizedExpression->True returns organized format, not human-readable *)
    If[ListQ[result],
        passCount++;
        Print["PASS: SimplifyQ with OrganizedExpression->True returns list"],
        failCount++;
        Print["FAIL: SimplifyQ with OrganizedExpression->True should return list"];
        Print["  Got: ", result]
    ]
];

(* --- Delta / Epsilon tests --- *)
Print["\n--- Delta/Epsilon Tests ---"];
AssertEqual[
    \[Delta][i, j]^2,
    \[Delta][i, j],
    "a squared symbolic delta has exactly two indices"
];
AssertEqual[
    With[{d2 = \[Delta][i, j]^2},
        {d2 /. {i -> 1, j -> 1}, d2 /. {i -> 1, j -> 2}}],
    {1, 0},
    "indices substituted after squaring give 1 for equal sites and 0 otherwise"
];
AssertEqual[
    \[Delta][x, y, Evaluation -> Identical],
    0,
    "δ(x,y,Evaluation->Identical) = 0"
];
AssertEqual[
    \[Delta][x, x, Evaluation -> Identical],
    1,
    "δ(x,x,Evaluation->Identical) = 1"
];
AssertEqual[\[Epsilon][x, y, z], 1, "ε(x,y,z) = 1"];
AssertEqual[\[Epsilon][y, x, z], -1, "ε(y,x,z) = -1"];
AssertEqual[\[Epsilon][x, x, z], 0, "ε(x,x,z) = 0"];

(* --- Summary --- *)
Print["\n=== Results: ", passCount, " passed, ", failCount, " failed, ", skipCount, " skipped ==="];
If[failCount > 0,
    Print["SOME TESTS FAILED"];
    If[$AIDiracQExitOnFailure,
        Exit[1],
        <|"status" -> "failed", "passCount" -> passCount, "failCount" -> failCount, "skipCount" -> skipCount|>
    ],
    If[skipCount > 0,
        Print["ALL NON-SKIPPED TESTS PASSED (", skipCount, " skipped)"],
        Print["ALL TESTS PASSED"]
    ];
    If[$AIDiracQExitOnFailure,
        Null,
        <|"status" -> If[skipCount > 0, "passed_with_skips", "passed"],
          "passCount" -> passCount, "failCount" -> failCount, "skipCount" -> skipCount|>
    ]
]
