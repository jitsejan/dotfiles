# Dotfiles & Machine Setup

A single, reproducible source of truth for my macOS development machine. Clone the
repo, run one script, and the machine is provisioned: packages installed, shell
configured, apps set up, and config files symlinked.

## The approach

- **Declarative where possible.** A [Brewfile](#brewfile) lists every package, cask,
  VS Code extension, and npm global. `brew bundle` makes the machine converge to that list.
- **Idempotent scripts.** Every script checks "is this already done?" before acting,
  so re-running `bootstrap.sh` is safe.
- **Symlinks, not copies.** Shell/terminal configs live in the repo and are symlinked
  into `~/.config`, so editing a tracked file *is* editing the live config.
- **One command to rule them all.** `./scripts/bootstrap.sh` orchestrates everything.
- **Works without admin rights.** The same scripts provision a locked-down,
  IT-managed Mac — see [No-admin mode](#no-admin-mode).
- **Secrets stay out of git.** `fish_variables` and other sensitive stores are gitignored.

```bash
# Full setup on a fresh machine
git clone git@github.com:jitsejan/dotfiles.git ~/dotfiles
cd ~/dotfiles
./scripts/bootstrap.sh
```

## Repository layout

```
dotfiles/
├── Brewfile                 # all brew/cask/vscode/npm packages
├── README.md
├── dotfiles.code-workspace  # VS Code workspace
├── .gitignore               # ignores secrets, .DS_Store, .venv, swap files
├── .config/
│   ├── fish/                # fish config (optional; zsh is the shell)
│   ├── iterm2/             # terminal profile (DynamicProfiles JSON)
│   ├── starship.toml        # prompt
│   ├── obsidian/            # tracked Obsidian config (app, theme, plugins)
│   ├── zsh/                 # zsh config (zshrc.zsh) + optional fish handoff
│   ├── claude/CLAUDE.md     # personal Claude Code rules → ~/.claude/CLAUDE.md
│   └── vscode/              # settings.json + keybindings.json
└── scripts/
    ├── bootstrap.sh         # orchestrator
    ├── lib/common.sh        # admin detection + path resolution, sourced by all
    ├── install_brew.sh      # Homebrew + brew bundle
    ├── install_node.sh      # node via fnm when brew would compile it
    ├── setup_shell.sh       # zsh: plugins + ~/.zshrc hook
    ├── install_python_tools.sh
    ├── install_apps.sh      # npm globals
    └── setup_*.sh           # per-tool setup (docker, dock, obsidian, …)
```

## Bootstrap flow

`bootstrap.sh` runs these steps in order:

0. **Admin detection** — `scripts/lib/common.sh` checks group membership and sets
   `DOTFILES_NO_ADMIN`. Everything downstream branches off that one flag.
1. **OS detection** — macOS runs `install_brew.sh`; Linux falls back to a
   (not-yet-implemented) `install_apt.sh`.
   `brew bundle` runs with `--verbose`, so downloads and any from-source compile
   show as they happen; set `DOTFILES_QUIET=1` for the terse output.
2. **Symlink configs** (see the list below) — done early so the shell setup finds
   its config already in place.
3. **zsh as the interactive shell** — `setup_shell.sh`. Clones the two zsh
   plugins if Homebrew doesn't have them and hooks `.config/zsh/zshrc.zsh` into
   `~/.zshrc`. zsh is the macOS default, so no `chsh` and no admin needed.
4. **Python tooling** — `install_python_tools.sh`.
5. **npm globals** — `install_apps.sh`.
6. **Per-tool setup** — Obsidian, Docker, Fork, Terraform,
   git-filter-repo, Dock.
7. **Manual-step summary** — anything that could not be automated (an admin-only
   installer, Obsidian's plugin browser) is collected during the run and printed
   at the end, so it doesn't scroll past unnoticed.

The symlinks created in step 2:
   - `~/.config/starship.toml` → repo `.config/starship.toml`
   - `~/.config/fish` → repo `.config/fish`
   - `~/.config/zsh` → repo `.config/zsh` (the zsh config)
   - `~/Library/Application Support/Code/User/settings.json` → repo
     `.config/vscode/settings.json`
   - `~/Library/Application Support/Code/User/keybindings.json` → repo
     `.config/vscode/keybindings.json`

   All of them go through `link_config` in `scripts/lib/common.sh`. A real file or
   directory already in the way (a hand-made `~/.config/fish` on a fresh Mac, say)
   is moved to `<path>.backup-<timestamp>` and listed as a manual step — never
   deleted. A symlink pointing somewhere else is replaced, a missing source is
   skipped with a warning, and each new link is read back to confirm it took.
   - (skipped if VS Code hasn't been launched once yet — its `User/` directory
     won't exist; re-run `bootstrap.sh` after first launch)

## Brewfile

The Brewfile is the heart of the setup — `brew bundle` installs everything in it.

It is evaluated as **Ruby**, which lets one file serve both machine types. Two
helpers do that work:

- `no_admin` — reads `HOMEBREW_DOTFILES_NO_ADMIN` and swaps Docker Desktop for
  colima, and drops the four `.pkg`-installer casks. The variable **must** carry
  the `HOMEBREW_` prefix: `brew` strips other variables from the environment it
  evaluates the Brewfile in, so a plain `DOTFILES_NO_ADMIN` silently arrives as
  `nil` and the admin branch is taken by mistake.
- `cask_unless_present` — skips a cask when the app already exists in
  `/Applications` or `~/Applications`. A managed Mac gets Chrome and Edge pushed
  by IT; without this, `brew bundle` installs a second copy into `~/Applications`
  that shadows the managed one and drifts separately.

CI parses the Brewfile **both ways**, so a syntax error can't hide in the branch
that the current machine doesn't take.

| Group | Packages |
|-------|----------|
| **Taps** | `hashicorp/tap`, `protonpass/tap` |
| **Secrets** | age, sops, openbao, protonpass/tap/pass-cli |
| **Shell & Terminal** | fish *(optional)*, starship, iterm2 |
| **Core Dev** | act, awscli, docker-desktop *(colima + docker CLI without admin)*, dockutil, duckdb, gh, git, git-filter-repo, node, opencode, pipx, libpq, hashicorp/tap/terraform, terragrunt, tmux, uv, gcloud-cli |
| **CLI Utilities** | bat, btop, cmatrix, eza, fd, fzf, glab, glow, jq, oha, qpdf, ripgrep, shellcheck, tree, zoxide |
| **Dev Apps** | fork, visual-studio-code |
| **Productivity** | rectangle, obsidian, granola, libreoffice |
| **Browsers** | google-chrome |
| **AI Tools** | chatgpt, claude |
| **Docs** | pandoc, librsvg, poppler |
| **Fonts** | font-jetbrains-mono-nerd-font |
| **VS Code** | 18 extensions (Python, Jupyter, Terraform, YAML, PlantUML, Mermaid, Atlassian, Monokai Pro, Makefile, rainbow-csv…) |
| **npm globals** | @anthropic-ai/claude-code, @mermaid-js/mermaid-cli, pptxgenjs |

**Keeping the Brewfile in sync with the Mac:**

```bash
brew bundle dump --file=- --describe   # what's actually installed
```

Then add what's installed-but-untracked and remove what's tracked-but-gone.

**Watch for formulae that leave homebrew-core.** `brew bundle` skips an entry
that no longer resolves *without failing*, so a package can quietly stop being
installed while the Brewfile still lists it. Terraform hit exactly this when
HashiCorp relicensed it to the BUSL and homebrew-core dropped the formula — the
entry has to be tap-qualified (`hashicorp/tap/terraform`) to work at all. If a
tracked tool keeps turning up missing, check `brew info <name>` before assuming
the install failed.

**Third-party taps must be trusted.** Homebrew 7 refuses to load a formula from
a tap outside homebrew-core until it is trusted, and `brew bundle` then skips
it. `install_brew.sh` runs `brew trust --formula` on every tap-qualified formula
in the Brewfile before the bundle. Trust is recorded in `~/.homebrew/trust.json`.

**Proton Pass CLI.** `pass-cli login` once per machine. After that, keep
`.env` files as references (`API_KEY=pass://Vault/Item/field`) and run
`pass-cli run --env-file .env -- <command>`, or render a template with
`pass-cli inject`. No secret values on disk.

## No-admin mode

Work Macs are often locked down: the account is not in the `admin` group, so
`sudo` is unavailable and `/Applications`, `/usr/local/bin`, `/opt` and
`/etc/shells` are all read-only. Rather than maintaining a second set of scripts,
every script asks `scripts/lib/common.sh` where things live and whether it may
escalate.

Detection is automatic (`dsmemberutil checkmembership -U "$(whoami)" -G admin`).
Set `DOTFILES_NO_ADMIN=1` to force the no-admin path on a machine that does have
admin rights — that's how the mode gets tested.

| Concern | With admin | Without admin |
|---|---|---|
| Homebrew prefix | `/opt/homebrew` via the official installer | user-owned prefix (`~/homebrew` on a fresh install), a git checkout of Homebrew's `main` branch |
| Casks | `/Applications` | `~/Applications` via `HOMEBREW_CASK_OPTS=--appdir=…` |
| Containers | Docker Desktop | colima + the `docker` CLI |
| Node | `brew "node"` | `fnm` + upstream's prebuilt binaries |
| opencode | `brew "opencode"` | `npm "opencode-ai"` |
| Dock | `dockutil` | `dockutil` (unchanged — the Dock is per-user state) |

### Homebrew in a user prefix

Homebrew officially supports only `/opt/homebrew` on Apple Silicon, but it runs
fine from a user-owned prefix. The caveat is bottles: a formula whose bottle is
not relocatable gets **compiled from source**, which is slow. In practice most
bottles relocate cleanly, so this is a tolerable tradeoff rather than a blocker.

Whether a bottle relocates is visible in the formula's metadata: a `cellar` of
`:any` or `:any_skip_relocation` pours anywhere, while a hardcoded
`/opt/homebrew/Cellar` means a source build. For this Brewfile, most
formulae pour cleanly. The six that don't:

| Formula | Cost in a user prefix |
|---|---|
| `openssl@3` | Long, and a dependency of much of the tree — the first run sits on it |
| `git`, `libpq`, `git-filter-repo` | Ordinary bounded builds, minutes each |
| `node`, `opencode` | **Unacceptable** — both need LLVM, which also has no relocatable bottle |

`node` and `opencode` are therefore not installed from Homebrew on a no-admin
machine. Building node from source pulls in a full LLVM 22 compile — hours of
CPU for a runtime that upstream ships as a ready-made binary. Instead:

- **node** comes from **`fnm`** (a `:any_skip_relocation` bottle, installs in
  seconds) which downloads upstream's official prebuilt Node. `install_node.sh`
  is *sourced* by `install_brew.sh` before `brew bundle` runs, because the
  Brewfile's `npm` entries need npm to already exist. `zshrc.zsh` (and
  `config.fish`) load `fnm env --use-on-cd` so the shell picks it up too.
- **opencode** comes from its npm package `opencode-ai`, which is prebuilt and
  tracks the same upstream releases.

To check this yourself before adding a formula:

```bash
brew info --json=v2 <formula> | \
  python3 -c "import sys,json; f=json.load(sys.stdin)['formulae'][0]; \
  print({k:v['cellar'] for k,v in f['bottle']['stable']['files'].items()})"
```

A value starting with `:` pours; a path means it compiles. The first run is slow
regardless; later runs reuse the built kegs and are fast.

Scripts never hardcode the prefix — `brew_prefix()` in `common.sh` resolves it,
and `config.fish` walks a list of candidate prefixes.

Homebrew calls a user prefix a
[Tier 3 configuration](https://docs.brew.sh/Support-Tiers#tier-3): supported, but
report issues to Homebrew's own repos rather than expecting upstream help.

**Known caveat on this machine.** The prefix is currently `~/Documents/.brew`,
which sits inside a directory holding personal files, so Homebrew's build sandbox
cannot wall formulae off from it:

```
Warning: The sandbox cannot prevent formulae from reading:
  /Users/<user>/Documents
because this required path is inside it: /Users/<user>/Documents/.brew
Formulae may access personal data in this directory.
```

Moving the prefix to `~/homebrew` (the location a fresh no-admin install uses)
would restore the sandbox, but requires reinstalling everything — including the
slow source builds. Deferred deliberately; it belongs in its own PR.

### When a source build can't fetch its tarball

Two constraints compound here. A formula without a relocatable bottle builds from
source, and the office network (Cloudflare Gateway) re-signs or blocks some
upstream hosts. The symptom is either a DNS failure *inside the build sandbox* —
which restricts network access even when the host resolves fine from your shell —
or a checksum mismatch, which means a block page arrived instead of the tarball:

```
curl: (6) Could not resolve host: invisible-mirror.net
Error: Formula reports different checksum
```

`tmux` hit this: its dependency `ncurses` has no relocatable bottle, and
`invisible-mirror.net` is not reachable through the proxy. The fix is to fetch the
identical tarball from a mirror that *is* reachable and seed Homebrew's cache with
it, then install normally:

```bash
curl -fsSL -o /tmp/ncurses.tar.gz https://ftp.gnu.org/gnu/ncurses/ncurses-6.6.tar.gz
shasum -a 256 /tmp/ncurses.tar.gz          # must match what brew reported
cp /tmp/ncurses.tar.gz "$(brew --cache --build-from-source ncurses)"
brew install tmux
```

`brew --cache --build-from-source <formula>` prints the exact path and filename
Homebrew expects, so the copy is all that is needed — Homebrew verifies the
checksum and skips the download. Generalise this to any formula whose source host
the network blocks.

### Fish without `chsh` (optional, not wired up by default)

zsh is the shell now; the notes below describe the fish handoff, which stays in
the repo for anyone who wants fish back: add a line to `~/.zshrc` that sources
`.config/zsh/launch-fish.zsh`.

`chsh` refuses any shell that isn't listed in `/etc/shells`, and adding a line
there needs `sudo`. So the login shell stays zsh and `~/.zshrc` sources
`.config/zsh/launch-fish.zsh`, which `exec`s Fish for interactive shells. The
logic is tracked in this repo; `~/.zshrc` only gets a marked one-line hook.

This is deliberately terminal-agnostic — it works in iTerm2, Terminal.app
and VS Code alike, rather than relying on one terminal's "run this
command" setting. Two escape hatches: `DOTFILES_NO_FISH=1` skips the handoff for
a session, and the `INSIDE_FISH` guard prevents a zsh→fish→zsh loop.

Because the source line sits at the *end* of `~/.zshrc`, exports above it (the
corporate CA bundle, for instance) are inherited by the Fish process.

The launcher does not rely on Fish being on zsh's `PATH`. A no-admin Homebrew is
a git clone in `~/homebrew`, and nothing adds its `bin/` to zsh's `PATH` the way
the official installer's `~/.zprofile` line does. So the launcher looks for
`fish` in the same prefixes as `brew_prefix()` and execs it by absolute path;
`config.fish` then puts the Homebrew prefix on `PATH` for the session.

### Containers via colima

Docker Desktop installs a privileged helper the first time it launches and asks
for an admin password. [colima](https://github.com/abiosoft/colima) runs the same
Docker API in a user-owned Lima VM, so the `docker` and `docker compose` CLIs
behave identically with no escalation. `setup_docker.sh` prefers Docker Desktop
when it's installed and falls back to colima otherwise.

### Software deliberately left out

`zoom`, `windows-app`, `intune-company-portal` and `mactex` all ship `.pkg`
installers that need an admin password — and none of them are wanted, so they are
**not tracked in the Brewfile at all** rather than skipped conditionally. A drift
check should not report them as missing.

**LaTeX is TinyTeX**, installed at `~/Library/TinyTeX` (~340MB, vs MacTeX's
9.7GB) — it unpacks into `$HOME` and needs no admin. It is not a Homebrew
package, so it is not in the Brewfile; install it with:

```bash
curl -sL https://yihui.org/tinytex/install-bin-unix.sh | sh
```

Skip the PATH step its installer offers — that writes `/etc/paths.d` and needs
sudo. `.config/zsh/zshrc.zsh` (and `config.fish`) add `~/Library/TinyTeX/bin/universal-darwin`
to `PATH` instead, conditionally, so a machine without TinyTeX is unaffected.

TinyTeX ships a minimal package set; add what a document needs with
`tlmgr install <pkg>`. One trap: anything using `microtype` also needs
`cm-super`, or the build dies with "auto expansion is only possible with
scalable fonts".

Note `zoom.us.app` may still be present in `/Applications`, pushed by corporate
device management. That is IT's copy and not managed here.

## Shell — zsh + Starship

**zsh** is the shell: the macOS default, so it needs no `chsh` and no admin, and
it's what READMEs, `.envrc` files and AI coding tools assume. Fish was the shell
before; with the config below zsh does what fish did, so fish's config stays in
the repo as an option but isn't wired up.

`.config/zsh/zshrc.zsh` is loaded from `~/.zshrc` through a marked hook. It has
two parts.

**Every zsh**, including scripts and tools: the Homebrew prefix, `~/.local/bin`,
libpq, TinyTeX, the corporate CA bundle, and `DEVELOPER_DIR` (the Xcode licence
workaround).

**Interactive shells only:**

- **Modern CLI aliases** — the "rust rewrites" replace the classics:

  | Alias | Runs | Replaces |
  |-------|------|----------|
  | `cat` | `bat` | cat |
  | `ls` | `eza -alh` | ls |
  | `grep` | `rg` (ripgrep) | grep |
  | `find` | `fd` | find |
  | `cd` | `z` (zoxide) | cd |
  | `please` | `sudo` | — |

- **Fish-style typing** — autosuggestions and syntax highlighting
  (`zsh-autosuggestions`, `zsh-syntax-highlighting`), ↑/↓ searching history for
  what's typed, a case-insensitive completion menu, one history shared by all tabs.
  The plugins load from Homebrew when installed there, otherwise from a git clone
  in `~/.local/share/zsh/plugins` (what `setup_shell.sh` sets up).
- **fnm**, **zoxide** and **fzf** (Ctrl-R history, Ctrl-T files, Alt-C cd).
- **Auto-dotenv** — the `dotenv [file]` function exports `NAME=value` lines, and a
  `chpwd` hook loads `.env` when entering a directory.

**Starship** drives the prompt (`starship.toml`):

- Two-tone powerline: directory → git branch → git status → Python project name.
- **Python-aware**: shows interpreter version + virtualenv, and detects **Rye**
  (`rye.lock`) and **uv** (`uv.lock`) projects with custom segments.
- Right-side: Python info, command duration, clock (`HH:MM:SS`).

## Terminal — iTerm2

iTerm2 is the only terminal tracked here. Ghostty was dropped in favour of it;
the Monokai palette below is the one that was carried through Kitty and Ghostty
before it, so colours are unchanged from the previous setup.

### Why a DynamicProfile

iTerm2 keeps its settings in `com.googlecode.iterm2.plist`, holds them in memory
while running, and writes the whole file out **on quit** — so anything written
into that plist from a script is silently clobbered the next time iTerm2 closes.

[DynamicProfiles](https://iterm2.com/documentation-dynamic-profiles.html) avoid
that: iTerm2 only ever *reads* the JSON files in its DynamicProfiles directory,
picks changes up within a few seconds, and needs no restart. So the profile is
tracked as plain JSON and symlinked in, like every other config here:

```
.config/iterm2/DynamicProfiles/monokai.json
  → ~/Library/Application Support/iTerm2/DynamicProfiles/monokai.json
```

`scripts/setup_iterm2.sh` validates the JSON and creates that symlink.

### What it sets

- **Font**: `JetBrainsMonoNFM-Regular` 13 — the Nerd Font *Mono* variant, which
  is the correct one for a terminal. Powerline glyphs enabled for Starship.
- **Colors**: the Monokai palette (dark `#191919` background, `#c4c4b5`
  foreground), all 16 ANSI slots plus cursor, selection and link colours.
- **Window**: 120×34, 6px-equivalent padding, 50k lines of scrollback.
- **Behaviour**: block cursor, non-blinking; both option keys send Esc+ (so
  option-as-alt works); silenced bell.

One thing a DynamicProfile *cannot* do is make itself the default profile — that
pointer lives in the main plist. `setup_iterm2.sh` records it as a manual step:
**Settings → Profiles → Monokai → Other Actions… → Set as Default**.

## Claude Code statusline

`.claude/statusline.sh` renders a Monokai-coloured status line in Claude Code:

```
~/code/personal/dotfiles · ⎇ master · Opus 5 · 12k
```

Directory (cyan), git branch with a `*` dirty marker (green/orange), model
(purple) and context usage (pink) — the same ANSI colours as the iTerm2 profile.

`~/.claude/settings.json` is **not** tracked, because it holds MCP server tokens.
So `scripts/setup_claude_statusline.sh` merges only the `statusLine` key into it,
writing via a temp file and leaving every other key untouched.

## Claude Code hooks and settings defaults

`scripts/setup_claude_settings.sh` merges the same way, adding only:

- **Attribution off**: `attribution` with empty `commit` and `pr`, and
  `sessionUrl: false`, so no Claude trailer, PR footer or session link anywhere.
- **The pace gate**: `.config/claude/hooks/pace-gate.sh`, linked to
  `~/.claude/hooks/pace-gate.sh`, runs before and after `gh pr merge` and
  Redmine status changes. Merges must be 10 minutes apart with the target
  repo's default branch green; status changes 60 seconds apart. The repo comes
  from `-R` or the session's directory. Override the gaps with
  `PACE_MERGE_GAP` and `PACE_STATUS_GAP`.

A hook already in place is not added twice. Employer-specific hooks and skills
stay out of this repo; add them from the employer's own setup.

## Claude Code rules

`.config/claude/CLAUDE.md` is linked to `~/.claude/CLAUDE.md`, the one Claude
Code file that applies in every project: writing style, issue → branch → PR,
outward actions, verification, secrets, Python with uv, and testing. A
project's own `CLAUDE.md` overrides it.

This repo is public, so nothing employer-specific goes in it. The file imports
`~/.claude/local.md`, which is **not** tracked: put a machine's
employer-specific defaults there (internal tools, house style, ticket system).
A machine without that file just gets the general rules.

### Seeding the employer layer

Without `~/.claude/local.md` the import dangles and the employer layer is
silently empty, so `scripts/setup_claude.sh` seeds it from
`.config/claude/templates/local.md`. On an interactive bootstrap it asks for the
organisation and its homepage; press Enter to skip and fill the file in later.
Set `DOTFILES_ORG` and `DOTFILES_ORG_URL` to answer without being asked, which
is also how an unattended run supplies them — it never blocks on the prompt.

Given an organisation it also stubs `~/.claude/skills/<org>-style/SKILL.md` from
`.config/claude/templates/brand-style.SKILL.md`, pre-addressed to that homepage
and dated. The stub is a skeleton with instructions, not a finished style: the
palette and typography come from reading the site. Write **Character** first —
two or three plain sentences about the register — because that is the part that
decides whether a page looks right, and the part no scraper produces.

Nothing is overwritten. Re-running reports what is already in place. Both the
employer file and the style skill stay out of this repo.

## Editor — VS Code

`.config/vscode/settings.json` + `keybindings.json` are symlinked into VS Code's
`User/` config directory (see Bootstrap flow, step 6):

- **Theme**: Monokai Pro (`monokai-pro-vscode` + icons).
- **PlantUML**: points at the public plantuml.com render server.
- **Atlascode**: Bitbucket integration enabled.
- **Chat tool auto-approve**: `uv` commands auto-approved in the integrated
  terminal's chat tools. Kept intentionally generic — project-specific
  auto-approve rules belong in that project's own `.vscode/settings.json`,
  not here.
- `keybindings.json` is currently empty (no custom overrides tracked).

`Brewfile`'s `vscode "..."` lines install the extensions themselves; these two
files carry the actual editor configuration.

## Databases

Postgres is used only to **connect to remote databases** — no server runs on this
machine — so the Brewfile tracks **`libpq`** (psql, pg_dump, pg_restore and the
client library) rather than a full `postgresql@N` distribution. A newer libpq
client talks to older servers fine.

`libpq` is keg-only, so Homebrew deliberately does not link it into the prefix's
`bin`. `zshrc.zsh` and `config.fish` add `$(brew --prefix)/opt/libpq/bin` to `PATH`; without
that, `psql` looks missing even when it is installed.

## Python tooling

**uv** (Astral) comes from the Brewfile — fast package installer/resolver plus
project and Python-version manager (it also replaces Rye, now maintenance-only).
Its bottle pours cleanly.

`install_python_tools.sh` installs the rest via **pipx**, each in its own
virtualenv:

| Tool | Purpose |
|---|---|
| `ruff` | lint + format + import sorting (replaces black & isort) |
| `pyright` | type checking |
| `harlequin` | SQL IDE for the terminal, with `harlequin-postgres` injected |

These deliberately do *not* live in the Brewfile. pipx installs prebuilt wheels
into `$HOME` — no compiler, no admin — and on this machine that matters more than
tidiness: `brew install harlequin` pulls in `gcc` and `llvm@22`, neither of which
has a relocatable bottle, so Homebrew would compile both from source for a tool
that pip ships ready-made. Check any new Python CLI the same way before reaching
for a formula.

harlequin speaks DuckDB out of the box; the injected `harlequin-postgres` adapter
covers the remote Postgres databases this machine connects to.

Workflow leans on **uv**, with Starship surfacing project details.

## AI & coding tools

- **Claude** desktop app + **Claude Code** CLI (`@anthropic-ai/claude-code`, npm global) —
  primary daily driver. See [`CLAUDE.md`](../CLAUDE.md) for how Claude Code should operate
  in this repo, plus the `machine-setup` and `drift-check` skills under `.claude/skills/`.
- **ChatGPT** desktop app — used occasionally, no CLI tooling tracked here.

## Per-tool setup scripts

Each is idempotent — verifies the app/binary exists, then configures it:

| Script | What it does |
|--------|--------------|
| `install_node.sh` | Ensures node + npm exist before the Brewfile's npm entries — via fnm without admin. **Sourced, not executed.** |
| `setup_shell.sh` | Sets up zsh: clones the plugins when Homebrew lacks them, hooks `zshrc.zsh` into `~/.zshrc`, flags a leftover fish handoff. |
| `setup_docker.sh` | Prefers Docker Desktop; falls back to starting a colima VM when Desktop isn't installed. |
| `verify.sh` | Read-only check of this Mac against the repo: Brewfile entries not installed (`brew bundle check --no-upgrade`), tracked configs not symlinked or with something in the way, the iTerm2 profile, and the fish setup. Lists outdated packages for information. Exits 1 when anything needs doing. `bootstrap.sh --dry-run` runs it. |
| `setup_dock.sh` | Rebuilds the macOS Dock via `dockutil` — grouped layout (Finder + Messages/Music → notes → dev/ops → web/AI → work → system); a spacer only goes between groups that actually added an app, so the Work group (Zoom, Slack, Outlook, Self Service+, Cisco Secure Client) appears only on the Mac that has those apps installed; finds apps in `~/Applications` as well as `/Applications`; skips any app that isn't installed; disables `show-recents`. **Clears the Dock first**, so set `DOTFILES_SKIP_DOCK=1` to leave an existing Dock alone. |
| `setup_terraform.sh` | Verifies Terraform + Terragrunt, ensures `~/.terraform.d`. |
| `setup_fork.sh` | Verifies Fork + checks global git user config. |
| `setup_git_filter_repo.sh` | Verifies install, prints safety warnings + usage patterns. |
| `setup_obsidian.sh` | Provisions the Obsidian vault (see below). |

## Obsidian

`setup_obsidian.sh` provisions the knowledge-base vault:

- **Vault**: `ObsidiJan` at `~/Documents/Obsidian`.
- Registers the vault in `~/Library/Application Support/obsidian/obsidian.json`.
- Copies tracked config from `.config/obsidian/` into the vault's `.obsidian/`:
  - `app.json` — editor prefs (tab size 4, spaces, readable line length, spellcheck
    en-US, attachments → `attachments/`).
  - `appearance.json` — **Cupertino 2** theme, base font 16.
  - `community-plugins.json` — enables **Bases** + **Notebook Navigator**.
  - `plugins/` — pre-seeded plugin settings.

> **Manual step:** community plugins (Bases, Notebook Navigator) must be installed once
> via Obsidian → Settings → Community plugins → Browse. Settings are pre-configured, so
> they work immediately after install.

## Maintenance playbook

- **Add a package** — edit `Brewfile`, run `brew bundle`, commit.
- **Tweak shell/prompt** — edit the symlinked file in the repo (changes are live), commit.
- **New machine** — clone + `./scripts/bootstrap.sh`.
- **Check what bootstrap would change** — `./scripts/verify.sh` (or `./scripts/bootstrap.sh --dry-run`); read-only.
- **Audit drift** — `brew bundle dump --describe` and diff against `Brewfile`.
- **Issues → branches → PRs** — track changes as GitHub issues, one branch/PR per issue
  (`claude/issue-<n>-<slug>`), squash-merge to `master`.
</content>
