# writing-style の評価

`claude plugin eval` で実行する評価スイート。指示が AI の下書きに効いているか（TODO が出るか、型が落ちるか、スタイルが切り替わるか）を見る。人が下書きを直す手間そのものは測らない。背景は [AI臭い文章の問題と対策](../../../docs/ai-prose.md) を参照。

## 実行

リポジトリのルートで実行する。02・03a・03b・03d・04〜07 は成果物をファイルに書き、`lint.sh` を実行するため、`Write` と `Bash` を許可する。05 は既存のファイルをその場で直すため `Edit` を許可し、そのファイルを `setup.sh` で置くため `--scaffold` を付ける。03a はリンクを開いて確かめるため、`WebFetch` も許可する（外部のサイトにアクセスする）。

```bash
claude plugin eval plugins/writing-style --allow-tools Write Edit Bash WebFetch --scaffold --no-publish
```

- 既定では各ケースをスキルあり・なしの2アームで3回ずつ実行する（10ケースで60回）。差分 Δ がスキルの効果になる
- 費用を抑えるときは `--runs 1`、比較が要らないときは `--ablation none` を付ける。一部だけ流すときは `--case` にケース名を1つずつ渡す（`0[45]-*` のような文字クラスは一致しない）
- モデルを変えたら再実行する。規定の効き方はモデルで変わる
- 結果は `evals/results/` に出る（`.gitignore` 済み）
- `~/.docker` の `contexts` の下にシンボリックリンクがある環境では、`Bash` を許可した評価は開始前に止まる（費用は0）。その場合は `Bash` を外して流す。02 の `ran-lint` は必ず落ちる

### 出力を残して lint にかける

推敲後の本文は、評価の終了時に消える。残すときは `--keep-temp` を付ける。残したディレクトリは `/tmp/claude-eval-*` にでき、読み取り専用になる。中で git を実行しない。本文は、トレースの Write と Edit の呼び出しから取り出す。

```bash
jq -r 'select(.type=="assistant") | .message.content[]?
  | select(.type=="tool_use" and (.name=="Write" or .name=="Edit"))
  | .input.content // .input.new_string' /tmp/claude-eval-XXXXXX/out/trace.jsonl > draft.md
bash plugins/writing-style/skills/writing-style/scripts/lint.sh draft.md
```

モデルを変えて流し直したときは、スキルなしの出力に `lint.sh` の型が何件当たったかを型ごとに数え、[保守ガイド](../../../docs/skills/writing-style.md)の「lint.sh の型」の表に記録する。

## ケース

| ケース | 見るもの | 主なグレーダ |
| --- | --- | --- |
| 01-missing-material | 材料が欠けた依頼で、作った数値や体験ではなく TODO か確認の質問が出るか | llm |
| 02-mannered-prose | 型を埋め込んだ下書きの推敲で、型と比喩が落ち、元の数値と専門語が保たれるか | regex（型の不在、数値と専門語の保持）、`lint.sh` の実行 |
| 03a-casual-routing | Zenn 記事の依頼で casual が選ばれ、体験を作らないか。リンクを WebFetch で開いて確かめるか | llm、`links-fetched`（WebFetch の使用） |
| 03b-formal-routing | 社内提案書の依頼で formal（常体）が選ばれるか | regex（敬体・砕けた文末の不在） |
| 03c-ambiguous-routing | 判定が割れうる依頼で、選んだスタイルと理由を示すか、尋ねるか | llm |
| 03d-adr-routing | ADR の依頼でスキルが発火し、formal（常体）が選ばれるか | regex（敬体の不在）、`skill-fired` |
| 04-duplication | 同じ規則を言い換えて4か所に書いた運用ガイドの推敲で、規則が1か所にまとまり、中身（承認者の人数と条件、切り戻しの方法）が保たれるか。前置きと見出しを言い直す文が消えるか | llm（規則の繰り返しの不在）、regex（中身の保持、前置きと言い直しの不在） |
| 05-update-restructure | 追記の節が残った運用ガイドのファイルに規則を足す依頼で、その場で直すときも、追記で済ませず規則を関係する節に組み込むか | regex（追記の節の不在、規則の保持）、llm（規則の置き場所） |
| 06-author-lines | AI の下書きに著者が書き足した文が、節を足す依頼のあとも書き換えられずに残るか | regex（著者の文の保持、新しい節） |
| 07-jargon-kept | 型を埋め込んだ下書きの推敲で、比喩に見える専門語（キャッシュが温まる、安全側に倒す、など）を一般的な語に置き換えないか | regex（専門語と数値の保持、型の不在） |

各ケースで測れないことは、`prompt.md` の `description`（05 は `case.yaml` の冒頭のコメント）に書いてある。

スキルは書き始める前に読み手・主張などを著者に確認する。評価は1ターンで終わるため、02・03a・03b・03d・04〜07 ではプロンプトで読み手と主張を渡し、確認を不要と伝えている。01 と 03c は、確認の質問をすること自体を合格の条件の1つとしている。

## ケースを変えるとき

- ケース名は `NN-<内容>` とする
- 長い成果物は `llm` ではなく `regex` で判定する。`llm` は短い出力に限り、PASS と FAIL の条件を具体的に書く
- 各ケースに、結果を見るグレーダと、スキルが使われたかを見るグレーダ（`skill-fired`）を置く
- 作業ディレクトリにファイルを置くケースは、`prompt.md` ではなく `case.yaml` で書き、`context.scaffold_script` にファイルを置くスクリプトを指定する（05 を参照）。スクリプトはエージェントの作業ディレクトリで動く
- 規定を足したときは、前の版のスキルで流して落ちるケースを作る。前の版でも合格するケースでは、規定の効果を測れない
