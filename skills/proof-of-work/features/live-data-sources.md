# Live sources

An admin connects a third-party API integration (such as HubSpot, Attio, Supabase, Airtable, Sentry, Mixpanel, or the built-in seeded test integration Hydra) to a project under the Semantic Layer. Each live source exposes compiled explores that users query in Explore, charts, dashboards and AI agents like warehouse explores, with optional results caching, discovered custom objects on Refresh, access rules and per-integration rate limits.

## Sub-features

- `live-create` connects a live source (`POST /api/v1/ee/projects/$P/external-connections`) and compiles its explores.
- `live-list` shows connected sources, query counts and explore counts under Semantic Layer → Live sources.
- `live-query` runs a metric query against a live source's explore (`POST /api/v2/projects/$P/query/metric-query`) and cuts the result at its row cap.
- `live-cache` serves repeat queries from the project's results cache when caching is enabled.
- `live-refresh` discovers custom objects configured on the source as additional explores.
- `live-delete` removes the connection and its explores (`DELETE /api/v1/ee/projects/$P/external-connections/$ID`).

## How to get to it (user POV)

- `Browse` → `Semantic Layer` → `Live sources`, or `$ENV_URL/projects/$P/semantic-layer/kinds/live` (Project Settings → Live sources redirects here). The sidebar lists `Live sources` once one exists.
- Click `Add a live source` (`Add` once one exists), or `+` in the sidebar's search field > `Live source` → pick an integration (e.g. `Hydra`) to create a source; click a source row to inspect its explores and settings.

## Driving it

Preconditions:

- `P=3675b69e-8324-4110-bdca-059031aa8da3`, `H=(-H "Authorization: ApiKey $PAT" -H 'Content-Type: application/json')`.
- Enterprise licence valid (`GET /api/v1/health` shows `license.valid: true`) and `live-source-hydra` flag on (both are true in Rainbow previews). Hydra needs no vendor credentials or outbound egress (`packages/backend/src/services/QuerySourceService/live/integrations/hydra/AGENTS.md`).

- **Create (Hydra).** `curl -X POST "${H[@]}" "$ENV_URL/api/v1/ee/projects/$P/external-connections" -d '{"name":"Proof Hydra","type":"bearer_token","origin":"https://hydra.invalid","secret":"any","apiSource":{"connector":"hydra","rowCount":400},"allowedMethods":["GET"],"allowedPathPrefixes":[],"allowedContentTypes":["application/json"],"explorePrefix":"proof_hydra"}'` returns 201 and `results.externalConnectionUuid` (`$ID`), exposing explores `proof_hydra_events` and `proof_hydra_users`.
- **Inspect in UI.** Open `/projects/$P/semantic-layer/kinds/live`. The `Sources` table lists `Hydra` / `Proof Hydra` with its `Queries` and `Explores` (2) counts.
- **Query.** `POST /api/v2/projects/$P/query/metric-query` with `{"context":"exploreView","invalidateCache":true,"query":{"exploreName":"proof_hydra_events","dimensions":["proof_hydra_events_plan"],"metrics":["proof_hydra_events_event_count"],"filters":{},"sorts":[],"limit":100,"tableCalculations":[],"customDimensions":[],"additionalMetrics":[]}}` returns `results.queryUuid`; poll `GET /api/v2/projects/$P/query/$Q?page=1&pageSize=100` until `status` is `ready` (returns deterministic seeded rows).
- **Row cap.** Create the source with `"rowCount":20000` and query dimension `proof_hydra_events_user_id` with `"limit":501`: the poll is `ready` with `totalResults: 500`, and `metadata.liveResultNotices[0].message` starts `Showing the first 500 rows`.
- **Results cache.** Check or enable project caching with `GET`/`PATCH /api/v1/projects/$P/results-cache-config` `{"cacheEnabled":true}`, then re-run with `"invalidateCache":false`: `results.cacheMetadata.cacheHit` is `true`. Restore the prior cache setting at cleanup.
- **Flag-off check.** `POST /api/v2/feature-flag/live-source-hydra` with `{"enabled":false}` refuses Hydra create, query and sync without altering stored records; `DELETE` the override afterwards.
- **Delete.** `curl -X DELETE -H "Authorization: ApiKey $PAT" "$ENV_URL/api/v1/ee/projects/$P/external-connections/$ID"`.

## Gotchas

- Creating or saving a Hydra source in the UI resets custom `apiSource` settings (`rowCount`, `objects`) to defaults; pass non-default settings via the API.
- Hydra queries read the last 30 UTC days of events unless filtered.
- Real vendor integrations (HubSpot, Attio, Supabase, Airtable, Sentry, Mixpanel, etc.) require user-supplied credentials, and their host in `rainbow.toml` `[[egress.allow]]` (several are already there); without those, vendor-specific scenarios are UNREACHABLE, while shared live-source engine behaviour can be proven with Hydra.
- Managing live sources uses the `manage:LiveSource` permission; test role restrictions with a non-admin persona.
