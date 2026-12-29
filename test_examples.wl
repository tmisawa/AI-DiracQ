(* Copyright (C) 2026 Takahiro Misawa
   SPDX-License-Identifier: GPL-2.0-only *)

(* test_examples.wl - Lightweight physics examples for AI-DiracQ *)
(* Run after loading AI_DiracQV1.m into the kernel. *)
(* By default, exit code is 0 if all pass, 1 if any fail. *)
(* Set $AIDiracQExitOnFailure = False before Get[] to return a summary instead. *)

If[!ValueQ[$AIDiracQExitOnFailure],
    $AIDiracQExitOnFailure = True
];

examplePassCount = 0;
exampleFailCount = 0;
exampleSkipCount = 0;

SetAttributes[AssertExampleEqual, HoldFirst];
AssertExampleEqual[expr_, expected_, label_String] := Module[{result},
    result = expr;
    If[result === expected,
        examplePassCount++;
        Print["PASS: ", label],
        exampleFailCount++;
        Print["FAIL: ", label];
        Print["  Expected: ", expected];
        Print["  Got:      ", result]
    ]
];

Print["=== AI-DiracQ Example Regression Tests ===\n"];

(* --- Kitaev spin examples --- *)
Print["--- Kitaev / Heisenberg Spin Examples ---"];
sx[i_] := \[Sigma][i, x];
sy[i_] := \[Sigma][i, y];
sz[i_] := \[Sigma][i, z];

AssertExampleEqual[
    Commutator[sx[1] ** sx[2], sy[2] ** sy[3]],
    2 I sx[1] ** sz[2] ** sy[3],
    "Kitaev bond-bond commutator gives a 3-spin term"
];

HHeis = sx[1] ** sx[2] + sy[1] ** sy[2] + sz[1] ** sz[2];
SzTot = sz[1] + sz[2];
AssertExampleEqual[
    Commutator[SzTot, HHeis],
    0,
    "two-site Heisenberg coupling conserves total Sz"
];

HKit = sx[1] ** sx[2] + sy[2] ** sy[3];
SzKit = sz[1] + sz[2] + sz[3];
AssertExampleEqual[
    Commutator[SzKit, HKit],
    2 I sx[1] ** sy[2] + 2 I sy[1] ** sx[2] -
        2 I \[Sigma][2, x] ** sy[3] - 2 I sy[2] ** \[Sigma][3, x],
    "three-site Kitaev chain does not conserve total Sz"
];

(* --- Fermion / Majorana examples --- *)
Print["\n--- Fermion / Majorana Examples ---"];
majA[j_] := f[j] + f\[Dagger][j];
majB[j_] := -I (f[j] - f\[Dagger][j]);
fbond[j_] := I majB[j] ** majA[j + 1];

AssertExampleEqual[
    AntiCommutator[majA[1], majA[1]],
    2,
    "Majorana gamma_A squares to 1 via anticommutator"
];

AssertExampleEqual[
    AntiCommutator[majA[1], majB[1]],
    0,
    "same-site gamma_A and gamma_B anticommute"
];

AssertExampleEqual[
    SimplifyQ[Commutator[fbond[1], fbond[2]]],
    0,
    "adjacent Kitaev-chain Majorana bonds commute to zero"
];

(* A spin-up hop into site 1 and its local Hubbard interaction.
   Set only the two-index opposite-spin deltas to zero. *)
AssertExampleEqual[
    Commutator[f\[Dagger][1, up] ** f[2, up],
        Subscript[n, f][1, up] ** Subscript[n, f][1, down]] /.
        {\[Delta][down, up] -> 0, \[Delta][up, down] -> 0},
    f\[Dagger][1, down] ** f\[Dagger][1, up] ** f[1, down] ** f[2, up],
    "hopping and on-site interaction reduce with two-index spin deltas"
];

(* The three recommended inputs in the README. Compute the references with
   ordinary matrix algebra so operator ordering is independent of DiracQ. *)
Print["\n--- Explicit Matrix Checks ---"];
Module[{px, py, pz, c, g, spin, ordered, square},
    {px, py, pz} = PauliMatrix /@ Range[3];
    c = {{0, 1}, {0, 0}};
    spin = Commutator[\[Sigma][1,x]/2, \[Sigma][1,y]/2];
    ordered = SimplifyQ[\[Sigma][1,y] ** \[Sigma][1,x]];
    g = f[1] + f\[Dagger][1];
    square = StandardOrderQ[g ** g];
    AssertExampleEqual[spin /. \[Sigma][1,z] -> pz,
        (px . py - py . px)/4, "spin-1/2 commutator matches Pauli matrices"];
    AssertExampleEqual[ordered /. \[Sigma][1,z] -> pz,
        py . px, "ordered Pauli product keeps y before x"];
    AssertExampleEqual[square IdentityMatrix[2],
        MatrixPower[c + ConjugateTranspose[c], 2], "Majorana square on one mode"]
];

(* --- Summary --- *)
Print[
    "\n=== Example Results: ", examplePassCount, " passed, ",
    exampleFailCount, " failed, ", exampleSkipCount, " skipped ==="
];
If[exampleFailCount > 0,
    Print["SOME EXAMPLE TESTS FAILED"];
    If[$AIDiracQExitOnFailure,
        Exit[1],
        <|"status" -> "failed", "passCount" -> examplePassCount,
          "failCount" -> exampleFailCount, "skipCount" -> exampleSkipCount|>
    ],
    If[exampleSkipCount > 0,
        Print["ALL NON-SKIPPED EXAMPLE TESTS PASSED (", exampleSkipCount, " skipped)"],
        Print["ALL EXAMPLE TESTS PASSED"]
    ];
    If[$AIDiracQExitOnFailure,
        Null,
        <|"status" -> If[exampleSkipCount > 0, "passed_with_skips", "passed"],
          "passCount" -> examplePassCount, "failCount" -> exampleFailCount,
          "skipCount" -> exampleSkipCount|>
    ]
]
