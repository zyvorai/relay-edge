<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/social/relay-edge-banner-dark.png">
  <img src="docs/social/relay-edge-banner-light.png" width="840" alt="relay-edge: simulated sites that feed Zyvor Relay. Farm, firewater, remote-edge and fleet simulators.">
</picture>

[![CI](https://github.com/zyvorai/relay-edge/actions/workflows/ci.yml/badge.svg)](https://github.com/zyvorai/relay-edge/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/zyvorai/relay-edge?label=release&color=0071e3)](https://github.com/zyvorai/relay-edge/releases)
[![License: Zyvor Production Licence v2.0](https://img.shields.io/badge/license-Zyvor_Production_Licence_v2.0-0071e3)](LICENSE)

[Quickstart](#quickstart) &nbsp;·&nbsp; [Getting started](docs/GETTING_STARTED.md) &nbsp;·&nbsp; [Overview](docs/OVERVIEW.md) &nbsp;·&nbsp; [API](docs/API.md)

</div>

![The home control room of the embedded web UI](docs/assets/ux/00-overview.png)

The upstream companion for Zyvor Relay: site topology, IoT simulators and stamped events that publish into Relay, through [relay-pubsub](https://github.com/zyvorai/relay-pubsub) or direct, with browser control rooms and no real hardware.

## Quickstart

Requires Go 1.27+.

```bash
git clone https://github.com/zyvorai/relay-edge.git
cd relay-edge
go run ./cmd/relay-edge   # HTTPS by default, self-signed under ./data/tls
```

Open <https://127.0.0.1:18086/ui/> and accept the certificate warning (`EDGE_TLS=0` gives plain HTTP). Publishing events needs a running Relay, or relay-pubsub in front of one: [Publish into Relay](docs/OVERVIEW.md#publish-into-relay).

The API is open until you set `EDGE_API_TOKEN`; set it before exposing the server. [Production checklist](docs/PRODUCTION.md)

## What you get

| Feature | What it does |
|---|---|
| **Stamped events** | Every event gets season, site, zone, recipients and a verification probe before Relay sees it. |
| **Four simulators** | Farm, fire-water plant, remote-edge site and device fleet. [Simulators](docs/SIMULATORS.md) |
| **Control rooms** | Browser views at `/ui` with live SSE streams. |
| **Two publish paths** | relay-pubsub (Google Pub/Sub wire) or direct to Relay. [Relay](docs/RELAY.md) |
| **Replay and chaos** | Seeded simulators, an event journal, time-scaled replay and seeded fault injection. [Replay](docs/REPLAY.md) |
| **Operate** | Bearer auth, rate limiting, Prometheus metrics, structured logs and backups. [Configuration](docs/CONFIGURATION.md) |

## How it works

![relay-edge stamps, Relay runs the loop](docs/ux/readme-how-it-works.jpg)

## Documentation

| Topic | Pages |
|---|---|
| Start | [Getting started](docs/GETTING_STARTED.md) · [Overview](docs/OVERVIEW.md) · [FAQ](docs/FAQ.md) |
| Reference | [API](docs/API.md) · [Configuration](docs/CONFIGURATION.md) · [Event matrix](docs/EVENT_MATRIX.md) |
| Operate | [Deployment](docs/DEPLOYMENT.md) · [Production](docs/PRODUCTION.md) · [Integration](docs/INTEGRATION.md) |
| Project | [Changelog](CHANGELOG.md) · [Test results](docs/TEST_RESULTS.md) · [Security](SECURITY.md) · [Contributing](CONTRIBUTING.md) |

## Maturity

relay-edge is a small, source-available (Zyvor Production Licence v2.0) **synthetic site/event
generator** — it exists to give Zyvor Relay realistic topology and traffic
to develop and demo against, without real IoT hardware. It's a narrower
category than general IoT platforms: closer in spirit to a synthetic
telemetry/topology generator than to a full IoT
device-management product — it doesn't manage real fleets, only simulates
and stamps events feeding one specific downstream (Relay).

**Maturity, stated honestly**: engineering preview. A controlled-site event feeder after the
[PRODUCTION](docs/PRODUCTION.md) checklist; **not** a device manager.
Defaults remain lab-open until you enable auth + real TLS. See
[QUALIFICATION](docs/QUALIFICATION.md) and [CHANGELOG](CHANGELOG.md).

## Support

Under the [Free Use Addendum](FREE-USE-ADDENDUM.md), evaluation is free for 60 days on any number of nodes (no production use), and use on up to 3 nodes for your own internal operations, production included, is free; beyond that a paid Order is needed. If it helps you, you can donate any amount you like: <https://rzp.io/rzp/utwdYh3>. A donation is voluntary and supports development and maintenance. It is not a purchase: it buys no support, SLA, features, priority or license, and it is not tax-deductible (Zyvor AI Labs Private Limited is a company, not a charity). Support contracts are separate: [sales@zyvor.dev](mailto:sales@zyvor.dev).

## License

**Free, with no order** ([Relay Edge Free Use Addendum](FREE-USE-ADDENDUM.md)): evaluate on any number of nodes for 60 days (no production use), or run up to 3 nodes, production included. This applies where other text here says a paid order is needed.

relay-edge is source-available under the **[Zyvor Production Licence v2.0](LICENSE)** (SPDX `LicenseRef-Zyvor-Production-2.0`, also in [LICENSES/](LICENSES/LicenseRef-Zyvor-Production-2.0.txt); see [NOTICE](NOTICE)). Under the [Free Use Addendum](FREE-USE-ADDENDUM.md), evaluation is free for 60 days on any number of nodes (no production use), and use on up to 3 nodes for your own internal operations, production included, is free; beyond that a paid Order is needed.

**Zyvor Enterprise** adds what production teams ask for: supported releases, deployment and upgrade guidance, priority incident triage, a named technical contact and 24x7 critical intake. Plans and terms: [docs/SUBSCRIPTION-MODEL.md](docs/SUBSCRIPTION-MODEL.md) · [Pricing](https://zyvor.dev/pricing?utm_source=github&utm_medium=relay-edge&utm_campaign=readme_license) · [sales@zyvor.dev](mailto:sales@zyvor.dev). Support from USD 8-18 per device per year (INR 793-1,784 incl. GST in India), USD 5,000 (INR 495,600) annual minimum; buy / get a quote at [zyvor.dev/buy](https://zyvor.dev/buy). Orders of USD 5,000 or more and quotes are invoiced in USD through Skydo.

Report vulnerabilities privately per [SECURITY.md](SECURITY.md). Contributing: [CONTRIBUTING.md](CONTRIBUTING.md).
