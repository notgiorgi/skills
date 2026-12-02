# deepsec run keys

`scripts/deepsec-or` gets a temporary OpenRouter inference key from the Executor app **OpenRouter Run Keys** (slug `openrouter-run-keys`, tools `mintRunKey` and `revokeRunKey`). The app creates keys named `deepsec-run-*` with an OpenRouter management key linked as its `management` account; each run key is capped ($5, 2h by default) and revoked when the script exits.

The key reaches deepsec only through the script's environment. Leave minting to the script: a key minted through MCP lands in the transcript.

## When the mint fails

Match the script's `mint failed:` output:

- **`executor: command not found`**: the Executor CLI is missing. Ask the user to install it (`npm i -g executor@beta --include=optional`).
- **`UnknownTool`**: the app is not deployed on this Executor. Deploy `executor-app/` from this skill folder with `executor apps create --name "OpenRouter Run Keys" --files <absolute-skill-path>/executor-app`, then `executor apps deploy --app <id> --commit <commit from executor apps source>`.
- **`AccountRequired`** or a health failure: no management key is linked. Through the Executor MCP, find the app ID with `tools.executor.apps.list`, then call `tools.executor.appAccounts.appConnect({ path: { app: <id>, requirement: "management" }, body: {} })` and give the user the returned `url`. They create a management key at https://openrouter.ai/settings/management-keys and paste it into Executor's form; secrets never go through chat. Confirm with `tools.executor.accountConnections.get({ path: { connection } })` reaching `completed`, then rerun the script.

## Mid-run failures

HTTP 402 or a spend-limit error means the run key hit its cap: rerun with a higher `--limit` (at most 50). The flags `--limit <usd>`, `--ttl <minutes>` and `--model <openrouter slug>` go before `--`; everything after `--` passes to `deepsec process`.
