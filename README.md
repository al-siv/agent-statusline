# agent-statusline

Status lines and status-bar configurations for macOS CLI agent harnesses:
**Qoder CLI**, **Claude Code**, **Codex CLI**, and **Antigravity CLI**.

This repository is the single source of truth so CLI updates, reinstalls, or
settings resets never wipe out custom status lines or their config bindings.
`./sync.sh push` deploys artifacts and restores bindings in each harness's
runtime config.

## Overview

| Harness | Component | Artifact | User RFC | Runtime Target Managed by `sync.sh` |
| --- | --- | --- | --- | --- |
| **Qoder CLI** (`qoderclicn`) | `qoder` | [`qoder/statusline-command.sh`](qoder/statusline-command.sh) | [`rfc/qoder.md`](rfc/qoder.md) | `~/.qoder-cn/statusline-command.sh` + `.statusLine` in `~/.qoder-cn/settings.json` |
| **Claude Code** (`claude`) | `claude` | [`claude/statusline.sh`](claude/statusline.sh) | [`rfc/claude.md`](rfc/claude.md) | `~/.claude/statusline.sh` + `.statusLine` in `~/.claude/settings.json` |
| **Codex CLI** (`codex`) | `codex` | [`codex/statusline.toml`](codex/statusline.toml) | [`rfc/codex.md`](rfc/codex.md) | `[tui]` keys `status_line`, `status_line_use_colors` in `~/.codex/config.toml` |
| **Antigravity CLI** (`agy`) | `agy` | [`agy/statusline.sh`](agy/statusline.sh) | [`rfc/agy.md`](rfc/agy.md) | `~/.gemini/antigravity-cli/statusline.sh` (script-only; `settings.json` is system-protected) |

## Components

### 1. Qoder CLI (`qoder`)

```text
my-app  feat/statusline  ∆:2+1/+35  Qwen 3.8 Max-XH  ctx:11%  cr:76%  AG:2  accept-edits
```

Single POSIX `sh` script ([`qoder/statusline-command.sh`](qoder/statusline-command.sh)) in the `agy`/`claude` visual language: directory basename, off-main git branch (omitted on `main`; `no-commits` / bold red `no-git` states), sparse file/line-balance delta `∆:...` (hidden when clean), bold vendor-colored model with a bold reasoning-effort suffix (`-L`/`-M`/`-H`/`-XH`/`-X` from the CLI settings), bold bright context % used, credit % left across all pools (plan, add-on, org and dedicated packages), live subagent counter (incremental transcript cache + subagent registry), and rightmost color-graded access mode. Full visual/color spec and decisions: [`rfc/qoder.md`](rfc/qoder.md).

### 2. Claude Code (`claude`)

![Claude Code status line example: my-app  feature/login  ∆:2+1/+35  Sonnet 4.6•L  340k  7d:3%/2.4d 5h:12%](docs/claude-example.svg)

Semantic four-layer 256-color Bash script ([`claude/statusline.sh`](claude/statusline.sh)): directory, off-main git branch (omitted on `main`), sparse file/line-balance delta `∆:...` (hidden when clean; bold red `no-git` outside git), bold family-colored model + reasoning effort flag, context tokens against the resolved auto-compact window, and `7d`/`5h` rate-limit share left with reset countdown. Full spec, color layers, and env vars: [`rfc/claude.md`](rfc/claude.md).

### 3. Codex CLI (`codex`)

```toml
[tui]
status_line = ["run-state", "reasoning", "current-dir", "context-used", "weekly-limit", "git-branch", "model", "fast-mode", "permissions", "codex-version"]
status_line_use_colors = true
```

Declarative `[tui]` widget slice ([`codex/statusline.toml`](codex/statusline.toml)) synced selectively into `~/.codex/config.toml` without touching MCP secrets or project trust tables. Details: [`rfc/codex.md`](rfc/codex.md).

### 4. Antigravity CLI (`agy`)

```text
>>>  my-app  feat/statusline  ∆:2+1/+35  Orch. Neon•H  7d:97+87%/6.5d 5h:82%  accept-edits
```

256-color Bash script ([`agy/statusline.sh`](agy/statusline.sh)) aligned with `claude`: fixed 3-char ASCII agent-state glyphs, directory, off-main branch (omitted on `main`), sparse `∆:...` (hidden when clean; bold red `no-git` outside git), bold 5-family colored shortened model + color-graded `•eff`, `7d`/`5h` quota left (bold Gemini % + reset countdown + optional secondary `3p`/Anthropic weekly share), and rightmost color-graded access mode. Full spec, palette, and env vars: [`rfc/agy.md`](rfc/agy.md).

## Sync & Installation

Check sync status across all harnesses (or pass component names `qoder`, `claude`, `codex`, `agy`):

```sh
./sync.sh status
```

Deploy artifacts and restore config bindings (script-only for `agy`):

```sh
./sync.sh push
```

Adopt an intentional runtime edit back into the repository (explicit per-component confirmation required):

```sh
./sync.sh pull --confirmed qoder|claude|codex|agy
```

## Workflow & Checks

Each component has a living current-state user spec in [`rfc/`](rfc) (no separate journals; Git history is the changelog). Activate the pre-push hook once with `git config core.hooksPath .hooks` and run `./.hooks/pre-push </dev/null` as a fast local preflight (checks runtime drift, `rfc/` coverage, Markdown links, shell syntax + `shellcheck`, isolated degradation/smoke rendering, and TOML slice schema). Policy: [`AGENTS.md`](AGENTS.md).

## License

[MIT](LICENSE)
