# macbook-setup

Bootstrap a new MacBook with one script.

This repo installs the base developer setup I actually use:

- Xcode Command Line Tools
- Git config + SSH key
- Homebrew for GUI apps and a small number of CLI formulas
- `mise` for runtimes and CLI tools
- `krew` plus the `ctx`, `ns`, and `oidc-login` `kubectl` plugins
- Claude Code
- Webwright runtime plus Codex and Claude Code plugins
- Zsh plugins, a repo-managed `.zshrc`, and non-interactive mise shims

## Quick start

Run this on a fresh machine:

```bash
curl -fsSL https://raw.githubusercontent.com/patrickleet/macbook-setup/main/init.sh | bash
```

The script will:

1. Install Xcode Command Line Tools
2. Prompt for your Git name and email
3. Install Homebrew if needed
4. Create an SSH key and copy the public key to your clipboard
5. Clone this repo into `~/dev/macbook-setup`
6. Install `mise` and all tools from [`mise.toml`](/Users/patrickleet/dev/macbook-setup/mise.toml)
7. Install `krew` and the `ctx` / `ns` / `oidc-login` `kubectl` plugins
8. Install Claude Code
9. Install Webwright and register its Codex / Claude Code plugins
10. Install GUI apps from [`Brewfile`](/Users/patrickleet/dev/macbook-setup/Brewfile)
11. Install Zsh plugins, symlink [`.zshrc`](/Users/patrickleet/dev/macbook-setup/.zshrc) to `~/.zshrc`, and configure mise shims in `~/.zprofile`

## What gets installed

### CLI tools

Most CLI tools and runtimes are managed through [`mise.toml`](/Users/patrickleet/dev/macbook-setup/mise.toml), with exact versions tracked in git.

Current setup includes:

- Runtimes and package managers: Node.js, pnpm, Python, Rust, Go
- Direct binary tools via `http:`, including Upbound `up` and Crossplane CLI
- Infra tools: `kubectl`, `helm`, `kubefwd`, `kn`, `lima`, `colima`, `docker-cli`, `docker-compose`, `aws-cli`, `gh`, `op`, `stripe-cli`, `flyctl`, `jq`, `yq`, `sops`
- `krew` plus the `ctx`, `ns`, and `oidc-login` `kubectl` plugins, installed by [`init.sh`](/Users/patrickleet/dev/macbook-setup/init.sh)
- Python CLI tools via `pipx`, including `gimme-aws-creds` and `git-filter-repo`
- Go-installed CLI tools via `go:`, including `flarectl`
- GitHub release binaries via `github:`, including `glow`, `dctl`, `kn`, and `codiff`
- Local development builds of `git-kb` and `atc` installed through Cargo rather than mise
- OpenCode via the `opencode` mise registry entry
- Global npm packages including `typescript`, `@openai/codex`, and `@xai-official/grok`
- Standalone CLIs installed by [`init.sh`](/Users/patrickleet/dev/macbook-setup/init.sh), including Claude Code
- Webwright from `microsoft/Webwright`, installed by [`scripts/install-webwright.sh`](/Users/patrickleet/dev/macbook-setup/scripts/install-webwright.sh) into the mise-managed Python environment with Chromium and Firefox Playwright browsers

[`scripts/install-webwright.sh`](/Users/patrickleet/dev/macbook-setup/scripts/install-webwright.sh) also registers Webwright for Codex and Claude Code, then installs `webwright@webwright` for both tools when their CLIs are available. Codex uses a generated local marketplace at `~/.local/share/webwright-codex-marketplace` that points to the `~/dev/Webwright` checkout.

Homebrew also manages a small number of CLI formulas that are not available through the current `mise` setup:

- `direnv`
- `docker-buildx`
- `poppler`
- `tree`
- `watch`

### Apps

GUI apps and a few Homebrew-managed CLI exceptions are managed through [`Brewfile`](/Users/patrickleet/dev/macbook-setup/Brewfile).

Current casks include:

- Arc
- Zed
- Ghostty
- Zoom
- Slack
- Discord
- Spotify
- Superwhisper
- Adobe Creative Cloud
- CrossOver
- ProtonVPN
- Dory (Docker engine; `.zshrc` sets `DOCKER_HOST` to `~/.dory/dory.sock`)

Current formula exceptions include:

- `direnv`
- `docker-buildx`
- `poppler`
- `tree`
- `watch`

### Shell setup

The repo-managed [`.zshrc`](/Users/patrickleet/dev/macbook-setup/.zshrc) sets up:

- Powerlevel10k
- `oh-my-zsh` git plugin
- `zsh-autosuggestions`
- `zsh-syntax-highlighting`
- `mise` shell activation
- ATC shims (`~/.local/share/atc/shims/bin`) kept ahead of mise tool bins on each prompt, so `codex` and `grok` resolve to the shims
- `direnv` shell hook
- AWS CLI tab completion for `aws`
- `~/.krew/bin` on `PATH`
- `DOCKER_HOST` pointing at Dory (`unix://$HOME/.dory/dory.sock`)
- A few personal aliases and helper functions

Interactive Zsh sessions use the full `mise activate zsh` integration from
`.zshrc`. Login and non-interactive sessions do not read `.zshrc`, so
[`scripts/configure-zprofile.sh`](/Users/patrickleet/dev/macbook-setup/scripts/configure-zprofile.sh)
maintains a marker-delimited `mise activate zsh --shims` block in
`~/.zprofile`. This makes mise-managed tools available to Git hooks, IDEs, and
automation while preserving Dory's managed block and other profile content.

pnpm is installed directly by mise rather than Corepack. Its exact version is
pinned in [`mise.toml`](/Users/patrickleet/dev/macbook-setup/mise.toml), where
Renovate proposes version changes for review.

## Updating the setup

Edit the source files in this repo, then re-run the relevant install step:

```bash
mise install
./scripts/repair-go-tools.sh
./scripts/install-webwright.sh
./scripts/update-tools.sh
brew bundle --file=~/dev/macbook-setup/Brewfile
ln -sf ~/dev/macbook-setup/.zshrc ~/.zshrc
~/dev/macbook-setup/scripts/configure-zprofile.sh
```

`init.sh` can also be re-run safely on an existing machine. It checks for existing installs and updates the cloned repo when possible.

Versions in [`mise.toml`](/Users/patrickleet/dev/macbook-setup/mise.toml) are pinned. Renovate uses the native `mise` manager from [`.github/renovate.json`](/Users/patrickleet/dev/macbook-setup/.github/renovate.json) to open pull requests when newer releases are available. Install the Renovate GitHub App for this repository to enable those pull requests.

After a Renovate pull request is merged into `main`, the background updater fast-forwards the local checkout to `origin/main` and applies the checked-in versions:

```bash
~/dev/macbook-setup/scripts/update-tools.sh
```

That script runs `mise install --yes` and `mise prune --yes`, repairs the dependent binaries and Docker Compose link, and refuses to run when the checkout is not on a clean `main` branch. It does not resolve upstream versions itself or upgrade Homebrew, Webwright, Krew plugins, or Zsh plugin checkouts.

To enable background updates on macOS, install the included LaunchAgent:

```bash
~/dev/macbook-setup/scripts/install-auto-updates.sh
```

It writes `~/Library/LaunchAgents/com.patrickleet.macbook-setup.mise-updates.plist` and logs to `~/Library/Logs/macbook-setup-mise-updates*.log`. The agent runs on login and hourly at `:15`, synchronizing `main` before applying pinned mise versions. Output is written line by line, so `tail -f` on the log shows progress while a run is in flight.

When a run refuses to start or a step fails, `update-tools.sh` posts a macOS notification with the reason. A run that keeps failing the same way notifies again at most every six hours, and the next successful run resets that. Notifications are sent through `osascript`, so they appear under Script Editor in System Settings → Notifications.

To remove that LaunchAgent later:

```bash
~/dev/macbook-setup/scripts/uninstall-auto-updates.sh
```

## Files

- [`init.sh`](/Users/patrickleet/dev/macbook-setup/init.sh): bootstrap script
- [`scripts/install-webwright.sh`](/Users/patrickleet/dev/macbook-setup/scripts/install-webwright.sh): installs or refreshes Webwright runtime and agent plugins
- [`scripts/repair-go-tools.sh`](/Users/patrickleet/dev/macbook-setup/scripts/repair-go-tools.sh): rebuilds missing Go internal tool binaries after mise installs Go
- [`scripts/configure-zprofile.sh`](/Users/patrickleet/dev/macbook-setup/scripts/configure-zprofile.sh): idempotently enables mise shims for login and non-interactive Zsh while preserving other profile content
- [`scripts/test-configure-zprofile.sh`](/Users/patrickleet/dev/macbook-setup/scripts/test-configure-zprofile.sh): validates profile preservation, idempotence, and login-shell pnpm resolution in an isolated fixture
- [`scripts/update-tools.sh`](/Users/patrickleet/dev/macbook-setup/scripts/update-tools.sh): synchronizes clean `main` and applies pinned mise versions
- [`mise.toml`](/Users/patrickleet/dev/macbook-setup/mise.toml): runtimes and CLI tools
- [`.github/renovate.json`](/Users/patrickleet/dev/macbook-setup/.github/renovate.json): Renovate configuration for mise dependencies
- [`Brewfile`](/Users/patrickleet/dev/macbook-setup/Brewfile): GUI apps
- [`.zshrc`](/Users/patrickleet/dev/macbook-setup/.zshrc): shell config symlinked into the home directory

## Notes

- The SSH public key is copied to your clipboard during setup so you can add it to GitHub.
- The script expects this repo to live at `~/dev/macbook-setup`.
- Restart your terminal after setup so the shell changes take effect.
