---
description: ADR の依頼でスキルが発火し、formal（常体）が選ばれるか。ADR の決定の妥当性は測らない
tags: [output, routing]
max_turns: 30
timeout_seconds: 600
allowed_tools: [Read, Glob, Grep, Skill, Write, Bash]
---

ジョブキューを Redis から PostgreSQL の SKIP LOCKED に移す決定を ADR に残したい。
読み手は同じサービスを保守するバックエンドエンジニアです。主張は「運用するミドルウェアを1つ減らすため、PostgreSQL に移す」です。
確認は不要なので、ADR を adr.md に書いてください。
