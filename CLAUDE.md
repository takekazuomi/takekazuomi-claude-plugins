# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## リポジトリ概要

Claude Code用のスキル集。プロジェクトに導入しチームで共有して使う。リポジトリ自体が marketplace 構造を持ち、各スキルを独立した plugin として配布（`/plugin install <skill>@takekazuomi-claude-plugins`、チーム共有は `--scope project`）。あわせて開発用に `~/.claude/skills/` へのシンボリックリンク（`mise run install`）も併用可能。

## 構造

ディレクトリ構成は [README.md](./README.md#構造) を参照。

## スキルの追加方法

1. `plugins/<スキル名>/skills/<スキル名>/SKILL.md` を作成
2. frontmatterに `name` と `description` を記述
3. `plugins/<スキル名>/.claude-plugin/plugin.json` を作成（`name`・`description`・`version`）
4. `.claude-plugin/marketplace.json` の `plugins` 配列にエントリ追加（`name`・`source`・`description`）
5. README.mdのスキル一覧テーブルと構造ツリーに追加
6. `mise.toml` の `SKILLS` にスキル名を追加
7. 検証: `mise run test:static`（`claude plugin validate --strict`・1〜6 の登録の整合・shellcheck）、`mise run install` でインストール確認

hook だけのプラグイン（スキルを持たないもの。例: `git-guard`）は、1・2・6 の代わりに `hooks/hooks.json` と、プラグインの `README.md` を置く。README.md のスキル一覧からは、その `README.md` へリンクする。

## スキル命名規則

- 形式: kebab-case（小文字+ハイフン）
- パターン: 名詞形式（`noun-noun`）
- 例: `bash-script-template`, `go-project-scaffold`, `mysql-container-setup`

## SKILL.mdフォーマット

```markdown
---
name: スキル名
description: スキルの説明
---

# スキル名

[詳細な手順]
```
