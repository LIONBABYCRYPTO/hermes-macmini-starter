#!/usr/bin/env bash
# =============================================================================
# Set up a self-hosted GitHub Actions runner on macOS
# =============================================================================
# Usage:
#   ./tools/setup-actions-runner.sh                    # Interactive
#   ./tools/setup-actions-runner.sh --repo user/repo    # Non-interactive
#   ./tools/setup-actions-runner.sh --jit               # Use JIT config token
# =============================================================================
set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

info() { echo -e "${BLUE}[INFO]${NC}  $*"; }
ok()   { echo -e "${GREEN}[OK]${NC}    $*"; }
warn() { echo -e "${YELLOW}[WARN]${NC}  $*"; }
err()  { echo -e "${RED}[ERR]${NC}   $*"; }

RUNNER_DIR="${HOME}/actions-runner"
USE_JIT=false
REPO=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo) REPO="$2"; shift 2 ;;
    --jit) USE_JIT=true; shift ;;
    *) err "Unknown: $1"; exit 1 ;;
  esac
done

# ---- Pre-flight ----
info "This script sets up a self-hosted GitHub Actions runner on your Mac Mini"
info ""

if ! command -v gh &>/dev/null; then
  err "gh CLI not found. Install: brew install gh && gh auth login"
  exit 1
fi

if ! gh auth status &>/dev/null 2>&1; then
  err "gh CLI not authenticated. Run: gh auth login"
  exit 1
fi

# ---- Get repo if not provided ----
if [[ -z "${REPO}" ]]; then
  echo "Enter the GitHub repository (e.g., LIONBABYCRYPTO/my-repo):"
  read -r REPO
fi

# ---- Get runner version ----
RUNNER_VERSION=$(curl -fsSL "https://api.github.com/repos/actions/runner/releases/latest" | \
  grep '"tag_name"' | sed 's/.*"tag_name": "v\(.*\)",.*/\1/')
info "Latest runner version: ${RUNNER_VERSION}"

# ---- Download runner ----
if [[ -d "${RUNNER_DIR}" ]]; then
  warn "Runner directory already exists at ${RUNNER_DIR}"
  echo "Remove and re-download? [y/N]: "
  read -r CONFIRM
  if [[ "${CONFIRM}" == "y" ]]; then
    rm -rf "${RUNNER_DIR}"
  else
    info "Using existing runner at ${RUNNER_DIR}"
  fi
fi

if [[ ! -d "${RUNNER_DIR}" ]]; then
  info "Downloading runner v${RUNNER_VERSION}..."
  mkdir -p "${RUNNER_DIR}"
  cd "${RUNNER_DIR}"
  curl -fsSL "https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/actions-runner-osx-x64-${RUNNER_VERSION}.tar.gz" \
    -o runner.tar.gz 2>/dev/null || {
    curl -fsSL "https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/actions-runner-osx-arm64-${RUNNER_VERSION}.tar.gz" \
      -o runner.tar.gz
  }
  tar xzf runner.tar.gz
  rm runner.tar.gz
  ok "Runner downloaded to ${RUNNER_DIR}"
fi

# ---- Configure ----
cd "${RUNNER_DIR}"

if [[ "${USE_JIT}" == true ]]; then
  # JIT config token — no long-lived PAT needed
  info "Generating JIT config token..."
  JIT_CONFIG=$(gh api \
    -X POST \
    "repos/${REPO}/actions/runners/generate-jitconfig" \
    -f "name=mac-mini-runner-jit-$(date +%s)" \
    -f "runner_group_id=1" \
    -f "labels[]=macos" \
    -f "labels[]=self-hosted" \
    -f "labels[]=X64" \
    -f "work_folder=_work" \
    2>&1)
  
  JIT_TOKEN=$(echo "${JIT_CONFIG}" | grep -o '"encoded_jit_token":"[^"]*"' | sed 's/"encoded_jit_token":"//;s/"//')
  
  if [[ -z "${JIT_TOKEN}" ]]; then
    warn "JIT config failed. Falling back to interactive setup..."
    ./config.sh --url "https://github.com/${REPO}" --labels "macos,self-hosted,X64"
  else
    ok "JIT token generated. Configuring runner..."
    ./run.sh --jitconfig "${JIT_TOKEN}"
  fi
else
  # Interactive setup
  info "Setting up runner interactively..."
  echo "Go to: https://github.com/${REPO}/settings/actions/runners/new"
  echo "Copy the config token and paste below:"
  read -r TOKEN
  ./config.sh --url "https://github.com/${REPO}" --token "${TOKEN}" --labels "macos,self-hosted,X64"
fi

# ---- Install as launchd service ----
LAUNCHD_PLIST="${HOME}/Library/LaunchAgents/com.github.actions.runner.plist"

cat > "${LAUNCHD_PLIST}" << PLISTEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>com.github.actions.runner</string>
  <key>ProgramArguments</key>
  <array>
    <string>${RUNNER_DIR}/run.sh</string>
  </array>
  <key>WorkingDirectory</key>
  <string>${RUNNER_DIR}</string>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>StandardOutPath</key>
  <string>${HOME}/Library/Logs/actions-runner.log</string>
  <key>StandardErrorPath</key>
  <string>${HOME}/Library/Logs/actions-runner.log</string>
</dict>
</plist>
PLISTEOF

launchctl load "${LAUNCHD_PLIST}" 2>/dev/null || true
ok "Runner installed as launchd service — auto-starts on boot"
ok "Logs: ~/Library/Logs/actions-runner.log"
ok "Runner setup complete for ${REPO}"

echo ""
info "Test it: create a .github/workflows/test.yml in ${REPO}"
info "         with 'runs-on: self-hosted' and push."
echo ""
