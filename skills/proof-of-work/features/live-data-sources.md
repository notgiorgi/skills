# Live sources

An admin connects a third-party API integration (GitHub, HubSpot, Attio, Stripe, Supabase, Airtable, Sentry, Mixpanel and others) to a project under the Semantic Layer. Each live source exposes compiled explores that users query in Explore, charts, dashboards and AI agents like warehouse explores, with optional results caching, discovered custom objects on Refresh, access rules and per-integration rate limits. Every integration needs the vendor's credentials: main has no credential-free test integration.

## Sub-features

- `live-create` connects a live source (`POST /api/v1/ee/projects/$P/live-sources`) and compiles its explores.
- `live-list` shows connected sources, query counts and explore counts under Semantic Layer → Live sources.
- `live-query` runs a metric query against a live source's explore (`POST /api/v2/projects/$P/query/metric-query`) and cuts the result at its row cap.
- `live-cache` serves repeat queries from the project's results cache when caching is enabled and the source's own TTL allows it.
- `live-refresh` discovers custom objects configured on the source as additional explores.
- `live-delete` removes the connection and its explores (`DELETE /api/v1/ee/projects/$P/live-sources/$ID`).

## How to get to it (user POV)

- `Browse` → `Semantic Layer` → `Live sources`, or `$ENV_URL/projects/$P/semantic-layer/kinds/live` (Project Settings → Live sources redirects here). The sidebar lists `Live sources` whenever an integration is enabled, even with no source connected.
- With no source, pick an integration straight from the page; once one exists, `Add` in the `Sources` header opens the `Add a live source` modal. Click a source row to inspect its explores and settings.

## Driving it

Preconditions:

- `P=3675b69e-8324-4110-bdca-059031aa8da3`, `H=(-H "Authorization: ApiKey $PAT" -H 'Content-Type: application/json')`.
- Enterprise licence valid (`GET /api/v1/health` shows `license.valid: true`, true on previews). No feature flag gates live sources today.
- Credentials for one integration, supplied by the user, and its API host in `rainbow.toml` `[[egress.allow]]`. GitHub is the cheapest: a read-only PAT on a public repo, and `api.github.com` is already allowed. Without credentials every scenario that creates a source is UNREACHABLE.

- **List.** `GET $ENV_URL/api/v1/ee/org/live-integrations` lists the enabled connectors (`github`, `hubspot`, ...); `GET $ENV_URL/api/v1/ee/projects/$P/live-sources` lists connected sources (`[]` on a fresh preview).
- **Create.** `POST "${H[@]}" "$ENV_URL/api/v1/ee/projects/$P/live-sources"` with `name`, `type: "bearer_token"`, `secret`, `apiSource: {"connector": "<id>", ...connector settings}` and an optional `explorePrefix`; `origin` and the `allowed*` lists are overwritten from the connector. Check a prefix first with `GET .../live-sources/explore-prefix?connector=<id>&prefix=<prefix>` (`results.exploreNames`), and the credentials with `POST .../live-sources/$ID/test`. 201 returns `results.externalConnectionUuid` (`$ID`).
- **Inspect in UI.** Open `/projects/$P/semantic-layer/kinds/live`. The `Sources` table lists the integration and source name with its `Queries` count and `Explores` (explores turned on).
- **Query.** `POST /api/v2/projects/$P/query/metric-query` with `{"context":"exploreView","invalidateCache":true,"query":{"exploreName":"<prefix>_<model>","dimensions":[...],"metrics":[...],"filters":{},"sorts":[],"limit":5,"tableCalculations":[],"customDimensions":[],"additionalMetrics":[]}}` (field ids from `GET .../live-sources/$ID/fields`) returns `results.queryUuid`; poll `GET /api/v2/projects/$P/query/$Q?page=1&pageSize=100` until `status` is `ready`.
- **Row cap.** Query with a `limit` below the rows the vendor has: the poll is `ready` and `metadata.liveResultNotices[0].message` reads `Showing the first <limit> rows. <Integration> has more: raise the row limit or add filters to see the rest.`; at the integration's own hard cap it reads `..., the most one <Integration> query can return. ...`.
- **Results cache.** Check or enable project caching with `GET`/`PATCH /api/v1/projects/$P/results-cache-config` `{"cacheEnabled":true}`, then re-run with `"invalidateCache":false`: `results.cacheMetadata.cacheHit` is `true`. The source's own TTL (default 1 h, `PATCH .../live-sources/$ID/cache` `{"cacheTtlSeconds":N}`) must allow it; `POST .../live-sources/$ID/cache/purge` makes the next run miss. Restore the prior cache setting at cleanup.
- **Delete.** `curl -X DELETE -H "Authorization: ApiKey $PAT" "$ENV_URL/api/v1/ee/projects/$P/live-sources/$ID"`.

## Gotchas

- The Hydra test integration is gone from main: `connector: "hydra"` is refused with 422, and there is no `live-source-hydra` flag. A flag-off scenario is UNREACHABLE until an integration declares a `featureFlag`.
- `POST /api/v1/ee/projects/$P/external-connections` with `apiSource` still works as a deprecated alias; use `/live-sources`.
- GitHub reads the last 30 UTC days unless filtered.
- Managing live sources uses the `manage:LiveSource` permission; a viewer gets 403 on `GET .../live-sources`.
