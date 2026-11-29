# Semantic Layer

A project member browses the published semantic layer by kind and source (warehouse models, virtual views, external files, live data sources), opens an explore, and inspects its fields and their descriptions. Kinds, sources, explores and fields have their own URLs.

## Sub-features

- `layer-sources` lists the project's source kinds (`PostgreSQL` under `/kinds/modelled`, plus `Live data sources` under `/kinds/live` and `External sources` under `/kinds/files`; see [`live-data-sources.md`](live-data-sources.md)).
- `layer-explore` opens an explore's `Fields` (and `Lineage` for modelled explores) view.
- `layer-field` opens a field's details from the list.

## How to get to it (user POV)

- `Browse` → `Semantic Layer` (or sidebar `Explore` → `Semantic layer` when `left-navigation` is on), or `$ENV_URL/projects/$P/semantic-layer` (`$P` must be a project UUID, not a slug).

## Driving it

Preconditions:

- Sign in as a user who can view the project. The preview's Jaffle shop seed has a PostgreSQL source with an `Orders` explore.

- **Browse.** Select `PostgreSQL` in the `Semantic Layer` tree (URL ends `/semantic-layer/kinds/modelled`), then `Orders` (`/semantic-layer/explores/orders`). The `Fields` tab (alongside `Lineage` on modelled explores; non-modelled explores omit the tab bar) lists `Dimensions` and `Metrics` with their descriptions.
- **Inspect a field.** Select `Status`. The detail dialog names the field `String dimension in Orders`. The URL ends in `/semantic-layer/explores/orders/fields/orders_status`.

## Gotchas

- The seed's dbt connection is read-only: for users with `manage:DeployProject` (admin/developer) and `semantic-studio-editing` on (preview default), a `role="note"` bar above the tree reads `Read-only. This dbt connection can't be written to.`. Viewers and editors do not see that note; the published field list is available to all.
- Passing a project slug instead of a UUID to `/projects/$P/semantic-layer` breaks permission and status calls.
