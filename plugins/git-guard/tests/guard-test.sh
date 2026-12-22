#!/usr/bin/env bash
# guard-test.sh — guard.sh が、止めるコマンドを止め、止めないコマンドを通すことを確かめる
#
# 使い方:
#   bash plugins/git-guard/tests/guard-test.sh
#
# 仕様:
#   - コマンドは JSON にして渡すだけで、実行しない
#   - cases/deny.txt と cases/allow.txt は1行に1件。cases/{deny,allow}/ は、複数行のコマンドを1ファイルに1件
#   - 手元にある awk（gawk、mawk、busybox）のすべてで確かめる
#   - 成功時は何も出さない
#
# 終了コード: 0 = すべて期待どおり、1 = 期待と食い違う

set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
guard="${here}/../hooks/guard.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT

# $1 = 期待（deny か allow）、$2 = コマンド
check() {
    local out got=allow
    out="$(jq -n --arg c "$2" '{session_id: "git push", tool_name: "Bash", tool_input: {description: "\"command\": git push", command: $c}}' |
        PATH="${bin}:${PATH}" "${guard}")" || got="異常終了"
    if [[ -n "${out}" ]]; then
        got="$(jq -r '.hookSpecificOutput.permissionDecision' <<<"${out}")" || got="JSON でない出力"
    fi
    [[ "${got}" == "$1" ]] || echo "FAIL ${name}: 期待 $1、結果 ${got}: $2" >>"${tmp}/failed"
}

run_all() {
    local want line file
    for want in deny allow; do
        while IFS= read -r line; do
            [[ -z "${line}" || "${line}" == \#* ]] || check "${want}" "${line}"
        done <"${here}/cases/${want}.txt"
        for file in "${here}/cases/${want}"/*; do
            check "${want}" "$(cat "${file}")"
        done
    done
    # コマンドを取り出せない入力は止める
    if echo '{"tool_name": "Bash", "x": "git"' | PATH="${bin}:${PATH}" "${guard}" >/dev/null 2>&1; then
        echo "FAIL ${name}: 壊れた入力を通した" >>"${tmp}/failed"
    fi
}

: >"${tmp}/failed"
for name in gawk mawk busybox awk; do
    path="$(command -v "${name}")" || continue
    bin="${tmp}/${name}"
    mkdir -p "${bin}"
    ln -s "${path}" "${bin}/awk"
    run_all &
done
wait

if [[ -s "${tmp}/failed" ]]; then
    cat "${tmp}/failed" >&2
    exit 1
fi
