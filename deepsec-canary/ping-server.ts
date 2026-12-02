// Canary for testing deepsec PR review. Intentionally vulnerable; do not merge.
import { exec } from "node:child_process";
import http from "node:http";

http
  .createServer((req, res) => {
    const url = new URL(req.url ?? "/", "http://localhost");
    const host = url.searchParams.get("host") ?? "localhost";
    exec(`ping -c 1 ${host}`, (_err, stdout) => res.end(stdout));
  })
  .listen(8080);
