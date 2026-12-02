# AGENTS.md — agent-statusline repository policy

Single source of truth for CLI status lines on macOS. Each component has one runtime artifact and one living user RFC (`rfc/<component>.md`); Git history is the sole changelog.

## Components and runtime boundaries

| Component | Artifact | RFC | Runtime target managed by `sync.sh` |
|---|---|---|---|
| `qoder` | [`qoder/statusline-command.sh`](qoder/statusline-command.sh) | [`rfc/qoder.md`](rfc/qoder.md) | `~/.qoder-cn/statusline-command.sh` + `.statusLine` in `~/.qoder-cn/settings.json` |
| `claude` | [`claude/statusline.sh`](claude/statusline.sh) | [`rfc/claude.md`](rfc/claude.md) | `~/.claude/statusline.sh` + `.statusLine` in `~/.claude/settings.json` |
| `codex` | [`codex/statusline.toml`](codex/statusline.toml) | [`rfc/codex.md`](rfc/codex.md) | `[tui]` keys `status_line`, `status_line_use_colors` in `~/.codex/config.toml` |
| `agy` | [`agy/statusline.sh`](agy/statusline.sh) | [`rfc/agy.md`](rfc/agy.md) | `~/.gemini/antigravity-cli/statusline.sh` (script-only) |

- **Protected boundaries:** never read or edit `~/.gemini/antigravity-cli/settings.json` (Antigravity system boundary) and never commit or overwrite unrelated keys/secrets in `~/.codex/config.toml` or `settings.json`.
- **Repo-first; foreign drift is not your commit:** edit artifacts here, then `./sync.sh push [component...]`. Adopt live-session runtime edits only after drift inspection and explicit user approval via `./sync.sh pull --confirmed <component...>`. Surface foreign or unexpected drift instead of adopting or committing it silently.
- **Confirmation boundary:** runtime deployment (`./sync.sh push`), runtime adoption (`./sync.sh pull --confirmed`), `git push`, and destructive actions require explicit user confirmation within stated scope.

## Harmonized user RFC (`rfc/<component>.md`)

`rfc/<component>.md` is the **sole owner of user-level visual and behavioral requirements (what & why)**; the script or TOML file is the **sole owner of implementation mechanics (how)**. Keep `README.md` and script header comments brief pointers to `rfc/<component>.md` so UX changes never require 3-way editing.

- **Owns:** layout example, segment order and visibility rules, color semantics and ANSI codes, env vars and config bindings, UX edge cases, non-obvious decisions, and non-goals.
- **Excludes:** `jq`/`sed`/`awk` expressions, shell variable names, Bash portability mechanics, test checklists, YAML frontmatter, numbered item IDs (`INV-N`/`QA-N`), dates, and version/change logs.
- **Harmonization:** keep only the current desired state. Rewrite or delete superseded requirements and decisions in place — never keep journals or "previously" notes (Git history holds provenance).
- **Conciseness:** keep each RFC brief and scannable (typically ~150–900 words depending on component surface area) using four flat headings: `## Раскладка и сегменты`, `## Цвета и семантика`, `## Конфигурация и рантайм`, `## Решения и границы`.

## Workflow and proportional verification

1. **Align and harmonize:** clarify upfront only when UX intent or trade-offs are ambiguous. For clear requests, update `rfc/<component>.md` and the component artifact together in one pass. Pure internal bugfixes or refactors that do not alter user-visible behavior or documented decisions leave `rfc/` untouched.
2. **Preflight check (`<1s`):** run `./.hooks/pre-push </dev/null` (checks runtime drift, `OBJECTS ↔ rfc/` bijection, CommonMark links, shell syntax + `shellcheck`, isolated non-git degradation and payload smoke tests, and TOML slice validity), plus targeted tests for any newly changed branch or edge case.
3. **Proportional independent review:**
   - *Routine visual, color, threshold, label, or RFC edits:* preflight + targeted branch check suffice; no subagent audit required.
   - *Substantive parser/cache/state-machine logic or harness mechanics (`sync.sh`, `.hooks/pre-push`, `AGENTS.md`):* run **one** fresh independent read-only review (separate context, without author diagnosis or preferred verdict) and fix all objective defects. Mechanics edits also require isolated temp-dir tests verifying acceptance and refusal paths without touching `~/`.
   - *Undocumented CLI stdin fields:* segments consuming newly discovered undocumented CLI fields require observed live-session confirmation (or explicit unverified labeling).
4. **Deploy and commit:** run `./sync.sh push` (within deployment authorization) so `./sync.sh status` is clean, then create one coherent conventional commit (`feat:` / `fix:` / `docs:` / `chore:`, no emoji). Multi-component commits (e.g., `feat(claude,agy): ...`) are encouraged when one logical change spans several harnesses.
5. **Pre-push hooks:** keep `git config core.hooksPath .hooks` active; never bypass `.hooks/pre-push` or push with failing/unverified checks. On a real `git push`, `.hooks/pre-push` also blocks uncommitted tracked diffs so pushed `HEAD` matches the deployed runtime.

## Language and research

- **English:** `AGENTS.md`, `README.md`, user-facing script output, new code comments, and commit messages (existing Russian comments in `sync.sh`/`.hooks/` stay legal until touched).
- **Russian:** `rfc/*.md` (human-facing user specs).
- **`analysis/`:** optional, non-normative empirical evidence only (e.g., undocumented CLI payload reverse-engineering) when it does not belong in `rfc/`. Keep no historical journals or harness adaptation logs.
