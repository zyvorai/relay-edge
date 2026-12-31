# relay-edge overview

Recent changes, the control rooms, how events reach Relay, the simulators, end-to-end scripts and deployment.

[Back to the README](https://github.com/zyvorai/relay-edge#readme)

## What's new

| | |
|---|---|
| **Deterministic runs, journal, replay, chaos** (not in a GitHub release yet) | `EDGE_SIM_SEED` / `POST /v1/sim/seed` for reproducible simulators, a CloudEvents/NDJSON event journal, time-scaled replay with deterministic idempotency keys, and seeded drop/duplicate/delay fault injection. [docs/REPLAY.md](REPLAY.md), [docs/RESEARCH.md](RESEARCH.md). |
| **Rate limiting and auth-on deploys** (not in a GitHub release yet) | Per-client-IP token bucket ahead of auth (`EDGE_RATE_LIMIT_RPS`); `deploy-remote.sh` now generates `EDGE_API_TOKEN` and sets `EDGE_REQUIRE_AUTH=1` by default. |
| **Prometheus and structured logs** (not in a GitHub release yet) | `/metrics` on `prometheus/client_golang` with a request-duration histogram, `log/slog` with `EDGE_LOG_FORMAT=json`, plus a reference Grafana dashboard and alerts. |
| **Scheduled backups and rollback** (not in a GitHub release yet) | A systemd backup timer, an opt-in Helm backup CronJob, and `scripts/rollback-remote.sh`. |
| **Live streams fixed** (not in a GitHub release yet) | The firewater, fleet and remote-edge SSE streams now flush to real clients. |
| **Production polish** (0.1.2) | Request body caps, graceful drain on shutdown, fsync'd JSON stores, Helm `networkPolicy.enabled`, cosign-signed `SHA256SUMS`. |

Full history: [CHANGELOG.md](https://github.com/zyvorai/relay-edge/blob/main/CHANGELOG.md).

---

## Why relay-edge

| When this happens… | relay-edge gives you… |
|---|---|
| You need to develop or demo against Relay and there is no IoT hardware on your desk | Four simulators (farm, firewater, remote-edge, fleet) that publish realistic events in minutes |
| Raw events arrive without the context operators need to act | Every event stamped with season, site, zone, recipients and a verification probe before Relay sees it |
| Your sites already speak Google Pub/Sub | Publish through relay-pubsub, or set `GATEWAY_BASE_URL=` and post straight to Relay's `POST /v1/events` |
| You want to prove the whole loop, not just a publish | Event-matrix and full-stack e2e scripts from all four families through Relay's Accept → Notify → Ack → Act → Verify |
| You need a reproducible run, or want to replay a recording or inject publish faults against Relay | Seeded simulators, an exportable journal (NDJSON or CloudEvents 1.0), idempotent time-scaled replay and seeded chaos: [REPLAY](REPLAY.md) |
| Someone has to watch the scenario run | Browser control rooms at `/ui` with live SSE streams |
| A lab tool has to survive a real site | Bearer auth, self-signed HTTPS by default, rate limiting, Prometheus metrics, backups and a [PRODUCTION](PRODUCTION.md) checklist |

![Capabilities at a glance: Model, Simulate, Publish, Operate](ux/readme-capabilities.jpg)

---

## See it live

Real screenshots of the embedded `/ui` control rooms.

<table>
<tr>
<td width="50%">

**[`/ui`](https://127.0.0.1:18086/ui) — home & lab**
<img src="assets/ux/00-overview.png" alt="relay-edge home control room">

</td>
<td width="50%">

**[`/ui/firewater.html`](https://127.0.0.1:18086/ui/firewater.html) — fire-water plant**
<img src="assets/ux/01-firewater.png" alt="relay-edge firewater simulator">

</td>
</tr>
<tr>
<td width="50%">

**[`/ui/fleet.html`](https://127.0.0.1:18086/ui/fleet.html) — 77 devices, 18 edge classes**
<img src="assets/ux/03-fleet.png" alt="relay-edge fleet simulator">

</td>
<td width="50%">

**[`/ui/remote-edge.html`](https://127.0.0.1:18086/ui/remote-edge.html) — distributed site NOC**
<img src="assets/ux/04-remote-edge.png" alt="relay-edge remote-edge simulator">

</td>
</tr>
<tr>
<td colspan="2">

**[`/ui/docs.html`](https://127.0.0.1:18086/ui/docs.html) — docs & stack test results**
<img src="assets/ux/02-docs.png" alt="relay-edge docs control room">

</td>
</tr>
</table>

---

## How it fits together

![relay-edge stamps, Relay runs the loop](ux/readme-how-it-works.jpg)

Relay runs the durable loop: **Accept → Notify → Ack → Act → Verify**.
relay-edge runs everything **before** Accept: seasons, sites, zones, devices, contacts, telemetry probes, and simulators that publish stamped events into Relay — via [relay-pubsub](https://github.com/zyvorai/relay-pubsub) or direct.

At sites that also run **Zynera**, Relay can optionally gate critical acts behind Zynera **Decision Records** (human freeze/attest). relay-edge only publishes events — it never calls Zynera. → [docs/ZYNERA.md](ZYNERA.md)

| Layer | Repo | Role at the edge |
|-------|------|------------------|
| **relay-edge** | this repo | Stamp domain context · simulators · `/ui` control rooms |
| **relay-pubsub** | [relay-pubsub](https://github.com/zyvorai/relay-pubsub) | Google Pub/Sub wire → Relay (optional but preferred) |
| **Relay** | relay | Notify · Ack · Act · Verify · policies |
| **Zynera** | Zynera | GPU/AI/K8s at edge sites · optional Decision Records |

**Two “edges”:** Zynera edge = where AI workloads run. relay-edge = where operational events get stamped and published. Same physical site, different jobs.

```text
 ┌──────────────────────────────────────────────────────────────────────┐
 │  Zynera edge site (optional)                                          │
 │  Zynera :30631 — GPUs · federation · Zeus · Decision Records          │
 │  relay-edge :18086 — farm · firewater · remote-edge · fleet · /ui      │
 └───────────────────────────────┬──────────────────────────────────────┘
                                 │ stamp + publish
              ┌──────────────────┴──────────────────┐
              ▼                                     ▼
   GATEWAY_BASE_URL set                  GATEWAY_BASE_URL empty
   relay-pubsub :8081                    POST /v1/events (direct)
              │                                     │
              └──────────────────┬──────────────────┘
                                 ▼
                          Zyvor Relay (:8443 or :18080)
                          Accept → Notify → Ack → Act → Verify
                          optional: Zynera approval before Act
```

---

## Quickstart

```bash
go test ./...
make build
make ci            # gofmt, vet, tests, build
make help
go run ./cmd/relay-edge   # HTTPS by default (self-signed under ./data/tls)
# open https://127.0.0.1:18086/ui/  (accept certificate warning)
# EDGE_TLS=0 for plain HTTP
```

| Browser | Control room |
|---------|--------------|
| [https://127.0.0.1:18086/ui](https://127.0.0.1:18086/ui) | Home · configure · lab · logs |
| [https://127.0.0.1:18086/ui/firewater.html](https://127.0.0.1:18086/ui/firewater.html) | Fire-water plant |
| [https://127.0.0.1:18086/ui/remote-edge.html](https://127.0.0.1:18086/ui/remote-edge.html) | Remote edge NOC |
| [https://127.0.0.1:18086/ui/fleet.html](https://127.0.0.1:18086/ui/fleet.html) | All edge classes |
| [https://127.0.0.1:18086/ui/docs.html](https://127.0.0.1:18086/ui/docs.html) | Docs & stack test results |

```bash
./scripts/smoke.sh              # farm lifecycle (publish steps need a Relay)
./scripts/smoke-firewater.sh    # industrial plant
./scripts/smoke-remote-edge.sh  # remote-edge scenarios
./scripts/smoke-fleet.sh        # fleet catalog + blackout / amr_lost
make smoke-all                  # all four (EDGE=http://127.0.0.1:18086)
./scripts/e2e-direct-relay.sh   # direct Relay — expanded scenarios (no pubsub)
```

**First time?** → [docs/GETTING_STARTED.md](GETTING_STARTED.md)

---

## Publish into Relay

Peers may be remote — set URLs to the hosts where those services listen (not laptop `127.0.0.1` unless everything is local).

### Via relay-pubsub (production)

```bash
export GATEWAY_BASE_URL=https://<pubsub-host>:8081
export RELAY_AUTH_TOKEN=<jwt>
export RELAY_TLS_INSECURE=1
go run ./cmd/relay-edge
```

In any UI: **Seed plant inventory** → **Publish into Relay** → scenario.

### Direct to Relay (minimal stack)

```bash
export GATEWAY_BASE_URL=
export RELAY_BASE_URL=https://<relay-host>:8443   # or :18080
export RELAY_AUTH_TOKEN=<jwt>
export RELAY_TLS_INSECURE=1
go run ./cmd/relay-edge
```

Responses show `"path": "relay"` when events hit Relay natively. → [docs/RELAY.md](RELAY.md)

---

## Event families

| Family | Count | Example types |
|--------|-------|---------------|
| **Farm** | 10 | `irrigation.required`, `crop.advisory`, `frost.alert` |
| **Firewater / edge** | 20+ | `firewater.tank.low`, `edge.comms.down`, `edge.vision.fire` |
| **Remote edge** | 6 | `remote-edge.link.offline`, `remote-edge.galleon.thermal` |
| **Fleet** | 6 | `fleet.power.island`, `fleet.robot.lost` |

Integration gate (all four families → relay-pubsub → Relay):

```bash
BASE=https://<relay>:8443 GATEWAY=https://<gateway>:8081 EDGE=https://<edge>:18086 \
  ./scripts/e2e-events-matrix.sh
# One lab setup uses Relay :18080 — see config/lab-stack-175.env.example
```

**Direct to Relay** (no relay-pubsub — edge `POST /v1/events`):

```bash
BASE=https://<relay>:8443 EDGE=https://<edge>:18086 RELAY_AUTH_TOKEN=<jwt> \
  ./scripts/e2e-direct-relay.sh
```

See [config/lab-direct.env.example](https://github.com/zyvorai/relay-edge/blob/main/config/lab-direct.env.example) and [docs/RELAY.md](RELAY.md#try-direct-mode-locally). One-liner: `./scripts/e2e-direct-stack.sh`.

---

## Simulate full stack

When Relay, relay-pubsub, and relay-edge are running (**any may be remote**; Zynera optional):

```bash
cp config/lab-stack.env.example config/lab-stack.env
# BASE / GATEWAY / EDGE = reachable host URLs (not 127.0.0.1 from your laptop)
# or: cp config/lab-stack-175.env.example config/lab-stack-175.env
# fill RELAY_AUTH_TOKEN; ZYNERA_* only if Zynera is deployed

set -a && source config/lab-stack.env && set +a
./scripts/e2e-stack.sh              # no Zynera required
# ./scripts/e2e-zynera-stack.sh     # when Zynera is co-located
```

→ [Integration guide](INTEGRATION.md#simulate-all-one-command)

**Verified on lab** (2026-08-29): two lab hosts — gateway e2e **PASS** (farm Act `rpg_*` included) — see [docs/TEST_RESULTS.md](TEST_RESULTS.md) or `/ui/docs.html`.

---

## Zynera + decision-making

relay-edge **publishes** stamped events. **Relay** runs the loop. **Zynera** (external sibling repo) holds optional human approval records.

→ **[Integration guide](INTEGRATION.md)** — architecture, glossary, simulation scripts

```text
relay-edge event
  → Relay Accept → Notify → Ack
  → [native] operator approve in Relay → Act → Verify
  → [forge]  Relay opens Decision Record → human freeze/attest in Zeus → Act → Verify
```

Configure on **Relay** (not relay-edge):

```bash
RELAY_FORGE_BASE_URL=http://<zynera-host>:30631
RELAY_FORGE_API_KEY=<zynera-api-gateway-secret>
```

---

## Deploy

| Target | Command |
|--------|---------|
| **Local** | `go run ./cmd/relay-edge`, or `make build` then `./bin/relay-edge` |
| **Linux host** | `./scripts/deploy-remote.sh <HOST> [USER]` (systemd or nohup) |
| **Container** | `ghcr.io/zyvorai/relay-edge:latest` |
| **Kubernetes** | `./deploy/scripts/deploy-k8s-remote.sh <HOST> [USER]` |

k8s deploys **relay-edge + relay-pubsub** together (self-signed HTTPS). → [docs/DEPLOYMENT.md](DEPLOYMENT.md)

**Lab deploy:** Relay, pubsub, and edge may each be on a different host. From your laptop, e2e uses remote `BASE`/`GATEWAY`/`EDGE` — never `127.0.0.1`. Example all-on-one boxes:

| Lab host | Relay | pubsub | console | edge |
|----------|-------|--------|---------|------|
| `<ephemeral-ip>` | `:8443` | `:8081` | `:8082` | `:18086` |
| `<ephemeral-ip>` | `:18080` | `:8081` | `:8082` | `:18086` |

Optional Zynera on a site: UI `:30862`, gateway `:30631`.

---

## Configuration

Full reference → **[docs/CONFIGURATION.md](CONFIGURATION.md)**

| Variable | Default | Purpose |
|----------|---------|---------|
| `EDGE_HTTP_ADDR` | `:18086` | Listen address |
| `EDGE_DATA_DIR` | `./data` | JSON stores (seasons, sites, zones, devices, contacts) |
| `EDGE_TLS` | `1` | `1` = self-signed HTTPS for API + UIs (code default; set `0` for plain HTTP) |
| `EDGE_TLS_CERT` / `EDGE_TLS_KEY` / `EDGE_TLS_SAN` | see docs | TLS paths and SANs |
| `EDGE_API_TOKEN` | _(unset)_ | Bearer auth for `/v1/*` (see [PRODUCTION](PRODUCTION.md)) |
| `EDGE_REQUIRE_AUTH` | `0` | Fail start if API token missing |
| `EDGE_MAX_BODY_BYTES` | `8388608` (8 MiB) | Cap for POST/PUT/PATCH bodies (413 when exceeded) |
| `EDGE_RATE_LIMIT_RPS` | `0` (disabled) | Per-client-IP requests/sec; `0` disables rate limiting |
| `EDGE_RATE_LIMIT_BURST` | `20` | Token-bucket burst size |
| `EDGE_SIM_SEED` | _(unset)_ | Integer seed for deterministic simulators |
| `EDGE_JOURNAL_MAX` | `5000` | Publish journal ring size (max 100000) |
| `EDGE_LOG_FORMAT` | `text` | `text` or `json` (structured logs for aggregators) |
| `EDGE_ENABLED_FAMILIES` | _(all)_ | Optional comma list: `farm`, `firewater`, `remote-edge`, `fleet`. When set, **only** listed families mount (including farm). |
| `GATEWAY_BASE_URL` | `https://127.0.0.1:8081` if **unset** | Local default only. Remote pubsub: `https://<host>:8081`. For **direct Relay**, set explicitly empty: `export GATEWAY_BASE_URL=` (unset ≠ direct) |
| `GATEWAY_AUTH_TOKEN` | — | Optional gateway JWT |
| `RELAY_BASE_URL` | `https://127.0.0.1:18080` | Direct path to Relay host (`:8443` / `:18080`). Remote OK. |
| `RELAY_AUTH_TOKEN` | — | JWT (sync with pubsub + Relay) |
| `RELAY_TLS_INSECURE` | `1` | Trust self-signed TLS (lab) |
| `FASAL_GCP_PROJECT` | `fasal-onprem` | GCP project in gateway publish URL |

---

## Part of the Zyvor stack

| Project | Role |
|---------|------|
| **relay** | Control plane — Accept → Notify → Ack → Act → Verify |
| **[relay-pubsub](https://github.com/zyvorai/relay-pubsub)** | Google Pub/Sub compatibility at the edge |
| **relay-edge** (here) | Domain, simulators, stamped publishes |
| **Zynera** | AI/K8s at edge; Decision Records via Relay |

→ [zyvor.dev](https://zyvor.dev)

---

## Optional: Gateway API front door (Setura)

Besides the classic Ingress, the Helm chart can expose the service through a [Setura](https://github.com/zyvorai/zyvor-setura-gateway) Gateway API front door. It is off by default and the Ingress is unchanged.

```sh
# once per cluster: install the Setura controller
setura gateway install --image ghcr.io/zyvorai/zyvor-setura-gateway:0.10.0 --namespace setura-system | kubectl apply -f -

# then switch the chart from Ingress to Gateway (enable one, not both)
helm upgrade --install relay-edge deploy/helm/relay-edge --set gateway.enabled=true --set ingress.enabled=false
```

The Gateway and HTTPRoute mirror the Ingress hosts, paths and backends. Set `gateway.tls.enabled=true` for an HTTPS listener.
