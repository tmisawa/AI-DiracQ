(* Copyright (C) 2026 Takahiro Misawa
   SPDX-License-Identifier: GPL-2.0-only *)

(* Two adjacent Kitaev bonds. Site 2 is shared, with S = Pauli/2. *)
Get[FileNameJoin[{DirectoryName[$InputFileName], "..", "AI_DiracQV1.m"}]];

bondX = (\[Sigma][1,x] ** \[Sigma][2,x])/4;
bondY = (\[Sigma][2,y] ** \[Sigma][3,y])/4;
result = SimplifyQ[I Commutator[bondX, bondY]];
expected = -(\[Sigma][1,x] ** \[Sigma][2,z] ** \[Sigma][3,y])/8;

Print["i [Hx, Hy] = ", ToString[result, InputForm]];
If[result =!= expected,
    Print["Kitaev commutator check failed. Expected ", ToString[expected, InputForm]];
    Exit[1]
];
