---
name: review-loop
description: Review a change before it ships by sequencing code-review and sol-loop, plus risk, copy, security, and PR claims checks.
disable-model-invocation: true
---

# Review loop

Every change gets the loop before it ships. Size sets how many rounds, never whether the loop runs.

The loop sequences other skills. Read each one when its step comes up; its rules live there.

Spawn Codex reviewers at explicit medium reasoning effort, including re-checks.
In T3, when targeting Codex, pass
`target.options: { reasoningEffort: "medium" }` to `delegate_task`.
For native Codex spawns, pass `fork_turns: "none"` and
`reasoning_effort: "medium"`. Set these tool arguments even when the parent
already uses medium. Other providers keep their own effort settings.

## 1. Scope

Pin base and diff as `$sol-loop` step 1 does, and find the standards files as `$code-review` step 3 does. Use that one base for every step. Mark the change **hot path** when it changes behaviour on shared code with many callers and no flag gating it.

Done: base SHA, diff command, standards file list, hot path yes/no.

## 2. Standards

Run `$code-review` against the base. Tests are code: read every new or changed test against the standards' test rules, bulk-edited ones (sed, codemod) included. Fix hard violations before step 3.

Done: every Standards finding fixed or declined with the rule cited.

## 3. Copy

Copy is user-facing text the diff adds: UI strings, error messages users see, and product docs. List each copy string the base diff adds or changes, with its file:line. No copy: skip to step 4.

Spawn one sub-agent in the foreground on Gemini Neon if available, otherwise the default sub-agent. Brief it to run `$unslop` on the list and return rewrites only. Apply each rewrite that keeps the meaning and fits the surrounding tone.

Done: every listed string checked against unslop's rules; each rewrite applied or declined.

## 4. Intent

Run `$sol-loop`. Add this line to its round 1 brief so Sol judges against the standards too:

```
Standards: <standards files>. Read them; a breach is a should.
```

Done: sol-loop's stop condition.

## 5. Security (when asked or flagged)

Run when the requester asks for a security review or the ticket flags the change as needing one. Otherwise skip to step 6.

Pick a scratch directory outside the repo and reuse it for every run; deepsec keeps its state in `data/` there, so a re-run reports only net-new findings. Spawn one sub-agent in the foreground with this brief. The run key stays inside the sub-agent; you receive only the findings.

```
Security review with deepsec on GLM-5.3. Repo: <repo root>. Base: <base SHA>. Workspace: <scratch dir>.
1. Mint: call tools["openrouter-run-keys"].mintRunKey({}) through the Executor MCP. Keep its hash.
2. Run from the workspace, key set only on this command:
   OPENROUTER_API_KEY=<key> npx -y deepsec@latest process --agent pi --model openrouter/z-ai/glm-5.3 --thinking-level high --root <repo root> --diff <base SHA>...HEAD --comment-out deepsec.md
3. Revoke: call tools["openrouter-run-keys"].revokeRunKey({ hash }), whether or not step 2 succeeded.
If minting fails, follow <absolute-skill-path>/references/deepsec-keys.md.
Reply with deepsec's exit code (0 none, 1 new findings, other failure), the contents of deepsec.md, and the revoke result. Refer to the key by its hash only.
```

Answer each finding per sol-loop step 3. After fixes, spawn the sub-agent again with the same workspace.

Done: every finding fixed or declined with file:line evidence, and the last run exits 0 with its key revoked.

## 6. Risk (hot path only)

Intent approval does not cover blast radius; run this even after APPROVE. One fresh Sol review through sol-loop's route, same base diff, with the Intent line replaced by:

```
Risk review. Answer each with file:line or a test name:
- Reachability: every caller that now hits the changed path; which ones tests cover.
- Failure: for each failure (throw, timeout, empty, stale), does the caller get an error or silently get wrong data? Silent wrong data is a blocker.
- Cache: does the key cover every input that changes the result? Are empty or error results cached? What invalidates, and how stale can a hit be?
```

Answer findings per sol-loop step 3. One re-check round if fixes changed behaviour.

Done: every question answered with evidence; no blocker or should open.

## 7. PR claims

If steps 3-6 changed code, rerun step 2 on the final diff first. Then, before writing or pushing the PR body, list each behaviour claim in it (what it does, fixes, leaves unchanged). Each cites a proof artifact (`$proof-of-work` output, screenshot, trace) or a test that shows it. Rewrite a claim the proof contradicts to what the proof shows; delete a claim nothing covers.

Done: every behaviour claim in the PR body cites its proof.

Report: findings per step, whether security and risk ran and why, which model unslopped copy, claims cut or rewritten.
