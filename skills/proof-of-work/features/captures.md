# Captures

A user exports a dashboard as an image or PDF, schedules or sends a delivery with an image or PDF attached, or has a data app delivered as a PDF. Each capture runs the page in the headless browser, signed in through a short-lived capture session: a single-use login grant turns into a session marked with a fixed expiry, which the app deletes when the attempt ends. Slack link unfurls use the same capture path (`slack.md`).

## Sub-features

- `cap-dash-export` exports a dashboard as an image or PDF.
- `cap-chart-export` renders one saved chart as a PNG.
- `cap-delivery` sends an image or PDF delivery by email, scheduled or with Send now.
- `cap-app-pdf` delivers a data app as a PDF, when the app registers a PDF builder.
- `cap-session` mints the capture session the headless browser signs in with, marks it, and tears it down.

## How to get to it (user POV)

- Dashboard: `Dashboard actions` > `Export dashboard`, pick Image or PDF in `Export format`, then `Export dashboard` / `Export PDF`.
- Deliveries: `Dashboard actions` > `Scheduled deliveries` (or the chart's `Scheduled deliveries`), format Image or PDF, an email target, then Send now on the saved row or in the unsaved form.
- Data app: `App actions` > `Schedule delivery`, format PDF.
- The page being captured is the minimal page (`dash-minimal` in `dashboards-and-charts.md`).

## Driving it

Preconditions:

- `P=3675b69e-8324-4110-bdca-059031aa8da3`, `H=(-H "Authorization: ApiKey $PAT" -H 'Content-Type: application/json')`, `D` = `Jaffle dashboard` (`dashboards-and-charts.md`), `C` a saved chart on it.
- The server has `HEADLESS_BROWSER_TOKEN` (previews set it). Without it every capture and the headless login return 503 `Image and PDF exports are temporarily unavailable`.
- Seed admin user uuid: `b264d83a-9000-426a-85ec-3f9c20f368ce`.

- **Dashboard export.** `POST /api/v2/dashboards/$D/exports` with `{"format":"image"}` or `{"format":"pdf"}` returns `results.jobId`; poll `GET /api/v1/schedulers/job/$JOB/status` until `completed`. The image's `results.details.url` is `$ENV_URL/api/v1/file/<id>`, which needs the PAT header (404 without); the PDF's is a presigned storage URL. `?projectUuid=` is read only with an embed token.
- **Chart export.** `POST /api/v1/saved/$C/export` with `{}` is synchronous: `results` is the PNG URL (`/api/v1/slack/preview/<id>`, a 302 to storage: `curl -L`). No job.
- **Delivery.** `POST /api/v1/dashboards/$D/schedulers` with `{"name":"Proof delivery","format":"image","cron":"0 9 * * 1","timezone":"UTC","enabled":true,"options":{},"targets":[{"recipient":"proof@example.com"}],"filters":[],"includeLinks":true,"notificationFrequency":null,"thresholds":[]}` returns `results.schedulerUuid` (`$S`). Send now on the saved row is `POST /api/v1/schedulers/$S/send` with `{}`; the form's Send now posts the unsaved delivery body to `POST /api/v1/schedulers/send`. Both return `results.jobId`. The mail lands in Mailpit: `guest: curl -s localhost:8025/api/v1/messages` lists it by `Subject` (the delivery name) and `To`. Delete with `DELETE /api/v1/schedulers/$S`.
- **Capture session by hand.** [`../scripts/guest-capture-session`](../scripts/guest-capture-session) runs in the guest (base64 it into an `exec` command) and does what the app does for each attempt: inserts a `headless_browser_login_grants` row (sha256 of a 43-character base64url token, 60 s expiry), posts the token to `/api/v1/headless-browser/login`, reads the session's marks, calls each `METHOD PATH [JSON]` line from stdin with that session's cookie, deletes the `sessions` row and calls `GET /api/v1/user` again. It never prints the cookie. On main: `login 200`, `marks captureExpiresAt=true headlessServiceAccount=false expired=<+15 min>`, reads 200, `GET /api/v1/user` 401 after teardown; a second login with the same token is 403. For a service-account capture pass the service account's user uuid (needs a licence): the marks read `headlessServiceAccount=true`.
- **Session during a real capture.** While an export job runs, `guest: runuser -u postgres -- psql -d postgres -XAt -c "select sid, expired from sessions where sess ? 'captureExpiresAt'"` shows its session; it is gone after `completed`. The log line `Headless browser login successful for user <uuid>` (`guest: grep ... /var/log/rainbow/dev.log`) appears once per attempt.

## Gotchas

- Mint a capture session with `guest-capture-session`, not from unit tests: refusal and teardown claims need the real login route and session row.
- Every probe line runs as the capture actor. Writes succeed on main, so probe writes only against proof-owned content and remove what they create.
- A session past `captureExpiresAt` is destroyed on its next request, which answers 401 `This session has expired`.
- Retries mint a new session each (up to `HEADLESS_BROWSER_MAX_SCREENSHOT_RETRIES`).
- Embed captures sign in with the embed token, not a capture session.
- Loom and other hosts outside `[[egress.allow]]` render as broken tiles in captures.
