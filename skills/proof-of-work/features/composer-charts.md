# Composer charts

A user saves a multi-step AI answer (a pipeline of `semanticLayer`, `sql`, `duckdb`, `python` and `merge` nodes) as a composer chart owned by either a **space** (default) or a **dashboard**. Space-owned charts open on their own page, appear in spaces, Omnibar search and Recently deleted, can be renamed, moved, deleted/restored, and can also be shown on dashboard tiles. Dashboard-owned charts live only on their owning dashboard's tiles. On dashboard tiles, filters, parameters and date zoom reach the pipeline; restoring a dashboard version brings back dashboard-owned chart pipelines as of that version; and `.composer.yml` files round-trip both owners through content as code. With `composer-charts` off, and in embeds, dashboard tiles read `"This chart is not available here"`. UI and error copy call it a fusion query; routes, tables and `.composer.yml` keep `composer`.

## Sub-features

- `cc-create` creates a composer chart owned by a space (`spaceUuid`, default in AI `Save chart`) or a dashboard (`dashboardUuid`).
- `cc-page` opens a space-owned chart at `/projects/$P/composer-charts/$UUID_OR_SLUG` with parameters, `Chart` (`Export`), `Lineage`, `Refresh`, `Ask AI Agent` and `Chart actions` (`Rename`, `Add to dashboard`, `Move`, `Delete`).
- `cc-browse` lists space-owned charts in Space content tables, Omnibar search and Recently deleted (gated by `composer-charts`).
- `cc-tile` shows a space-owned or dashboard-owned chart as a `composer_chart` tile on view, minimal and edit pages; deleting a space-owned chart leaves tiles intact reading `"This chart has been deleted."`.
- `cc-run` runs the stored pipeline standalone (`POST /api/v2/projects/$P/query/composer-chart`) or on a tile (`POST /api/v2/projects/$P/query/dashboard-composer-chart`, with dashboard filters, parameters and `dateZoom`).
- `cc-export` downloads data (`Download data`) or picture (`Export image`: PNG or SVG, opaque or transparent; not for table, big number, custom, map or `data_app_viz` charts) from `Tile actions` or the standalone page's `Export` button.
- `cc-lineage` shows the pipeline's nodes (`View lineage` in `Tile actions`, or `Lineage` on the standalone page).
- `cc-ask-ai` opens Ask AI with the chart or tile pinned (`Ask AI Agent` on tile header, standalone chart page, or space row `Chart actions`; hidden on minimal and embed pages, and when `composer-charts` is off).
- `cc-agent` lets an AI agent or MCP client find, read, run, edit and create space-owned or dashboard-owned composer charts; new warehouse SQL in an edit or create waits for SQL approval.
- `cc-promote` promotes a dashboard with the composer charts it shows: dashboard-owned ones as copies, space-owned ones into the matching upstream space, created when missing.
- `cc-rollback` restores a dashboard version and its dashboard-owned chart pipelines (space-owned charts are left alone).
- `cc-duplicate` copies a dashboard with fresh copies of dashboard-owned charts while keeping live space-owned charts referenced; deleting the dashboard cascades only dashboard-owned charts.
- `cc-code` reads and writes `/code/composerCharts`; changing `spaceSlug` moves a space-owned chart without a new version, and a changed pipeline adds a chart version.

## How to get to it (user POV)

- AI thread: on a composer answer, `Quick actions` > `Save` opens `Save chart`: `Chart name`, `Chart description`, `Save to` (`Space` default, or `Dashboard`), `Next`, pick `Space` (and `Dashboard` when dashboard-owned), `Save`. Afterwards the menu offers `View saved chart` (space-owned) or `View on dashboard` (dashboard-owned).
- Standalone page `/projects/$P/composer-charts/$UUID_OR_SLUG` (space-owned only; accepts UUID or slug; reachable from Space list or Omnibar).
- Put a space-owned chart on a dashboard: `Chart actions` > `Add to dashboard` on its page, its space row's `Chart actions` > `Add to Dashboard`, or `Add tile` > `Saved chart` in dashboard edit mode.
- Dashboard `/projects/$P/dashboards/$D/view`: tile body is `[data-testid="composer-chart-visualization"]`; hovering shows `Ask AI Agent` and `Tile actions` (`Copy link to tile`, `View lineage`, `Download data`, `Export image`, `Edit tile content`).
- `Dashboard actions` > `Version history` (`/projects/$P/dashboards/$D/history`): select an older row, then its dots menu > `Restore this version`, then `Restore`.

## Driving it

Preconditions:

- `P=3675b69e-8324-4110-bdca-059031aa8da3`, `H=(-H "Authorization: ApiKey $PAT" -H 'Content-Type: application/json')`, a proof-owned space `$S` and dashboard `$D` (`dashboards-and-charts.md`). Save as admin: the editor persona gets 403 saving a `sql` node.
- `composer-charts` reads `true` in `GET /api/v2/feature-flag` (the preview default).

- **Create (space-owned).** `curl "${H[@]}" -X POST "$ENV_URL/api/v2/projects/$P/composer-charts" -d '{"spaceUuid":"'$S'","name":"Proof composer","description":null,"pipeline":{"schemaVersion":1,"terminalNodeId":"result","nodes":[{"sourceType":"sql","nodeId":"result","title":"Orders","sql":"select status, count(*)::integer as n from jaffle.orders group by 1"}]},"chart":{"schemaVersion":1,"columns":[{"reference":"status","fieldType":"dimension"},{"reference":"n","fieldType":"metric"}],"chartConfig":{"type":"table","config":{}},"pivotConfig":null,"tableConfig":{"columnOrder":["status","n"]}}}'` returns `results.uuid` (`$CS`), `slug`, `versionUuid` and `owner: {"type":"space","spaceUuid":"$S"}`. For a dashboard-owned chart, pass `"dashboardUuid":"'$D'"` instead of `spaceUuid` (`$CD`; no tile is added).
- **Read / rename / move / delete (space-owned).** `GET /api/v2/projects/$P/composer-charts/$SLUG` (accepts UUID or slug) returns `versionUuid`, `owner`, `space`, `pipeline`, `chart`. `PATCH .../composer-charts/$CS` updates `name`/`description`; `GET .../composer-charts/$CS/dashboards` lists dashboards showing it; `POST /api/v2/content/$P/move` moves it across spaces; `DELETE .../composer-charts/$CS` deletes it. `PATCH` and `DELETE` on a dashboard-owned chart return 400 `This fusion query belongs to a dashboard. Change it from that dashboard.`
- **Run standalone (space-owned).** `POST /api/v2/projects/$P/query/composer-chart` with `{"composerChartUuid":"'$CS'","parameters":{},"invalidateCache":true}` returns `results.queries[]` (`nodeId`, `queryUuid`) and `chartStageQueryUuid`. Poll `GET /api/v2/projects/$P/query/$Q?page=1&pageSize=500` until `status` is `ready`.
- **Tile.** `PATCH /api/v1/dashboards/$D` with `{"tiles":[{"type":"composer_chart","x":0,"y":0,"w":12,"h":9,"tabUuid":null,"properties":{"title":"Proof composer","composerChartUuid":"'$CS'","chartName":null}}],"tabs":[],"filters":{"dimensions":[],"metrics":[],"tableCalculations":[]}}`; the tile uuid `$T` is in `results.tiles`.
- **Run on tile.** `POST /api/v2/projects/$P/query/dashboard-composer-chart` with `{"composerChartUuid":"'$CS'","dashboardUuid":"'$D'","tileUuid":"'$T'","dashboardFilters":{"dimensions":[],"metrics":[],"tableCalculations":[]},"parameters":{},"excludedParameterKeys":[],"invalidateCache":true}` (optional `dateZoom`) returns `results.queries[]`, `chartStageQueryUuid`, `dateZoomApplied`, `zoomableFields`. Poll `GET /api/v2/projects/$P/query/$Q?page=1&pageSize=500` until `status` is `ready`.
- **New version via code.** Take `results.composerCharts[0]` from `GET /api/v1/projects/$P/code/composerCharts?ids=$SLUG`, change `pipeline`, and POST the document to `/api/v1/projects/$P/code/composerCharts/$SLUG`: `results.action` is `update` and the chart gets a new `versionUuid`.
- **Rollback.** Save `$D` again so a dashboard version follows the chart change, pick an earlier `versionUuid` from `GET /api/v1/dashboards/$D/history` (newest first), and `POST /api/v1/dashboards/$D/rollback/$V` with `{}`. Dashboard-owned charts revert to that version's pipeline under a new `versionUuid`; space-owned charts are unchanged.
- **Agent.** Ask the agent about the chart by name. Its tool calls include `readContent` (`type: "composer_chart"`) and `runContentQuery` (`source.type: "chart"` for space-owned or `"dashboardChart"` for dashboard-owned, with `chartType: "composer_chart"`).
- **Promote.** Follow `Promote` in `dashboards-and-charts.md`: `promoteDiff` lists both owner types under `composerCharts` (`create`; a space-owned one has a non-null `data.spacePath`), and upstream tiles point at new uuids. A second `promoteDiff` reads `no changes`.
- **DB.** `composer_charts` (`dashboard_uuid` XOR `space_uuid` via `composer_charts_one_owner`, `deleted_at`, `search_vector`), `composer_chart_versions` (`pipeline`, `chart`), `dashboard_tile_composer_charts` (nullable `composer_chart_uuid`, `ON DELETE SET NULL`); a saved AI answer sets `ai_artifact_versions.saved_composer_chart_uuid`.

## Gotchas

- Add a dashboard-owned chart's tile straight after creating: the next dashboard save deletes dashboard-owned charts no dashboard version or open draft shows. Space-owned charts are not cleaned up by dashboard saves.
- Rollback restores only dashboard-owned chart versions current when the target dashboard version was saved, and re-runs save checks (an editor restoring a `sql` node gets 403 and nothing writes).
- Payloads are strict: unknown keys are refused, `nodeId` matches `^[a-zA-Z_][a-zA-Z0-9_]{0,62}$`, the terminal node must read every node, and `columns[].reference` takes the node's output column names (no dots). A mismatch is 400.
- `dashboardSlug` in `.composer.yml` is optional/nullable (`null` or omitted for space-owned charts; switching owner type between space and dashboard returns 400). Classic SQL charts (`/sqlRunner/saved`) take a different shape with `config.metadata.version`; keep the two apart.
- Ownership checks on run: a dashboard-owned chart returns 403 `This fusion query is not on that dashboard tile` for a wrong `tileUuid` and 400 `This fusion query belongs to the dashboard "<name>" (<uuid>). Run it through its tile on that dashboard.` on standalone `/query/composer-chart`. `GET /composer-charts/$CD` returns 200 with `owner.type: "dashboard"`, while its page reads `Fusion query not found`. A space-owned chart runs on both endpoints.
- Legacy `POST /api/v2/projects/$P/composer-charts/$C/run` is deprecated; use `/query/dashboard-composer-chart` and `/query/composer-chart`.
- With `compose-sql-runner` off, saved composer charts still run `sql`, `duckdb`, `semanticLayer` and `merge` nodes, but `python` nodes fail with 403 `python queries are not enabled` (and also need a configured Python sandbox). Check `GET /api/v2/projects/$P/query-sources`.
- With `composer-charts` off, dashboard tiles show `"This chart is not available here"` and Space/Omnibar/Recently deleted hide composer charts, but a space-owned chart's standalone page, `GET`, `/query/composer-chart`, `PATCH` and `DELETE` still work (`Ask AI Agent` hides).
- Embeds render the not-available tile. For a client older than 3.245.0, or an embed API call without a `Lightdash-Version` header, the API leaves `composer_chart` tiles out of the dashboard instead.
