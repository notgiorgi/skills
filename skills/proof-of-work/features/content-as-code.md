# Content as code

A user downloads a project's charts and dashboards as YAML with the `lightdash` CLI, edits the files, and uploads them back; the server creates, updates or skips each item and reports what it did. The browser also lets authors view saved YAML and upload files. The same documents are readable and writable over the `/api/v1/projects/{p}/code/...` endpoints the CLI calls.

## Sub-features

- `cac-download` writes `charts/<slug>.yml` and `dashboards/<slug>.yml` (SQL charts `<slug>.sql.yml`, composer charts `<slug>.composer.yml`) for a project or selected items.
- `cac-download-linked` a `--dashboards` download also writes the charts those dashboards use.
- `cac-upload-noop` an unedited upload changes nothing.
- `cac-upload-edit` an edited file updates the item and adds a version.
- `cac-upload-create` a file for a slug the project lacks creates the item.
- `cac-api-read` `GET .../code/charts|dashboards?ids=` returns the documents.
- `cac-api-write` `POST .../code/charts|dashboards/{slug}` upserts one document and reports the action.
- `cac-lint` `lightdash lint` validates local content and dbt model files without a server write.
- `cac-ui` shows saved YAML and opens a YAML upload dialog.

## How to get to it (user POV)

- Terminal: `lightdash download`, `lightdash upload`, `lightdash lint` (each takes `--help`).
- API: `/api/v1/projects/{projectUuid}/code/charts`, `/code/dashboards`, `/code/sqlCharts`, `/code/composerCharts` (`POST` to the same paths plus `/{slug}`), and `GET`/`POST /code/spaces`.
- Browser: `Dashboard actions` or classic `Chart actions` → `View as code` or `Upload content` (composer chart `Chart actions` has neither).

## Driving it

Preconditions:

- For CLI drives, use a build from the revision under proof: in a checkout at the env's served sha, `pnpm -F @lightdash/cli build`, then run `node packages/cli/dist/index.js`. Record its `--version`. Upload needs Node 24 or newer.
- Shell env: `export LIGHTDASH_URL="$ENV_URL" LIGHTDASH_API_KEY="$PAT" LIGHTDASH_PROJECT=3675b69e-8324-4110-bdca-059031aa8da3 HOME="$(mktemp -d)"`. The env vars override any saved `lightdash login`; the temp `HOME` keeps your own `~/.config/lightdash` out of the run.
- Inside the guest instead: `guest: cd /tmp && LIGHTDASH_URL=http://localhost:8080 LIGHTDASH_API_KEY=$PAT LIGHTDASH_PROJECT=$P lightdash download --path /tmp/cac`.
- Work in a proof-owned dashboard (create one per `dashboards-and-charts.md`) so uploads never touch seed content.

- **Browser YAML.** Open `View as code` and wait for the saved YAML and `Copy YAML`. In desktop view mode, an author with `create:ContentAsCode` can open `Upload content` and add space, classic chart and dashboard `.yml` or `.yaml` files (rejects `sql_chart` and `composer_chart`; classic charts upload with `force: true`). The dialog lists the target project and limits.
- **Download selected.** Run `node packages/cli/dist/index.js download --path ./cac --dashboards <dashboard-slug> --skip-spaces`. Exit 0; `./cac/dashboards/<dashboard-slug>.yml` exists plus one `./cac/charts/<chart-slug>.yml` per chart on it.
- **Download project.** Run `node packages/cli/dist/index.js download --path ./cac-all`. Exit 0; the summary counts charts and dashboards; spot-check a known slug such as `charts/how-much-revenue-do-we-have-per-payment-method.yml`.
- **No-op upload.** Run `node packages/cli/dist/index.js upload --path ./cac --skip-spaces`. Exit 0 with `All content was skipped (no local changes detected)` (the `Total ...` and `All content ...` lines print when stderr is not a terminal; in a terminal set `CI=true`). Server side: `GET /api/v1/saved/$C/history` length unchanged.
- **Edited upload.** Wait 31 s after download, change `name:` in `charts/<chart-slug>.yml`, rerun upload. Output shows `Total charts updated: 1`; `curl -H "Authorization: ApiKey $PAT" "$ENV_URL/api/v1/saved/$C"` returns the new name and `/history` gained one version.
- **Forced upload.** Add `--force` (optionally `--charts <slug>` / `--dashboards <slug> --include-charts`) to send files regardless of mtime. Use it for an immediate edit or a fresh target project.
- **Round trip.** Download again into a new path with the same flags (`--skip-spaces`, filters) and `diff -r -x .lightdash-metadata.json` against the edited copy: no differences, except that renaming a chart also changes its `chartName` in the dashboard file.
- **API read.** `curl -H "Authorization: ApiKey $PAT" "$ENV_URL/api/v1/projects/$P/code/charts?ids=<chart-slug>"` returns `results.charts[0]` (same fields as the YAML, no uuid; resolve uuids by slug) and `results.missingIds` for unknown slugs. Repeat `ids=` per slug: `ids=a,b` is read as one slug; `code/dashboards?ids=<dashboard-slug>` likewise (`code/composerCharts?ids=` matches slugs only).
- **API write.** POST the document read above, as JSON, to `$ENV_URL/api/v1/projects/$P/code/charts/<chart-slug>` (`-H 'Content-Type: application/json'`). 200 with `results.charts[0].action` one of `no changes`, `create`, `update`; `results.dashboards[]` and `results.spaces[]` report side effects. The unchanged check compares `updatedAt`, `name`, `description`, `slug` (plus `data_app_viz` binding changes): a body that changes only `chartConfig` or `metricQuery` returns `no changes` and writes nothing; add `"force": true` to apply it. `/code/composerCharts/{slug}` returns flat `{action, composerChartUuid}`, takes no `force`, supports both dashboard-owned (`dashboardSlug` set) and space-owned (`dashboardSlug` null/omitted, `spaceSlug` required), and compares `name`, `description`, `pipeline`, `chart` (plus `spaceSlug` for space-owned only — changing `spaceSlug` moves it with `action: "update"` and no new version; switching owner type returns 400). `GET` and unchanged `POST /code/composerCharts` work with `composer-charts` off, while create/update/move 403. `/code/charts/{slug}` refuses a composer document with 400.
- **Lint.** `node packages/cli/dist/index.js lint --path ./cac` exits 0 for valid `.yml` files (including `.composer.yml`; ignores `.space.yml` and rejects `.yaml` content files) and 2 naming the file and field for an invalid one.
- **Second side.** Pair every CLI claim with server state: `GET /api/v1/saved/$C/history`, `GET /api/v1/dashboards/$D/history`, the chart or dashboard page in the browser, or `guest: runuser -u postgres -- psql -d postgres -XAt -c "select count(*) from saved_queries_versions v join saved_queries q using (saved_query_id) where q.slug='<chart-slug>'"`.

## Gotchas

- The upload skips a file whose mtime is within 30 s of its download time (kept in `<path>/.lightdash-metadata.json`): an immediate edit looks unchanged. Wait, `touch` the file later, or pass `--force`.
- `upload --dashboards <slug>` alone skips every chart file, edited or not; add `--include-charts` (or list them with `--charts`) to send the dashboard's charts.
- `--force` re-sends unchanged content; a forced classic chart upload turns `no changes` into `update` and appends an identical version. Composer charts ignore it. Measure no-op behaviour without `--force`.
- An identical dashboard upload reports `update` and appends a dashboard version, while its charts report `no changes`. Compare history counts, not the action label, before calling a no-op a regression.
- A classic chart with no description never reads `no changes` from the API write: an identical document returns `update` and appends a version. Use a chart with a description for no-op checks.
- The guest's `lightdash` is rebuilt only when `packages/cli/**` changes; a change in `packages/common` alone leaves it on the old schema. Build from the checkout when common changed.
- The published npm CLI differs from the checkout build; name which one produced each transcript.
- CLI output and server errors call composer charts fusion queries (`Skipped fusion query ...`); the `.composer.yml` extension and `/code/composerCharts` routes keep the old name.
- Seed charts are shared fixtures: upload only into proof-owned dashboards and spaces, and delete them at cleanup.
