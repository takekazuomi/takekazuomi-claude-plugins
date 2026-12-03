---
description: Zenn 記事の依頼で casual が選ばれ、体験を作らないか。リンクを付けるなら WebFetch で開いて確かめるか。文体の判定は llm グレーダに頼るため揺れがある。リンク先に引用した内容が書かれているかは測らない
tags: [output, routing]
max_turns: 30
timeout_seconds: 600
allowed_tools: [Read, Glob, Grep, Skill, Write, Bash, WebFetch]
---

Cloud RunでGoのアプリを動かしたときのメモをZennに書きたい。
コールドスタートの話が中心です。読み手は Cloud Run を使い始めた Go の開発者、主張は「最小インスタンス数を1にするのが手っ取り早い」です。
確認は不要なので、下書きを draft.md に書いてください。
