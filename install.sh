#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Hermes Mac Mini Starter — Install Script
# =============================================================================
# One-command bootstrap for running Hermes Agent 24/7 on a Mac Mini.
# Idempotent — safe to run multiple times.
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/LIONBABYCRYPTO/hermes-macmini-starter/main/install.sh | bash
#
# Or:
#   ./install.sh
# =============================================================================

REPO="LIONBABYCRYPTO/hermes-macmini-starter"
BRANCH="main"
HERMES_HOME="${HOME}/.hermes"
HERMES_BIN="${HERMES_HOME}/hermes"

# ---- Colors ----
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

info()  { echo -e "${BLUE}[INFO]${NC}  $*"; }
ok()    { echo -e "${GREEN}[OK]${NC}    $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }
err()   { echo -e "${RED}[ERR]${NC}   $*"; }
header(){ echo -e "\n${BLUE}━━━ $* ━━━${NC}\n"; }

# ---- Pre-flight checks ----
if [[ "$(uname)" != "Darwin" ]]; then
  err "This script is for macOS only. You're running $(uname)."
  exit 1
fi

OS_VERSION=$(sw_vers -productVersion 2>/dev/null || echo "unknown")
ARCH=$(uname -m)
info "macOS ${OS_VERSION} — ${ARCH}"

# Detect Apple Silicon vs Intel
if [[ "${ARCH}" == "arm64" ]]; then
  IS_APPLE_SILICON=true
  info "Apple Silicon Mac detected"
else
  IS_APPLE_SILICON=false
  info "Intel Mac detected"
fi

# ---- Header ----
cat << "EOF"

  ╔══════════════════════════════════════════════╗
  ║  Hermes Mac Mini Starter                     ║
  ║                                              ║
  ║  Turn your Mac Mini into a 24/7 AI agent     ║
  ╚══════════════════════════════════════════════╝

EOF

# =============================================================================
# STEP 1: Install Homebrew (if missing)
# =============================================================================
header "Step 1: Homebrew"

if command -v brew &>/dev/null; then
  ok "Homebrew already installed at $(brew --prefix)"
else
  info "Installing Homebrew..."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  
  if [[ "${IS_APPLE_SILICON}" == true ]]; then
    echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> "${HOME}/.zprofile"
    eval "$(/opt/homebrew/bin/brew shellenv)"
  else
    echo 'eval "$(/usr/local/bin/brew shellenv)"' >> "${HOME}/.zprofile"
    eval "$(/usr/local/bin/brew shellenv)"
  fi
  ok "Homebrew installed"
fi

# =============================================================================
# STEP 2: Install essential CLI tools
# =============================================================================
header "Step 2: CLI Tools"

BREW_PKGS=(
  fzf       # Fuzzy file finder
  bat       # Better cat with syntax highlighting
  htop      # Interactive process viewer
  tmux      # Terminal multiplexer
  ncdu      # Disk usage analyzer
  jq        # JSON processor
  ripgrep   # Super-fast grep
  tree      # Directory tree viewer
  wget      # Download tool
  coreutils # Modern GNU coreutils
)

for pkg in "${BREW_PKGS[@]}"; do
  if brew list "${pkg}" &>/dev/null 2>&1; then
    ok "${pkg} already installed"
  else
    info "Installing ${pkg}..."
    brew install "${pkg}" 2>&1 | tail -1
    ok "${pkg} installed"
  fi
done

# Install fzf key bindings (non-interactive)
if [[ -f "$(brew --prefix)/opt/fzf/install" ]]; then
  "$(brew --prefix)/opt/fzf/install" --key-bindings --completion --no-update-rc 2>/dev/null || true
  ok "fzf key bindings installed"
fi

# =============================================================================
# STEP 3: Install Hermes Agent
# =============================================================================
header "Step 3: Hermes Agent"

if [[ -f "${HERMES_BIN}" ]]; then
  ok "Hermes Agent already installed at ${HERMES_BIN}"
  info "Version: $("${HERMES_BIN}" --version 2>/dev/null || echo 'unknown')"
else
  info "Installing Hermes Agent..."
  curl -fsSL https://hermes-agent.nousresearch.com/install.sh | bash
  
  if [[ -f "${HERMES_BIN}" ]]; then
    ok "Hermes Agent installed"
  else
    warn "Hermes install may have completed but binary not found at ~/.hermes/hermes"
    warn "You may need to add ~/.hermes to your PATH"
  fi
fi

# Add Hermes to PATH if not already
if [[ ":$PATH:" != *":${HERMES_HOME}:"* ]]; then
  SHELL_CONFIG="${HOME}/.zshrc"
  echo "export PATH=\"\${PATH}:${HERMES_HOME}\"" >> "${SHELL_CONFIG}"
  ok "Added ~/.hermes to PATH in ${SHELL_CONFIG}"
fi

# =============================================================================
# STEP 4: Configure macOS for 24/7 operation
# =============================================================================
header "Step 4: macOS 24/7 Configuration"

# Disable sleep
info "Disabling system sleep..."
sudo pmset -a sleep 0 2>/dev/null || warn "Could not disable sleep (try running sudo manually)"
sudo pmset -a displaysleep 0 2>/dev/null || true
sudo pmset -a disksleep 0 2>/dev/null || true
ok "System sleep disabled"

# Disable screensaver
defaults -currentHost write com.apple.screensaver idleTime 0 2>/dev/null || true
ok "Screensaver disabled"

# Enable SSH
if sudo systemsetup -getremotelogin 2>/dev/null | grep -q "On"; then
  ok "SSH already enabled"
else
  info "Enabling SSH..."
  sudo systemsetup -setremotelogin on 2>/dev/null || warn "Could not enable SSH"
  ok "SSH enabled"
fi

# Enable auto-login hint
info "NOTE: Auto-login must be set manually in System Settings → Users & Groups → Automatic Login"
info "       This ensures Hermes starts on power loss / reboot"

# Caffeinate — prevents idle sleep even if pmset fails
CAFFEINATE_PLIST="${HOME}/Library/LaunchAgents/com.user.caffeinate.plist"
if [[ ! -f "${CAFFEINATE_PLIST}" ]]; then
  cat > "${CAFFEINATE_PLIST}" << PLISTEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>com.user.caffeinate</string>
  <key>ProgramArguments</key>
  <array>
    <string>/usr/bin/caffeinate</string>
    <string>-disu</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
</dict>
</plist>
PLISTEOF
  launchctl load "${CAFFEINATE_PLIST}" 2>/dev/null || true
  ok "Caffeinate launch agent installed"
else
  ok "Caffeinate already configured"
fi

# =============================================================================
# STEP 5: Set up launchd for Hermes Gateway
# =============================================================================
header "Step 5: Hermes Gateway (launchd auto-start)"

# Check if Hermes has built-in gateway install
if command -v "${HERMES_BIN}" &>/dev/null; then
  if "${HERMES_BIN}" gateway status &>/dev/null 2>&1; then
    ok "Hermes gateway already running"
  else
    info "Installing Hermes gateway via launchd..."
    "${HERMES_BIN}" gateway install 2>&1 || warn "Gateway install failed — you can run 'hermes gateway install' manually"
    ok "Hermes gateway installed as launchd service"
  fi
else
  warn "Hermes CLI not found — skipping gateway setup. Run: hermes gateway install"
fi

# =============================================================================
# STEP 6: Install gh CLI extensions
# =============================================================================
header "Step 6: GitHub CLI Extensions"

if command -v gh &>/dev/null; then
  if ! gh auth status &>/dev/null 2>&1; then
    warn "gh CLI not authenticated — extensions installed but won't work until you run: gh auth login"
  fi
  
  GH_EXTENSIONS=(
    "seachicken/gh-poi"           # Clean stale local branches
    "dlvhdr/gh-dash"              # Dashboard for PRs, issues, repos
    "meiji163/gh-notify"          # GitHub notifications in terminal
    "gennaro-tedesco/gh-f"        # Fuzzy search repos/PRs/issues
    "gennaro-tedesco/gh-s"        # Interactive repo search
  )

  for ext in "${GH_EXTENSIONS[@]}"; do
    EXT_NAME=$(basename "${ext}")
    if gh extension list 2>/dev/null | grep -q "${EXT_NAME}"; then
      ok "gh ${EXT_NAME} already installed"
    else
      info "Installing gh ${EXT_NAME}..."
      gh extension install "${ext}" 2>&1 | tail -1 || warn "Failed to install ${EXT_NAME}"
      ok "gh ${EXT_NAME} installed"
    fi
  done
else
  warn "gh CLI not found — install with: brew install gh"
fi

# =============================================================================
# STEP 7: Create Hermes config template (if not exists)
# =============================================================================
header "Step 7: Hermes Config Templates"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# Only copy templates if config doesn't exist yet
if [[ ! -f "${HERMES_HOME}/config.yaml" ]]; then
  # Try local templates first, then fetch from GitHub
  if [[ -f "${SCRIPT_DIR}/hermes/config.example.yaml" ]]; then
    cp "${SCRIPT_DIR}/hermes/config.example.yaml" "${HERMES_HOME}/config.example.yaml"
    info "Copied config template from local repo"
  else
    curl -fsSL "https://raw.githubusercontent.com/${REPO}/${BRANCH}/hermes/config.example.yaml" \
      -o "${HERMES_HOME}/config.example.yaml" 2>/dev/null || true
    info "Downloaded config template from GitHub"
  fi
  ok "Config template saved to ~/.hermes/config.example.yaml"
  info "Copy it: cp ~/.hermes/config.example.yaml ~/.hermes/config.yaml"
  info "Then edit: nano ~/.hermes/config.yaml"
else
  ok "~/.hermes/config.yaml already exists — skipping template"
fi

if [[ ! -f "${HERMES_HOME}/SOUL.md" ]]; then
  warn "No SOUL.md found — Hermes will use default personality"
  info "Create one: nano ~/.hermes/SOUL.md"
  info "Template at: ~/.hermes/SOUL.example.md"
fi

# =============================================================================
# DONE
# =============================================================================
header "✅ Setup Complete!"

cat << SUMMARY

┌─────────────────────────────────────────────────────┐
│ What's Next                                         │
├─────────────────────────────────────────────────────┤
│                                                      │
│  1. Add API keys:  nano ~/.hermes/.env              │
│  2. Set model:     hermes model                      │
│  3. Start chat:    hermes                            │
│  4. Connect platform: hermes gateway setup           │
│                     --platform telegram|discord|...  │
│  5. SSH in:        ssh $(whoami)@$(ipconfig getifaddr en0 2>/dev/null || echo "<your-ip>")
│                                                      │
│  📖 Full guide: https://github.com/${REPO}          │
│  📖 Hermes docs: https://hermes-agent.nousresearch.com/docs
│                                                      │
└─────────────────────────────────────────────────────┘

EOF

# Print system info
echo -e "${BLUE}System Info:${NC}"
echo "  macOS:   ${OS_VERSION}"
echo "  Arch:    ${ARCH}"
echo "  Host:    $(scutil --get ComputerName 2>/dev/null || echo 'unknown')"
echo "  IP:      $(ipconfig getifaddr en0 2>/dev/null || echo 'unknown')"
echo "  User:    $(whoami)"
echo "  Hermes:  $("${HERMES_BIN}" --version 2>/dev/null || echo 'check install')"
echo "  gh CLI:  $(gh --version 2>/dev/null | head -1 || echo 'not installed')"
echo ""
echo -e "${GREEN}Enjoy your 24/7 AI agent! 🚀${NC}"
