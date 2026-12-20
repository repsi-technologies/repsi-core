#!/usr/bin/env bash
# Open online plan payments (repsi.app/pay) on the VPS. Run on the server:  bash deploy/enable-billing.sh
#   1. asks for the Cashfree keys and checks them with Cashfree (no order is created, nothing is charged)
#   2. adds the plans, then shows what happens to existing gyms and waits for your yes
#   3. switches billing on and restarts
# The keys go only into the server's env file. A copy of the old file is kept next to it.
set -euo pipefail

REPO_DIR="${REPSI_DIR:-/opt/repsi-core}"
ENV_FILE="${REPSI_ENV_FILE:-/etc/repsi/production.env}"
COMPOSE=(sudo -n --preserve-env=REPSI_RELEASE docker compose -f docker-compose.production.yml)
cd "$REPO_DIR"
export REPSI_RELEASE="${REPSI_RELEASE:-$(git rev-parse --short HEAD)}"
run() { "${COMPOSE[@]}" run --rm --no-deps -T api uv run --no-sync python -m "$@" </dev/null; }

# Replaces KEY=... or adds it. The value is read from stdin, so it never shows in the process list.
set_env() {
  sudo python3 -c '
import os, sys
path, key = sys.argv[1], sys.argv[2]
value = sys.stdin.read().strip()
lines = [l for l in open(path, encoding="utf-8").read().splitlines() if not l.strip().startswith(key + "=")]
with open(path, "w", encoding="utf-8") as f:
    f.write("\n".join(lines + [key + "=" + value]) + "\n")
' "$ENV_FILE" "$1"
}

BACKUP="$ENV_FILE.before-billing-$(date +%Y%m%d%H%M%S)"
sudo cp -p "$ENV_FILE" "$BACKUP"
echo "The current settings are saved in $BACKUP"

echo
echo "Cashfree dashboard > Payment Gateway > Developers > API Keys (production keys)"
read -rp "App ID: " APP_ID
read -rsp "Secret key (hidden while you type): " SECRET; echo
[ -n "$APP_ID" ] && [ -n "$SECRET" ] || { echo "Both keys are needed. Nothing was changed."; exit 1; }
read -rp "Email for payment alerts: " ALERT_EMAIL

printf '%s' "$APP_ID" | set_env CASHFREE_APP_ID
printf '%s' "$SECRET" | set_env CASHFREE_SECRET_KEY
printf 'PROD' | set_env CASHFREE_ENV
printf 'https://api.repsi.app' | set_env SAAS_PUBLIC_API_URL
printf 'https://repsi.app/pay' | set_env SAAS_CHECKOUT_URL
printf '%s' "$ALERT_EMAIL" | set_env SAAS_ALERT_EMAIL
unset SECRET

echo; echo "== Checking the keys with Cashfree"
run scripts.check_cashfree || { sudo cp -p "$BACKUP" "$ENV_FILE"; echo "Billing stays off and the old settings are back."; exit 1; }

echo; echo "== Backing up the database and adding the plans"
run scripts.backup --label before-billing
run scripts.sync_saas_plans

echo; echo "== What happens to gyms already on REPSI"
TODAY=$(date +%F)
run scripts.backfill_saas_subscriptions --launch-date "$TODAY" --rows
echo
echo "Once billing is on, a gym whose trial or paid time ends becomes read-only until it pays."
echo "Check-ins, member payments and exports keep working for that gym."
read -rp "Type yes to apply this and open payments: " ANSWER
if [ "$ANSWER" != "yes" ]; then
  echo "Billing stays off. The keys are saved, so you can run this again later."
  exit 0
fi
run scripts.backfill_saas_subscriptions --launch-date "$TODAY" --apply

printf 'true' | set_env SAAS_BILLING_ENABLED
python3 app/api/scripts/check_production_env.py "$ENV_FILE" || sudo python3 app/api/scripts/check_production_env.py "$ENV_FILE"
"${COMPOSE[@]}" up -d --force-recreate

echo; echo "== Waiting for the API"
for _ in $(seq 1 36); do
  if curl -fsS http://127.0.0.1:8000/api/v1/saas-billing/config 2>/dev/null | grep -q '"enabled":true'; then
    echo "Payments are open at https://repsi.app/pay"
    echo "Last step, in Cashfree > Developers > Webhooks, add:"
    echo "  https://api.repsi.app/api/v1/saas-billing/webhooks/cashfree"
    echo "Then buy the smallest plan with your own gym to check it end to end."
    echo "To switch payments off again: set SAAS_BILLING_ENABLED=false in $ENV_FILE and restart."
    exit 0
  fi
  sleep 5
done
echo "The API didn't come back with billing on. Restoring the old settings."
sudo cp -p "$BACKUP" "$ENV_FILE"
"${COMPOSE[@]}" up -d --force-recreate
exit 1
