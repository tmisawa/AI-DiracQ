(* Copyright (C) 2026 Takahiro Misawa
   SPDX-License-Identifier: GPL-2.0-only *)

(* Spin-1/2 Heisenberg bonds with unit exchange and hbar = 1. *)
Get[FileNameJoin[{DirectoryName[$InputFileName], "..", "AI_DiracQV1.m"}]];

bond[i_, j_] := Total[Table[
    \[Sigma][i, axis] ** \[Sigma][j, axis], {axis, {x, y, z}}
]]/4;
current = SimplifyQ[I Commutator[bond[1, 2], bond[2, 3]]];

(* Expand S1 . (S2 x S3) independently in cyclic and anticyclic terms. *)
triple[p_, q_, r_] := (\[Sigma][1, p] ** \[Sigma][2, q] ** \[Sigma][3, r])/8;
chirality = (
    triple[x, y, z] + triple[y, z, x] + triple[z, x, y]
  - triple[x, z, y] - triple[z, y, x] - triple[y, x, z]
);

Print["i [H12, H23] = ", ToString[current, InputForm]];
If[current =!= chirality,
    Print["Heisenberg commutator check failed. Expected ", ToString[chirality, InputForm]];
    Exit[1]
];
