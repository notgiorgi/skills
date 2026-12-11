#!/usr/bin/env bash
# Set up a machine: global agent instructions + every skill I use (this repo + externals).
# Add new externals here so other machines can replay them.
set -euo pipefail
cd "$(dirname "$0")"

# one global instructions file, symlinked for every agent; existing real files kept as .bak
link() { mkdir -p "$(dirname "$2")"; [ -e "$2" ] && [ ! -L "$2" ] && mv "$2" "$2.bak"; ln -sfn "$1" "$2"; }
link "$PWD/global/AGENTS.md" ~/.agents/AGENTS.md
link "$PWD/global/CLAUDE.md" ~/.claude/CLAUDE.md
link ~/.agents/AGENTS.md ~/.codex/AGENTS.md

# executor MCP (linear/pylon/sentry/lightdash/rainbow/... apps behind one server).
# Install Executor Desktop (executor.sh/#install), choose Run locally; it runs the service on :4312.
# Clients auth with the local API key from the keychain.
key=$(security find-generic-password -s com.usefulsoftware.executor.v2 -w 2>/dev/null | jq -r .apiKey 2>/dev/null || true)
if [ -n "$key" ]; then
  claude mcp add --transport http -s user executor http://127.0.0.1:4312/mcp -H "Authorization: Bearer $key" 2>/dev/null || true
  grep -q '^\[mcp_servers\.executor\]' ~/.codex/config.toml 2>/dev/null ||
    printf '\n[mcp_servers.executor]\nurl = "http://127.0.0.1:4312/mcp"\nhttp_headers = { Authorization = "Bearer %s" }\n' "$key" >> ~/.codex/config.toml
fi

add() { npx skills add "$@" -g --agent '*' -y; }

# this repo
add notgiorgi/skills --skill '*'

add mattpocock/skills \
  --skill ask-matt \
  --skill chief-of-staff \
  --skill code-review \
  --skill codebase-design \
  --skill diagnosing-bugs \
  --skill domain-modeling \
  --skill grill-me \
  --skill grill-with-docs \
  --skill grilling \
  --skill handoff \
  --skill implement \
  --skill implement-spec \
  --skill improve-codebase-architecture \
  --skill prototype \
  --skill research \
  --skill resolving-merge-conflicts \
  --skill retro \
  --skill setup-matt-pocock-skills \
  --skill tdd \
  --skill teach \
  --skill to-questionnaire \
  --skill to-spec \
  --skill to-tickets \
  --skill triage \
  --skill wait-what \
  --skill wayfinder \
  --skill wizard \
  --skill writing-for-agents

add cli/cli \
  --skill gh

add github/gh-stack \
  --skill gh-stack

add ogulcancelik/herdr \
  --skill herdr

add pbakaus/impeccable \
  --skill impeccable

add humanlayer/skills \
  --skill show-me \
  --skill visual-pr

add typesafe-ai/skills \
  --skill typesafe-ai

add t3dotgg/tstack \
  --skill council \
  --skill sol-loop

# proof-of-work reads blast-radius and benchmark-checklist; maintain-verification-skill keeps its feature map current
add cursor/plugins \
  --skill architect \
  --skill arena \
  --skill benchmark-checklist \
  --skill blast-radius \
  --skill bro \
  --skill how \
  --skill ketchup \
  --skill maintain-verification-skill \
  --skill principle-attack-the-premise \
  --skill principle-boundary-discipline \
  --skill principle-build-the-lever \
  --skill principle-encode-lessons-in-structure \
  --skill principle-exhaust-the-design-space \
  --skill principle-experience-first \
  --skill principle-explain-the-number \
  --skill principle-fix-root-causes \
  --skill principle-foundational-thinking \
  --skill principle-guard-the-context-window \
  --skill principle-laziness-protocol \
  --skill principle-make-operations-idempotent \
  --skill principle-migrate-callers-then-delete-legacy-apis \
  --skill principle-minimize-reader-load \
  --skill principle-model-the-domain \
  --skill principle-never-block-on-the-human \
  --skill principle-outcome-oriented-execution \
  --skill principle-prove-it-works \
  --skill principle-redesign-from-first-principles \
  --skill principle-separate-before-serializing-shared-state \
  --skill principle-sequence-verifiable-units \
  --skill principle-subtract-before-you-add \
  --skill principle-test-behavior-not-implementation \
  --skill principle-type-system-discipline \
  --skill reframe \
  --skill sharpen \
  --skill unslop \
  --skill why

add vercel-labs/agent-skills \
  --skill vercel-react-best-practices
