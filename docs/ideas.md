# 今後のアイディア（順不同）

> ステータス: アイディア出しのみ。詳細検討は未着手。

## 1. PR review スキルの分割

- PR review を利用技術ごとに分割するか、レビュー内で仕分けるかを検討
  - Go 部分
  - SQL 部分
  - grpc 部分
  - ドキュメント部分
- それぞれに要件を付与

## 2. Skill 作成スキル

- スキルを新規作成するためのスキルを作る

## 3. コミット・PR 作成の許可制と writing style 連携

- コミット作成・PR 作成は禁止とし、許可を求める方式にする
- それぞれのコメント（コミットメッセージ・PR 本文）は writing style spec に従って `./tmp/` に作成する
- この仕組みをスキルで実現するのが良いか、別の手段（hook 等）が良いかを検討する
- → 検討メモ: [commit-pr-approval-design.md](./commit-pr-approval-design.md)

## 4. writing-style の型の項目に、著者の材料が必要な旨の印を付ける

> ステータス: 実装済み（2026-12-03）。印は「【要: 著者の材料】」。経緯は [writing-style スキル 保守ガイド](./skills/writing-style.md) の「読みやすさの改善（2026-12-03）」

- 事象: casual の記事構成パターン（`styles/casual.md`「導入部」）の「きっかけ・動機」を埋めるため、AI が著者の示していない動機を作って書いた（[natural-japanese-comparison.md](./natural-japanese-comparison.md) の初稿、2026-09-24）
- 規定は既にある（`styles/common.md` の「書き始める前に決めること」と共通チェックリスト、`styles/casual.md` の「著者の感情・評価を削らない」）。型の近くに無いため、型の項目が一般則より優先された
- 方針: 規定の本文は common に1回だけ書き、著者の材料が必要な型の項目に印を付ける。印の意味は common で定義する
- 仮の表記は `※著者`。意味が伝わりにくいため、表記は別途検討
- `styles/formal.md` の骨子表の前にある「事実が確認できないものは書かない」は、同じ役割を型全体に対して果たしている
- 効果の確認: `evals/03a-casual-routing` の `no-invented-experience` に、導入のきっかけ・動機を作っていないかを加え、スキルあり・なしで比べる
