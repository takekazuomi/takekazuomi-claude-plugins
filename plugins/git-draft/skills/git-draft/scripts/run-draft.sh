#!/usr/bin/env bash
# run-draft.sh — git-draft の下書きを、1件ずつレビューして実行する
#
# 使い方:
#   run-draft.sh <下書きのディレクトリ>            1件ずつ表示し、y と答えたものだけを実行する
#   run-draft.sh --dry-run <下書きのディレクトリ>  形式を確かめて全件を表示する（何も実行しない）
#
# 仕様:
#   - <番号>-<名前>.md を名前の順に処理する。形式は SKILL.md の「下書きの形式」を参照
#   - 済んだ段は <番号>-<名前>.done に結果（SHA か #番号）を残し、次からは飛ばす
#   - PR と Issue を作るか更新するかは、実行時の状態で決める
#   - Claude Code の中では --dry-run だけを受け付ける。実行は人が別のターミナルで行う
#
# 終了コード: 0 = 完了、1 = エラーか中止

set -euo pipefail

dry_run=0
dir=""

# parse_step が埋める値
op="" branch="" head="" base="" title="" number="" repo="" body=""
files=()
labels=()

die() {
    echo "Error: $*" >&2
    exit 1
}

usage() {
    echo "使い方: run-draft.sh [--dry-run] <下書きのディレクトリ>" >&2
    exit 1
}

# {{step:名前}} を、その段の結果に置き換える。結果は resolved に入れる
resolved=""
resolve_refs() {
    local text="$1" name value
    while [[ "${text}" =~ \{\{step:([A-Za-z0-9._-]+)\}\} ]]; do
        name="${BASH_REMATCH[1]}"
        [[ -f "${dir}/${name}.md" ]] || die "{{step:${name}}} の指す ${name}.md が無い"
        if [[ -f "${dir}/${name}.done" ]]; then
            value="$(<"${dir}/${name}.done")"
        elif [[ "${dry_run}" -eq 1 ]]; then
            value="<${name} の結果>"
        else
            die "${name} が済んでいないので、その結果を参照するこの段は実行できない"
        fi
        # ${text//…/…} は、bash の版によって置換後の文字列の引用符や & の扱いが違うため使わない
        text="${text%%"{{step:${name}}}"*}${value}${text#*"{{step:${name}}}"}"
    done
    resolved="${text}"
}

# 下書きを読み、冒頭の項目と本文に分ける
parse_step() {
    local file="$1" line key value state=0
    op="" branch="" head="" base="" title="" number="" repo="" body=""
    files=()
    labels=()

    while IFS= read -r line || [[ -n "${line}" ]]; do
        line="${line%$'\r'}"
        case "${state}" in
            0)
                [[ "${line}" == "---" ]] || die "${file}: 1行目が --- でない"
                state=1
                ;;
            1)
                if [[ "${line}" == "---" ]]; then
                    state=2
                    continue
                fi
                [[ -n "${line}" ]] || continue
                [[ "${line}" =~ ^([a-z]+):[[:space:]]*(.*)$ ]] || die "${file}: 読めない行: ${line}"
                key="${BASH_REMATCH[1]}"
                value="${BASH_REMATCH[2]}"
                [[ -n "${value}" ]] || die "${file}: ${key} が空"
                case "${key}" in
                    op) op="${value}" ;;
                    branch) branch="${value}" ;;
                    head) head="${value}" ;;
                    base) base="${value}" ;;
                    title) title="${value}" ;;
                    number) number="${value#\#}" ;;
                    repo) repo="${value}" ;;
                    file) files+=("${value}") ;;
                    label) labels+=("${value}") ;;
                    *) die "${file}: 知らない項目: ${key}" ;;
                esac
                ;;
            2)
                # 本文の前の空行は捨てる
                [[ -n "${body}" || -n "${line}" ]] && body+="${line}"$'\n'
                ;;
        esac
    done <"${file}"
    [[ "${state}" -eq 2 ]] || die "${file}: 冒頭の項目が --- で閉じていない"

    # 本文の後ろの空行を捨てる
    while [[ "${body}" == *$'\n' ]]; do body="${body%$'\n'}"; done

    resolve_refs "${head}" && head="${resolved}"
    resolve_refs "${title}" && title="${resolved}"
    resolve_refs "${body}" && body="${resolved}"

    case "${op}" in
        commit)
            [[ -n "${branch}" && -n "${head}" ]] || die "${file}: commit には branch と head が要る"
            [[ "${#files[@]}" -gt 0 ]] || die "${file}: commit には file が要る"
            [[ -n "${body}" ]] || die "${file}: コミットメッセージが無い"
            ;;
        push) [[ -n "${branch}" ]] || die "${file}: push には branch が要る" ;;
        pr)
            [[ -n "${branch}" && -n "${base}" && -n "${title}" ]] || die "${file}: pr には branch、base、title が要る"
            [[ -n "${body}" ]] || die "${file}: 本文が無い"
            ;;
        issue)
            [[ -n "${title}" ]] || die "${file}: issue には title が要る"
            [[ -z "${number}" || "${number}" =~ ^[0-9]+$ ]] || die "${file}: number が数字でない: ${number}"
            [[ -n "${body}" ]] || die "${file}: 本文が無い"
            ;;
        *) die "${file}: op は commit、push、pr、issue のどれか: ${op:-（無し）}" ;;
    esac
}

check_branch() {
    local current
    current="$(git rev-parse --abbrev-ref HEAD)"
    [[ "${current}" == "${branch}" ]] || die "ブランチが違う（下書き: ${branch}、今: ${current}）"
}

show_body() {
    printf -- '---------- 本文 ----------\n%s\n---------- ここまで ----------\n' "${body}"
}

# 今の内容と新しい内容の差分を表示する。同じなら 1 を返す
show_change() {
    local old_title="$1" old_body="$2"
    if [[ "${old_title}" == "${title}" && "${old_body}" == "${body}" ]]; then
        return 1
    fi
    [[ "${old_title}" == "${title}" ]] || printf 'タイトル: %s\n       → %s\n' "${old_title}" "${title}"
    diff -u --label 今の本文 --label 新しい本文 \
        <(printf '%s\n' "${old_body}") <(printf '%s\n' "${body}") || true
}

# y のとき 0、s のとき 1、e で編集したとき 2 を返す
ask() {
    local file="$1" answer editor
    while true; do
        read -r -p "実行するか [y=実行 e=下書きを編集 s=スキップ q=中止]: " answer </dev/tty || die "中止した"
        case "${answer}" in
            y | Y) return 0 ;;
            s | S) return 1 ;;
            e | E)
                read -r -a editor <<<"${EDITOR:-vi}"
                "${editor[@]}" "${file}" </dev/tty >/dev/tty || die "エディタが失敗した"
                return 2
                ;;
            q | Q) die "中止した（済んだ段はそのまま残る）" ;;
            *) echo "y / e / s / q のどれかを入力する" >&2 ;;
        esac
    done
}

# リモートのブランチの先端。無ければ空。fetch していなくても今の値が分かる
remote_head() {
    local out
    out="$(git ls-remote origin "refs/heads/${branch}")" || die "リモートを読めない"
    printf '%s' "${out%%[[:space:]]*}"
}

# 以下の plan_* は、内容を表示して action を決める。action が空なら実行するものが無い
action=""
result=""

plan_commit() {
    local current status rest
    check_branch
    if [[ "${dry_run}" -eq 0 ]]; then
        current="$(git rev-parse HEAD)"
        [[ "${current}" == "${head}"* ]] || die "下書きを作ったあとに HEAD が変わった（下書き: ${head}、今: ${current}）"
        git diff --cached --quiet || die "すでに stage されている変更がある。外してから実行する"
    fi
    status="$(git --literal-pathspecs status --short --untracked-files=all -- "${files[@]}")"
    [[ -n "${status}" ]] || die "コミットする変更が無い: ${files[*]}"
    rest="$(git status --short --untracked-files=all | grep -vxF -- "${status}" || true)"

    printf 'ブランチ: %s\n---------- 含める変更 ----------\n%s\n' "${branch}" "${status}"
    [[ -z "${rest}" ]] || printf -- '---------- 含めない変更 ----------\n%s\n' "${rest}"
    show_body
    action="commit"
}

run_commit() {
    if ! { git --literal-pathspecs add -A -- "${files[@]}" && git commit -q -F - <<<"${body}"; }; then
        # stage が空だったことは plan_commit で確かめてある
        git reset -q
        die "コミットに失敗した（stage は元に戻した）"
    fi
    result="$(git rev-parse HEAD)"
}

plan_push() {
    local remote current
    check_branch
    if [[ "${dry_run}" -eq 1 ]]; then
        printf 'push 先: origin %s\n' "${branch}"
        return
    fi
    remote="$(remote_head)"
    current="$(git rev-parse HEAD)"
    if [[ "${remote}" == "${current}" ]]; then
        echo "push 済み"
        result="${current}"
        return
    fi
    if [[ -n "${remote}" ]] && ! git merge-base --is-ancestor "${remote}" HEAD 2>/dev/null; then
        die "リモートの ${branch} に、手元に無いコミットがある（${remote}）。取り込んでから実行する"
    fi
    printf 'push 先: origin %s\n---------- push するコミット ----------\n' "${branch}"
    if [[ -n "${remote}" ]]; then
        git --no-pager log --oneline "${remote}..HEAD"
    else
        git --no-pager log --oneline HEAD --not --remotes=origin
    fi
    action="push"
}

run_push() {
    git push -q -u origin "refs/heads/${branch}:refs/heads/${branch}" || die "push に失敗した"
    result="$(git rev-parse HEAD)"
}

plan_pr() {
    local found old_title old_body
    check_branch
    printf 'PR: %s → %s\nタイトル: %s\n' "${branch}" "${base}" "${title}"
    if [[ "${dry_run}" -eq 1 ]]; then
        show_body
        return
    fi
    [[ "$(remote_head)" == "$(git rev-parse HEAD)" ]] || die "手元のコミットが push されていない"
    found="$(gh pr list --head "${branch}" --base "${base}" --state open --json number --jq '.[0].number // empty')" ||
        die "PR の一覧を取得できない"
    if [[ -z "${found}" ]]; then
        [[ "${#labels[@]}" -eq 0 ]] || printf 'ラベル: %s\n' "${labels[*]}"
        show_body
        action="pr-create"
        return
    fi
    number="${found}"
    old_title="$(gh pr view "${number}" --json title --jq .title)" || die "PR #${number} を読めない"
    old_body="$(gh pr view "${number}" --json body --jq .body | tr -d '\r')" || die "PR #${number} を読めない"
    echo "PR #${number} がすでにあるので、更新する"
    if show_change "${old_title}" "${old_body}"; then
        action="pr-edit"
    else
        echo "変更は無い"
        result="#${number}"
    fi
}

plan_issue() {
    local found old_title old_body
    local target=()
    [[ -z "${repo}" ]] || target=(-R "${repo}")
    printf 'Issue%s: %s\n' "${repo:+（${repo}）}" "${title}"
    [[ "${#labels[@]}" -eq 0 ]] || printf 'ラベル: %s\n' "${labels[*]}"
    if [[ "${dry_run}" -eq 1 ]]; then
        [[ -z "${number}" ]] || echo "#${number} を更新する"
        show_body
        return
    fi
    if [[ -n "${number}" ]]; then
        old_title="$(gh issue view "${number}" ${target[@]+"${target[@]}"} --json title --jq .title)" || die "Issue #${number} を読めない"
        old_body="$(gh issue view "${number}" ${target[@]+"${target[@]}"} --json body --jq .body | tr -d '\r')" || die "Issue #${number} を読めない"
        echo "Issue #${number} を更新する（ラベルは変えない）"
        if show_change "${old_title}" "${old_body}"; then
            action="issue-edit"
        else
            echo "変更は無い"
            result="${repo}#${number}"
        fi
        return
    fi
    found="$(DRAFT_TITLE="${title}" gh issue list ${target[@]+"${target[@]}"} --state open --limit 1000 --json number,title \
        --jq 'map(select(.title == env.DRAFT_TITLE)) | .[0].number // empty')" || die "Issue の一覧を取得できない"
    if [[ -n "${found}" ]]; then
        echo "同じタイトルの Issue #${found} がすでにあるので、作らない"
        result="${repo}#${found}"
        return
    fi
    show_body
    action="issue-create"
}

# gh の create が返す URL から #番号 を取る
number_from_url() {
    [[ "$1" =~ /([0-9]+)$ ]] || die "番号を読み取れない: $1"
    number="${BASH_REMATCH[1]}"
}

run_gh() {
    local url label
    local args=()
    [[ -z "${repo}" ]] || args+=(-R "${repo}")
    if [[ "${action}" == *-create ]]; then
        for label in ${labels[@]+"${labels[@]}"}; do args+=(--label "${label}"); done
    fi
    args+=(--title "${title}" --body-file -)
    case "${action}" in
        pr-create)
            url="$(gh pr create --base "${base}" --head "${branch}" "${args[@]}" <<<"${body}")" || die "PR の作成に失敗した"
            number_from_url "${url}"
            ;;
        pr-edit) url="$(gh pr edit "${number}" "${args[@]}" <<<"${body}")" || die "PR の更新に失敗した" ;;
        issue-create)
            url="$(gh issue create "${args[@]}" <<<"${body}")" || die "Issue の作成に失敗した"
            number_from_url "${url}"
            ;;
        issue-edit) url="$(gh issue edit "${number}" "${args[@]}" <<<"${body}")" || die "Issue の更新に失敗した" ;;
    esac
    result="${repo}#${number}"
    echo "${url}"
}

process_step() {
    local file="$1" name="$2" answer
    while true; do
        printf '\n========== %s ==========\n' "${name}"
        parse_step "${file}"
        action=""
        result=""
        "plan_${op}"
        [[ "${dry_run}" -eq 0 ]] || return 0
        [[ -n "${action}" ]] || break

        answer=0
        ask "${file}" || answer=$?
        case "${answer}" in
            0)
                case "${action}" in
                    commit) run_commit ;;
                    push) run_push ;;
                    *) run_gh ;;
                esac
                break
                ;;
            1) return 0 ;;
        esac
    done
    printf '%s\n' "${result}" >|"${dir}/${name}.done"
    echo "済み: ${result}"
}

main() {
    local file name top
    local steps=()

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --dry-run) dry_run=1 ;;
            -*) usage ;;
            *)
                [[ -z "${dir}" ]] || usage
                dir="$1"
                ;;
        esac
        shift
    done
    [[ -n "${dir}" ]] || usage
    [[ -d "${dir}" ]] || die "ディレクトリが無い: ${dir}"
    dir="$(cd "${dir}" && pwd)"

    if [[ "${dry_run}" -eq 0 ]]; then
        [[ -z "${CLAUDECODE:-}" ]] || die "Claude Code の中では実行しない。別のターミナルで実行する（確認は --dry-run）"
        (: </dev/tty) 2>/dev/null || die "端末が無いので、確認を尋ねられない"
        command -v gh >/dev/null || die "gh が無い"
    fi

    # どこから呼ばれても、下書きのある作業ツリーで動かす
    top="$(git -C "${dir}" rev-parse --show-toplevel)" || die "git の作業ツリーの中に無い: ${dir}"
    cd "${top}"

    for file in "${dir}"/[0-9]*.md; do
        [[ -f "${file}" ]] && steps+=("${file}")
    done
    [[ "${#steps[@]}" -gt 0 ]] || die "下書き（<番号>-<名前>.md）が無い: ${dir}"

    for file in "${steps[@]}"; do
        name="$(basename "${file}" .md)"
        if [[ -f "${dir}/${name}.done" ]]; then
            echo "${name}: 済み（$(<"${dir}/${name}.done")）"
            continue
        fi
        process_step "${file}" "${name}"
    done
}

main "$@"
