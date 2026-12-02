# deepsec run keys

The security sub-agent gets a temporary OpenRouter inference key from the Executor app **OpenRouter Run Keys** (slug `openrouter-run-keys`, tools `mintRunKey` and `revokeRunKey`). The app creates keys named `deepsec-run-*` with an OpenRouter management key linked as its `management` account. Each run key is capped ($5) and expires (2h) even if the revoke call never happens; pass `limitUsd` (at most 50) or `ttlMinutes` (at most 1440) to change them.

## When the mint fails

Match the error from `mintRunKey`:

- **No Executor MCP tools** in this session: ask the user to connect Executor (`claude mcp add executor -- executor mcp`, after `npm i -g executor@beta --include=optional`).
- **`UnknownTool`**: call the bracket path `tools["openrouter-run-keys"]`; the dotted form never resolves a hyphenated slug. If the bracket path also fails, the app is not deployed on this Executor. Deploy `executor-app/` from this skill folder with `executor apps create --name "OpenRouter Run Keys" --files <absolute-skill-path>/executor-app`, then `executor apps deploy --app <id> --commit <commit from executor apps source>`.
- **`AccountRequired`** or a health failure: no management key is linked. Through the Executor MCP, find the app ID with `tools.executor.apps.list`, then call `tools.executor.appAccounts.appConnect({ path: { app: <id>, requirement: "management" }, body: {} })` and give the user the returned `url`. They create a management key at https://openrouter.ai/settings/management-keys and paste it into Executor's form; secrets never go through chat. Confirm with `tools.executor.accountConnections.get({ path: { connection } })` reaching `completed`, then mint again.

## Mid-run failures

HTTP 402 or a spend-limit error means the run key hit its cap: revoke it, then mint with a higher `limitUsd` and run again.
