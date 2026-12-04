# Semantic Layer

A project member browses the published semantic layer in a workspace: a sidebar of sources, models, virtual views and warehouse tables beside the open item. A model opens as one list of fields, and a field expands in place to its description and SQL. Sources and models have their own URLs.

## Sub-features

- `layer-sources` lists the project's sources: `PostgreSQL`, plus `Live sources` ([`live-data-sources.md`](live-data-sources.md)) and `External sources` once the project has one.
- `layer-explore` opens a model's `Fields` (and `Lineage` for modelled explores) view.
- `layer-field` expands a field's details in the list.

## How to get to it (user POV)

- `Browse` → `Semantic Layer` (or sidebar `Explore` → `Semantic layer` when `left-navigation` is on), or `$ENV_URL/projects/$P/semantic-layer` (`$P` must be a project UUID, not a slug).

## Driving it

Preconditions:

- Sign in as a user who can view the project. The preview's Jaffle shop seed has a PostgreSQL source with an `Orders` model.

- **Browse.** Under `Models` in the sidebar, select `Orders` (`/semantic-layer/explores/orders`). `Fields` has `aria-current="page"`, and `Lineage` beside it opens `?view=lineage`.
- **Inspect a field.** Type `status` in the `Filter <n> fields` input, then click `[data-field="orders_status"] > button`. It turns `aria-expanded="true"` and shows the field's description beneath; the URL stays the same.
- **Warehouse tables.** Select `PostgreSQL` (`/semantic-layer/kinds/modelled`) for the warehouse's schemas, or open `Tables` in the sidebar. Both need SQL Runner access: a viewer has no `Tables`.

## Gotchas

- The seed's dbt connection is read-only: for users with `manage:DeployProject` (admin/developer) and `semantic-studio-editing` on (preview default), a `role="note"` bar across the top reads `Read-only. This dbt connection can't be written to.`. Viewers and editors do not see that note; the published field list is available to all.
- A field URL (`/explores/orders/fields/orders_status`) opens the model with no field expanded.
- Passing a project slug instead of a UUID to `/projects/$P/semantic-layer` breaks permission and status calls.
