# Dotfiles

Dotfiles for machine-agnostic setup including support for macOS, Arch Linux, and Debian-based Linux. It is based on [chezmoi](https://www.chezmoi.io/) for managing files and will require installing it as the main dependency before this can be set up.

Secondary dependencies are 1Password for managing some secrets and SSH keys, and Homebrew for macOS. Attempts are made to provide this during provisioning the dotfiles through [chezmoi scripts](https://www.chezmoi.io/user-guide/use-scripts-to-perform-actions/), but it may not work perfectly yet.

All tool configurations follow the [XDG Base Directory Specification](https://specifications.freedesktop.org/basedir-spec/latest/) to keep `$HOME` clean. Config goes in `~/.config/`, data in `~/.local/share/`, cache in `~/.cache/`, and state in `~/.local/state/`.

## Install

Because of the heavy reliance on the 1Password CLI (`op`), that needs to be [installed](https://developer.1password.com/docs/cli/get-started/) first, before anything else can be installed.

After 1Password CLI is installed, a new machine can be set up by installing and bootstrapping at the same time with:

```
sh -c "$(curl -fsLS get.chezmoi.io)" -- -b "$HOME/.local/bin" init --apply "dakotahp"
```

During `init`, chezmoi will prompt for two configuration flags:

* **work_computer**: enables work git identity and `~/.gitconfig-work` setup
* **dev_computer**: enables [mise](https://mise.jdx.dev/) for managing language runtimes (Go, Node, Ruby). Debian-based machines always get mise, for the latest btop, Neovim, lazygit, and lazydocker
* **gpg_passphrase_ref** (Linux only): 1Password secret reference that `gpg-unlock` reads; leave it empty to skip

From here the scripts will create XDG directories, install packages (via Homebrew on macOS, yay on Arch, or apt and mise on Debian-based Linux), configure macOS defaults, install oh-my-zsh and plugins, and apply dotfiles to `~`.

## Daily Workflow

The most up-to-date info is on the [quick start guide](https://www.chezmoi.io/quick-start/). The gist is to always edit actual dotfiles with `chezmoi edit ~/.config/zsh/.zshrc` or relevant file name which uses the temporary state of chezmoi before applying changes. Then `chezmoi diff` to see what changes will occur, and `chezmoi apply` to make them effective.

The repo is at `chezmoi cd` to be able to commit changes for the remote repo.

### Two chezmoi behaviors that cost time if you forget them

**Deleting from the source does not delete the target.** Remove a file or directory from this repo and `chezmoi apply` leaves the deployed copy in place, so a rename produces two live copies and the old one keeps working. This matters most for skills and agents, where the stale copy still registers and shows up alongside the new one. Delete the target by hand, or use `chezmoi destroy <target>`.

**A drifted file can silently halt the rest of the apply.** If a target has changed since chezmoi last wrote it, apply stops to ask before overwriting. With no terminal to prompt on it aborts at that file, and since it walks paths in order, everything alphabetically after it never applies. `~/.config/claude/settings.json` triggers this routinely because Claude Code writes to it. If an apply seems to have done nothing, resolve that file first with `chezmoi apply --force <path>`, then apply normally.

## Checking Changes

Run `script/check` after editing templates or scripts. It is manual, with no hook or CI, and takes a few seconds. It catches the three ways these files usually break:

* **A template that does not render.** Every `.tmpl` is rendered for six machine profiles (Mac work, Mac personal, Arch, Debian, Ubuntu, other Linux), so a typo in a branch this machine never takes still fails.
* **Invalid JSON or TOML.** Rendered `.json` and `.toml` files are parsed, for example `settings.json`, which Claude Code refuses to load if it is broken.
* **Shell script bugs.** `shellcheck` lints the bash scripts in `bin/`, `script/`, and `.chezmoiscripts/`, including the rendered output of templated ones.

It does not render the templates that read from 1Password, and it does not lint zsh files, which `shellcheck` does not support. It also cannot tell you what `chezmoi apply` will do on a real machine; `chezmoi diff` covers that.

## Shell Architecture

Shell configuration is modular. Rather than a monolithic `.zshrc`, interactive shell config is split into numbered files under `~/.config/zshell_components/` that are sourced in sort order:

* `0-xdg-setup.sh`: XDG environment variables for ~30 tools
* `1-oh-my-zsh.sh`: oh-my-zsh framework and plugins
* `2-aliases.sh`: shell aliases
* `3-claude-launcher.sh`: wraps `claude` to pin its per-session model and effort, and to put mise shims on `PATH`
* `4-1password.sh`: picks how 1Password asks for approval (Linux only)
* `mise.sh`: mise activation (dev and Debian-based machines)

To add new shell configuration, create a new numbered file in `dot_config/zshell_components/` rather than appending to `dot_config/zsh/dot_zshrc.tmpl`.

`~/.zshenv` is the only zsh file in the home folder. It sets `ZDOTDIR`, which tells zsh to read `.zprofile` and `.zshrc` from `~/.config/zsh/`. Some installers still add lines to `~/.zshrc`, which zsh now ignores. Move those lines to `~/.config/zsh/.zshrc.local`.

## Machine-Local Overrides

Chezmoi creates these files on first run for per-machine customization. They are not tracked by the repo:

* `~/.config/zsh/.zshrc.local`: extra shell config
* `~/.gitconfig.local`: extra git config
* `~/.aliases.local`: extra aliases
* `~/.env.local`: extra environment variables (machine-specific secrets, paths, etc.)
* `~/.config/dotfiles/private-words`: words that must not enter this repo, one per line

`~/.config/mise/config.toml` holds extra or changed mise tool versions for one machine. The repo's baseline is `~/.config/mise/conf.d/baseline.toml`, and `config.toml` wins when both set a tool. `mise use -g` writes to `config.toml`, so the baseline stays as the repo has it.

Use these for anything specific to one machine that shouldn't be committed.

## Secrets

`~/.env` is rendered from `private_dot_env.tmpl`, which reads values out of 1Password. The values are baked in at `chezmoi apply` time, so shell startup has no runtime dependency on 1Password, but **1Password has to be unlocked when you run `chezmoi apply`** or the render fails.

Machine-specific values go in `~/.env.local` instead, which is untracked.

### Privacy checks

This repo is public, so three checks look for private details before they get out:

* `script/privacy-check` runs as part of `script/check`. It fails on secrets (`gitleaks`), on email addresses that are not in its allowed list, and on new uses of a word from `~/.config/dotfiles/private-words`.
* `script/privacy-review` asks Claude to read the unpushed commits. The `pre-push` hook runs it and stops the push if it finds something or cannot run. `git push --no-verify` skips it. It can miss things.
* GitHub push protection blocks a push that contains a known type of key or token.

The `/start-day` skill reads the work calendar ID from `WORK_CALENDAR_ID`. Export it in `~/.env.local`.

### 1Password over SSH

On Linux, each new shell checks for an SSH connection. At the desktop, `op` and SSH keys use the 1Password app and its approval window. Over SSH, `op` asks for the account password in the terminal, and SSH uses a forwarded agent or `~/.ssh/id_ed25519`.

* Run `op account add` once per machine, with `OP_BIOMETRIC_UNLOCK_ENABLED=false` set, before you use `op` over SSH.
* Run `opsign` in each SSH shell that needs `op`.
* Run `op-mode ssh` or `op-mode desktop` to switch the current shell, for example in a tmux pane that you opened at the desktop. `op-mode` alone prints the current mode.

### Commit signing on Linux

`gpg-unlock` reads the gpg passphrase from 1Password and unlocks signing for the whole machine until the time limit in `gpg-agent.conf`. At the desktop you approve it in the 1Password window. Over SSH you type the 1Password account password.

`chezmoi init` asks for the secret reference (`op://vault/item/field`) once on each Linux machine, and keeps it in `~/.config/chezmoi/chezmoi.toml`. It is not the passphrase, and it stays out of this repo.

If signing is locked, `pinentry-context` picks how gpg asks. It opens a window at the desktop and asks in the terminal over SSH, as `op-mode` says. In Claude Code it refuses at once, because a prompt there breaks the terminal. Run `gpg-unlock` in your own terminal, then let Claude retry.

## Claude Code

Claude Code config is tracked here and deploys to `~/.config/claude/` rather than `~/.claude/`, because `0-xdg-setup.sh` exports `CLAUDE_CONFIG_DIR`. What lives there:

* `CLAUDE.md`: global instructions applied in every project
* `skills/`: slash commands and multi-step workflows
* `agents/`: subagent definitions, each pinning a model, an effort level, and a tool scope
* `settings.json`: permissions, sandbox, hooks, plugins

### Planning to implementation chain

These are meant to be run in order, the first two usually in the same session:

1. `/technical-plan`: a short human-facing overview. Approach, the decisions that mattered and their rejected alternatives, blast radius, risks, sequencing. Deliberately excludes schemas and signatures so it stays readable.
2. `/technical-requirements-document`: the detailed spec, run straight afterward so it inherits the plan's context. Ends in a ticket-by-ticket breakdown and offers to create the tickets in Linear.
3. `/feature <ticket>` per ticket, in its own session. Each starts cold, which is why the TRD's governing rule is that every ticket must be implementable without having seen the planning conversation.

`/product-requirements` writes a PRD if a product spec is needed first, though that is usually a PM's job now.

**`/feature` expects a defined task and will refuse a vague one.** Its Step 2 validates a specification you give it rather than designing one, so an investigation that happened to find a bug is not sufficient input; it will offer to write the ticket first. That refusal is deliberate, since promoting an informal session to a spec turns unreviewed assumptions into implemented code.

**`build` and `/feature` are alternatives, not layers.** Do not dispatch one through the other. `/feature` runs the full pipeline (spec validation, TDD, two review passes, draft PR) and needs no agent prefix, because its subagents pin their own tiers. `build` is for a scoped change that does not warrant all of that.

### Model and effort are deliberately not in settings.json

Claude Code writes interactive `/model` and effort changes back into `settings.json` itself. Tracking those two keys therefore meant chezmoi and Claude Code taking turns overwriting each other, and it meant an ad-hoc switch for one task silently became the default for every session afterward. Both keys were removed for that reason, so **do not add `model` or `effortLevel` back to `settings.json.tmpl`.**

The defaults live in `3-claude-launcher.sh` instead, passed as `--model` and `--effort`. Command-line flags outrank settings files and apply to a single invocation, so every launch starts from a known baseline no matter what the previous session persisted. Change them for one shell with `CLAUDE_DEFAULT_MODEL` and `CLAUDE_DEFAULT_EFFORT`, or edit the launcher to move the baseline.

The corollary is that **nothing can learn the session's live effort by reading `effortLevel`.** The launcher's flag is never written back, so the key holds whatever an interactive change last persisted, which is usually a different value from the running session. `/feature` Step 0 tried reading it and passed silently whenever the stale value happened to match, so it now reports the model and asks a human to confirm effort instead.

### GPG signing inside the sandbox

Commits are signed and the sandbox blocks that by default, so `settings.json.tmpl` carries three rules that exist only to let a sandboxed `git commit` sign. They look removable and are not:

- `sandbox.filesystem.allowWrite` on `gnupg`, because gpg takes a lockfile in `GNUPGHOME` before it touches the keybox.
- `sandbox.network.allowUnixSockets` for `S.gpg-agent` and `S.keyboxd`, because on macOS the agent sockets live in that same directory. Dropping just these two fails with `IPC connect call failed`; dropping just the write rule fails with `Operation not permitted`.
- A `SessionStart` hook running `gpgconf --launch gpg-agent`, because a sandboxed gpg cannot cold-start the agent: spawning it means creating its socket, and the daemon would inherit the sandbox. Without the hook the first commit after a reboot fails with `No agent running`.

`allowUnixSockets` is macOS-only and ignored on Linux, where the sockets live under `/run/user` instead.

### The CircleCI CLI cannot be sandboxed

`circleci` is in `sandbox.excludedCommands` because no combination of allowlists makes it work. It reads the system boot time through `gopsutil` on every invocation, that is a `sysctl kern.boottime` call the sandbox denies, and the CLI treats the failure as fatal. It exits 1 with `getting boot time: operation not permitted` before parsing arguments, so even `circleci version` fails. There is no config or env var to skip it.

Allowlisting is therefore not an option for the CLI, only exclusion. The `circleci.com` and `app.circleci.com` entries in `allowedDomains` and the matching `WebFetch` rules are for everything else that talks to CircleCI, a sandboxed `curl` against `api/v2` or fetching a pipeline page, which do work through the normal allowlist.

### Git over SSH cannot be sandboxed

`git fetch *`, `git push *`, `git ls-remote *`, `git-spice *` and `gh *` are excluded. The trailing ` *` matters: an entry with no wildcard matches only the bare command with no arguments, so a plain `git fetch` entry left `git fetch origin <branch>` sandboxed. The sandbox routes git's SSH through its SOCKS proxy with `nc -X 5`, but the proxy requires a username and password that `nc` never sends, so the handshake dies with `Connection to UNKNOWN port 65535: Broken pipe`. The SSH key also lives in the 1Password agent socket, which the sandbox does not expose.

An exclusion applies only when every command in the Bash call is excluded. `cd repo && git push`, `git -C repo push` and `gh pr view | jq` all stay sandboxed and fail with `Operation not permitted` on `~/.ssh/known_hosts` or `~/.config/gh/config.yml`. A `2>&1` redirect, or two excluded commands joined with `&&`, still match. The global `CLAUDE.md` tells agents to run these commands bare for this reason. Without that rule the first attempt fails in the sandbox and the retry without it succeeds.

`git pull` is deliberately not excluded: its merge can run repo hooks and merge drivers. `git fetch` is deliberately not in `permissions.allow`, so the auto-mode check still reviews its arguments, since `--upload-pack` runs a command outside the sandbox.

Note that `excludedCommands` is read at session start and does not hot-reload, so a change here needs a new session. The filesystem and network rules above do reload live.

### Mode agents

Three agents in `agents/` exist to pick a tier by naming the kind of work rather than by remembering a model and an effort level. Prefix an agent-view prompt with one:

```
plan turn PROJ-88 into a technical plan and TRD
build PROJ-91: add the CSV export endpoint
quick rename the stale `apiV1` constant everywhere
```

| Agent | Tier | For |
|---|---|---|
| `plan` | opus / xhigh | Producing a plan, design, or decision. Errors here multiply into every ticket downstream. |
| `build` | sonnet / high | Implementing one already-planned ticket. |
| `quick` | haiku / low | A task you already know is easy. Abandon it rather than pushing through if it turns out not to be. |

Each applies to that single dispatch and leaves nothing behind. Typing `/model opus` as its own input in the agent view also works, but it stays in effect for later dispatches until cleared with `/model default`, which is the behavior the launcher defaults exist to avoid.

Two read-only helpers pair with `plan`: `plan-falsifier` verifies a draft plan's assumptions against the real code and cites `file:line`, and `plan-rederiver` derives an independent plan from the requirements alone so you can diff it for blind spots. Run both on a draft before cutting tickets, since a flaw in the plan propagates into all of them.

## Packages

Packages are defined in `.chezmoidata/packages.toml` with sections for `common`, `homebrew`, `homebrew_cask`, and `yay` (Arch). The `run_onchange` script watches this file and re-runs the appropriate package manager when it changes.

To add a new tool, add it to the relevant section in `packages.toml` and run `chezmoi apply`.

## Components

The dotfiles install and configure the following tools:

* [starship](https://starship.rs/): CLI prompt
* [oh-my-zsh](https://ohmyz.sh/): zsh framework with plugins
* [fzf](https://github.com/junegunn/fzf): fuzzy finder
* [zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions): fish-like autosuggestions
* [zsh-syntax-highlighting](https://github.com/zsh-users/zsh-syntax-highlighting): command syntax highlighting
* [zoxide](https://github.com/ajeetdsouza/zoxide): smarter cd
* [eza](https://github.com/eza-community/eza): modern ls replacement (aliased to `ls`)
* [bat](https://github.com/sharkdp/bat): cat with syntax highlighting (aliased to `cat`)
* [ripgrep](https://github.com/BurntSushi/ripgrep): fast recursive search
* [mise](https://mise.jdx.dev/): language runtime manager (dev machines only)
* [lazygit](https://github.com/jesseduffield/lazygit): terminal UI for git

Of those, the ones whose config is tracked in `dot_config/` are git, lazygit, mise, readline, starship, and claude. Everything else is installed but runs on defaults.

On Omarchy, chezmoi also adds natural mouse scrolling to `~/.config/hypr/input.lua`. `modify_input.lua` adds only that block and keeps the rest of the file, so touchpad and other settings stay local to each machine.

## Utility Scripts

The `bin/` directory is on `$PATH` and contains:

* **gday**: daily setup runner; reads `GDAY_STEPS` from a project-local `.env.gday` file and executes each step
* **abs-upload**: uploads audio files to Audiobookshelf as podcast episodes (`-p` podcast, `-t` episode title, `-l` library); default podcast is "YouTube Videos"; reads the server URL and API key from 1Password, or `ABS_URL` and `ABS_TOKEN`; used by the `/video-to-podcast` skill
* **host-color**: sets the prompt color of this machine's hostname; shows a list to pick from, or takes a color name; `auto` goes back to the color picked from the hostname
* **signoff**: pre-commit CI validation; reads `SIGNOFF_CI_STEPS` from a project-local `.env.signoff`, runs them, and creates a signed git tag on success

`dot_local/bin/` is deployed to `~/.local/bin` and contains:

* **caffeinate-toggle**: toggles a one-hour `caffeinate` session that keeps the display awake, with a notification
* **claude-vault-context**: links Claude sessions to their work project folder in the Obsidian vault; `--find KEY` prints the folder for a ticket or Linear project ID
* **github-digest**: merges safe Dependabot bumps one at a time and writes a GitHub digest to the Obsidian vault; changes nothing without `--merge` or `--publish`; see [GitHub digest job](#github-digest-job)
* **gpg-unlock**: unlocks commit signing with the passphrase from 1Password (Linux only); see [Commit signing on Linux](#commit-signing-on-linux)
* **merge-window**: go/no-go check before merging to the main branch of a work repo; `-w` waits until it is safe
* **pinentry-context**: picks a window, a terminal prompt or a refusal when gpg asks for a passphrase (Linux only)

### GitHub digest job

`github-digest` runs from cron on an always-on machine. It needs `jq`, `curl` and `gh` 2.53.0 or newer. The `gh` package that Ubuntu and Linux Mint ship is too old, so use [GitHub's package source](https://github.com/cli/cli/blob/trunk/docs/install_linux.md) there.

1. Create two GitHub tokens, so that the job cannot open private repos of any organization:

   * A [fine-grained token](https://github.com/settings/personal-access-tokens/new) for all repositories that you own. Repository permissions: Contents, Pull requests, Workflows and Actions (read and write), Commit statuses (read-only).
   * A [classic token](https://github.com/settings/tokens/new) with only the `notifications` scope. GitHub has no fine-grained access to notifications.

   Without these tokens, the job uses the `gh` login of the machine.
2. Create `~/.config/github-digest/env` with mode `600`:

   ```sh
   GITHUB_REPO_TOKEN=<fine-grained token>
   GITHUB_NOTIFICATIONS_TOKEN=<classic token>
   CRYSTAL_COVE_URL=https://obsidian.example.com/
   CRYSTAL_COVE_TOKEN=<MCP_AUTH_TOKEN of the Crystal Cove server>
   ```

3. Run `script/test-github-digest` in this repo. Then test the job in two steps. `github-digest` only prints. `github-digest --publish` also writes the note, and still merges nothing.
4. Create the log folder: `mkdir -p ~/.local/state`. Cron cannot start the job without it.
5. Add the job with `crontab -e`. Cron uses the time zone of the machine, and `PATH` must include the folder that holds `gh`:

   ```cron
   PATH=/usr/local/bin:/usr/bin:/bin
   0 4 * * * $HOME/.local/bin/github-digest --merge --publish >>$HOME/.local/state/github-digest.log 2>&1
   ```

It merges a bump only if Dependabot wrote every commit, only dependency files change, the version is a patch or a minor, and CI passes after a rebase. If a CI job never started because GitHub had no free machine, it starts that job again, once per run. Everything else goes under "Needs you" in the digest. It ignores bumps that are more than 30 days old. It reads CI results from GitHub Actions and commit statuses. For checks from other GitHub Apps, such as code scanning, it uses the merge state that GitHub gives the PR, because fine-grained tokens cannot read those checks. If it cannot write to the vault, it prints the digest to the log.

"Other repos" lists notifications from repos that you do not own, without the owners in `SKIP_OWNERS`. It shows everything new since the last run, read or not, and older items that are still unread. Each item has the start of its newest comment. The job cannot read comments in private repos, so those items show only the title.

## Operating System Support

The following OSes are supported at this time:

* macOS
* Arch Linux

Package management is the major thing that prevents other OSes and work is being done to remove that dependency.

## Git Configuration

### Pre-commit Hook

A global pre-commit hook at `~/.config/git/hooks/pre-commit` warns before committing directly to `master` or `main`. In personal repos where this is fine, opt out per-repo with:

```
git config hooks.allowMasterCommit true
```

In non-interactive environments (CI, scripts, Claude Code) the hook detects the missing terminal and rejects the commit. To allow non-interactive commits to master/main in a specific repo, set the same config option above.

If the canonical GPG key is imported into the machine, the default git configuration for all repositories is to use that signing key and a personal git identity.

For work machines, `init` will ask if the machine is for work and a boolean config value will be set and set up an empty `~/.gitconfig-work` git config file.

The global `.gitconfig` dot file will import `.gitconfig-work`, if available, in the home directory. This allows for using a different git identity and info for any repos under `~/Code/work/`. Add the appropriate values to `~/.gitconfig-work` for it to take effect so commits to work codebases have the appropriate email and GPG key:

```
[user]
  email =
  name =
  signingkey =
```

This requires [creating a brand new GPG key](https://docs.github.com/en/authentication/managing-commit-signature-verification/generating-a-new-gpg-key) associated with the work email address and [adding](https://github.com/settings/keys) to GitHub. `signingkey` value should be set to the short name of the signing key from `gpg --list-secret-keys --keyid-format=long`.
