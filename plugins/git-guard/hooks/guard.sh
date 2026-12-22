#!/usr/bin/env bash
# guard.sh — AI が git と GitHub の状態を変えるコマンドを直接呼ぶのを止める（PreToolUse hook）
#
# 標準入力: hook の JSON（tool_input.command を見る）
# 標準出力: 止めるときだけ、permissionDecision が deny の JSON
#
# 仕様:
#   - 判定は guard.awk がする。利用者の環境に jq などを求めないため、awk だけを使う
#   - git と gh の文字を含むのに判定できなかったときは、止める側に倒す

set -euo pipefail

input="$(cat)"
case "${input}" in
    *git* | *gh*) ;;
    *) exit 0 ;;
esac

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# LC_ALL=C: 1バイトずつ読む。日本語を含む長いコマンドでも遅くならない
if ! printf '%s\n' "${input}" | LC_ALL=C awk -f "${here}/guard.awk"; then
    echo "git-guard: コマンドを判定できなかったので止めた" >&2
    exit 2
fi
