# 🧠 Hermes Mac Mini Starter

> **One-command bootstrap to run [Hermes Agent](https://github.com/NousResearch/hermes-agent) 24/7 on a Mac Mini (Intel & Apple Silicon).**  
> Launchd auto-start, sleep disabled, SSH enabled, self-hosted GitHub Actions runner, model watchdog — everything tested on real hardware.

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](CONTRIBUTING.md)

---

## ✨ What You Get

| Feature | Status |
|---------|--------|
| One-command Hermes Agent install | ✅ |
| Launchd auto-start (survives reboot) | ✅ |
| Sleep & screensaver disabled | ✅ |
| SSH enabled for remote access | ✅ |
| Essential CLI tools (`fzf`, `bat`, `htop`, `tmux`, `ncdu`, `jq`) | ✅ |
| Top `gh` CLI extensions (`poi`, `gh-dash`, `gh-notify`) | ✅ |
| Self-hosted GitHub Actions runner | ✅ (optional) |
| Model provider watchdog (auto-heal) | ✅ |
| Health check & monitoring | ✅ |
| Intel Mac Mini supported | ✅ (tested on Macmini8,1) |
| Apple Silicon supported | ✅ |

---

## 🚀 Quick Start

```bash
curl -fsSL https://raw.githubusercontent.com/LIONBABYCRYPTO/hermes-macmini-starter/main/install.sh | bash
```

That's it. The script is **idempotent** — run it again safely.

### What happens step-by-step

1. **Detects your Mac** — Intel or Apple Silicon, macOS version
2. **Installs Homebrew** if missing
3. **Installs essential CLI tools** via Homebrew
4. **Installs Hermes Agent** via the official installer
5. **Configures macOS** — disables sleep, enables SSH, configures auto-login
6. **Sets up launchd** — Hermes gateway auto-starts on boot
7. **Installs gh CLI extensions** — `poi`, `dash`, `notify`, `f`, `s`
8. **Optionally sets up** a self-hosted GitHub Actions runner

---

## 📦 What's Inside

```
hermes-macmini-starter/
├── install.sh              # 🚀 One-command bootstrap (the main event)
├── README.md               # This file
├── LICENSE                 # MIT
├── .gitignore              # Blocks secrets, .env, runtime state
│
├── hermes/                 # Config templates for ~/.hermes/
│   ├── config.example.yaml # Full Hermes config with fallback providers
│   ├── SOUL.example.md     # Agent persona template for a 24/7 Mac Mini host
│   └── .env.example        # API keys template
│
├── launchd/                # macOS LaunchAgent plists
│   └── ai.hermes.gateway.plist  # Gateway auto-start & auto-restart
│
└── tools/                  # Utilities & glue
    ├── health-check.sh     # Check Hermes, disk, uptime, runner status
    ├── setup-actions-runner.sh  # Self-hosted GitHub Actions runner
    └── model-watchdog.sh   # Auto-heal when model provider goes down
```

---

## 🔧 Manual Configuration

After install, you'll need to configure one thing:

### 1. Add your API keys

Edit `~/.hermes/.env` (created by the installer with a template):

```bash
# At minimum, set ONE provider key
HERMES_DEEPSEEK_API_KEY=sk-your-key-here
# OR
HERMES_OPENAI_API_KEY=sk-your-key-here
# OR
HERMES_OPENROUTER_API_KEY=sk-or-your-key-here
```

### 2. Set your model

```bash
hermes model        # Interactive model picker
```

### 3. Verify it works

```bash
hermes              # Start a chat session
```

---

## 🔌 Connecting Platforms

```bash
hermes gateway setup --platform telegram    # Telegram
hermes gateway setup --platform discord     # Discord
hermes gateway setup --platform whatsapp    # WhatsApp
```

See the [Hermes Docs](https://hermes-agent.nousresearch.com/docs) for all platforms.

---

## 🧪 Health Checks

```bash
# Quick system health
~/tools/health-check.sh

# Check Hermes gateway status
hermes gateway status

# Check GitHub Actions runner
cd ~/actions-runner && sudo launchctl list | grep actions

# View launchd logs
tail -f ~/Library/Logs/hermes-gateway.log
```

---

## 🔄 Self-Hosted GitHub Actions Runner

```bash
# Interactive setup (prompts for repo and token)
./tools/setup-actions-runner.sh
```

Or follow the [manual guide](tools/setup-actions-runner.sh) for JIT config tokens.

---

## 🐧 Platform Notes

### Intel Mac Mini (Macmini8,1) — tested ✓
- 8GB RAM is enough for Hermes + tools
- `pmset` disables sleep reliably
- launchd works with `gui/$UID` domain

### Apple Silicon (M1/M2/M4)
- More RAM = better (16GB+ for local inference)
- Uses same launchd setup
- `llama.cpp` and `mlx` both supported for local models

---

## 📊 Cost Estimates

| Item | Cost |
|------|------|
| Used Intel Mac Mini | ~$150–250 SGD |
| Electricity (24/7, idle) | ~$5–10 SGD/month |
| API inference (light use) | ~$5–20 SGD/month |
| API inference (heavy use) | ~$30–100 SGD/month |

Much cheaper than renting a VPS with comparable specs.

---

## 🤝 Contributing

PRs welcome! See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

Things we'd love help with:
- Apple Silicon-specific tweaks
- Docker-based deployment option
- More provider examples in `config.example.yaml`
- Additional platform gateway configs
- Better error handling in `install.sh`

---

## 📚 Related

- [Hermes Agent](https://github.com/NousResearch/hermes-agent) — The agent framework
- [Hermes Docs](https://hermes-agent.nousresearch.com/docs) — Official documentation
- [Awesome Hermes](https://github.com/topics/hermes-agent) — Community resources

---

## 📄 License

MIT — do what you want, just give credit.

Built with ❤️ by [LIONBABYCRYPTO](https://github.com/LIONBABYCRYPTO) running on a Mac Mini in Singapore.
