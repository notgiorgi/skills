import {
  decodeJson,
  defineApp,
  defineProvider,
  json,
  mutation,
  number,
  object,
  router,
  secrets,
  string,
  type MutationContext,
} from "apps";

// Same definition as the OpenRouter app's provider, so accounts stay interchangeable.
const openrouter = defineProvider({
  name: "OpenRouter",
  hosts: ["openrouter.ai"],
  auth: {
    apiKey: secrets({
      label: "API key",
      fields: object({
        token: string({
          minLength: 1,
          description:
            "A **management** key from [OpenRouter management keys](https://openrouter.ai/settings/management-keys). It can create and delete keys but not call models.",
        }),
      }),
    }),
  },
  async health({ account, fetch, signal }) {
    const response = await fetch("https://openrouter.ai/api/v1/key", {
      signal,
      headers: { Authorization: `Bearer ${account.fields.token}` },
    });
    const { data } = await decodeJson(
      response,
      object({ data: object({ label: string(), is_management_key: json() }) }),
    );
    if (data.is_management_key !== true)
      throw new Error("This is an inference key. Connect a management key instead.");
    return { accountInfo: { displayName: data.label } };
  },
});

const requirements = { app: { accounts: { management: openrouter } } };
type Ctx = MutationContext<typeof requirements, "app">;

const PREFIX = "deepsec-run-";
const API = "https://openrouter.ai/api/v1/keys";
const auth = (ctx: Ctx) => ({
  Authorization: `Bearer ${ctx.app.accounts.management.fields.token}`,
  "content-type": "application/json",
});

const mintRunKey = mutation(
  {
    description:
      "Create a short-lived, spend-capped OpenRouter inference key for one deepsec run. Returns the key once; revoke it with revokeRunKey when the run ends.",
    input: object({
      limitUsd: number({ description: "Spend cap in USD" }).default(5),
      ttlMinutes: number({ description: "Minutes until the key expires" }).default(120),
    }),
    output: object({ key: string(), hash: string(), expiresAt: string(), limitUsd: number() }),
  },
  async (ctx: Ctx, { limitUsd, ttlMinutes }) => {
    if (limitUsd <= 0 || limitUsd > 50) throw new Error("limitUsd must be in (0, 50]");
    if (ttlMinutes <= 0 || ttlMinutes > 24 * 60) throw new Error("ttlMinutes must be in (0, 1440]");
    const expiresAt = new Date(Date.now() + ttlMinutes * 60_000).toISOString();
    const response = await ctx.fetch(API, {
      method: "POST",
      signal: ctx.signal,
      headers: auth(ctx),
      body: JSON.stringify({
        name: `${PREFIX}${new Date().toISOString()}`,
        limit: limitUsd,
        expires_at: expiresAt,
        include_byok_in_limit: true,
      }),
    });
    const created = await decodeJson(
      response,
      object({ key: string(), data: object({ hash: string() }) }),
    );
    return { key: created.key, hash: created.data.hash, expiresAt, limitUsd };
  },
);

const revokeRunKey = mutation(
  {
    description: "Delete a key minted by mintRunKey. Refuses keys this app did not create.",
    input: object({ hash: string({ minLength: 1 }) }),
    output: object({ deleted: string(), usageUsd: number() }),
  },
  async (ctx: Ctx, { hash }) => {
    const url = `${API}/${encodeURIComponent(hash)}`;
    const existing = await decodeJson(
      await ctx.fetch(url, { signal: ctx.signal, headers: auth(ctx) }),
      object({ data: object({ name: string(), usage: number() }) }),
    );
    if (!existing.data.name.startsWith(PREFIX))
      throw new Error(`Refusing to delete key not named ${PREFIX}*`);
    const response = await ctx.fetch(url, { method: "DELETE", signal: ctx.signal, headers: auth(ctx) });
    await decodeJson(response, json());
    return { deleted: existing.data.name, usageUsd: existing.data.usage };
  },
);

export default defineApp(requirements, { tools: router({ mintRunKey, revokeRunKey }) });
