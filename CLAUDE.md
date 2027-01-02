# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What This Is

A chezmoi-managed dotfiles repository supporting macOS, Arch Linux, and Debian-based Linux. Files prefixed with `dot_` map to `~/.*` (e.g., `dot_zshenv.tmpl` → `~/.zshenv`). Files under `dot_config/` map to `~/.config/`. The `private_` prefix marks files containing sensitive data.

## Key Commands

```bash
chezmoi apply              # Apply dotfiles to home directory
chezmoi diff               # Preview what chezmoi apply would change
chezmoi edit ~/.config/zsh/.zshrc  # Edit a managed file through chezmoi
chezmoi cd                 # Navigate to this source repo
chezmoi data               # Show template data (work_computer, dev_computer, etc.)
```

Run `script/check` before every commit. It renders every template for six machine profiles (Mac work, Mac personal, Arch, Debian, Ubuntu, other Linux), validates rendered JSON and TOML, runs `shellcheck` on the bash scripts, and runs `script/privacy-check`. Templates that read secrets from 1Password are skipped.

## Chezmoi Template System

Templates use Go text/template syntax (`{{ }}`). Key template variables defined in `.chezmoi.toml.tmpl`:

- `.work_computer` / `.dev_computer` — booleans prompted on `chezmoi init`
- `.gpg_passphrase_ref` — 1Password reference for `gpg-unlock`, prompted on `chezmoi init` (Linux only). Read it with `get`, because machines that did not run `init` again do not have it
- `.xdgConfigDir`, `.xdgCacheDir`, `.xdgDataDir`, `.xdgStateDir` — XDG paths
- `.chezmoi.os` — `"darwin"` or `"linux"`
- `.chezmoi.osRelease.id` — e.g., `"arch"`. Read `idLike` with `get`, because Arch and Debian do not set it
- `.githubUsername` — `"dakotahp"`

Conditional blocks control OS-specific and machine-type-specific behavior throughout.

## Architecture

### Shell Loading Order

1. `dot_zshenv.tmpl` — sets `ZDOTDIR` to `~/.config/zsh`. The only zsh file that must stay in `$HOME`
2. `dot_config/zsh/dot_zprofile.tmpl` — login shell setup (brew, mise shims)
3. `dot_config/zsh/dot_zshrc.tmpl` — interactive shell: starship, zoxide, env vars, then dynamically sources all `*.zsh`/`*.sh` files from `dot_config/zshell_components/` in sort order
4. `dot_config/zshell_components/0-xdg-setup.sh.tmpl` — XDG env vars for ~30 tools
5. `dot_config/zshell_components/1-oh-my-zsh.sh.tmpl` — oh-my-zsh + plugins
6. `dot_config/zshell_components/2-aliases.sh.tmpl` — shell aliases
7. `dot_config/zshell_components/4-1password.sh.tmpl` — `op-mode`: desktop or SSH approval for 1Password and gpg (Linux only)
8. `dot_config/zshell_components/mise.sh.tmpl` — mise activation (dev and Debian-based machines)

`3-claude-launcher.sh.tmpl` wraps `claude` so mise shims are on PATH for agent shells.

The numeric prefixes control load order. New shell components go here as numbered files.

### Secrets

Environment secrets load from `dot_env.tmpl` which pulls values from 1Password at template render time. Machine-local env vars go in `~/.env.local` (not managed by chezmoi).

### Chezmoi Scripts (`.chezmoiscripts/`)

Scripts run during `chezmoi apply` with execution order controlled by naming:
- `run_before_*` — prerequisites (e.g., install Homebrew)
- `run_once_*` — one-time setup (XDG dirs, oh-my-zsh, macOS defaults)
- `run_onchange_*` — re-run when content changes (package installation watches `packages.toml`)

Package lists live in `.chezmoidata/packages.toml` with sections for `common`, `homebrew`, `homebrew_cask`, `yay`, and `apt`.

### Git Configuration

`dot_config/git/config` uses conditional includes: repos under `~/Code/work/` load `~/.gitconfig-work` for work identity. GPG signing is on by default. The pre-commit hook in `dot_config/git/hooks/` prevents direct commits to master/main unless a repo sets `hooks.allowMasterCommit`. The pre-push hook runs the script that a repo names in `hooks.prePush`, and does nothing in other repos.

### Machine-Local Overrides

Files not managed by chezmoi for per-machine customization (created by `run_once_after_create_dotlocal_files.sh`):
- `~/.config/zsh/.zshrc.local` — extra shell config
- `~/.gitconfig.local` — extra git config
- `~/.aliases.local` — extra aliases
- `~/.env.local` — extra environment variables
- `~/.config/dotfiles/private-words` — words that `script/privacy-check` must keep out of this repo

`~/.config/mise/config.toml` is also local, but mise creates it, not the script. It overrides the repo's baseline in `~/.config/mise/conf.d/baseline.toml` (source: `dot_config/mise/conf.d/baseline.toml.tmpl`). Put baseline tools in the template, never in `config.toml`.

### Claude Code Config (`dot_config/claude/`)

Source for `~/.config/claude/`: global `CLAUDE.md`, `settings.json.tmpl`, `skills/`, `agents/`, `plugins/`. Always edit here, never the deployed copy; the sandbox blocks writes to the deployed paths. Skills reach the Obsidian vaults through the obsidian-vault MCP server. `.chezmoidata/vaults.toml` holds the work vault path, which only `claude-vault-context` uses.

### Utility Scripts (`bin/`)

Not deployed by chezmoi (listed in `.chezmoiignore`). Added to `$PATH` via `dot_config/zsh/dot_zshrc.tmpl`. Notable: `gday` (daily setup runner), `signoff` (CI validation + signed tag creation), `abs-upload` (upload audio to Audiobookshelf as podcast episodes). The README "Utility Scripts" section lists every script in `bin/` and `dot_local/bin/`; update it when you add one.

`dot_local/bin/` is deployed to `~/.local/bin` (e.g. `merge-window`, `caffeinate-toggle`, `claude-vault-context`).

## Pre-commit

`script/check` is the full lint and test step for this repo. Run it before every commit and push.

This repo is public. `script/privacy-check` looks for secrets, email addresses, and words from `~/.config/dotfiles/private-words`. Never copy words from that file into the repo. The `pre-push` hook runs `script/privacy-review`, which asks Claude to look for private details in the commits. Never skip it with `--no-verify`.

## Conventions

- Changes end up on master. Do not open pull requests or push other branches.
- Do not push master unless I ask. I push it myself, so finished work stops at local master.
- Branches and worktrees are fine for the work itself. Once I approve the change, merge it into local master (`git merge --ff-only`), then remove the worktree and branch.
- Committing directly on master is also fine. The repo sets `hooks.allowMasterCommit` so the pre-commit hook allows it.
- 2-space indentation, UTF-8, LF line endings (`.editorconfig`)
- Files ignored by chezmoi are listed in `.chezmoiignore`
- XDG Base Directory Specification is enforced — tools should not pollute `$HOME`
- New shell config should be a numbered file in `dot_config/zshell_components/`, not appended to `dot_config/zsh/dot_zshrc.tmpl`
