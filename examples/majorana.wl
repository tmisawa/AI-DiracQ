(* Copyright (C) 2026 Takahiro Misawa
   SPDX-License-Identifier: GPL-2.0-only *)

(* Input for scripts/run.wl. One fermionic mode gives two Majorana operators. *)
gammaA = f[1] + f\[Dagger][1];
gammaB = -I (f[1] - f\[Dagger][1]);

(* The anticommutator matrix should be twice the identity. *)
Outer[AntiCommutator, {gammaA, gammaB}, {gammaA, gammaB}, 1]
