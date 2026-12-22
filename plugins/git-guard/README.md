# git-guard

AI（Claude Code）が、git と GitHub の状態を変えるコマンドを直接呼ぶのを止めるプラグイン。スキルは持たず、PreToolUse hook だけで動く。止めたときは、[git-draft](../git-draft/skills/git-draft/SKILL.md) で下書きを用意し、実行を人に任せるよう AI に伝える。

導入すると、確認なしで拒否（deny）する。人がターミナルで流すコマンドには影響しない。

```text
/plugin install git-guard@takekazuomi-claude-plugins
```

git-draft に依存するので、一緒に導入される。

## 止めるもの

| 対象 | 止める操作 |
| --- | --- |
| git | `add`、`commit`、`push`、`fetch`、`pull`、`merge`、`rebase`、`reset`、`restore`、`checkout`、`switch`、`cherry-pick`、`revert`、`clean`、`rm`、`mv` など |
| git（操作による） | `branch` と `tag` の作成・変更・削除、`stash`、`worktree`、`remote`、`submodule`、`notes`、`reflog`、`bisect` の書き込み |
| gh | `pr`、`issue`、`release`、`repo`、`label`、`gist`、`workflow`、`run`、`project`、`secret`、`variable`、`cache`、`ssh-key`、`gpg-key` の、読み取り以外 |
| gh api | GET と HEAD 以外。GraphQL は、`mutation` を含むものと、中身をファイルから読むもの |

`git status`、`git log`、`gh pr view`、`gh repo clone` などの読み取りと、`git` の `--dry-run`、`--help` は止めない。

コマンドはシェルの字句として読む。`cd x && git push`、`git -C x commit`、`bash -c 'git push'`、`$(git push)` は止め、`grep "git push"` やヒアドキュメントに書いた文章は止めない。

## 止められないもの

うっかり実行するのを防ぐためのもので、意図して回避するのを防ぐ境界ではない。確実に防ぐには、GitHub の branch protection を併用する。

- スクリプトファイル、Makefile、別の言語のプログラムの中から呼ばれる `git` と `gh`
- 変数やエイリアスで組み立てたコマンド
- GitHub の MCP サーバ、`curl` での API 呼び出し、PowerShell ツール
- `git config` の変更と、`git clone`、`git init`

## 必要なもの

bash と awk。Linux の gawk、mawk、busybox で確かめている。macOS と Windows では確かめていない。`git` か `gh` の文字を含む入力を判定できなかったときは止める。bash が無くて hook 自体が起動しないときは止まらない。

## テスト

`mise run test:static` に含まれる。止める例と止めない例は、`tests/cases/` に1行1件で足す。
