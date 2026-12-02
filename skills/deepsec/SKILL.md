---
name: deepsec
description: Security review of a branch diff with deepsec on GLM-5.3. Use when the user asks for a security review or deepsec.
---

# deepsec

Review a diff for security issues in **rounds**, tracked in a **ledger**. A sub-agent runs each round with a temporary OpenRouter key from Executor, so the key stays in its context and you receive only findings.

## 1. Scope

Take the base SHA from the caller; otherwise `git fetch origin` and use `git merge-base origin/<default branch> HEAD`. Make a security folder outside the repo and copy [`assets/ledger.tsv`](assets/ledger.tsv) into it.

Done: repo root, base SHA, security folder with `ledger.tsv`.

## 2. Run a round

Make a fresh `round-<N>/` workspace in the security folder. A fresh workspace makes deepsec report every finding it still sees, so each round re-checks earlier fixes. Spawn one sub-agent in the foreground with this brief:

```
Security review with deepsec on GLM-5.3. Repo: <repo root>. Base: <base SHA>. Workspace: <round folder>.
1. Mint: call tools["openrouter-run-keys"].mintRunKey({}) through the Executor MCP. Keep its hash.
2. Run from the workspace, key set only on this command:
   OPENROUTER_API_KEY=<key> npx -y deepsec@latest process --agent pi --model openrouter/z-ai/glm-5.3 --thinking-level high --root <repo root> --diff <base SHA>...HEAD --comment-out deepsec.md
3. Revoke: call tools["openrouter-run-keys"].revokeRunKey({ hash }), whether or not step 2 succeeded.
If minting fails, follow <absolute-skill-path>/references/keys.md.
Reply with deepsec's exit code (0 none, 1 findings, other failure), the contents of deepsec.md, and the revoke result. Refer to the key by its hash only.
```

Done: the reply has exit code 0 or 1 and a revoke result. Any other exit code: fix the cause from the reply, then run the round again.

## 3. Answer findings

Match each reported finding to a ledger id by slug and file; give the rest the next `F<n>`. Check each one yourself: fix a real issue with the smallest change; decline the rest with file:line evidence. Then append one row per ledger id for this round, carried ones included. Rows are never edited; the latest row per id is its state:

- `fixed`: changed, with the fix's file:line, or no longer reported.
- `declined`: not a real issue, with file:line evidence. Carries while reported again.
- `open`: a `fixed` id reported again, or a finding still unanswered.

Done: every finding this round reported has a row.

## 4. Next round or stop

Run another round when a fix changed code. Budget three rounds; then show each open id's two sides in two lines and let the user decide.

Done: the latest round reports nothing open or unmatched, every ledger id ends `fixed` or `declined`, and every round's key is revoked.

Report: rounds run, each id's final status with its evidence, and each round's `usageUsd` from the revoke result.
