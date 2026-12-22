#!/usr/bin/env bash
# run-draft-test.sh — run-draft.sh を、偽物の git と gh で最後まで通して確かめる
#
# 使い方:
#   bash plugins/git-draft/tests/run-draft-test.sh
#
# 仕様:
#   - 本物の git と gh は呼ばない。書き込みの操作は偽物が記録し、その記録を期待と比べる
#   - 確認の入力は、util-linux の script が作る擬似端末から渡す。無い環境（macOS など）では、入力の要る確認を飛ばす
#   - 成功時は何も出さない
#
# 終了コード: 0 = すべて期待どおり、1 = 期待と食い違う

set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
target="${here}/../skills/git-draft/scripts/run-draft.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT
failed=0
export FAKE=""

fail() {
    echo "FAIL ${case_name}: $*" >&2
    sed 's/^/    /' "${FAKE}/out" >&2
    failed=1
}

# 新しい状態を作る
setup() {
    case_name="$1"
    FAKE="${tmp}/${case_name}"
    mkdir -p "${FAKE}/d"
    echo "1111111111111111111111111111111111111111" >"${FAKE}/head"
    : >"${FAKE}/log"
    : >"${FAKE}/out"
}

draft() { cat >"${FAKE}/d/$1.md"; }

draft_commit() {
    printf '%s\n' --- 'op: commit' 'branch: work' 'head: 1111111' 'file: a.txt' --- '件名' '' '理由 & "引用"' | draft 01-commit
}
draft_push() { printf '%s\n' --- 'op: push' 'branch: work' --- | draft 02-push; }
draft_pr() {
    printf '%s\n' --- 'op: pr' 'branch: work' 'base: main' 'title: PR の題' --- '## 目的' '' '- 目的（{{step:01-commit}}）' | draft 03-pr
}

# 擬似端末の中でコマンドを流す。script は $SHELL を起動するので、利用者のシェルの設定が
# PATH を書き換えて本物の gh が呼ばれないよう、/bin/sh にしたうえで PATH を中で設定する
in_tty() {
    env -u CLAUDECODE -u ENV -u BASH_ENV SHELL=/bin/sh FAKE_PATH="${here}/fake:${PATH}" \
        script -qec "PATH=\"\${FAKE_PATH}\"; export PATH; $1" /dev/null
}

# 本物の git と gh を呼ばないことを、テストを始める前に確かめる
assert_fakes() {
    local cmd got
    for cmd in git gh; do
        got="$(in_tty "bash -c 'command -v ${cmd}'" </dev/null | tr -d '\r\n')"
        [[ "${got}" == *"${here}/fake/${cmd}"* ]] || {
            echo "Error: 偽物の ${cmd} が使われない（${got}）。テストを中止する" >&2
            exit 1
        }
    done
}

# 終了コードを確かめながら流す。残りの引数は1行ずつの入力
run() {
    local want="$1" got=0
    shift
    printf '%s\n' "$@" | in_tty "bash '${target}' '${FAKE}/d'" >"${FAKE}/out" 2>&1 || got=$?
    [[ "${got}" -eq "${want}" ]] || fail "終了コードが ${got}（期待は ${want}）"
}

dry() {
    local want="$1" got=0
    env PATH="${here}/fake:${PATH}" bash "${target}" --dry-run "${FAKE}/d" >"${FAKE}/out" 2>&1 || got=$?
    [[ "${got}" -eq "${want}" ]] || fail "終了コードが ${got}（期待は ${want}）"
}

logged() { grep -qF -- "$1" "${FAKE}/log" || fail "実行されていない: $1"; }
not_logged() { ! grep -qF -- "$1" "${FAKE}/log" || fail "実行された: $1"; }
shown() { grep -qF -- "$1" "${FAKE}/out" || fail "表示されていない: $1"; }

test_without_tty() {
    setup dry-run
    draft_commit; draft_push; draft_pr
    dry 0
    shown "PR の題"
    shown "<01-commit の結果>"
    shown "?? other.txt"
    [[ ! -s "${FAKE}/log" ]] || fail "書き込みの操作が実行された"

    setup bad-key
    printf '%s\n' --- 'op: push' 'brunch: work' --- | draft 01-push
    dry 1
    shown "知らない項目: brunch"

    setup bad-ref
    printf '%s\n' --- 'op: issue' 'title: t' --- '{{step:09-none}}' | draft 01-issue
    dry 1
    shown "09-none.md が無い"

    setup wrong-branch
    printf '%s\n' --- 'op: push' 'branch: main' --- | draft 01-push
    dry 1
    shown "ブランチが違う"

    setup inside-claude
    draft_push
    local got=0
    CLAUDECODE=1 PATH="${here}/fake:${PATH}" bash "${target}" "${FAKE}/d" >"${FAKE}/out" 2>&1 || got=$?
    [[ "${got}" -eq 1 ]] || fail "Claude Code の中で止まらない"
    shown "別のターミナルで実行する"
}

# 擬似端末の終了待ちに1回1秒ほどかかるので、ケースごとに並列で流す（状態はケースごとに別のディレクトリ）
test_with_tty() {
    local pid
    local pids=()

    (
        setup all
        draft_commit; draft_push; draft_pr
        run 0 y y y
        logged "git add -A -- a.txt"
        logged '理由 & "引用"'
        logged "git push -q -u origin refs/heads/work:refs/heads/work"
        logged "gh pr create --base main --head work --title PR の題"
        logged "- 目的（2222222222222222222222222222222222222222）"
        [[ "$(cat "${FAKE}/d/03-pr.done")" == "#7" ]] || fail "PR の番号が残っていない"
        # 流し直しても何も実行しない
        : >"${FAKE}/log"
        run 0
        [[ ! -s "${FAKE}/log" ]] || fail "済んだ段が実行された"
        exit "${failed}"
    ) &
    pids+=("$!")

    (
        setup pr-exists
        cat "${FAKE}/head" >"${FAKE}/remote"
        echo 5 >"${FAKE}/pr"
        printf '%s\n' --- 'op: pr' 'branch: work' 'base: main' 'title: 新しい題' --- '新しい本文' | draft 01-pr
        run 0 y
        shown "-古い本文"
        shown "+新しい本文"
        logged "gh pr edit 5 --title 新しい題"
        not_logged "pr create"
        exit "${failed}"
    ) &
    pids+=("$!")

    (
        setup not-pushed
        printf '%s\n' --- 'op: pr' 'branch: work' 'base: main' 'title: t' --- b | draft 01-pr
        run 1 y
        shown "push されていない"
        exit "${failed}"
    ) &
    pids+=("$!")

    (
        setup head-moved
        draft_commit
        echo "3333333333333333333333333333333333333333" >"${FAKE}/head"
        run 1 y
        shown "HEAD が変わった"
        not_logged "git add"
        exit "${failed}"
    ) &
    pids+=("$!")

    (
        setup staged
        draft_commit
        touch "${FAKE}/staged"
        run 1 y
        shown "すでに stage されている"
        exit "${failed}"
    ) &
    pids+=("$!")

    (
        setup commit-fails
        draft_commit
        touch "${FAKE}/commit-fails"
        run 1 y
        logged "git reset"
        [[ ! -f "${FAKE}/d/01-commit.done" ]] || fail "失敗した段が済みになった"
        exit "${failed}"
    ) &
    pids+=("$!")

    (
        setup diverged
        draft_push
        echo "4444444444444444444444444444444444444444" >"${FAKE}/remote"
        touch "${FAKE}/diverged"
        run 1 y
        shown "手元に無いコミットがある"
        not_logged "git push"
        exit "${failed}"
    ) &
    pids+=("$!")

    (
        setup issues
        printf '%s\n' --- 'op: issue' 'title: 親' 'label: enhancement' --- '親の本文' | draft 01-parent
        printf '%s\n' --- 'op: issue' 'title: 子' --- '親は {{step:01-parent}}' | draft 02-child
        run 0 y y
        logged "gh issue create --label enhancement --title 親"
        logged "親は #7"
        exit "${failed}"
    ) &
    pids+=("$!")

    (
        setup skip-parent
        printf '%s\n' --- 'op: issue' 'title: 親' --- '親の本文' | draft 01-parent
        printf '%s\n' --- 'op: issue' 'title: 子' --- '親は {{step:01-parent}}' | draft 02-child
        run 1 s
        shown "01-parent が済んでいない"
        not_logged "issue create"
        exit "${failed}"
    ) &
    pids+=("$!")

    (
        setup same-title
        printf '%s\n' --- 'op: issue' 'title: 親' --- '本文' | draft 01-parent
        echo 9 >"${FAKE}/issue"
        run 0
        not_logged "issue create"
        [[ "$(cat "${FAKE}/d/01-parent.done")" == "#9" ]] || fail "既存の番号が残っていない"
        exit "${failed}"
    ) &
    pids+=("$!")

    (
        setup issue-edit
        printf '%s\n' --- 'op: issue' 'number: 21' 'repo: o/r' 'title: 古いタイトル' --- '新しい本文' | draft 01-issue
        run 0 y
        logged "gh issue edit 21 -R o/r --title 古いタイトル"
        [[ "$(cat "${FAKE}/d/01-issue.done")" == "o/r#21" ]] || fail "番号が残っていない"
        exit "${failed}"
    ) &
    pids+=("$!")

    (
        setup quit
        draft_commit; draft_push
        run 1 q
        [[ ! -s "${FAKE}/log" ]] || fail "中止したのに実行された"
        exit "${failed}"
    ) &
    pids+=("$!")

    (
        setup edit
        printf '%s\n' --- 'op: issue' 'title: t' --- '直す前' | draft 01-issue
        # shellcheck disable=SC2016 # $1 はエディタの偽物の中で展開する
        printf '#!/bin/sh\nprintf "%%s\\n" --- "op: issue" "title: t" --- "直した後" >"$1"\n' >"${FAKE}/editor"
        chmod +x "${FAKE}/editor"
        EDITOR="${FAKE}/editor" run 0 e y
        logged "直した後"
        not_logged "直す前"
        exit "${failed}"
    ) &
    pids+=("$!")

    for pid in "${pids[@]}"; do
        wait "${pid}" || failed=1
    done
}

main() {
    test_without_tty
    if script --version 2>/dev/null | grep -q util-linux; then
        assert_fakes
        test_with_tty
    else
        echo "util-linux の script が無いので、入力の要る確認を飛ばした" >&2
    fi
    exit "${failed}"
}

main "$@"
