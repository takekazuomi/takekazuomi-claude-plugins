---
name: pr-workflow
description: worktree作成からPR作成まで一貫して進めるワークフロー。ブランチ作成、実装、lint/test、コミットとPRの下書きを段階的に実施。機能追加やバグ修正でPRを作成する際に使用。
---

# pr-workflow

worktree作成からPR作成まで一貫して進めるワークフロー。

コミット、push、PR 作成は git-draft スキルに従う。AI は下書きを用意して止まり、ユーザーが別のターミナルで実行する。worktree の作成と削除も、コマンドを示してユーザーに任せる。

git-draft が使えなければ、`/plugin install git-draft@takekazuomi-claude-plugins` を案内して止まる。AI がコミットや PR 作成を代わりに実行しない。

## いつ使うか

- 新機能の追加時（feature/ブランチ）
- バグ修正時（fix/ブランチ）
- リファクタリング時（refactor/ブランチ）

**注意**: 単純な1コミット修正では使用せず、直接mainブランチで作業可能。

## 使用方法

```
/pr-workflow [ブランチタイプ/ブランチ名] [説明]
```

例:
- `/pr-workflow feature/add-login ログイン機能の追加`
- `/pr-workflow fix/null-pointer`
- `/pr-workflow` （対話的に入力）

## ワークフロー

### Phase 1: 初期化

1. リポジトリ情報の取得
   - `git remote get-url origin` からユーザー/リポジトリを取得
   - ghq構造（github.com/ユーザー/リポジトリ）を想定

2. ブランチ名の決定
   - 引数で指定された場合はそれを使用
   - 未指定の場合はユーザーに確認

### Phase 2: worktree作成

次のコマンドを、値を埋めてユーザーに示し、実行を待つ。

```bash
git worktree add -b <ブランチ名> ~/wt/github.com/<ユーザー>/<リポジトリ>/<ブランチタイプ>/<ブランチ名> main
```

worktreeパス: `~/wt/github.com/<ユーザー>/<リポジトリ>/<ブランチタイプ>/<ブランチ名>`

実行したと言われたら、`git worktree list` で作成を確かめてから次へ進む。

### Phase 3: 実装作業

- ファイル編集は絶対パスを使用
- コマンド実行は `cd <worktreeパス> && <コマンド>` 形式
- Plan modeで計画・実装を進める

### Phase 4: 検査

```bash
cd <worktreeパス> && command make lint && command make test
```

Makefile が無ければ、プロジェクトの lint と test の手順に従う。失敗したら、修正して Phase 3 に戻るか、そのまま続けるかをユーザーに確認する。

### Phase 5: 下書き

git-draft の手順で、worktree の `tmp/git-draft/<話題>/` に下書きを用意し、実行のコマンドを示して止まる。話題には、ブランチ名を使う。

- **PR まで一度に出す場合**: コミット（目的ごとに1件）、push、PR の順に並べる
- **途中でコミットだけする場合**: コミットの下書きだけを用意する。実行されたのを確かめて Phase 3 に戻る。次の下書きは、`<ブランチ名>-2` のように別の話題に分ける

メッセージと本文の書き方、`tmp/` が gitignore されていることの確認は、git-draft に従う。

### Phase 6: 確認と案内

ユーザーが実行したと言ったら、次を行う。

1. git-draft の手順で、コミット、push、PR の結果を読み直す
2. PR の URL を示す
3. マージ後に使う、worktree の削除コマンドを示す

   ```bash
   git worktree remove ~/wt/github.com/<ユーザー>/<リポジトリ>/<ブランチタイプ>/<ブランチ名>
   ```

## ユーザーに渡すところ

| タイミング | 内容 |
|-----------|---------|
| 初期化時 | ブランチ名の確認（引数未指定時） |
| 初期化後 | worktree の作成 |
| 検査の失敗時 | 修正するか、続けるかの判断 |
| 下書きの用意後 | 下書きのレビューと、`run-draft.sh` の実行 |
| PR のレビュー後 | マージと、worktree の削除 |

## 注意事項

- `command make` を使用（Makefileのalias問題回避）
