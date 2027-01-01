#!/usr/bin/env bash
# Copyright 2027 Zyvor AI Labs · https://zyvor.dev
# SPDX-License-Identifier: LicenseRef-Zyvor-Production-2.0
# Deploy relay-edge to a remote host and point it at Relay + Pub/Sub gateway.
# Prefers systemd when available; falls back to nohup.
# Usage: ./scripts/deploy-remote.sh <HOST> [USER]
set -euo pipefail
if [[ $# -lt 1 || -z "${1:-}" ]]; then
  echo "usage: $0 <HOST> [USER]" >&2
  exit 1
fi
HOST="$1"
USER="${2:-sus}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# Isolated from other products that may share ~/.deployments/relay-edge
REMOTE_DIR="${REMOTE_DIR:-.deployments/zyvor-relay-edge}"
EDGE_PORT="${EDGE_PORT:-18086}"
USE_SYSTEMD="${USE_SYSTEMD:-auto}"

# Keep the credentials of an existing install. A value in the environment wins.
# A failed read stops the deploy rather than replacing what is installed.
EXISTING_ENV="$(ssh -o BatchMode=yes "${USER}@${HOST}" "f=\$HOME/${REMOTE_DIR}/relay-edge.env; if [ -e \"\$f\" ]; then cat \"\$f\"; fi")"
existing() { printf '%s\n' "$EXISTING_ENV" | sed -n "s/^$1=//p" | head -n1; }

# Auth is on by default. Generate a token on the first deploy if the caller
# didn't supply one, so a bare `deploy-remote.sh <HOST>` can never produce an
# open API.
EDGE_API_TOKEN_GENERATED=0
EDGE_API_TOKEN="${EDGE_API_TOKEN:-$(existing EDGE_API_TOKEN)}"
if [[ -z "$EDGE_API_TOKEN" ]]; then
  EDGE_API_TOKEN="$(openssl rand -hex 32 2>/dev/null || head -c32 /dev/urandom | od -An -tx1 | tr -d ' \n')"
  EDGE_API_TOKEN_GENERATED=1
fi
EDGE_REQUIRE_AUTH="${EDGE_REQUIRE_AUTH:-1}"
if [[ "$EDGE_REQUIRE_AUTH" == "0" && "${CONFIRM_INSECURE:-}" != "1" ]]; then
  cat >&2 <<'WARN'
WARNING: deploying relay-edge WITHOUT authentication (EDGE_REQUIRE_AUTH=0).
The entire /v1/* and /v1/admin/* API will be open to anyone who can reach
the host. Re-run with CONFIRM_INSECURE=1 to proceed anyway, or drop
EDGE_REQUIRE_AUTH=0 to deploy with auth enabled (recommended).
WARN
  exit 1
fi

echo "== relay-edge deploy → ${USER}@${HOST}:${REMOTE_DIR} :${EDGE_PORT} =="

cd "$ROOT"
mkdir -p bin
GOOS=linux GOARCH=amd64 CGO_ENABLED=0 go build -trimpath -ldflags='-s -w' -o bin/relay-edge-linux-amd64 ./cmd/relay-edge

ssh -o BatchMode=yes "${USER}@${HOST}" "mkdir -p ~/${REMOTE_DIR}/{bin,.run,data,scripts,backups}"
scp -o BatchMode=yes bin/relay-edge-linux-amd64 "${USER}@${HOST}:/tmp/relay-edge.new"
scp -o BatchMode=yes "$ROOT/deploy/systemd/relay-edge.service" "${USER}@${HOST}:/tmp/relay-edge.service"
scp -o BatchMode=yes "$ROOT/scripts/backup-data.sh" "$ROOT/scripts/restore-data.sh" \
  "${USER}@${HOST}:~/${REMOTE_DIR}/scripts/"

TOK_FILE=$(mktemp)
if [[ -n "${RELAY_AUTH_TOKEN:-}" ]]; then
  printf '%s' "$RELAY_AUTH_TOKEN" >"$TOK_FILE"
elif [[ -f /tmp/lab-relay.jwt ]]; then
  cp /tmp/lab-relay.jwt "$TOK_FILE"
else
  printf '%s' "$(existing RELAY_AUTH_TOKEN)" >"$TOK_FILE"
fi
scp -o BatchMode=yes "$TOK_FILE" "${USER}@${HOST}:/tmp/relay-edge.jwt"
rm -f "$TOK_FILE"

# Optional gateway shared secret
GW_FILE=$(mktemp)
if [[ -n "${GATEWAY_AUTH_TOKEN:-}" ]]; then
  printf '%s' "$GATEWAY_AUTH_TOKEN" >"$GW_FILE"
elif [[ -f /tmp/lab-gateway.token ]]; then
  cp /tmp/lab-gateway.token "$GW_FILE"
else
  printf '%s' "$(existing GATEWAY_AUTH_TOKEN)" >"$GW_FILE"
fi
scp -o BatchMode=yes "$GW_FILE" "${USER}@${HOST}:/tmp/relay-edge-gateway.token"
rm -f "$GW_FILE"

ssh -o BatchMode=yes "${USER}@${HOST}" bash -s <<REMOTE
set -euo pipefail
USE_SYSTEMD='${USE_SYSTEMD}'
# Free the port regardless of which deploy dir previously owned it
fuser -k ${EDGE_PORT}/tcp 2>/dev/null || true
pkill -f '/.deployments/zyvor-relay-edge/bin/relay-edge' || true
pkill -f '/.deployments/relay-edge/bin/relay-edge' || true
sudo systemctl stop relay-edge 2>/dev/null || true
sleep 1
cd ~/${REMOTE_DIR}
[[ -f ./bin/relay-edge ]] && cp -f ./bin/relay-edge ./bin/relay-edge.previous
mv -f /tmp/relay-edge.new ./bin/relay-edge
chmod +x ./bin/relay-edge ./scripts/backup-data.sh ./scripts/restore-data.sh
TOK=\$(cat /tmp/relay-edge.jwt 2>/dev/null || true)
GW=\$(cat /tmp/relay-edge-gateway.token 2>/dev/null || true)
rm -f /tmp/relay-edge.jwt /tmp/relay-edge-gateway.token

ENV_FILE=\$HOME/${REMOTE_DIR}/relay-edge.env
{
  echo "EDGE_HTTP_ADDR=:${EDGE_PORT}"
  echo "EDGE_DATA_DIR=\$HOME/${REMOTE_DIR}/data"
  echo "EDGE_TLS=1"
  echo "EDGE_TLS_CERT=\$HOME/${REMOTE_DIR}/data/tls/cert.pem"
  echo "EDGE_TLS_KEY=\$HOME/${REMOTE_DIR}/data/tls/key.pem"
  echo "EDGE_TLS_SAN=localhost,127.0.0.1,${HOST},relay-edge"
  echo "RELAY_BASE_URL=https://127.0.0.1:8443"
  echo "RELAY_TLS_INSECURE=${RELAY_TLS_INSECURE:-1}"
  if [[ "${RELAY_EDGE_DIRECT:-}" == "1" ]]; then
    echo "GATEWAY_BASE_URL="
  else
    echo "GATEWAY_BASE_URL=https://127.0.0.1:8081"
    echo "FASAL_GCP_PROJECT=fasal-onprem"
  fi
  [[ -n "\$TOK" ]] && echo "RELAY_AUTH_TOKEN=\$TOK"
  [[ -n "\$GW" ]] && echo "GATEWAY_AUTH_TOKEN=\$GW"
  echo "EDGE_API_TOKEN=${EDGE_API_TOKEN}"
  echo "EDGE_REQUIRE_AUTH=${EDGE_REQUIRE_AUTH}"
} > "\$ENV_FILE"
chmod 600 "\$ENV_FILE"

want_systemd=0
case "\$USE_SYSTEMD" in
  1|true|yes|on) want_systemd=1 ;;
  0|false|no|off) want_systemd=0 ;;
  *)
    if command -v systemctl >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
      want_systemd=1
    fi
    ;;
esac

if [[ "\$want_systemd" -eq 1 ]]; then
  UNIT=/tmp/relay-edge.service
  sed -e "s|User=relay-edge|User=\$(whoami)|" \
      -e "s|Group=relay-edge|Group=\$(id -gn)|" \
      -e "s|WorkingDirectory=/var/lib/relay-edge|WorkingDirectory=\$HOME/${REMOTE_DIR}|" \
      -e "s|EnvironmentFile=-/etc/relay-edge/relay-edge.env|EnvironmentFile=\$ENV_FILE|" \
      -e "s|ExecStart=/usr/local/bin/relay-edge|ExecStart=\$HOME/${REMOTE_DIR}/bin/relay-edge|" \
      -e "s|ReadWritePaths=/var/lib/relay-edge|ReadWritePaths=\$HOME/${REMOTE_DIR}|" \
      -e "s|ProtectHome=true|ProtectHome=false|" \
      "\$UNIT" | sudo tee /etc/systemd/system/relay-edge.service >/dev/null
  sudo systemctl daemon-reload
  sudo systemctl enable --now relay-edge
  rm -f /tmp/relay-edge.service
  echo "started via systemd"
else
  rm -f /tmp/relay-edge.service
  set -a
  # shellcheck disable=SC1090
  source "\$ENV_FILE"
  set +a
  nohup ./bin/relay-edge > .run/edge.log 2>&1 &
  echo \$! > .run/edge.pid
  echo "started via nohup (pid \$(cat .run/edge.pid))"
fi
sleep 2
curl -fsSk http://127.0.0.1:${EDGE_PORT}/healthz 2>/dev/null || curl -fsSk https://127.0.0.1:${EDGE_PORT}/healthz
echo
curl -fsSk http://127.0.0.1:${EDGE_PORT}/readyz 2>/dev/null || curl -fsSk https://127.0.0.1:${EDGE_PORT}/readyz
echo
REMOTE

echo "OK: https://${HOST}:${EDGE_PORT}/ui/  (self-signed — accept browser warning)"
echo "    http may still work only if EDGE_TLS=0"
echo "Smoke: EDGE=https://${HOST}:${EDGE_PORT} ./scripts/smoke.sh"
echo "       EDGE=https://${HOST}:${EDGE_PORT} ./scripts/smoke-fleet.sh"
if [[ "$EDGE_API_TOKEN_GENERATED" == "1" ]]; then
  echo "Generated EDGE_API_TOKEN (kept in ~/${REMOTE_DIR}/relay-edge.env on the host and reused): ${EDGE_API_TOKEN}"
fi
if [[ "$EDGE_REQUIRE_AUTH" == "0" ]]; then
  echo "WARNING: deployed with EDGE_REQUIRE_AUTH=0 — API is open."
fi
