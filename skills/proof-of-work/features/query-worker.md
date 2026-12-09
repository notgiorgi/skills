# Async query worker

With NATS enabled, the API inserts a query into `query_history` as `pending`, publishes a job on the JetStream subject `warehouse.query.jobs`, sets the row `queued` and returns the query uuid. A separate `natsWorker` process fetches the job, reads the row, claims it (`pending` or `queued` → `executing`, setting `processing_started_at`), runs it against the warehouse, stores the results and acks; the client polls until the status is `ready`, `error`, `expired` or `cancelled`. Previews run every query inside the API instead: `rainbow.toml` declares no NATS service, and `natsWorker.ts` does not start under the preview's `CI=true`. [`../scripts/query-worker`](../scripts/query-worker) adds both for a proof.

## Sub-features

- `qw-run` a query submitted through the product completes through the worker.
- `qw-preclaim` the worker fetches a job and fails before its claim (here, an app-database pool timeout), and the user sees `This query failed to start. Try again.`
- `qw-disposition` how the worker settles the message after a failure, and what the consumer then delivers.

## How to get to it (user POV)

- Any chart, dashboard tile, Explore or SQL runner run: the page posts to `/api/v2/projects/$P/query/<kind>` (`chart`, `dashboard-chart`, `metric-query`, `sql`, ...) for a `queryUuid`, then polls `GET /api/v2/projects/$P/query/<queryUuid>?page=1&pageSize=<n>` until `status` leaves `pending`/`queued`/`executing`.
- No settings page: the worker is infrastructure, seen only through the poll, `query_history` and the worker log.

## Driving it

Preconditions:

- `QW=<absolute-skill-path>/scripts/query-worker`, run on the host with `executor` on `PATH`; every subcommand takes the env name. `$QW --help` lists the options.
- An env this proof owns: setup restarts its API.

- **Setup.** `$QW setup <env>` pushes `nats-server` 2.11.17 into the guest (100 `exec` chunks: guest egress refuses GitHub release assets), starts units `pow-nats` (client `127.0.0.1:4222`, monitor `:8222`, spool `/opt/pow-query-worker/jetstream`) and `pow-query-worker` (`natsWorker.ts --stream warehouse`, health `:8082`), adds the drop-in `rainbow-dev.service.d/pow-query-worker.conf` (`NATS_ENABLED`, `NATS_URL`), restarts the API, waits for all three to answer health, then runs one chart query and exits non-zero unless it polls `ready` and the worker log shows `completed query job` for it. The worker runs with `--concurrency 2`, `--pool 1` (its app-DB pool), `--acquire-timeout-ms 3000` and application name `pow-query-worker` unless told otherwise; the product's own defaults are concurrency 1 and a 30 s acquire timeout. `--set NAME=value` adds worker env. About a minute; re-run it after every redeploy.
- **Run a query.** `$QW submit <env> --wait 30` posts `/query/chart` for the seed chart `How much revenue do we have per payment method?` (`--chart <uuid>` for another) with `invalidateCache: true`, then prints the uuid, the poll, the row and the worker log lines that name it. Without `--wait` it prints the uuid only. Queries from the browser or other routes take the same path, except one the results cache answers: the API returns it without a job.
- **Fail before the claim.** `$QW hold <env> <seconds>` installs a one-shot `BEFORE UPDATE` trigger on `query_history` that sleeps `<seconds>` in the worker's first claim (only for application name `pow-query-worker`), submits a blocker query and returns once the worker's only connection sleeps, printing `blockerQueryUuid` and `heldUntil`. Every job the worker fetches before `heldUntil` times out acquiring a connection before its claim; the API keeps serving. Submit the target query right after (`$QW submit <env>`, or the product route the claim names), then wait past `heldUntil` and read the evidence. The blocker itself completes `ready` when the hold ends. A later `hold` re-arms it. The outcome depends on when the hold ends, so set up with `--acquire-timeout-ms 10000`:
  - `$QW hold <env> 30 && $QW submit <env> --wait 50`: the poll ends `error` with `This query failed to start. Try again.`, `errored_at` set and `processing_started_at` null.
  - `$QW hold <env> 60 && $QW submit <env> --wait 75`: the worker cannot write that status either, logs `NATS query status write failed`, and the row stays `queued`.
- **Read the evidence.** `$QW status <env> [<query-uuid>]` prints unit states, health, the API's and worker's `NATS_*`/pool env (`apiEnv`, `workerEnv`), the worker's DB connections (`wait: "PgSleep"` while held), one line per JetStream consumer, and with a uuid its poll, row and worker log.
  - Worker log: `guest: journalctl -u pow-query-worker -o cat`, JSON lines; it outlives cleanup. Per job: `Worker worker-warehouse-<n> started query job <jobId> on warehouse.query.jobs`, then `... completed query job ...` (acked), or `... failed query job ...: <error>` followed, after the status write, by the disposition line `{"level":"warn","message":"NATS query message disposition","queryUuid":"...","action":"term","deliveryCount":1,"reason":"KnexTimeoutError"}`. A redelivery logs `NATS query message redelivered` with its `deliveryCount`.
  - Row: `query_history` columns `status`, `error`, `errored_at`, `processing_started_at` (set by the claim, by the API itself on a results-cache hit while NATS is on, and on queue expiry; null for a query the API runs with NATS off), `results_created_at`, `created_at`, `context`.
  - JetStream: `guest: curl -s 'localhost:8222/jsz?consumers=true&config=true'`, stream `WAREHOUSE_QUERY_JOBS`, durable `worker-warehouse`: `delivered.consumer_seq`, `ack_floor.consumer_seq`, `num_ack_pending`, `num_pending`, `num_redelivered`, `config.max_deliver`, `config.ack_wait`, and the stream's `state.messages`.
- **Cleanup.** `$QW cleanup <env>` drops the trigger, function and sequence, removes the drop-in and both units and `/opt/pow-query-worker`, restarts the API, and prints `clean: ...` (exit 0) or `left behind:` and each leftover (exit 1). Confirm with `$QW status <env>`: both units `inactive`, `apiEnv` without `NATS_*`, `trigger: "0"`; and `$QW submit <env> --wait 15` reaches `ready` with `processing_started_at: null`.

## Gotchas

- `set_env` cannot turn on `NATS_ENABLED` (see Settings in `../references/lightdash.md`); the drop-in does. The worker unit passes its env through `/usr/bin/env` in `ExecStart`, because systemd lets `EnvironmentFile` (`/etc/lightdash.env`, which holds `CI=true`) override `Environment=`.
- The worker loads source with `tsx` when it starts, so after a redeploy it runs the old revision until setup runs again; a re-forked guest has no units at all.
- The stream and its consumer live in memory and setup restarts `pow-nats`, so every setup recreates both from the revision's config (`max_deliver`, `ack_wait`) and drops jobs not yet delivered. With `max_deliver` 1 a message is delivered once whatever its disposition; an acked or terminated one leaves the stream's `messages` count. Baselines before `1535a7fcbe` NAK a pre-claim failure instead, which leaves the message in that count and the row `queued`.
- A job whose warehouse query errors after the claim still logs `completed query job` and is acked: the error is on the row and in the poll.
- A pre-claim failure logs `failed query job` about two acquire timeouts (6 s with setup's default) after `started`. The status write then waits up to one more timeout: the row reaches `error` only when the hold ends between two and three timeouts after `started`.
- A row older than `NATS_QUEUE_TIMEOUT_MS` (default 180000) when the worker reaches its claim becomes `expired` instead of running; with holds near that length, set it with `--set`.
- Every job the worker fetches while held fails, including ones an open browser tab triggers. Cleanup during a hold terminates the held connection, so the blocker's claim fails and its row stays `queued`: let the hold end first when the blocker matters.
- `hold` refuses unless the worker runs with `--pool 1` and `--concurrency` of at least 2 (the defaults).
- Only the warehouse stream gets a worker. DuckDB and external-source jobs find no stream and the API runs them itself. Pre-aggregate and materialization jobs have no such fallback: their row goes `error` with `Failed to enqueue ...`, which matters only on an env with pre-aggregates enabled. `--streams` starts more, unproven on previews.
