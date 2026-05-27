#!/usr/bin/env bash
# =============================================================================
# Hermes Mac Mini — Health Check Script
# =============================================================================
# Usage:
#   ./tools/health-check.sh         # Check local machine
#   ./tools/health-check.sh --remote user@host  # Check remote Mac Mini
# =============================================================================
set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

ok()    { echo -e "${GREEN}[✓]${NC} $*"; }
warn()  { echo -e "${YELLOW}[!]${NC}  $*"; }
err()   { echo -e "${RED}[✗]${NC}  $*"; }
info()  { echo -e "${BLUE}[i]${NC}  $*"; }

REMOTE=""
if [[ "${1:-}" == "--remote" ]]; then
  REMOTE="${2:?Usage: $0 --remote user@host}"
  info "Checking remote host: ${REMOTE}"
fi

run() {
  if [[ -n "${REMOTE}" ]]; then
    ssh "${REMOTE}" "bash -s" <<< "$*"
  else
    eval "$@"
  fi
}

header() { echo -e "\n${BLUE}═══════════════════════════════════════${NC}"; }
label()  { echo -e "\n${YELLOW}▶ $*${NC}"; }

header

# ---- System ----
label "System"

UPTIME=$(run "uptime | sed 's/.*up //' | sed 's/,.*//'")
ok "Uptime: ${UPTIME}"

LOAD=$(run "sysctl -n vm.loadavg 2>/dev/null || uptime | grep -o 'load averages:.*'")
ok "Load: ${LOAD}"

DISK=$(run "df -h / | awk 'NR==2{print \$3 \"/\" \$2 \" (\" \$5 \")\"}'")
ok "Disk: ${DISK} used"

MEM=$(run "vm_stat | head -5 | paste -sd ' ' || echo 'N/A'")
ok "Memory: check with 'htop'"

# ---- Hermes ----
label "Hermes Agent"

if run "command -v hermes &>/dev/null || test -f ~/.hermes/hermes"; then
  HERMES_BIN=$(run "echo ~/.hermes/hermes")
  VERSION=$(run "\"${HERMES_BIN}\" --version 2>/dev/null || echo 'unknown'")
  ok "Hermes ${VERSION}"
  
  if run "\"${HERMES_BIN}\" gateway status &>/dev/null 2>&1"; then
    ok "Gateway: running"
  else
    warn "Gateway: not running"
  fi
else
  err "Hermes not found"
fi

# ---- GitHub Actions Runner ----
label "GitHub Runner"

if run "test -f ~/actions-runner/run.sh"; then
  RUNNER_PID=$(run "ps aux | grep 'actions-runner' | grep -v grep | awk '{print \$2}' || true")
  if [[ -n "${RUNNER_PID}" ]]; then
    ok "Runner PID ${RUNNER_PID}: running"
  else
    warn "Runner installed but not running"
  fi
else
  warn "No actions-runner directory"
fi

# ---- Network ----
label "Network"

IP=$(run "ipconfig getifaddr en0 2>/dev/null || echo 'unknown'")
ok "IP: ${IP}"

SSH=$(run "sudo systemsetup -getremotelogin 2>/dev/null || echo 'unknown'")
ok "SSH: ${SSH}"

# ---- Services ----
label "Services"

for svc in "ai.hermes.gateway" "com.user.caffeinate" "com.github.actions.runner"; do
  STATUS=$(run "launchctl list \"${svc}\" 2>/dev/null | awk 'NR==2{print \$1}' || echo 'not found'")
  if [[ "${STATUS}" == "0" ]]; then
    ok "${svc}: running"
  elif [[ "${STATUS}" == "not found" ]]; then
    warn "${svc}: not loaded"
  else
    warn "${svc}: exited (code ${STATUS})"
  fi
done

header
echo ""
