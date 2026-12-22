#!/usr/bin/env bash
# lint-test.sh — lint.sh の検出件数を fixture で確かめる
#
# 使い方:
#   bash plugins/writing-style/tests/lint-test.sh
#
# 仕様:
#   - lint/hits.txt の検出件数を、ラベルごとに lint/expected.tsv と比べる
#   - 期待にないラベルの検出も失敗にする（合計件数で比べる）
#   - lint/no-hits.txt は ERROR・WARN が0件であることを確かめる
#   - 成功時は何も出さない
#
# 終了コード:
#   0 = すべて期待どおり
#   1 = 期待と食い違う
#   2 = 前提のファイルが無い

set -euo pipefail

die() {
    echo "Error: $*" >&2
    exit 2
}

main() {
    local dir lint out label want got total=0 failed=0

    dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    lint="${dir}/../skills/writing-style/scripts/lint.sh"
    [[ -f "${lint}" ]] || die "lint.sh が見つからない: ${lint}"
    [[ -f "${dir}/lint/expected.tsv" ]] || die "expected.tsv が見つからない"

    out="$(bash "${lint}" "${dir}/lint/hits.txt" || true)"
    while IFS=$'\t' read -r label want; do
        [[ -z "${label}" || "${label}" == \#* ]] && continue
        got="$(grep -cF "] ${label} |" <<< "${out}" || true)"
        total=$((total + want))
        if [[ "${got}" != "${want}" ]]; then
            echo "hits.txt: ${label} が ${got} 件（期待は ${want} 件）" >&2
            failed=1
        fi
    done < "${dir}/lint/expected.tsv"

    got="$(grep -cE '\[(ERROR|WARN)\]' <<< "${out}" || true)"
    if [[ "${got}" != "${total}" ]]; then
        echo "hits.txt: 検出の合計が ${got} 件（期待は ${total} 件）" >&2
        failed=1
    fi
    if [[ "${failed}" -ne 0 ]]; then
        grep -E '\[(ERROR|WARN)\]' <<< "${out}" >&2 || true
    fi

    out="$(bash "${lint}" "${dir}/lint/no-hits.txt" || true)"
    if grep -qE '\[(ERROR|WARN)\]' <<< "${out}"; then
        echo "no-hits.txt: 検出してはいけない箇所を検出した" >&2
        grep -E '\[(ERROR|WARN)\]' <<< "${out}" >&2
        failed=1
    fi

    return "${failed}"
}

main "$@"
