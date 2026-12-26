(* Copyright (C) 2026 Takahiro Misawa
   SPDX-License-Identifier: GPL-2.0-only *)

(* Run a trusted calculation in a fresh local kernel. The input is Wolfram code. *)
If[Length[$ScriptCommandLine] =!= 2,
    Print["Usage: wolframscript -local -file scripts/run.wl calculation.wl"];
    Exit[2]
];

(* Load first so the kernel resolves operator names before reading the input. *)
If[Check[Get[FileNameJoin[{DirectoryName[$InputFileName], "..", "AI_DiracQV1.m"}]], $Failed] === $Failed,
    Print["Could not load AI-DiracQ."];
    Exit[1]
];

If[Context[Commutator] =!= "DiracQ`" || Context[AntiCommutator] =!= "DiracQ`" ||
   Context[\[Sigma]] =!= "DiracQ`" ||
   Commutator[\[Sigma][1,x], \[Sigma][1,y]] =!= 2 I \[Sigma][1,z],
    Print["AI-DiracQ failed its symbol or Pauli commutator check."];
    Exit[1]
];

Module[{path = ExpandFileName[Last[$ScriptCommandLine]], value, limit},
    If[FileType[path] =!= File,
        Print["Expected a local calculation file."];
        Exit[2]
    ];
    (* Stop a runaway evaluation. AI_DIRACQ_TIMEOUT overrides the default, in seconds. *)
    limit = Environment["AI_DIRACQ_TIMEOUT"];
    limit = Which[
        !StringQ[limit], 120,
        StringMatchQ[limit, RegularExpression["0*[1-9][0-9]*"]], FromDigits[limit],
        True,
        Print["AI_DIRACQ_TIMEOUT must be a positive integer in seconds."];
        Exit[2]
    ];
    value = CheckAbort[TimeConstrained[Check[Get[path], $Failed], limit,
        Print["Timed out after ", limit, " s. Simplify the input or raise AI_DIRACQ_TIMEOUT."];
        Exit[3]
    ], $Aborted];
    If[value === $Failed || value === $Aborted || value === $TimedOut || FailureQ[value],
        Print["Calculation failed. Inspect the input and any kernel messages."];
        Exit[1]
    ];
    If[value === Null,
        Print["The calculation returned Null. Check for an unsupported operation or a trailing semicolon."];
        Exit[1]
    ];
    Print[ToString[value, InputForm]]
]
