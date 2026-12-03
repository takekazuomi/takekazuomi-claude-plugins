# yomiyasu と writing-style の比較

2026-10-01 に、AI が生成した日本語を書き直す Agent Skill「yomiyasu」の紹介記事が Zenn で公開された[^zenn]。本書は yomiyasu[^repo] と本リポジトリの `writing-style` を、[natural-japanese との比較](./natural-japanese-comparison.md)と同じ次の4観点で比較する。あわせて、記事にある検証の記述を yomiyasu の実装と照合する。

- 日本語の自然さの評価方法
- ツールの管理方法
- プロンプトとツールの配分
- 結果の評価方法

yomiyasu の新規性は限られる。新しいのは、書き直しで意味を保つ規定、2026年に増えた比喩動詞の語彙カタログ、スキル本文自体が比喩動詞で書かれているという指摘の3点である。非生物主語や名詞化などの残りの観点には、natural-japanese などに先行例がある。writing-style に取り込む価値があるのは、意味を保つ規定（主張・比重・言い切りの強さ・文の働きと、言い換えで消える含み）である。

記事が示す検証の数値は割り引いて読む必要がある。記事に載っている文脈付きの正規表現は lint の実装に無く、コーパス中の AI 生成文48本で比喩動詞の検出は0件だった。検出率と、書き直しによる改善は測定されていない。

## 比較の対象

- yomiyasu: v1.0.1（コミット `b14ee43`、2026-10-01）
- writing-style: 本リポジトリの `plugins/writing-style`（v0.4.0）

## 作者とリポジトリ

記事の著者は大賀愛一郎氏で、ALGO ARTIS の Publication から公開された。いいねは273件である（2026-10-01 時点）。

リポジトリ nanaism/yomiyasu は 2026-09-30 に作成された。2026-10-01 時点でスターは852、フォークは15、コミットは7件で、ライセンスは MIT である。リポジトリには記事の原稿 `articles/yomiyasu-ai-writing-lint.md` も含まれる。

## 日本語の自然さの評価方法

| | yomiyasu | writing-style |
| --- | --- | --- |
| 目標 | 誰が何をどうしたかが文単体で伝わる文章 | 根拠と断定の釣り合い、文書種別に合った文体 |
| 機械検査 | 正規表現による語句の型と、太字・箇条書き・文末の形式指標 | 正規表現による語句の型、textlint |
| 数値化 | lint の0〜100点 | なし |
| 書き直しの確定 | AI | 著者 |

yomiyasu は AI 臭さの原因を3つの病理で説明する。非生物主語と比喩動詞の組み合わせ、サ変名詞と「の」の連鎖による名詞化、太字・箇条書き・否定対比による形式インフレである。書き直しは AI が行い、主張・比重・言い切りの強さ・文の働きの4点を変えないことを最優先ルールとする[^skill-rule]。比喩を言い換えるときは、「うっかり」「ようやく」のような元の語の含みを別の言葉で残す。

writing-style も比喩を扱う。common.md の「比喩で直截な言明を置き換えない」は、直截な言い換えがある比喩を落とす規定である（[common.md](../plugins/writing-style/skills/writing-style/styles/common.md)）。言い換えがあるかどうかの判断は著者に返す。writing-style が軸に置くのは、断定の強さと根拠の強さの釣り合いである。

writing-style の不変条件（[ai-prose.md 8.2節](./ai-prose.md#82-不変条件)）と照らすと、yomiyasu は次の2点で整合する。

- 採点は決定的な lint による。AI の自己採点を合否に使わないため、I3「AI の自己判定を検査に使わない」と衝突しない
- 元の文に無い動作主・数値・条件を足さず、情報が足りないときは「書き手に確かめたい点」として最大2点を出力の末尾に示す[^skill-add]。I1「穴は TODO として出し、人間らしい断定で埋めない」と整合する

異なるのは確定の主体である。yomiyasu は書き直した本文を出力し、言い回しを AI が確定する。writing-style は WARN の箇所と比喩の候補を著者に返し、lint の通過を完了とみなさない（I7）。

文体の規定には、両者で逆向きのものがある。

| | yomiyasu | writing-style |
| --- | --- | --- |
| 文末 | です・ます | formal は常体、casual はカジュアルな文末を含む |
| 体言止め | 名詞化の典型として書き直す対象 | formal の箇条書きの行末で使う |
| 箇条書き | tech は全体の15%以下 | formal は上限なし、casual は30%以下 |
| 太字 | tech は1,000字あたり1〜2個 | 規定なし |
| 和欧文間の半角空白 | 削除する | 規定なし |

体言止めの衝突は範囲が限られる。yomiyasu が問題にするのは「保守性担保機能の形骸化の防止。」のように、地の文の述語を名詞の連鎖で置き換えた文である。writing-style の formal が体言止めを求めるのは箇条書きの行末だけで、地の文には句点を付ける。ただし、地の文の名詞化を禁じる規定は writing-style に無い。

## ツールの管理方法

| | yomiyasu | writing-style |
| --- | --- | --- |
| 言語と規模 | Python、418行 | bash、約470行 |
| 依存の解決 | 標準ライブラリのみ | なし（textlint は利用者の環境） |
| 出力 | テキスト、JSON | テキスト |
| 終了コード | 0。`--strict` で warn があれば1 | ERROR か WARN があれば1 |
| 検出結果の回帰テスト | コーパス160本とベンチマークスクリプト | なし |
| 配布経路 | `npx skills`、openskills、Claude Code プラグイン | Claude Code プラグイン、開発用のシンボリックリンク |

yomiyasu の lint `yomiyasu_lint.py` が検出する規則は11種である[^lint]。太字の密度、箇条書きの比率、同一文末の3連続、絵文字、補足の括弧、和欧文間の半角空白、行末の全角コロン、語彙リスト、比喩動詞、前置きと定型の結び、否定対比である。点数は100から warn 1件につき5点、info 1件につき2点を引く。

ベンチマークスクリプト `benchmark_corpus.py` は、文脈を見ない単純な正規表現と `yomiyasu_lint.py` を同じコーパスに当て、件数を比べる。CI やコミット時のフックからは呼ばれない。

## プロンプトとツールの配分

| | SKILL.md | 参照文書 | スクリプト |
| --- | --- | --- | --- |
| yomiyasu | 122行 | 367行 | 418行 |
| writing-style | 127行 | 約510行 | 約470行 |

yomiyasu の参照文書は、構文変換の原則（`gemini-syntax.md`）、語彙と構文のカタログ（`slop-catalog.md`）、ドメイン別の仕様3種（tech・business・essay）である。lint を実行するのは、フルモードの指定時かファイル保存時だけである。修正の試行は最大2回とし、警告を消すための言い換えを繰り返さない[^skill-lint]。

writing-style は、文書種別で casual か formal を選び、`common.md` とどちらか一方を読む。書き始める前に読み手・アウトプット・課題・主張を著者と確認し、書き終えたら9工程で推敲する。

両スキルの併用は想定しにくい。yomiyasu の SKILL.md は、文体調整や校正の類似スキルを有効にしていると出力が乱れるおそれを挙げ、無効化の検討を求めている[^skill-conflict]。description の対象も、PR の説明文、仕様書、技術記事で writing-style と重なる。

## 結果の評価方法

| | yomiyasu | writing-style |
| --- | --- | --- |
| 検出器 | コーパス160本で誤検出の件数を測定 | 検体1本で確認 |
| スキル全体 | 書き直しの前後を lint の点数で比べる例2組 | スキルあり・なしの比較、regex と LLM のグレーダー |
| トリガー | なし | Skill ツールが実際に呼ばれたか（正例のみ） |
| 人による評価 | なし | 評価結果の解釈を人が行う |

writing-style の評価の詳細と結果は、[natural-japanese との比較](./natural-japanese-comparison.md#writing-style)に記載がある。

### yomiyasu のコーパス

コーパスは5群160本で、内訳は次のとおり[^bench]。raw_ai と blacklist_ai は、Sonnet による8ジャンル×3文体の各24本である。yomiyasu_rewritten は、その2群を書き直した48本である。

| 群 | 本数 | 内容 | lint の平均点 | 比喩動詞の検出 |
| --- | --- | --- | --- | --- |
| human | 16 | 人が書いた文書 | 97.4 | 0 |
| edge_cases | 48 | 日常語や慣用句を含む境界値の文 | 100.0 | 0 |
| raw_ai | 24 | 素の生成 | 97.6 | 0 |
| blacklist_ai | 24 | 禁止語を指示した生成 | 97.4 | 0 |
| yomiyasu_rewritten | 48 | yomiyasu で書き直した文 | 97.7 | 0 |

単純な正規表現の件数は、edge_cases で46件、human で14件だった。lint の比喩動詞の検出はどちらも0件で、記事の「誤検出抑制率100%」はこの値である。

AI 生成文の2群（48本）でも、比喩動詞の検出は0件だった。平均点も5群で97.4〜100.0とほぼ同じである。このコーパスで確かめられたのは誤検出が無いことだけで、AI 生成文での検出率と、書き直しで点数が上がることは示されていない。

集計にも不具合がある。`benchmark_corpus.py` は形式インフレを規則名 `excessive_bold` などで数える[^bench-script]。lint が出す規則名は `excess_bold` と `excess_list` のため、形式インフレの件数は全群で0になる。

### 記事の記述と実装の差

| 記事の記述 | 実装（`b14ee43`） |
| --- | --- |
| 握る・倒す・溶かす・壊れるに否定の後読みを付けた正規表現で、誤検出を抑えた[^art-regex] | 該当の正規表現は lint に無い。比喩動詞の検出は「側に倒す」「時間を溶かす」など文脈込みの11パターン[^lint-verb] |
| 減点は比喩動詞 −10、記号 −5、形式 −5、名詞の連続と読点過多 −3[^art-score] | 減点は warn −5、info −2。名詞の連続と読点過多を検出する規則は無い |
| 減点ゼロになるまで検証を繰り返す | SKILL.md は修正の試行を最大2回とする |
| SKILL.md 自身を lint で検査し、自然な日本語の完全なお手本にした[^art-self] | SKILL.md を lint にかけると67点（warn 5件、info 4件） |

記事の病理②（名詞化）を検出する規則も lint に無い。名詞化への対処は、SKILL.md の書き直し手順だけが担う。

`evals/comparison_benchmark.md` の書き直し例にも、「足さない」規定との不一致がある[^cmp]。セットA の書き直し後の文は「高品質な行政サービスの提供」で結ばれる。「行政」は入力の LLM 生成文にも、人が書いた元の文章にも無い。

## 互いの lint を当てた結果

| 対象 | yomiyasu_lint | writing-style の lint.sh |
| --- | --- | --- |
| writing-style の `SKILL.md` | 40点 | 対象外 |
| writing-style の `common.md` | 4点 | 対象外 |
| writing-style の `formal.md` | 56点 | 対象外 |
| writing-style の `casual.md` | 28点 | 対象外 |
| yomiyasu の `SKILL.md` | 67点 | ERROR 2件、WARN 20件 |
| yomiyasu の記事の原稿 | 80点 | ERROR 4件、WARN 12件 |

writing-style の文書の点数が低い主な原因は、例示の ❌ と ✅（絵文字として検出）、行末の全角コロン、太字の密度、箇条書きの比率である。formal は箇条書きの比率に上限を置かないため、yomiyasu の形式の基準とは方針が異なる。

yomiyasu の `SKILL.md` に出た ERROR 2件は、禁止表現を例として引いた箇所での誤検出である。記事の原稿の ERROR 4件は、種明かし構文、ダッシュ2件、定型の結びである。

<!-- lint-off -->

記事が既存スキルに向けた指摘は、writing-style 自身にも当てはまる。比較した時点（`7201966`）の writing-style の文書には「走らせる」（[SKILL.md](https://github.com/takekazuomi/takekazuomi-claude-plugins/blob/7201966/plugins/writing-style/skills/writing-style/SKILL.md) に4箇所）、「脚注＝検算用の足場」「脚注を渡す設計」（[casual.md](https://github.com/takekazuomi/takekazuomi-claude-plugins/blob/7201966/plugins/writing-style/skills/writing-style/styles/casual.md?plain=1#L121) 121行目）があった。yomiyasu の lint はこれらを検出しない。目視で確認した。改修は「比較後の改修」の節を参照。

<!-- lint-on -->

## 新規性

先行する natural-japanese（`9a78a42`、2026-09-04）[^nj]と stop-ai-slop-jp（`e09d327`、2026-06-11）[^sas]、および writing-style と照合した。照合は各リポジトリの該当コミットをキーワードで検索して行ったため、別の言い回しで書かれた規定は見落としている可能性がある。

### 新しい点

<!-- lint-off -->

**書き直しで意味を保つ規定。** 主張・比重・言い切りの強さ・文の働きの4点を変えず、比喩を言い換えるときは「うっかり」「ようやく」のような含みを残す[^skill-rule]。先行の2スキルに同種の規定は無い。writing-style にあるのは「主張を作らない」「主張を弱めない」だけで、比重と文の働きと含みの観点が無い。

**2026年に増えた比喩動詞と急増語の語彙カタログ。** 「倒す」「溶かす」「効く」「静かに壊れる」や「実測」「境界」などを、言い換えの方針とともに並べる[^catalog]。先行の2スキルは、この語群を対象にしていない。ただし語の選定は逆瀬川氏の Qiita 7万記事の調査[^qiita]による。同調査は「潰す」「倒す」などを、作業を比喩で表す動詞として分類している。yomiyasu の貢献は、調査の結果をスキルとしてまとめたことである。

**スキル本文そのものが比喩動詞で書かれているという指摘。** 記事は、調査した5スキルの本文に「効く」が計28回あったとする[^art-verb]。照合すると、先行の3スキルすべてに当てはまる。natural-japanese の文体憲法には「結論はタイトルと最初の一文に渡す」「書く前に縛るほうが効く」[^nj-const]、stop-ai-slop-jp には「記号のアーティファクトを潰す」「音読が効く」[^sas-skill]、writing-style には「走らせる」がある。一方、「LLM はプロンプトの文体を模倣する」という主張そのものは、記事の中で検証されていない。

<!-- lint-on -->

### 先行例がある点

| yomiyasu の観点 | 先行例 |
| --- | --- |
| 非生物主語の解体 | natural-japanese の「無生物主語＋他動詞」[^nj-trans]。`lint.py` に形態素解析による検出器がある |
| サ変名詞化と「の」の連鎖 | natural-japanese の悪文カタログ C2[^nj-c2]。「の」の3連以上は `lint.py --reading-load` の `no_chain` が検出する。サ変名詞化の検出は未実装 |
| 否定対比、太字、箇条書き | natural-japanese の文体憲法3条・6条・9条、writing-style の対比構文の WARN |
| 禁止語リストだけでは直らない | natural-japanese の「書く前に縛る」、writing-style の「比喩で直截な言明を置き換えない」 |
| 材料が無ければ足さず、書き手に返す | natural-japanese の文体憲法5条、writing-style の I1 |
| AI の自己採点を避け、lint で検出する | natural-japanese の「検出は機械、判断は AI」 |
| 和欧文間の半角空白 | stop-ai-slop-jp の `phrases.md`[^sas-phrases] |
| コーパスで lint の誤検出を測る | natural-japanese は誤検出率に加えて検出率も測る（[natural-japanese との比較](./natural-japanese-comparison.md#natural-japanese)） |

記事が挙げる短文の混入（グッドハートの法則）は、natural-japanese への批判にあたる。natural-japanese は、文長の均質さ（`low_sentence_variance`）への対処として「一番言いたい文を思い切って短くする」を挙げている[^nj-rev]。yomiyasu はこの処方を採らない。記事は「短文を無理に差し込まない」を基準に挙げ、参照文書は10文字未満の短文の連打を避けるとしている[^gemini]。

## writing-style への示唆

取り込む候補は次の2つである。

| 候補 | writing-style の現状 | 案 |
| --- | --- | --- |
| 書き直しで保つ4点と含み | 共通チェックリストにあるのは「主張を作らない」「主張を弱めない」だけ | 既存の下書きを推敲するときに変えないものとして、`SKILL.md` 2節に置く。共通チェックリストは7項目で、目安の上限に近いため増やさない |
| 自身の文書の比喩動詞 | 前節の「走らせる」「足場」「渡す」がある | 直截な語に置き換える。プロンプトの文体が出力に移る効果は未検証のため、`evals` では悪化しないことだけを確かめる |

地の文の名詞化は、`lint.sh` に入れない。漢字・カタカナ2字以上の名詞を「の」でつないだ連鎖を正規表現で数えた結果は次のとおりである。

| 連鎖 | 本リポジトリの docs（9文書） | human | edge_cases | raw_ai | blacklist_ai | yomiyasu_rewritten |
| --- | --- | --- | --- | --- | --- | --- |
| 名詞3つ | 22 | 0 | 0 | 3 | 0 | 5 |
| 名詞4つ | 0 | 0 | 0 | 0 | 0 | 0 |

名詞3つの連鎖は、「本書の対策の前提」のような通常の表現を拾うため、WARN にすると誤検出が多い。名詞4つの連鎖は、どの群にも無い。yomiyasu で書き直した群は素の生成の群より件数が多く、yomiyasu もこの型を減らしていない。地の文が「名詞の名詞。」で終わる文も、本リポジトリの docs と yomiyasu のコーパスで0件だった。このため、formal の体言止めを箇条書きの行末に限るという規定も足さない。

次の2点は writing-style の現在の方針と衝突するため、取り込むかどうかは別途判断が要る。

- lint の点数化。記事自身が、指標に合わせて文を切り刻む弊害（グッドハートの法則）を指摘している
- 和欧文間の半角空白の削除。本リポジトリの文書は空白を入れて書いている

## 比較後の改修（2026-10-02）

ここまでの記述は、比較した時点の記録として残す。比較のあと、次の2点を writing-style に反映した（[差分](https://github.com/takekazuomi/takekazuomi-claude-plugins/commit/f825cd1d7624121e2ba52d183fcad3a618fddb00)）。

- 比喩動詞の検出を `lint.sh` の WARN に追加。語幹で検出し、「溶かす」は除外した。新規性の2点目に対応
- writing-style 自身の比喩（「走らせる」「足場」「渡す」「落とす」「拾う」「返す」など）を直截な表現に置き換えた。示唆の表の2行目に対応

同じコミットで、インラインコード中の除外マーカーを除外の開始と扱っていた `lint.sh` の不具合も直した。意味保持の4点と含みの取り込みは、まだ行っていない。

## 数値の出どころ

- yomiyasu のリポジトリ情報: GitHub API の値（2026-10-01 取得）
- yomiyasu のコーパスの値: コミット済みの `tests/corpus/benchmark_results.json`。本書の作成時に再実行はしていない
- 両 lint の点数と件数: `b14ee43` と本リポジトリの dev ブランチで、2026-10-01 に手元で実行した値
- 名詞の連鎖の件数: 2026-10-02 に手元で数えた値。本リポジトリの docs は `docs/*.md` と `docs/skills/*.md` から本書を除いた9文書
- 新規性の照合: natural-japanese は `9a78a42`、stop-ai-slop-jp は `e09d327` をキーワードで検索した結果
- 記事の記述: Zenn の公開版と、リポジトリの原稿 `articles/yomiyasu-ai-writing-lint.md`。lint を当てたのは原稿のほう

## 参照

[^zenn]: 大賀愛一郎「AI-Slopな日本語を構造レベルで読みやすくするSkill『yomiyasu（よみやす）』を作りました」（2026-10-01） <https://zenn.dev/algoartis/articles/0b1c731881b25c>
[^repo]: nanaism/yomiyasu。AI が生成した日本語を書き直す Agent Skill <https://github.com/nanaism/yomiyasu>
[^skill-rule]: SKILL.md の最優先ルール「意味の保持」 <https://github.com/nanaism/yomiyasu/blob/b14ee43/SKILL.md#L19-L27>
[^skill-add]: SKILL.md の「意味保持と情報の不増補」 <https://github.com/nanaism/yomiyasu/blob/b14ee43/SKILL.md#L51-L52>
[^skill-lint]: SKILL.md の機械的検査の手順と試行回数 <https://github.com/nanaism/yomiyasu/blob/b14ee43/SKILL.md#L92-L101>
[^skill-conflict]: SKILL.md の類似スキルとの干渉の注意 <https://github.com/nanaism/yomiyasu/blob/b14ee43/SKILL.md#L12>
[^lint]: `yomiyasu_lint.py`。検出規則と点数の算出 <https://github.com/nanaism/yomiyasu/blob/b14ee43/scripts/yomiyasu_lint.py#L216-L366>
[^lint-verb]: `yomiyasu_lint.py` の比喩動詞のパターン <https://github.com/nanaism/yomiyasu/blob/b14ee43/scripts/yomiyasu_lint.py#L47-L59>
[^bench]: コーパスの集計結果 <https://github.com/nanaism/yomiyasu/blob/b14ee43/tests/corpus/benchmark_results.json>
[^bench-script]: `benchmark_corpus.py` の集計の規則名 <https://github.com/nanaism/yomiyasu/blob/b14ee43/scripts/benchmark_corpus.py#L92-L98>
[^art-regex]: 記事の原稿の lookaround の正規表現 <https://github.com/nanaism/yomiyasu/blob/b14ee43/articles/yomiyasu-ai-writing-lint.md?plain=1#L225-L234>
[^art-score]: 記事の原稿の減点方式 <https://github.com/nanaism/yomiyasu/blob/b14ee43/articles/yomiyasu-ai-writing-lint.md?plain=1#L305-L318>
[^art-self]: 記事の原稿の SKILL.md の自己検査 <https://github.com/nanaism/yomiyasu/blob/b14ee43/articles/yomiyasu-ai-writing-lint.md?plain=1#L278-L279>
[^cmp]: 比較ベンチマークのセットA <https://github.com/nanaism/yomiyasu/blob/b14ee43/evals/comparison_benchmark.md?plain=1#L38-L45>
[^nj]: coji/natural-japanese。仕事の日本語を読みやすく書く・直すための Agent Skill <https://github.com/coji/natural-japanese>
[^sas]: iKora128/stop-ai-slop-jp。日本語の AI 特有の文体を取り除くスキル <https://github.com/iKora128/stop-ai-slop-jp>
[^catalog]: yomiyasu の語彙と構文のカタログ <https://github.com/nanaism/yomiyasu/blob/b14ee43/references/slop-catalog.md>
[^qiita]: 逆瀬川ちゃん「生成AI以前と以後でエンジニアの文章はどう変わったのか: Qiitaの7万記事を数えてみた話」（2026-09-11） <https://nyosegawa.com/posts/qiita-writing-before-after-ai/>
[^art-verb]: 記事の原稿の「スキル本文そのものが比喩動詞で書かれている」 <https://github.com/nanaism/yomiyasu/blob/b14ee43/articles/yomiyasu-ai-writing-lint.md?plain=1#L146-L154>
[^nj-const]: natural-japanese の文体憲法 <https://github.com/coji/natural-japanese/blob/9a78a42/skills/natural-japanese/references/writing-constitution.md>
[^sas-skill]: stop-ai-slop-jp の SKILL.md <https://github.com/iKora128/stop-ai-slop-jp/blob/e09d327/SKILL.md?plain=1#L50-L54>
[^nj-trans]: natural-japanese の翻訳調のパターン <https://github.com/coji/natural-japanese/blob/9a78a42/skills/natural-japanese/references/translationese.md>
[^nj-c2]: natural-japanese の悪文カタログ C2「サ変名詞化と『の』の連鎖」 <https://github.com/coji/natural-japanese/blob/9a78a42/skills/natural-japanese/references/readability-antipatterns.md?plain=1#L157-L167>
[^sas-phrases]: stop-ai-slop-jp の半角スペースの規定 <https://github.com/iKora128/stop-ai-slop-jp/blob/e09d327/references/phrases.md?plain=1#L322-L336>
[^nj-rev]: natural-japanese の改稿ガイド。指摘ごとの対処 <https://github.com/coji/natural-japanese/blob/9a78a42/skills/natural-japanese/references/revision-guide.md?plain=1#L49>
[^gemini]: yomiyasu の構文変換の原則。文長と読点の目安 <https://github.com/nanaism/yomiyasu/blob/b14ee43/references/gemini-syntax.md?plain=1#L121>
