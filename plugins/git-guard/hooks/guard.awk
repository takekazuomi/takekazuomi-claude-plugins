# guard.awk — hook の JSON からコマンドを取り出し、git と GitHub の状態を変えるものがあれば deny を出力する
#
# コマンドはシェルの字句として読む。引用符、コメント、ヒアドキュメントの中の文字は対象にせず、
# $(...)、`...`、bash -c、eval の中は対象にする。
# 終了コード: 0 = 判定できた、3 = コマンドを取り出せない

{ raw = raw $0 "\n" }

END {
    CN = 0    # C[1..CN]: 読む対象の文字。bash -c などの中身は、後ろに足して読む
    DEPTH = 0
    HIT = ""
    for (k = 1; k < 128; k++) CHR[k] = sprintf("%c", k)
    if (!load_command()) exit 3
    scan(1, CN, "")
    if (HIT != "") deny(HIT)
}

function deny(what) {
    gsub(/[^A-Za-z0-9 _-]/, "", what)
    printf "{\"hookSpecificOutput\":{\"hookEventName\":\"PreToolUse\",\"permissionDecision\":\"deny\",\"permissionDecisionReason\":\""
    printf "git-guard: `%s` は git か GitHub の状態を変えるので止めた。", what
    printf "コミット、push、PR、Issue は、git-draft スキルで下書きを用意し、実行は人に任せる。"
    printf "それ以外の操作は、コマンドを示して人に任せる。"
    printf "別の書き方やスクリプトで同じ操作を試さない。\"}}\n"
}

# ---- JSON ----

# raw の i 文字目の " から文字列を読む。to_c なら C へ、そうでなければ JV へ入れ、閉じる " の次の位置を返す
function json_string(i, to_c,    c, code) {
    JV = ""
    for (i++; i <= RAWLEN; i++) {
        c = substr(raw, i, 1)
        if (c == "\"") return i + 1
        if (c == "\\") {
            c = substr(raw, ++i, 1)
            if (c == "n") c = "\n"
            else if (c == "t") c = "\t"
            else if (c == "r") c = "\r"
            else if (c == "b" || c == "f") c = " "
            else if (c == "u") {
                code = hex4(substr(raw, i + 1, 4))
                i += 4
                c = (code in CHR) ? CHR[code] : "?"
            }
        }
        if (to_c) C[++CN] = c
        else JV = JV c
    }
    return i
}

function hex4(s,    k, v) {
    v = 0
    s = tolower(s)
    for (k = 1; k <= 4; k++) v = v * 16 + index("0123456789abcdef", substr(s, k, 1)) - 1
    return v
}

# tool_input.command を C へ取り出す
function load_command(    i, c, d, type, key, want_key) {
    RAWLEN = length(raw)
    d = 0
    i = 1
    while (i <= RAWLEN) {
        c = substr(raw, i, 1)
        if (c == "\"") {
            if (want_key) {
                i = json_string(i, 0)
                key[d] = JV
                want_key = 0
            } else if (d == 2 && key[1] == "tool_input" && key[2] == "command") {
                json_string(i, 1)
                return 1
            } else i = json_string(i, 0)
            continue
        }
        if (c == "{" || c == "[") {
            type[++d] = c
            key[d] = ""
            want_key = (c == "{")
        } else if (c == "}" || c == "]") {
            d--
            want_key = 0
        } else if (c == ",") want_key = (type[d] == "{")
        i++
    }
    return 0
}

# ---- シェルの字句 ----

# C[i..end] を読み、コマンドごとに check する。term（")" か "`"）で閉じたら、その位置を返す
function scan(i, end, term,    c, d, n, w, inw, W, skip, hn, HD, HT, HX, k, from, line, q) {
    n = 0; w = ""; inw = 0; skip = 0; hn = 0
    for (; i <= end; i++) {
        if (HIT != "") return end
        c = C[i]
        d = (i < end) ? C[i + 1] : ""

        if (term != "" && c == term) break

        if (c == "\\") {
            i++
            if (d != "\n") { w = w d; inw = 1 }
        } else if (c == "'") {
            for (i++; i <= end && C[i] != "'"; i++) w = w C[i]
            inw = 1
        } else if (c == "$" && d == "'") {
            for (i += 2; i <= end && C[i] != "'"; i++) {
                if (C[i] == "\\") i++
                w = w C[i]
            }
            inw = 1
        } else if (c == "\"") {
            for (i++; i <= end && C[i] != "\""; i++) {
                if (C[i] == "\\") {
                    i++
                    if (C[i] != "\n") w = w C[i]
                } else if (C[i] == "$" && i < end && C[i + 1] == "(") {
                    i = substitution(i + 1, end)
                    w = w "$"
                } else if (C[i] == "`") {
                    i = scan(i + 1, end, "`")
                    w = w "$"
                } else w = w C[i]
            }
            inw = 1
        } else if (c == "`") {
            i = scan(i + 1, end, "`")
            w = w "$"; inw = 1
        } else if ((c == "$" || c == "<" || c == ">") && d == "(") {
            i = substitution(i + 1, end)
            w = w "$"; inw = 1
        } else if (c == "$" && d == "{") {
            i = skip_pair(i + 1, end, "{", "}")
            w = w "$"; inw = 1
        } else if (c == "#" && !inw) {
            while (i < end && C[i + 1] != "\n") i++
        } else if (c == "(") {
            if (d == "(" && !inw && n == 0) i = skip_pair(i, end, "(", ")")
            else if (inw && w ~ /=$/) {    # 配列の代入
                i = skip_pair(i, end, "(", ")")
                w = w "$"
            } else {
                if (inw) { W[++n] = w; w = ""; inw = 0 }
                check(W, n); n = 0
                i = scan(i + 1, end, ")")
            }
        } else if (c == "<" && d == "<" && C[i + 2] != "<") {    # ヒアドキュメント
            if (inw && w !~ /^[0-9]+$/) W[++n] = w
            w = ""; inw = 0
            i += 2
            HT[++hn] = 0
            if (C[i] == "-") { HT[hn] = 1; i++ }
            while (i <= end && (C[i] == " " || C[i] == "\t")) i++
            HD[hn] = ""
            for (; i <= end && C[i] !~ /[ \t\n;|&<>()]/; i++) {
                if (C[i] == "'" || C[i] == "\"") {
                    q = C[i]
                    for (i++; i <= end && C[i] != q; i++) HD[hn] = HD[hn] C[i]
                } else if (C[i] != "\\") HD[hn] = HD[hn] C[i]
            }
            i--
            HX[hn] = (n > 0 && is_shell(base(W[1])))
        } else if (c == "<" || c == ">" || (c == "&" && d == ">")) {    # リダイレクト。次の語は宛先
            if (inw && w !~ /^[0-9]+$/) W[++n] = w
            w = ""; inw = 0
            while (i < end && C[i + 1] ~ /[<>&|]/) i++
            skip = 1
        } else if (c ~ /[ \t\r\n;|&)]/) {
            if (inw) {
                if (skip) skip = 0
                else W[++n] = w
                w = ""; inw = 0
            }
            if (c ~ /[\n;|&]/) {
                check(W, n); n = 0; skip = 0
            } else if (c == ")") n = 0    # case の分岐の見出し
            if (c == "\n" && hn > 0) {
                for (k = 1; k <= hn; k++) {
                    from = i + 1
                    while (i < end) {
                        q = i
                        line = ""
                        while (i < end && C[i + 1] != "\n") {
                            i++
                            if (!(HT[k] && line == "" && C[i] == "\t")) line = line C[i]
                        }
                        i++
                        if (line == HD[k]) break
                    }
                    if (HX[k]) scan(from, q, "")
                    if (i > end) break
                }
                hn = 0
            }
        } else {
            w = w c; inw = 1
        }
    }
    if (inw && !skip) W[++n] = w
    check(W, n)
    return i
}

# C[i] の ( から始まるコマンド置換を読み、閉じる ) の位置を返す。算術式 $((...)) は読み飛ばす
function substitution(i, end) {
    if (C[i + 1] == "(") return skip_pair(i, end, "(", ")")
    return scan(i + 1, end, ")")
}

function skip_pair(i, end, open, close_,    level) {
    level = 0
    for (; i <= end; i++) {
        if (C[i] == "\\") i++
        else if (C[i] == open) level++
        else if (C[i] == close_ && --level == 0) break
    }
    return i
}

# 文字列をコマンドとして読む（bash -c、eval）
function scan_text(s,    from, k, len) {
    if (DEPTH >= 10) return
    DEPTH++
    from = CN + 1
    len = length(s)
    for (k = 1; k <= len; k++) C[++CN] = substr(s, k, 1)
    scan(from, CN, "")
    DEPTH--
}

# ---- 判定 ----

function has(list, word) { return index(" " list " ", " " word " ") > 0 }

function base(word) {
    sub(/^.*\//, "", word)
    sub(/\.exe$/, "", word)
    return word
}

function is_shell(name) { return has("bash sh zsh dash ksh", name) }

function check(W, n,    p, b, q, s) {
    if (HIT != "") return
    p = 1
    while (p <= n) {
        if (has("if then elif else while until do ! {", W[p]) || W[p] ~ /^[A-Za-z_][A-Za-z0-9_]*[+]?=/) {
            p++
            continue
        }
        b = base(W[p])
        if (b == "git") { check_git(W, n, p + 1); return }
        if (b == "gh") { check_gh(W, n, p + 1); return }
        if (is_shell(b)) {
            for (q = p + 1; q <= n; q++) {
                if (W[q] ~ /^-[A-Za-z]*c[A-Za-z]*$/) { scan_text(W[q + 1]); return }
                if (W[q] ~ /^[-+][A-Za-z]*[oO]$/) q++
                else if (W[q] !~ /^[-+]/) return
            }
            return
        }
        if (b == "eval") {
            s = ""
            for (q = p + 1; q <= n; q++) s = s W[q] " "
            scan_text(s)
            return
        }
        # 別のコマンドを起動するもの。引数の中の最初の git・gh・シェルを、起動されるコマンドとみなす
        if (!has("command builtin exec env nohup nice time timeout sudo xargs", b)) return
        if (b == "command" && W[p + 1] ~ /^-[vV]$/) return
        for (q = p + 1; q <= n; q++) {
            b = base(W[q])
            if (b == "git" || b == "gh" || b == "eval" || is_shell(b)) break
        }
        p = q
    }
}

# W[p..n] に word がそのままあるか
function arg(W, n, p, word) {
    for (; p <= n; p++) if (W[p] == word) return 1
    return 0
}

function check_git(W, n, p,    cmd, sub_) {
    while (p <= n && W[p] ~ /^-/) p += has("-C -c --git-dir --work-tree --namespace --super-prefix --config-env", W[p]) ? 2 : 1
    if (p > n) return
    cmd = W[p++]
    if (arg(W, n, p, "--help") || arg(W, n, p, "--dry-run")) return

    if (has("add am checkout cherry-pick clean commit fetch filter-branch merge mv pull push rebase reset restore revert rm stage switch update-index update-ref", cmd)) {
        HIT = "git " cmd
        return
    }
    sub_ = (p <= n) ? W[p] : ""
    if (cmd == "branch" || cmd == "tag") {
        if (ref_writes(W, n, p, cmd)) HIT = "git " cmd
    } else if (cmd == "stash") {
        if (!has("list show", sub_) || sub_ == "") HIT = "git stash"
    } else if (cmd == "worktree") {
        if (sub_ != "" && sub_ != "list") HIT = "git worktree " sub_
    } else if (cmd == "remote") {
        if (has("add remove rm rename set-url set-head set-branches prune update", sub_) && sub_ != "") HIT = "git remote " sub_
    } else if (cmd == "submodule") {
        if (has("add init deinit update set-branch set-url sync absorbgitdirs", sub_) && sub_ != "") HIT = "git submodule " sub_
    } else if (cmd == "notes") {
        if (sub_ !~ /^-/ && sub_ != "" && !has("list show", sub_)) HIT = "git notes " sub_
    } else if (cmd == "reflog") {
        if (has("expire delete", sub_) && sub_ != "") HIT = "git reflog " sub_
    } else if (cmd == "bisect") {
        if (sub_ != "" && !has("log view visualize terms", sub_)) HIT = "git bisect " sub_
    }
}

# git branch と git tag が書き込みか。書き込みのオプションがあるか、一覧のオプションが無いのに名前があれば書き込み
function ref_writes(W, n, p, cmd,    list, name) {
    list = name = 0
    for (; p <= n; p++) {
        if (W[p] ~ /^--(list|contains|no-contains|merged|no-merged|points-at|verify)(=|$)/) list = 1
        else if (W[p] == "--sort" || W[p] == "--format") p++
        else if (W[p] ~ /^--(delete|move|copy|force|set-upstream-to|unset-upstream|edit-description|track|annotate|sign|local-user|message|file)(=|$)/) return 1
        else if (W[p] ~ /^--/) continue
        else if (cmd == "branch" && W[p] ~ /^-[a-zA-Z]*[dDmMcCfut]/) return 1
        else if (cmd == "tag" && W[p] ~ /^-[asdfmFu]/) return 1
        else if (cmd == "branch" && W[p] ~ /^-[a-zA-Z]*[lar]/) list = 1
        else if (cmd == "tag" && W[p] ~ /^-[lnv]/) list = 1
        else if (W[p] !~ /^-/) name = 1
    }
    return name && !list
}

function check_gh(W, n, p,    group, verb, reads) {
    while (p <= n && W[p] ~ /^-/) p += has("-R --repo", W[p]) ? 2 : 1
    if (p > n) return
    group = W[p++]
    if (arg(W, n, p, "--help")) return
    if (group == "api") { check_gh_api(W, n, p); return }

    # 読み取りだけを並べ、残りは止める。gh に操作が増えても、書き込みを見落とさない
    if (group == "pr") reads = "list ls view diff checks status"
    else if (group == "issue") reads = "list ls view status"
    else if (group == "release") reads = "list ls view download verify verify-asset"
    else if (group == "repo") reads = "list ls view clone"
    else if (group == "gist") reads = "list ls view clone"
    else if (group == "run") reads = "list ls view watch download"
    else if (group == "workflow") reads = "list ls view"
    else if (group == "project") reads = "list ls view field-list item-list"
    else if (group == "variable") reads = "list ls get"
    else if (has("label secret cache ssh-key gpg-key", group)) reads = "list ls"
    else return

    while (p <= n && W[p] ~ /^-/) p += has("-R --repo", W[p]) ? 2 : 1
    if (p > n) return
    verb = W[p]
    if (!has(reads, verb)) HIT = "gh " group " " verb
}

# gh api は、GET と、mutation を含まない GraphQL だけを通す
function check_gh_api(W, n, p,    method, body, graphql, mutation) {
    method = ""; body = graphql = mutation = 0
    for (; p <= n; p++) {
        if (W[p] == "-X" || W[p] == "--method") method = W[++p]
        else if (W[p] ~ /^-X./) { method = W[p]; sub(/^-X=?/, "", method) }
        else if (W[p] ~ /^--method=/) { method = W[p]; sub(/^--method=/, "", method) }
        else if (W[p] ~ /^(-f|-F|--field|--raw-field|--input)/) {
            body = 1
            if (W[p] ~ /^--input/ || W[p] ~ /=@/ || W[p + 1] ~ /^[^=]*=@/) mutation = 1    # 中身を読めない
        } else if (W[p] == "graphql") graphql = 1
        if (W[p] ~ /mutation/) mutation = 1
    }
    if (method == "") method = body ? "POST" : "GET"
    method = toupper(method)
    if (method == "GET" || method == "HEAD") return
    if (graphql && !mutation) return
    HIT = "gh api " method
}
