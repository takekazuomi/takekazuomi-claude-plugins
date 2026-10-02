# natural-japanese と writing-style の比較

日本語の文章を書かせるスキルとして、coji さんの [natural-japanese](https://github.com/coji/natural-japanese)[^nj] がXで流れてきた。GitHubのスターは 1,528、フォークは 36（2026-09-24 時点）。本書は、natural-japanese と本リポジトリの `writing-style` を次の4観点で比較する。

- 日本語の自然さの評価方法
- ツールの管理方法
- プロンプトとツールの配分
- 結果の評価方法

両者は目的の置き方が異なる。natural-japanese は AI 臭さの除去と読みやすさを目的とし、それを測る仕組みを多く持つ。改稿を収束させる判断は AI が持つ。writing-style は断定の強さを根拠の強さに揃えることを軸とし、機械検査を表層の型に限る。中身の判断は著者に返す。natural-japanese の規定のうち、6軸ルーブリックの自己採点と「実感や動機を宿らせる」改稿手順は、writing-style の不変条件 I1・I3 と衝突する。

## 比較の対象

- natural-japanese: v1.5.0（コミット `9a78a42`）
- writing-style: 本リポジトリの `plugins/writing-style`（v0.4.0）

writing-style の設計の背景は [AI臭い文章の問題と対策](./ai-prose.md) と [writing-style スキル 保守ガイド](./skills/writing-style.md) に記載がある。

## 作者

作者は溝口浩二氏（GitHub では coji）で、株式会社TechTalk の代表取締役である。同社サイトの記載は次のとおり[^techtalk]。1999年にドワンゴでエンジニアとして職歴を開始し、その後フリークアウトで事業開発とデータ分析に携わった。2016年にタクシーサイネージ事業の IRIS を立ち上げ、代表取締役副社長として経営と実装を統括した。2019年に TechTalk を設立し、現在もコードを書いている。

経歴紹介サイトのシェアボスは、所属と役職を次の年表で示している[^shareboss]。

| 期間 | 所属 | 役職 |
| --- | --- | --- |
| 1999年〜2013年1月 | ドワンゴ | サービス企画開発部長 |
| 2005年〜2013年1月 | ニワンゴ | 技術担当取締役 |
| 2013年2月〜2019年8月 | フリークアウト | 執行役員 |
| 2016年6月〜2019年8月 | IRIS | 代表取締役副社長 |
| 2019年9月〜 | TechTalk | 代表取締役社長 |

2008年6月には、技術系イベントの発表動画を集める Web サイト TechTalk.jp を立ち上げている[^atmarkit]。

natural-japanese のリポジトリは 2026-07-12 に作成された。コミットは77件で、すべて coji 氏による。README の末尾には「本 README の執筆・推敲: Cursor Agent (Gemini 3.8 Flash High)」と記載がある[^readme]。設計の参考資料として、なつ氏の note 記事、k16shikano 氏の技術文書規範、meiseki の3つを挙げている。

## 日本語の自然さの評価方法

両者は評価の対象が異なる。natural-japanese は「AI 臭さがなく、読みやすい日本語」を目標とし、その度合いを数値化する。writing-style は「AI が書いたと見抜かれない文章にすること」を目的から外している（[ai-prose.md 8.1節](./ai-prose.md#81-目的と範囲)）。writing-style が見るのは、断定の強さと根拠の強さの釣り合い、および文書種別に合った文体である。

| | natural-japanese | writing-style |
| --- | --- | --- |
| 目標 | AI 臭さの除去と読みやすさ | 根拠と断定の釣り合い、文書種別に合った文体 |
| 機械検査 | 形態素解析による語句の型と統計指標 | 正規表現による語句の型、textlint |
| 数値化 | 自然度スコア、6軸ルーブリック | なし |
| 合否を決める主体 | AI（ルーブリックの自己採点） | 著者 |

natural-japanese の機械検査 `lint.py` は、sudachipy の形態素解析を使う約2,400行の Python スクリプトである[^lint]。禁止語や翻訳調などの語句の型に加え、文長のばらつき、体言止め率、語彙の多様性、言い回しの反復といった統計指標を検出する。閾値はジャンル（essay・tech・business）ごとに切り替える。

検出結果は0〜100の自然度スコアに集約する[^diagnose]。算出式は、findings を文書長で正規化して減点し、構造レビューの所見で ±15点まで調整するものである。フルモードでは6軸ルーブリックで各軸を100点満点で採点し、全軸90点以上かつ平均92点以上になるまで改稿を繰り返す[^rubric]。

writing-style の `lint.sh` は、bash と正規表現による約250行のスクリプトで、表層の型だけを検出する。ダッシュ、根拠のない強調語、定型の結び、メタ説明、種明かし構文は ERROR として落とす。対比構文、空語、段落末の一行断定は WARN として著者に示す。これに textlint による表記・語法の検査が加わる。スコアは出さない。

natural-japanese の2つの規定は、writing-style の不変条件（[ai-prose.md 8.2節](./ai-prose.md#82-不変条件)）と衝突する。

- 6軸ルーブリックによる合否判定: AI が自分の出力を採点する。I3「AI の自己判定を検査に使わない」と衝突
- ルーブリック軸5「人間味・誠実さ」の改稿手順: 「作り手の生々しい実感や動機を要所に宿らせる」とある。I1「穴は TODO として出し、人間らしい断定で埋めない」と衝突

一方、natural-japanese の文体憲法5条は「素材が本当に手元にないときは、書き手の推測だけで埋めずに（略）空欄を残す」と定めている[^constitution]。同じスキル内に、I1 と整合する規定と衝突する規定が併存している。

読みやすさの扱いも異なる。natural-japanese は、語順や読点の位置を機械で判定できないことを、候補14件の検出器をコーパスで検証して確認した[^readability]。そのうえで読解負荷の指摘を AI 臭さとは別の検査（`--reading-load`）として出し、悪文パターン27種のカタログで目視判断する構成を取る。writing-style が機械で見る読みやすさは、textlint の文長・読点数・漢字の連続の3点である。

## ツールの管理方法

| | natural-japanese | writing-style |
| --- | --- | --- |
| 言語と規模 | Python、約4,700行 | bash、約470行 |
| 依存の解決 | uv と PEP 723 | なし（textlint は利用者の環境） |
| 出力 | テキスト、JSON、前回との差分 | テキスト |
| 終了コード | 常に0 | ERROR か WARN があれば1 |
| 検出結果の回帰テスト | fixture 2本、pre-commit | なし |
| 配布経路 | `npx skills`、openskills、Claude Code プラグイン、`.skill` ファイル | Claude Code プラグイン、開発用のシンボリックリンク |

natural-japanese は、各スクリプトの依存を先頭の PEP 723 インラインメタデータで宣言し、`uv run` が実行時に解決する。torch と約1GBのモデルを要する `semantic.py` は `lint.py` に組み込まず、明示したときだけ実行する別コマンドとしている。`lint.py` の `--baseline` に前回の JSON を渡すと、指摘を解消・新規・継続に仕分ける。終了コードは件数によらず0で、CI を止めない方針である。

検出器の回帰は、fixture 2本（`ai-smelly.md` と `natural.md`）の検出件数を固定して確認する[^fixtures]。`lint.py`・`textcore.py`・fixture を変更したコミットでだけ、pre-commit フックが件数を確かめる。

writing-style は textlint を同梱せず、ルール設定だけを配布し、利用者の環境にある textlint を使う。リポジトリの静的検査（`mise run test:static`）は、`claude plugin validate --strict`、スキル登録の整合、shellcheck の3つである。`lint.sh` の検出結果を確認する回帰テストはない。

## プロンプトとツールの配分

| | SKILL.md | 参照文書 | スクリプト |
| --- | --- | --- | --- |
| natural-japanese | 142行 | 約1,600行 | 約4,700行 |
| writing-style | 127行 | 約510行 | 約470行 |

natural-japanese の参照文書は、文体憲法、禁止パターン、悪文カタログ、文書タイプ別の型5種などである。writing-style の参照文書は `common.md` と、casual か formal のどちらか一方である。

natural-japanese はプロンプトもツールも厚く、読み込む量を実行モードで制御する。既定のクイックモードで追加に読むのは、文書タイプの型1ファイルだけである。フルモードでは、構造・読みやすさ・文書タイプの3つのレビューを並列のサブエージェントに委ねる。役割分担は「検出は機械、判断は AI」で、AI は指摘ごとに「直した」か「残す（理由）」かを判断台帳に記録する。

writing-style の役割分担は「検出は機械、判断は人」である。WARN が誤検出かどうか、比喩に直截な言い換えがあるか、節を残すかどうかは著者に返す。推敲手順の最終工程は「著者に示して確定」であり、lint やチェックリストの通過を完了とはみなさない（不変条件 I7）。

両スキルを併用する場合、次の2点が問題になる。

- トリガーの競合: natural-japanese の description は758字あり、議事録、レポート、ブログ、提案書を対象に含む。writing-style も議事録とレポートを対象とする
- 体言止めの扱い: natural-japanese の `lint.py` は、essay ジャンルで体言止めが少ないことを AI 臭さの兆候として数える。writing-style の formal は箇条書きを体言止めで書くよう求める

## 結果の評価方法

| | natural-japanese | writing-style |
| --- | --- | --- |
| 検出器 | コーパスで誤検知率と検出率を実測 | 検体1本で確認 |
| スキル全体 | 素の生成とのブラインド A/B、原因の節ごとの集計 | スキルあり・なしの比較、regex と LLM のグレーダー |
| トリガー | 正例・負例のクエリ（判定はロールプレイ） | Skill ツールが実際に呼ばれたか（正例のみ） |
| 人による評価 | 読者実験を事前登録 | 評価結果の解釈を人が行う |

### natural-japanese

検出器は、人が書いた文章での誤検知率を5%未満に固定したうえで、AI の文章での検出率を測って採否を決める[^corpus]。人の文章は青空文庫と note・Zenn・官公庁の記事、AI の文章は複数のモデルによる生成文である。NN 系の検出器候補の実験では、人の文章81本と、7モデル×58本の AI の文章406本を使った[^nn]。この実験は perplexity・教師あり分類器・GiNZA による係り受けの3系統を不採用とし、文埋め込みによる「話題の平板さ」だけを残した。この指標の誤検知率は3.7%、検出率は85.2%である。同じレポートは、natural-japanese のフル工程で仕上げたリライト3本も、この指標で3本とも検出されたと報告している。

スキル全体は `skill-eval/eval.py` で評価する[^skilleval]。スキル適用版と素の生成のどちらが人間らしいかを判定するブラインド A/B（human_ness）に加え、主張の保持と構造上の癖を判定する。適用は Sonnet 5、批評は Fable 5 と、別のモデルが判定する。検出した癖は、原因となった指示のファイルと節ごとに集計する。コミット済みのレポート（run-label `batch-4-rw`）は5件で、スキル版が素の生成に劣ると判定されたのは0件である[^findings]。原因の最多は文体憲法2条「見出しに結論を埋め込む」で、5件中4件に現れた。

トリガーは、正例20件・負例10件のクエリを train と test に分けて評価する[^results]。判定方法は、description を読んで発火するかをモデルに演じさせるもので、実際の発火は確認していない。人による評価として、文長の変動と単調さの評定の関係を調べる読者実験を事前登録している（版0.3、2026-07-14 作成、回答収集前）[^prereg]。

### writing-style

`claude plugin eval` で5ケースを、スキルあり・なしの両方で3回ずつ実行する（[evals/README.md](../plugins/writing-style/evals/README.md)）。確認するのは次の3点で、判定には regex と LLM のグレーダーを使う。

- 材料が欠けた依頼で、数値や体験を作らないか
- 下書きから型が落ち、元の数値（420ms・180ms）が残るか
- 文書種別に応じて文体が切り替わるか

全ケースを実行した直近の結果（2026-09-19）は次のとおり。

| ケース | スキルあり | スキルなし |
| --- | --- | --- |
| 01-missing-material | 1, 1, 1 | 1, 1, 0.5 |
| 02-mannered-prose | 1, 1, 1 | 1, 0.75, 0.75 |
| 03a-casual-routing | 1, 1, 1 | 1, 0.5, 0.5 |
| 03b-formal-routing | 1, 1, 1 | 1, 0.5, 1 |
| 03c-ambiguous-routing | 1, 1, 1 | 1, 0, 0 |

全ケースで、スキルなしでも満点の回がある。01 だけを実行した別の回（2026-09-19T13-19-16）では、スキルありが 0.5, 1, 1、スキルなしが 1, 1, 1 だった。文章の質そのものを測らないことは evals/README.md に明記している。発火すべきでない依頼（負例）のケースはない。

## 数値の出どころ

- natural-japanese: リポジトリにコミットされたレポートの値。本書の作成時に再実行はしていない
- writing-style: 手元の `plugins/writing-style/evals/results/` の値。このディレクトリは `.gitignore` の対象

## 参照

[^nj]: coji/natural-japanese。仕事の日本語を読みやすく書く・直すための Agent Skill <https://github.com/coji/natural-japanese>
[^techtalk]: 株式会社TechTalk の会社概要と代表者の経歴 <https://www.techtalk.jp/>
[^shareboss]: シェアボスの溝口浩二氏のプロフィール。所属と役職の年表 <https://shareboss.net/p/boss/koji-mizoguchi/>
[^atmarkit]: ＠IT自分戦略研究所「溝口浩二――コードを愛する『動画中継職人』」（2008-10-07）。TechTalk.jp の立ち上げの経緯 <https://jibun.atmarkit.co.jp/lcom01/rensai/comrade07/comrade02.html>
[^readme]: natural-japanese の README。設計の考え方、参考資料、クレジット <https://github.com/coji/natural-japanese/blob/9a78a42/README.md>
[^lint]: `lint.py`。検出器の本体とジャンル別の閾値 <https://github.com/coji/natural-japanese/blob/9a78a42/skills/natural-japanese/scripts/lint.py>
[^diagnose]: 診断モードのスコアの算出式とバンド <https://github.com/coji/natural-japanese/blob/9a78a42/skills/natural-japanese/references/diagnose.md>
[^rubric]: 6軸推敲ルーブリックと合格基準 <https://github.com/coji/natural-japanese/blob/9a78a42/skills/natural-japanese/references/eval-rubric.md>
[^constitution]: 文体憲法12条。5条が素材不足時の扱い <https://github.com/coji/natural-japanese/blob/9a78a42/skills/natural-japanese/references/writing-constitution.md>
[^readability]: 読みやすさの検出器候補14件の検証レポート <https://github.com/coji/natural-japanese/blob/9a78a42/corpus/reports/readability-sweep.md>
[^fixtures]: fixture の回帰チェック。期待する検出件数を固定 <https://github.com/coji/natural-japanese/blob/9a78a42/dev/check-fixtures.sh>
[^corpus]: 校正用コーパスの目的、構成、ライセンス方針 <https://github.com/coji/natural-japanese/blob/9a78a42/corpus/README.md>
[^nn]: NN・係り受け系の検出器候補の実験レポート（2026-07-13） <https://github.com/coji/natural-japanese/blob/9a78a42/corpus/reports/nn-detector-sweep.md>
[^skilleval]: スキル評価ハーネスの使い方 <https://github.com/coji/natural-japanese/blob/9a78a42/corpus/experiments/skill-eval/README.md>
[^findings]: スキル適用の所見の集約レポート <https://github.com/coji/natural-japanese/blob/9a78a42/corpus/reports/skill-eval-findings.md>
[^results]: description のトリガー精度の改善記録 <https://github.com/coji/natural-japanese/blob/9a78a42/evals/RESULTS.md>
[^prereg]: 文長と読者評価の関係を調べる読者実験の事前登録 <https://github.com/coji/natural-japanese/blob/9a78a42/corpus/experiments/rhythm/reader-study/preregistration.md>
