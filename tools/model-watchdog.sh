#!/usr/bin/env bash
# =============================================================================
# Model Provider Watchdog — Auto-heal for Hermes
# =============================================================================
# If the main model provider stops responding (OAuth expiry, rate limit, etc.),
# this script detects it and cycles fallback providers or restarts the gateway.
#
# Install as a cron job:
#   */5 * * * * ~/tools/model-watchdog.sh
#
# Or add to launchd for persistent monitoring.
# =============================================================================
set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

info() { echo -e "${BLUE}[WATCHDOG]${NC} $*"; }
ok()   { echo -e "${GREEN}[WATCHDOG]${NC} $*"; }
warn() { echo -e "${YELLOW}[WATCHDOG]${NC} $*"; }

LOG="${HOME}/Library/Logs/hermes-watchdog.log"
HERMES_BIN="${HOME}/.hermes/hermes"

# Test the current provider with a simple request
test_provider() {
  timeout 15 "${HERMES_BIN}" -e 'Say "ok" and nothing else' 2>/dev/null || return 1
  return 0
}

# Restart gateway
restart_gateway() {
  info "Restarting Hermes gateway..."
  "${HERMES_BIN}" gateway restart 2>/dev/null || {
    "${HERMES_BIN}" gateway stop 2>/dev/null || true
    "${HERMES_BIN}" gateway start 2>/dev/null || true
  }
  sleep 3
}

# ---- Main ----

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Watchdog check..." >> "${LOG}"

if ! command -v "${HERMES_BIN}" &>/dev/null; then
  warn "Hermes not found — skipping" | tee -a "${LOG}"
  exit 0
fi

if test_provider; then
  ok "Provider responding" >> "${LOG}"
  exit 0
fi

warn "Provider not responding! Attempting recovery..." | tee -a "${LOG}"

# Attempt 1: Restart gateway
restart_gateway
sleep 2

if test_provider; then
  ok "Recovered after gateway restart" | tee -a "${LOG}"
  exit 0
fi

# Attempt 2: Hard restart — kill and relaunch
warn "Hard restarting..." | tee -a "${LOG}"
"${HERMES_BIN}" gateway stop 2>/dev/null || true
sleep 2
"${HERMES_BIN}" gateway start 2>/dev/null || true
sleep 5

if test_provider; then
  ok "Recovered after hard restart" | tee -a "${LOG}"
  exit 0
fi

# Failed — send alert
warn "⚠️  Hermes is DOWN and could not auto-recover!" | tee -a "${LOG}"
echo "Manual intervention needed: ssh in and check." >> "${LOG}"

exit 1
