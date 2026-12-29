# AI-DiracQ

[English](#ai-diracq) · [日本語](#日本語)

AI-DiracQ lets an AI agent compute operator commutators in a local Wolfram
kernel. This small, unofficial adaptation of [DiracQ](https://github.com/jgwright1986/DiracQ)
supports Pauli matrices, fermions, bosons and Hubbard X operators. It works
from scripts and notebooks without a palette or a separate server.

The [usage guide](https://tmisawa.github.io/AI-DiracQ/) collects common
inputs with the values they print.

## Use with an agent

You need a local Wolfram kernel and `wolframscript`. The commands below
assume `wolframscript` is on your PATH. On macOS the standard location is
`/Applications/Wolfram.app/Contents/MacOS/wolframscript`. If your shell cannot
find `wolframscript`, run this line. Add it to `~/.zshrc` to keep the setting.

```sh
export PATH="/Applications/Wolfram.app/Contents/MacOS:$PATH"
```

If the application has another name or location, change the path to match.

Give the agent this directory and point it to [SKILL.md](SKILL.md). If your
agent loads skills from a directory, clone the whole repository there under
the name `ai-diracq`. The skill needs the package and scripts in this tree.

```sh
git clone https://github.com/tmisawa/AI-DiracQ.git ai-diracq
cd ai-diracq
```

Try this prompt with an agent that can run local commands.

> Use AI-DiracQ to calculate i[Hx, Hy] for Hx = S1x S2x and Hy = S2y S3y.
> Use spin 1/2, explain the sign and verify the coefficient in terms of
> Pauli matrices.

The [runner](scripts/run.wl) loads AI-DiracQ, verifies a Pauli commutator,
then evaluates a file in the same kernel. The [Majorana example](examples/majorana.wl)
builds two Hermitian operators from one fermion mode,
$\gamma_A = f + f^\dagger$ and $\gamma_B = -i(f - f^\dagger)$.
Each squares to the identity and the two anticommute. The script returns
the matrix of anticommutators
$\lbrace\gamma_a,\gamma_b\rbrace=2\delta_{ab}$ for $a,b\in\lbrace A,B\rbrace$.

```sh
wolframscript -local -file scripts/run.wl examples/majorana.wl
# {{2, 0}, {0, 2}}
```

For your own calculation, pass the runner a trusted `.wl` file. Do not load
the package in the file; the runner has already loaded it. Leave the last
expression without a semicolon. The runner prints the result in `InputForm`.
A kernel message or a missing result causes a nonzero exit. The file runs
with your account's permissions.

The runner allows 120 seconds for the input calculation, excluding kernel
startup. Set `AI_DIRACQ_TIMEOUT` to a positive integer in seconds to change
the limit. Exit codes are 1 for a failed check or calculation, 2 for invalid
input paths, arguments or timeout settings, and 3 for a timeout.

## Three-spin terms from two adjacent bonds

Both examples use spin 1/2, $\hbar=1$ and unit exchange couplings.
Reversing the order of the bonds changes the sign of the commutator.

### Kitaev bonds

From the repository root, run the [Kitaev example](examples/kitaev.wl).

```sh
wolframscript -local -file examples/kitaev.wl
```

The two Kitaev bonds share site 2. Only the spin components at that
site fail to commute. With $[S_2^x,S_2^y]=iS_2^z$ and $S^a=\sigma^a/2$,
the script checks

$$
i[S_1^x S_2^x,S_2^y S_3^y] = -S_1^x S_2^z S_3^y
= -\frac{1}{8}\sigma_1^x\sigma_2^z\sigma_3^y.
$$

### Heisenberg bonds

The [Heisenberg example](examples/heisenberg.wl) uses
$H_{ij}=\mathbf S_i\cdot\mathbf S_j$. It checks that the local energy
current, with the bonds ordered as below, equals the scalar spin chirality
by comparing the commutator with the six terms of the triple product.

$$
i[H_{12}, H_{23}] = \mathbf S_1\cdot(\mathbf S_2\times\mathbf S_3).
$$

```sh
wolframscript -local -file examples/heisenberg.wl
```

Both scripts print the commutator in terms of Pauli matrices and exit with
code 1 if the result differs from the expected expression.

## Use in a notebook

Start a fresh kernel. If the notebook is saved in the repository root,
evaluate these lines in the first cell. Otherwise set the working directory
to the repository root before calling `Get`.

```wolfram
SetDirectory[NotebookDirectory[]];
Get["AI_DiracQV1.m"]
```

Then try these expressions in a second cell.

```wolfram
Commutator[\[Sigma][1,x], \[Sigma][1,y]]  (* 2 I \[Sigma][1,z] *)
AntiCommutator[f\[Dagger][1], f[1]]      (* 1 *)
Commutator[b[1], b\[Dagger][1]]          (* 1 *)
```

## Avoid silent algebra errors

All three mistakes below can produce a plausible but wrong answer with
exit code 0.

- An undefined `S` or `sigma` can be treated as a scalar. For example,
  `Commutator[S[1,x], S[1,y]]` returns zero. For spin 1/2 write
  `Commutator[\[Sigma][1,x]/2, \[Sigma][1,y]/2]`.
- A space or `*` between operators can reorder them. For example,
  `SimplifyQ[\[Sigma][1,y] \[Sigma][1,x]]` gives the opposite sign.
  Use `SimplifyQ[\[Sigma][1,y] ** \[Sigma][1,x]]` to obtain `-I \[Sigma][1,z]`.
- A power of a sum can expand as if the terms commuted. For
  `g = f[1] + f\[Dagger][1]`, use `StandardOrderQ[g ** g]` to obtain 1.
  `SimplifyQ[g^2]` gives an incorrect result.

Use ordinary multiplication for scalar coefficients and `**` for ordered
products. Inside a commutator, `\[CircleTimes]` can evaluate too early.

## Scope and tests

AI-DiracQ uses the same context as DiracQ and adds kernel-wide rules for
`NonCommutativeMultiply`, `Times` and `Power`. Use separate kernels for the two packages.
The GUI, canonical variables, general angular momentum operators and
dynamic operator registration are omitted, as are helpers for moving
operators and extracting parts of expressions such as `PushOperatorLeft`
and `QCoefficient`. This version fixes commutator name conflicts,
infinite loops in fermion and number-operator simplification, and the
squaring rule for Kronecker deltas with symbolic indices.

Tested with Wolfram Language 14.3 on macOS. From the repository root,
run the algebra and physics tests, the usage guide check, all three examples
and the runner exit-code checks with one command. [The example tests](test_examples.wl)
compare the three recommended inputs above with explicit matrices.
[The usage guide check](test_usage.wl) evaluates every input on the pages
in `docs/` and compares the printed values.
Set `WOLFRAMSCRIPT` to the executable
path if `wolframscript` is outside your PATH.

```sh
sh test_all.sh
```

## Development and releases

Develop on `develop`. For a release, run `sh test_all.sh` locally and
record the commit, Wolfram version, test summaries and exit status in
the release pull request from `develop` to `main`. Repeat the checks if
the commit changes. After the checks pass, merge the pull
request and tag the resulting commit on `main` as `vMAJOR.MINOR.PATCH`.
Tags are created manually.

[GitHub Actions](.github/workflows/ci.yml) checks Wolfram Language syntax,
shell scripts, local documentation links and matching English and Japanese
examples on pushes and pull requests to either branch.

GitHub Pages serves the usage guide from [docs/](docs/index.html) on `main`,
so a change to the pages goes live with a release.

The full Wolfram Engine job is optional and runs only on pushes. To enable
it, set the Actions secret `WOLFRAMSCRIPT_ENTITLEMENTID` and the repository
variable `WOLFRAM_CI` to `true`. [On-demand licensing](https://hub.docker.com/r/wolframresearch/wolframengine)
uses Wolfram Service Credits. Without this setup, run `sh test_all.sh` locally
before merging.

## Credit and license

Original package by John G. Wright and B. Sriram Shastry.
See [the DiracQ paper](https://doi.org/10.5334/jors.cb) in the Journal of Open
Research Software **3**, e13 (2015), and the [preprint](https://arxiv.org/abs/1301.4494).

AI-DiracQ modifications, scripts, tests and documentation © 2026 Takahiro Misawa.
The [source header](AI_DiracQV1.m) lists the changes.

AI-DiracQ was developed with the assistance of Claude Code and OpenAI Codex. The implementation was tested using Wolfram Language and cross-checked against explicit matrix representations.

Distributed under the [GNU General Public License, version 2 only](LICENSE)
(`GPL-2.0-only`), without warranty.

---

## 日本語

[English](#ai-diracq)

AI-DiracQ は、AI エージェントがローカルの Wolfram カーネルで演算子の交換関係を計算するための、
[DiracQ](https://github.com/jgwright1986/DiracQ) の非公式な軽量版です。
パウリ行列、フェルミオン、ボゾン、Hubbard の X 演算子を扱えます。
専用のパレットやサーバーは不要で、スクリプトやノートブックから使えます。

よく使う入力と出力される値は、[使い方ページ](https://tmisawa.github.io/AI-DiracQ/ja.html)にまとめています。

### AI エージェントから使う

ローカルの Wolfram カーネルと `wolframscript` が必要です。以下では
`wolframscript` にパスが通っていると仮定します。macOS での標準の場所は
`/Applications/Wolfram.app/Contents/MacOS/wolframscript` です。
`wolframscript` が見つからないと表示される場合は、次の1行を実行してください。
`~/.zshrc` に書いておくと、次回以降も有効です。

```sh
export PATH="/Applications/Wolfram.app/Contents/MacOS:$PATH"
```

アプリの名前や場所が違う場合は、パスをそれに合わせて変えてください。

エージェントにこのディレクトリを指定し、[SKILL.md](SKILL.md) を読むよう伝えてください。
エージェントがスキルを専用のディレクトリから読み込む場合は、その下にリポジトリ全体を
`ai-diracq` という名前で配置します。スキルがリポジトリ内のパッケージ本体とスクリプトを使うためです。

```sh
git clone https://github.com/tmisawa/AI-DiracQ.git ai-diracq
cd ai-diracq
```

ローカルでコマンドを実行できるエージェントには、例えば次のように依頼できます。

> AI-DiracQ を使って、Hx = S1x S2x、Hy = S2y S3y のときの i[Hx, Hy] を計算してください。
> スピンは 1/2 とし、符号の由来を説明して、パウリ行列で表したときの係数も検算してください。

[実行スクリプト](scripts/run.wl) は AI-DiracQ を読み込み、パウリ行列の交換関係を
確認してから、同じカーネルで入力ファイルを評価します。
[Majorana の例](examples/majorana.wl) では、1つのフェルミオンモードから
$\gamma_A=f+f^\dagger$ と $\gamma_B=-i(f-f^\dagger)$ を作ります。
どちらもエルミート演算子で、二乗は単位演算子になり、互いに反交換します。
出力は反交換子 $\lbrace\gamma_a,\gamma_b\rbrace=2\delta_{ab}$（$a,b\in\lbrace A,B\rbrace$）を並べた行列です。

```sh
wolframscript -local -file scripts/run.wl examples/majorana.wl
# {{2, 0}, {0, 2}}
```

独自の計算を実行するときは、内容を確認した信頼できる `.wl` ファイルを実行スクリプトに渡してください。
ファイルは利用者の権限で実行されます。パッケージを読み込む行は省き、
最後の式にはセミコロンを付けません。結果は `InputForm` で表示されます。
カーネルがメッセージを出した場合や結果がない場合は、終了コードが0以外になります。

入力の評価の制限時間は既定で120秒です（カーネルの起動時間は含みません）。
`AI_DIRACQ_TIMEOUT` に秒数を正の整数で指定すると変更できます。
終了コードは検査や計算の失敗が1、入力パス・引数・制限時間の設定の誤りが2、時間切れが3です。

### 隣接する2本の結合から生じる三体スピン項

以下の2例では、スピンの大きさを 1/2、$\hbar$ を1、交換相互作用の係数を1とします。
交換子に入れる結合の順序を逆にすると符号が反転します。

#### Kitaev 模型

リポジトリのルートで [Kitaev 模型の例](examples/kitaev.wl) を実行します。

```sh
wolframscript -local -file examples/kitaev.wl
```

隣接する2本の結合はサイト2を共有します。異なるサイトのスピンは可換なので、
共有サイトでの $[S_2^x,S_2^y]=iS_2^z$ と $S^a=\sigma^a/2$ から次式が得られます。

$$
i[S_1^x S_2^x,S_2^y S_3^y] = -S_1^x S_2^z S_3^y
= -\frac{1}{8}\sigma_1^x\sigma_2^z\sigma_3^y.
$$

#### Heisenberg 模型

[Heisenberg 模型の例](examples/heisenberg.wl) では
$H_{ij}=\mathbf S_i\cdot\mathbf S_j$ とします。
次式の結合の順序で定義した局所エネルギー流がスカラースピンカイラリティに一致することを、
右辺を6項に展開して検算します。

$$
i[H_{12}, H_{23}] = \mathbf S_1\cdot(\mathbf S_2\times\mathbf S_3).
$$

```sh
wolframscript -local -file examples/heisenberg.wl
```

どちらのスクリプトも交換子の計算結果をパウリ行列で表示し、期待する式と一致しなければ
終了コード1で終了します。

### ノートブックから使う

新しいカーネルを起動します。ノートブックをリポジトリのルートに保存した場合は、
最初のセルで次の2行を評価します。別の場所に保存した場合は、作業ディレクトリを
リポジトリのルートに設定してから `Get` を実行してください。

```wolfram
SetDirectory[NotebookDirectory[]];
Get["AI_DiracQV1.m"]
```

次のセルで交換子や反交換子を計算します。

```wolfram
Commutator[\[Sigma][1,x], \[Sigma][1,y]]  (* 2 I \[Sigma][1,z] *)
AntiCommutator[f\[Dagger][1], f[1]]      (* 1 *)
Commutator[b[1], b\[Dagger][1]]          (* 1 *)
```

### 正常終了しても誤答になりうる入力

以下の3つは、終了コードが0でも意図した計算にならない例です。

- 未定義の `S` や `sigma` はスカラーとして扱われることがあります。
  `Commutator[S[1,x], S[1,y]]` は0を返します。スピン 1/2 なら
  `Commutator[\[Sigma][1,x]/2, \[Sigma][1,y]/2]` と書きます。
- 演算子を空白や `*` で掛けると、順序が入れ替わることがあります。
  `SimplifyQ[\[Sigma][1,y] \[Sigma][1,x]]` では符号が逆になります。
  `SimplifyQ[\[Sigma][1,y] ** \[Sigma][1,x]]` と書くと `-I \[Sigma][1,z]` が得られます。
- 和のべきは各項が可換とみなされて展開されることがあります。
  `g = f[1] + f\[Dagger][1]` のとき、`SimplifyQ[g^2]` は誤答になります。
  `StandardOrderQ[g ** g]` と書くと1が得られます。

スカラー係数には通常の積、順序が重要な演算子の積には `**` を使います。
交換子の引数に `\[CircleTimes]` を使うと、交換子を計算する前に積が評価されることがあります。

### 対応範囲とテスト

AI-DiracQ は DiracQ と同じコンテキストを使い、`NonCommutativeMultiply`、
`Times`、`Power` にカーネル全体で有効な規則を追加します。
両パッケージは別々のカーネルで使ってください。

GUI、正準変数、一般の角運動量演算子、演算子の動的登録は省いています。
演算子を移動したり式の一部を取り出したりする `PushOperatorLeft` や
`QCoefficient` なども含みません。交換子の名前の衝突、フェルミオンや数演算子の
簡約時の無限ループ、記号を添字とするクロネッカーのデルタの二乗規則を修正しました。

macOS の Wolfram Language 14.3 で動作確認しています。
リポジトリのルートで次のコマンドを実行すると、基本演算と物理例のテスト、使い方ページの検査、
3つの例題、実行スクリプトの終了コードの検査をまとめて実行できます。
[物理例のテスト](test_examples.wl)では、上で推奨した3つの入力を具体的な行列と照合します。
[使い方ページの検査](test_usage.wl)では、`docs/` のページに載せた入力をすべて評価し、
出力される値を照合します。
`wolframscript` にパスが
通っていない場合は、環境変数 `WOLFRAMSCRIPT` に実行ファイルのパスを指定してください。

```sh
sh test_all.sh
```

### 開発とリリース

開発は `develop` で進めます。リリース時にはローカルで `sh test_all.sh` を実行し、
対象コミット、Wolfram のバージョン、試験の集計と終了コードを `develop` から
`main` へのプルリクエストに記録します。対象コミットが変わった場合は再検査します。
検査に通ったらマージし、`main` 上の
マージ後のコミットに `vMAJOR.MINOR.PATCH` 形式のタグを手動で付けます。

[GitHub Actions](.github/workflows/ci.yml) では、両ブランチへの push とプルリクエストで
Wolfram Language の構文、シェルスクリプト、文書のローカルリンク、英日両版の
コード例の一致を確認します。

使い方ページは、GitHub Pages が `main` の [docs/](docs/index.html) から配信します。
ページの変更はリリース時に公開されます。

Wolfram Engine による全テストは任意で、push 時にのみ実行します。
有効にする場合は Actions のシークレット `WOLFRAMSCRIPT_ENTITLEMENTID` にライセンスの
エンタイトルメント ID を登録し、リポジトリ変数 `WOLFRAM_CI` を `true` に設定します。
[オンデマンドライセンス](https://hub.docker.com/r/wolframresearch/wolframengine)では
Wolfram Service Credits を消費します。未設定の場合はマージ前にローカルで
`sh test_all.sh` を実行してください。

### 原著者・改変者とライセンス

DiracQ の原著者は John G. Wright 氏と B. Sriram Shastry 氏です。
[掲載論文](https://doi.org/10.5334/jors.cb)（Journal of Open Research Software **3**, e13, 2015）
と[プレプリント](https://arxiv.org/abs/1301.4494)を参照してください。

AI-DiracQ の改変部分、スクリプト、テスト、文書の著作権は三澤貴宏（Takahiro Misawa、2026年）に帰属します。
改変内容は[ソースコードの冒頭](AI_DiracQV1.m)に記載しています。

AI-DiracQ の開発には Claude Code と OpenAI Codex を使用しました。
実装は Wolfram Language でテストし、演算子を具体的な行列で表した計算結果とも照合しました。

[`GPL-2.0-only`](LICENSE) のもとで、無保証で配布します。
