---
name: ai-diracq
description: Derive and verify symbolic lattice-operator commutators, anticommutators and products with AI-DiracQ in a local Wolfram kernel. Use for spin-1/2, fermion, boson and Hubbard X algebra, including Kitaev bonds and conservation checks.
license: GPL-2.0-only
---

# AI-DiracQ

Use the directory containing this file as the skill root. The [runner](scripts/run.wl)
loads the package in a fresh local Wolfram kernel, checks symbol ownership and
a Pauli identity, then reads one calculation file. A local Wolfram installation
with a working kernel is required for execution.

## Translate the question

- State the order of the commutator and any prefactor such as `I` or `-I`.
  Keep the user's site order, Hamiltonian signs and coupling constants.
- `\[Sigma][i,x]` is a Pauli matrix. For spin 1/2 at ℏ = 1 use
  `\[Sigma][i,x]/2`. A bond between two such spins carries a factor of 1/4.
  The package defines `(\[Sigma]^Plus)[i]` as σˣ + iσʸ. Divide by two for
  the spin raising operator, and likewise for `Minus`.
- Use `f[i]`, `f\[Dagger][i]`, `b[i]`, `b\[Dagger][i]` and
  `X[i,ket,bra]`. Keep spin or species labels when supplied.
  Use `AntiCommutator` for an anticommutator.
- Use `**` for every ordered product and ordinary multiplication for scalar
  coefficients. The immediate product `\[CircleTimes]` can reorder factors
  before the commutator runs.
- Use Wolfram escapes as shown, including `\[Sigma]` and `\[Dagger]`. Do not
  assign values to the package symbols `x`, `y`, `z`, `f`, `b`, `X` or `n`.

## Check the input before running

These mistakes can give wrong results with exit code 0.

- Undefined operator names can act as scalars. In particular,
  `Commutator[S[1,x], S[1,y]]` returns 0. Use `\[Sigma][1,x]/2` and
  `\[Sigma][1,y]/2` for the two spin components. Translate undefined
  `c` and `cdag` to the package's fermion operators.
- A space or `*` between operators can reverse their order. For example,
  `SimplifyQ[\[Sigma][1,y] \[Sigma][1,x]]` gives the wrong sign.
  `SimplifyQ[\[Sigma][1,y] ** \[Sigma][1,x]]` gives `-I \[Sigma][1,z]`.
- Do not square a sum of noncommuting operators with `^2`. For
  `g = f[1] + f\[Dagger][1]`, `SimplifyQ[g^2]` gives an incorrect product.
  Use `StandardOrderQ[g ** g]` to obtain 1.

## Run a calculation

Write a small, reviewed `.wl` file in a working directory. It executes as local
code with the user's permissions. Translate the math into trusted code and
review any supplied files first. Omit package loading and end the file with
the expression to return, without a final semicolon.

```wolfram
hx = (\[Sigma][1,x] ** \[Sigma][2,x])/4;
hy = (\[Sigma][2,y] ** \[Sigma][3,y])/4;
SimplifyQ[I Commutator[hx, hy]]
```

Set `skill_dir` to the directory containing this file and `calculation` to
the input file path.
Use `wolframscript` on PATH or set `WOLFRAMSCRIPT` to the installed executable.
On macOS, also check
`/Applications/Wolfram.app/Contents/MacOS/wolframscript`.

```sh
"${WOLFRAMSCRIPT:-wolframscript}" -local -file "$skill_dir/scripts/run.wl" "$calculation"
```

## Check and report

- Exit 1 signals a failed check, evaluation error or missing result. Exit 2
  indicates invalid arguments, a missing file or an invalid time limit.
  Exit 3 means the input exceeded the runner's limit (default 120 seconds).
  Set `AI_DIRACQ_TIMEOUT` to a positive integer in seconds to change it.
  Avoid `wolframscript -timeout`, which can return exit code 0 on timeout.
- Check for unevaluated calls even on success. Keep symbolic deltas unless
  the label equalities are known. Apply `SimplifyQ` to the result. If two
  forms differ, try a second pass or `StandardOrderQ` before comparing them.
- For the example, the shared site gives $[S_2^x,S_2^y]=iS_2^z$. The answer
  is $-S_1^x S_2^z S_3^y$, or $-\sigma_1^x\sigma_2^z\sigma_3^y/8$.
  See the [standalone check](examples/kitaev.wl).
- For a fermion example, use [majorana.wl](examples/majorana.wl) as the
  runner input. The two Majorana operators should yield the anticommutator
  matrix `{{2, 0}, {0, 2}}`.
- For a new identity, check a known limit or a small explicit matrix example.
  Before reporting zero, test a known nonzero pair using the same operator
  definitions. For a sum, inspect one overlapping pair before cancellation.
- Return the result in the user's convention, the key check and any assumptions.
  If the kernel is unavailable or execution failed, distinguish a derivation
  from a successful run. Include a reproducible snippet when useful.
