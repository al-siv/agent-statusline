#!/usr/bin/env bash
# Semantic, four-layer 256-color status line for Claude Code (reads status JSON on stdin).
# Spec, palette, env vars, and design decisions: rfc/claude.md.
# Dependencies: bash, jq, git, awk.

input=$(cat)

# ---- Configuration (override via environment) ------------------------------
CTX_WINDOW="${STATUSLINE_CTX_WINDOW:-}"                   # auto-compact window (tokens); empty = detect
CTX_WARN_PCT="${STATUSLINE_CTX_WARN_PCT:-60}"             # % of auto-compact window -> orange
CTX_CRIT_PCT="${STATUSLINE_CTX_CRIT_PCT:-80}"             # % of auto-compact window -> red
RL_WARN_LEFT="${STATUSLINE_RL_WARN_LEFT:-20}"             # rate-limit % left -> orange
RL_CRIT_LEFT="${STATUSLINE_RL_CRIT_LEFT:-5}"              # rate-limit % left -> red
SAFE_EFFORT="${STATUSLINE_SAFE_EFFORT:-high xhigh}"       # effort levels not flagged
MAIN_BRANCH="${STATUSLINE_MAIN_BRANCH:-main}"             # home branch (omitted from display)

# ---- ANSI palette (256-color) ----------------------------------------------
ORANGE=$'\033[38;5;208m'       # traffic light: warn
RED=$'\033[38;5;196m'          # traffic light: critical
RED_B=$'\033[1;38;5;196m'      # alert: no-git outside a git repository
BOLD=$'\033[1m'                # identity fallback: unrecognized model (bold)
GREEN=$'\033[38;5;40m'         # information: addition (new files, positive line balance)
YELLOW=$'\033[38;5;220m'       # information: modified tracked files
CYAN=$'\033[38;5;45m'          # information: off main branch
MAGENTA_B=$'\033[1;38;5;201m'  # attention: run config off default
OPUS=$'\033[1;38;5;177m'       # identity: Opus   (bold light violet)
SONNET=$'\033[1;38;5;218m'     # identity: Sonnet (bold light pink)
FABLE=$'\033[1;38;5;86m'       # identity: Fable  (bold bright turquoise)
HAIKU=$'\033[1;38;5;117m'      # identity: Haiku  (bold light sky blue)
RESET=$'\033[0m'
if [ -n "${NO_COLOR:-}" ]; then
  ORANGE=""; RED=""; RED_B=""; BOLD=""; GREEN=""; YELLOW=""; CYAN=""; MAGENTA_B=""
  OPUS=""; SONNET=""; FABLE=""; HAIKU=""; RESET=""
fi

# ---- Fields from the status JSON -------------------------------------------
cwd=$(jq -r '(.workspace?.current_dir? | strings | select(length > 0)) // (.cwd? | strings | select(length > 0)) // "."' <<<"$input" 2>/dev/null)
[ -z "$cwd" ] && cwd="."
proj=$(jq -r '(.workspace?.project_dir? | strings) // empty' <<<"$input" 2>/dev/null)
dir=$(basename -- "$cwd" 2>/dev/null); [ -z "$dir" ] && dir="."
model=$(jq -r '(.model?.display_name? | strings) // empty' <<<"$input" 2>/dev/null | sed 's/ context)/)/')
model_id=$(jq -r '(.model?.id? | strings) // empty' <<<"$input" 2>/dev/null)
eff=$(jq -r '(.effort?.level? | strings) // empty' <<<"$input" 2>/dev/null)
# Context tokens: exact input-side count from current_usage (the same formula
# Claude Code uses for used_percentage); null before the first API call.
ctx=$(jq -r '(.context_window?.current_usage? // null)
  | if type != "object" then empty
    else (
      ((.input_tokens? | select(type == "number" and isfinite and (isnan | not) and . >= 0)) // 0)
      + ((.cache_creation_input_tokens? | select(type == "number" and isfinite and (isnan | not) and . >= 0)) // 0)
      + ((.cache_read_input_tokens? | select(type == "number" and isfinite and (isnan | not) and . >= 0)) // 0)
    ) | select(isfinite)
    end' <<<"$input" 2>/dev/null)
used=$(jq -r '(.context_window?.used_percentage? | select(type == "number" and isfinite and (isnan | not) and . >= 0)) // empty' <<<"$input" 2>/dev/null)
size=$(jq -r '(.context_window?.context_window_size? | select(type == "number" and isfinite and (isnan | not) and . >= 1) | floor) // empty' <<<"$input" 2>/dev/null)
five=$(jq -r '(.rate_limits?.five_hour?.used_percentage? | select(type == "number" and isfinite and (isnan | not))) // empty' <<<"$input" 2>/dev/null)
week=$(jq -r '(.rate_limits?.seven_day?.used_percentage? | select(type == "number" and isfinite and (isnan | not))) // empty' <<<"$input" 2>/dev/null)
week_reset=$(jq -r '(.rate_limits?.seven_day?.resets_at? // null) | if type == "number" and isfinite and (isnan | not) and . > 0 then ((. - now) | if . < 0 then 0 else . end) else empty end' <<<"$input" 2>/dev/null)

branch=$(git -C "$cwd" --no-optional-locks rev-parse --abbrev-ref HEAD 2>/dev/null)

out="$dir"

# ---- git: branch + sparse delta (or bold red no-git outside git) -----------
if [ -n "$branch" ]; then
  if [ "$branch" != "$MAIN_BRANCH" ]; then
    out="$out  ${CYAN}${branch}${RESET}"
  fi

  porc=$(git -C "$cwd" --no-optional-locks status --porcelain 2>/dev/null)
  if [ -n "$porc" ]; then
    n=$(grep -c '^??' <<<"$porc")     # new (untracked)
    c=$(grep -vc '^??' <<<"$porc")    # changed/deleted/staged (tracked)
  else n=0; c=0; fi
  diffstat=$(git -C "$cwd" --no-optional-locks diff HEAD --numstat 2>/dev/null)
  la=$(LC_ALL=C awk '$1 ~ /^[0-9]+$/ {a+=$1} END{printf "%.0f", a+0}' <<<"$diffstat")
  lr=$(LC_ALL=C awk '$2 ~ /^[0-9]+$/ {d+=$2} END{printf "%.0f", d+0}' <<<"$diffstat")

  delta=""
  if [ "$c" -gt 0 ] 2>/dev/null; then
    delta="${YELLOW}${c}${RESET}"
  fi
  if [ "$n" -gt 0 ] 2>/dev/null; then
    delta="${delta}+${GREEN}${n}${RESET}"
  fi
  if [ "$la" -gt 0 ] || [ "$lr" -gt 0 ]; then
    bal=$(( la - lr ))
    if [ "$bal" -gt 0 ]; then
      bal_s="${GREEN}+${bal}${RESET}"
    elif [ "$bal" -lt 0 ]; then
      bal_s="${bal}"
    else
      bal_s="0"
    fi
    delta="${delta}/${bal_s}"
  fi
  [ -n "$delta" ] && out="$out  ∆:${delta}"
else
  if [ -n "$RED_B" ]; then out="$out  ${RED_B}no-git${RESET}"
  else out="$out  no-git"; fi
fi

# ---- model (always bold; one color per family, display name then id) -------
if [ -n "$model" ]; then
  mcol=""
  for src in "$model" "$model_id"; do
    case "$(tr '[:upper:]' '[:lower:]' <<<"$src")" in
      *opus*)   mcol="$OPUS";;
      *sonnet*) mcol="$SONNET";;
      *fable*)  mcol="$FABLE";;
      *haiku*)  mcol="$HAIKU";;
    esac
    [ -n "$mcol" ] && break
  done
  [ -z "$mcol" ] && mcol="$BOLD"
  if [ -n "$mcol" ]; then out="$out  ${mcol}${model}${RESET}"
  else out="$out  $model"; fi
fi

# ---- effort •eff, glued to the model (bold magenta when not in SAFE_EFFORT) -
# Displayed compactly: low=L medium=M high=H xhigh=XH max=X (unknown as-is)
if [ -n "$eff" ]; then
  case "$eff" in
    low)    ef="L";;
    medium) ef="M";;
    high)   ef="H";;
    xhigh)  ef="XH";;
    max)    ef="X";;
    *)      ef="$eff";;
  esac
  if [ -n "$model" ]; then sep="•"; else sep="  "; fi
  case " $SAFE_EFFORT " in
    *" $eff "*) out="$out$sep$ef";;
    *)          out="$out$sep${MAGENTA_B}${ef}${RESET}";;
  esac
fi

# ---- Auto-compact window (tokens) ------------------------------------------
# The status JSON carries only the model maximum (context_window_size), so the
# window is resolved in Claude Code's own order: CLAUDE_CODE_AUTO_COMPACT_WINDOW
# (leading integer, clamped to 100000..1000000), then autoCompactWindow from the
# settings files, low to high priority: user, project, local, managed. A file
# that sets the top-level key drops per-model entries from lower files; the
# modelSettings entry for the running model beats the top-level key; "auto"
# means no setting. The result is capped at the model maximum, which is also the
# fallback. The --autocompact flag and server-tuned defaults are invisible here;
# STATUSLINE_CTX_WINDOW overrides everything.
acw_settings() {
  local cfg="${CLAUDE_CONFIG_DIR:-$HOME/.claude}" root="${proj:-$cwd}" managed f
  case "$(uname -s)" in
    Darwin) managed="/Library/Application Support/ClaudeCode/managed-settings.json";;
    *)      managed="/etc/claude-code/managed-settings.json";;
  esac
  for f in "$cfg/settings.json" "$root/.claude/settings.json" \
           "$root/.claude/settings.local.json" "$managed"; do
    [ -f "$f" ] && jq -c '{autoCompactWindow, modelSettings}' "$f" 2>/dev/null
  done | jq -rs --arg id "$model_id" '
    # canonical model name: drop [1m], Bedrock prefix/suffix, date suffix
    def canon: ascii_downcase | sub("\\[1m\\]$"; "")
      | sub("^([a-z]+\\.)?anthropic\\."; "") | sub("-v[0-9]+(:[0-9]+)?$"; "")
      | sub("[-@][0-9]{8}$"; "");
    # per-model windows of one file; a canonical key beats its other spellings
    def per_model: reduce ((.modelSettings // {}) | to_entries[]
        | select(.value | type == "object" and .autoCompactWindow != null)) as $e
      ({}; ($e.key | canon) as $k
        | if $e.key == $k or (has($k) | not) then .[$k] = $e.value.autoCompactWindow
          else . end);
    reduce .[] as $s ({default: null, by_model: {}};
      ($s | per_model) as $m
      | if $s.autoCompactWindow == null then .by_model += $m
        else {default: $s.autoCompactWindow, by_model: $m} end)
    | (if .by_model | has($id | canon) then .by_model[$id | canon] else .default end)
    | select(type == "number") | floor'
}
ctx_window() {
  local w=""
  if [ -n "$CTX_WINDOW" ]; then
    w="$CTX_WINDOW"
  elif [ -n "${CLAUDE_CODE_AUTO_COMPACT_WINDOW:-}" ]; then
    w=$(awk -v v="$CLAUDE_CODE_AUTO_COMPACT_WINDOW" 'BEGIN{
      if (match(v, /^[0-9]+/)) { n = substr(v, 1, RLENGTH) + 0
        print (n < 100000) ? 100000 : (n > 1000000) ? 1000000 : n }}')
  fi
  [ -z "$w" ] && w=$(acw_settings)
  case "$w" in ''|*[!0-9]*) w="";; esac
  [ "$w" = 0 ] && w=""
  if [ -n "$size" ] && [ -z "$CTX_WINDOW" ]; then
    case "$size" in ''|*[!0-9]*) ;; *)
      if [ "$size" -gt 0 ] && { [ -z "$w" ] || [ "$w" -gt "$size" ]; }; then w="$size"; fi
      ;;
    esac
  fi
  case "$w" in ''|*[!0-9]*) w="";; esac
  [ "$w" = 0 ] && w=""
  printf '%s' "$w"
}

# ---- TRAFFIC LIGHT: context tokens in thousands ----------------------------
# Falls back to used_percentage * context_window_size when current_usage is null.
# Colored by share of the auto-compact window: orange from CTX_WARN_PCT, red
# from CTX_CRIT_PCT.
if [ -z "$ctx" ] && [ -n "$used" ] && [ -n "$size" ]; then
  ctx=$(LC_ALL=C awk -v u="$used" -v s="$size" 'BEGIN{
    if (u !~ /^[+]?([0-9]+([.][0-9]+)?|[.][0-9]+)([eE][+-]?[0-9]+)?$/) exit 1
    if (s !~ /^[+]?([0-9]+([.][0-9]+)?|[.][0-9]+)([eE][+-]?[0-9]+)?$/) exit 1
    v = sprintf("%.0f", u/100*s)
    if (v !~ /^[0-9]+$/ || length(v) > 18) exit 1
    print v
  }') || ctx=""
fi
if [ -n "$ctx" ]; then
  tk=$(LC_ALL=C awk -v t="$ctx" 'BEGIN{
    if (t !~ /^[+]?([0-9]+([.][0-9]+)?|[.][0-9]+)([eE][+-]?[0-9]+)?$/) exit 1
    v = sprintf("%.0f", t/1000)
    if (v !~ /^[0-9]+$/ || length(v) > 18) exit 1
    print v
  }') || tk=""
  if [ -n "$tk" ]; then
    col=""
    win=$(ctx_window)
    if [ -n "$win" ]; then
      case $(LC_ALL=C awk -v t="$ctx" -v w="$win" -v a="$CTX_WARN_PCT" -v c="$CTX_CRIT_PCT" \
               'BEGIN{p = t * 100 / w; print (p >= c) ? 2 : (p >= a) ? 1 : 0}') in
        2) col="$RED";;
        1) col="$ORANGE";;
      esac
    fi
    if [ -n "$col" ]; then out="$out  ${col}${tk}k${RESET}"; else out="$out  ${tk}k"; fi
  fi
fi

# ---- TRAFFIC LIGHT: rate limits, as the share left -------------------------
rl_seg() {  # $1=label  $2=used percent
  [ -z "$2" ] && return
  local p col=""
  p=$(LC_ALL=C awk -v u="$2" 'BEGIN {
    if (u !~ /^[+-]?([0-9]+([.][0-9]+)?|[.][0-9]+)([eE][+-]?[0-9]+)?$/) exit 1
    p = 100 - sprintf("%.0f", u)
    if (p <= 0) p = 0
    s = sprintf("%.0f", p)
    if (s !~ /^[0-9]+$/ || length(s) > 18) exit 1
    print s
  }') || return 0
  if   [ "$p" -lt "$RL_CRIT_LEFT" ]; then col="$RED"
  elif [ "$p" -lt "$RL_WARN_LEFT" ]; then col="$ORANGE"
  fi
  if [ -n "$col" ]; then printf '%s%s:%s%%%s' "$col" "$1" "$p" "$RESET"
  else printf '%s:%s%%' "$1" "$p"; fi
}
fmt_reset() {  # $1=remaining seconds -> X.X{d|h|m}
  [ -z "$1" ] && return
  local val
  val=$(LC_ALL=C awk -v s="$1" 'BEGIN {
    if (s !~ /^[+-]?([0-9]+([.][0-9]+)?|[.][0-9]+)([eE][+-]?[0-9]+)?$/) exit 1
    r = s + 0
    if (r <= 0) r = 0
    if (r >= 86400) {
      out = sprintf("%.1fd", r / 86400)
    } else if (r >= 3600) {
      h = sprintf("%.1f", r / 3600) + 0
      if (h >= 24) out = sprintf("%.1fd", r / 86400)
      else out = sprintf("%.1fh", h)
    } else {
      m = sprintf("%.1f", r / 60) + 0
      if (m >= 60) out = sprintf("%.1fh", r / 3600)
      else out = sprintf("%.1fm", m)
    }
    if (out !~ /^[0-9]+[.][0-9][dhm]$/ || length(out) > 18) exit 1
    print out
  }') || return 0
  printf '%s' "$val"
}
rl=""
seg=$(rl_seg 7d "$week")
rt=$(fmt_reset "$week_reset")
if [ -n "$seg" ] && [ -n "$rt" ]; then
  seg="${seg}/${rt}"
elif [ -z "$seg" ] && [ -n "$rt" ]; then
  seg="7d:-/${rt}"
fi
[ -n "$seg" ] && rl="$seg"
seg=$(rl_seg 5h "$five")
[ -n "$seg" ] && rl="$rl${rl:+ }$seg"
[ -n "$rl" ] && out="$out  $rl"

printf '%s\n' "$out"
