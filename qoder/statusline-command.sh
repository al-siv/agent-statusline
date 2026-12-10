#!/bin/sh
# Semantic, 256-color status line for Qoder CLI (reads session JSON on stdin).
# Spec, palette, env vars, and design decisions: rfc/qoder.md.
# Dependencies: sh, jq, git, awk.

input=$(cat)

# ---- Configuration (override via environment) ------------------------------
CTX_WARN_PCT="${STATUSLINE_CTX_WARN_PCT:-60}"             # % of context window -> orange
CTX_CRIT_PCT="${STATUSLINE_CTX_CRIT_PCT:-80}"             # % of context window -> red
RL_WARN_LEFT="${STATUSLINE_RL_WARN_LEFT:-20}"             # credits % left -> orange
RL_CRIT_LEFT="${STATUSLINE_RL_CRIT_LEFT:-5}"              # credits % left -> red
MAIN_BRANCH="${STATUSLINE_MAIN_BRANCH:-main}"             # home branch (omitted from display)
# A non-numeric override must not reach `[ -lt ]` or awk: it would write
# "Illegal number" to stderr and drop the color silently
case "$CTX_WARN_PCT" in ''|*[!0-9]*) CTX_WARN_PCT=60 ;; esac
case "$CTX_CRIT_PCT" in ''|*[!0-9]*) CTX_CRIT_PCT=80 ;; esac
case "$RL_WARN_LEFT" in ''|*[!0-9]*) RL_WARN_LEFT=20 ;; esac
case "$RL_CRIT_LEFT" in ''|*[!0-9]*) RL_CRIT_LEFT=5 ;; esac

# ---- ANSI palette (256-color) ----------------------------------------------
# Colors are stored as real ESC bytes (not \033 literals) so the final
# printf '%s' is byte-exact and can never reinterpret segment content
GRAY=$(printf '\033[38;5;245m')        # calm baseline: default access mode
ORANGE=$(printf '\033[38;5;208m')      # traffic light: warn
RED=$(printf '\033[38;5;196m')         # traffic light: critical / negative line balance
RED_B=$(printf '\033[1;38;5;196m')     # alert: no-git outside a git repository
BOLD=$(printf '\033[1m')               # bold neutral: unrecognized model vendor
GREEN=$(printf '\033[38;5;40m')        # information: addition (new files, positive line balance)
YELLOW=$(printf '\033[38;5;220m')      # information: modified tracked files / repo without commits
BRANCH_HI=$(printf '\033[1;38;5;51m')  # information: off-main branch (bold bright cyan)
AGENTS=$(printf '\033[1;38;5;255m')    # attention: live subagents (bold bright white)

M_QWEN=$(printf '\033[1;38;5;177m')     # identity: Qwen (bold bright violet)
M_MINIMAX=$(printf '\033[1;38;5;205m')  # identity: MiniMax (bold hot pink)
M_DEEPSEEK=$(printf '\033[1;38;5;49m')  # identity: DeepSeek (bold bright spring turquoise)
M_KIMI=$(printf '\033[1;38;5;39m')      # identity: Kimi (bold bright azure blue)
M_GLM=$(printf '\033[1;38;5;227m')      # identity: Zhipu GLM (bold bright neon yellow)

MODE_PLAN=$(printf '\033[38;5;75m')    # access mode: plan and unknown (sky blue)
MODE_EDIT=$(printf '\033[1;38;5;214m') # access mode: accept-edits (bold amber-gold)
MODE_AUTO=$(printf '\033[1;38;5;118m') # access mode: auto (bold lime-green)
MODE_YOLO=$(printf '\033[1;38;5;203m') # access mode: yolo / dont-ask (bold coral-red)

RESET=$(printf '\033[0m')
if [ -n "${NO_COLOR:-}" ]; then
  GRAY=""; ORANGE=""; RED=""; RED_B=""; BOLD=""; GREEN=""; YELLOW=""; BRANCH_HI=""; AGENTS=""
  M_QWEN=""; M_MINIMAX=""; M_DEEPSEEK=""; M_KIMI=""; M_GLM=""
  MODE_PLAN=""; MODE_EDIT=""; MODE_AUTO=""; MODE_YOLO=""
  RESET=""
fi

# ---- Fields from the status JSON -------------------------------------------
# context_window.total_input_tokens is the current prompt size, but its name
# suggests a cumulative sum, so it is used only when it agrees with the CLI's
# own used_percentage; otherwise tokens come from used_percentage * window.
# Credits left are floored, never rounded up: the line must not overstate the pool.
parsed=$(printf '%s' "$input" | jq -r '
  def n: select(type == "number") | select(isfinite and (isnan | not));
  def s: strings | gsub("\n"; " ");
  def abs: if . < 0 then -. else . end;
  (.context_window? // {}) as $cw
  | (($cw.context_window_size? | n) // null) as $win
  | (($cw.used_percentage? | n) // (($cw.remaining_percentage? | n) | 100 - .) // null) as $used
  | (($cw.total_input_tokens? | n) // null) as $tin
  | (if ($win != null and $win > 0 and $used != null) then
       (if ($tin != null and (((($tin / $win) * 100) - $used) | abs) <= 2) then $tin
        else ((($used / 100) * $win) | round) end)
     elif $tin != null then $tin
     else null end) as $tokens
  | ((.credits?.user_quota? // {}) | if type == "object" then . else {} end) as $q
  | [
      ((.model?.display_name? | s | select(length > 0)) // (.model?.id? | s | select(length > 0)) // ""),
      ((.model?.id? | s) // ""),
      (if $tokens != null then (($tokens | if . < 0 then 0 else . end) | floor | tostring) else "" end),
      (if $win != null then ($win | floor | tostring) else "" end),
      (if (($q.total? | n) // null) != null and (($q.remaining? | n) // null) != null and $q.total > 0
       then ((($q.remaining / $q.total * 100)
              | if . < 0 then 0 elif . > 100 then 100 else . end) | floor | tostring)
       else "" end),
      ((.workspace?.current_dir? | s) // (.cwd? | s) // ""),
      ((.transcript_path? | s) // ""),
      ((.permission_mode? | s) // "")
    ] | join("\n")
' 2>/dev/null)

model=""; model_id=""; tokens=""; win=""; credits=""; cwd=""; transcript=""; mode=""
if [ -n "$parsed" ]; then
  {
    IFS= read -r model
    IFS= read -r model_id
    IFS= read -r tokens
    IFS= read -r win
    IFS= read -r credits
    IFS= read -r cwd
    IFS= read -r transcript
    IFS= read -r mode
  } <<EOF
$parsed
EOF
fi
[ -z "$cwd" ] && cwd=$(pwd | tr '\n' ' ')
dir=$(basename -- "$cwd" 2>/dev/null); [ -z "$dir" ] && dir="."
# jq output is external as much as the cache files: a non-numeric value hides
# the segment instead of feeding garbage to the color thresholds
case "$tokens"  in ''|*[!0-9]*) tokens="" ;; esac
case "$win"     in ''|*[!0-9]*) win="" ;; esac
case "$credits" in ''|*[!0-9]*) credits="" ;; esac

out="$dir"

# ---- git: branch + sparse delta (or bold red no-git outside git) -----------
if git -C "$cwd" --no-optional-locks rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  # Commit-less repos: HEAD does not resolve, so rev-parse --abbrev-ref HEAD
  # prints the literal string HEAD, which must not masquerade as a branch name
  if git -C "$cwd" --no-optional-locks rev-parse --verify -q HEAD >/dev/null 2>&1; then
    branch=$(git -C "$cwd" --no-optional-locks rev-parse --abbrev-ref HEAD 2>/dev/null)
  else
    branch=""
    out="$out  ${YELLOW}no-commits${RESET}"
  fi
  if [ -n "$branch" ] && [ "$branch" != "$MAIN_BRANCH" ]; then
    out="$out  ${BRANCH_HI}${branch}${RESET}"
  fi

  porc=$(git -C "$cwd" --no-optional-locks status --porcelain 2>/dev/null)
  if [ -n "$porc" ]; then
    n=$(printf '%s\n' "$porc" | grep -c '^??')     # new (untracked)
    c=$(printf '%s\n' "$porc" | grep -vc '^??')    # changed/deleted/staged (tracked)
  else n=0; c=0; fi
  diffstat=$(git -C "$cwd" --no-optional-locks diff HEAD --numstat 2>/dev/null)
  la=$(printf '%s\n' "$diffstat" | LC_ALL=C awk '$1 ~ /^[0-9]+$/ {a+=$1} END{printf "%.0f", a+0}')
  lr=$(printf '%s\n' "$diffstat" | LC_ALL=C awk '$2 ~ /^[0-9]+$/ {d+=$2} END{printf "%.0f", d+0}')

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
      bal_s="${RED}${bal}${RESET}"
    else
      bal_s="0"
    fi
    delta="${delta}/${bal_s}"
  fi
  [ -n "$delta" ] && out="$out  ∆:${delta}"
else
  out="$out  ${RED_B}no-git${RESET}"
fi

# ---- model (always bold; one color per vendor family, display name then id) --
# Full vendor names match anywhere; short internal aliases (qmodel/mmodel/...)
# require a leading token boundary so words like CustomModel do not false-match.
if [ -n "$model" ]; then
  mcol=""
  for src in "$model" "$model_id"; do
    s="/$(printf '%s' "$src" | tr '[:upper:]' '[:lower:]')"
    case "$s" in
      *qwen*|*[[:space:]/_:-]qmodel*|*[[:space:]/_:-]qfmodel*|*[[:space:]/_:-]q35model*)
        mcol="$M_QWEN";;
      *minimax*|*[[:space:]/_:-]mmodel*)
        mcol="$M_MINIMAX";;
      *deepseek*)
        mcol="$M_DEEPSEEK";;
      *kimi*|*[[:space:]/_:-]kmodel*)
        mcol="$M_KIMI";;
      *glm*|*zhipu*|*[[:space:]/_:-]gmodel*)
        mcol="$M_GLM";;
    esac
    [ -n "$mcol" ] && break
  done
  [ -z "$mcol" ] && mcol="$BOLD"
  out="$out  ${mcol}${model}${RESET}"
fi

# ---- TRAFFIC LIGHT: context tokens in thousands against the window ---------
if [ -n "$tokens" ]; then
  tk=$(LC_ALL=C awk -v t="$tokens" 'BEGIN {
    v = sprintf("%.0f", t / 1000)
    if (v !~ /^[0-9]+$/ || length(v) > 18) exit 1
    print v
  }') || tk=""
  if [ -n "$tk" ]; then
    col=""
    win_s=""
    if [ -n "$win" ] && [ "$win" -gt 0 ] 2>/dev/null; then
      win_s=$(LC_ALL=C awk -v w="$win" 'BEGIN {
        if (w >= 1000000) { s = sprintf("%.1f", w / 1000000); sub(/[.]0$/, "", s); print s "M" }
        else print sprintf("%.0f", w / 1000) "k"
      }')
      case "$(LC_ALL=C awk -v t="$tokens" -v w="$win" -v a="$CTX_WARN_PCT" -v c="$CTX_CRIT_PCT" \
               'BEGIN{p = t * 100 / w; print (p >= c) ? 2 : (p >= a) ? 1 : 0}')" in
        2) col="$RED";;
        1) col="$ORANGE";;
      esac
    fi
    if [ -n "$col" ]; then out="$out  ${col}${tk}k${RESET}"; else out="$out  ${tk}k"; fi
    [ -n "$win_s" ] && out="$out/${win_s}"
  fi
fi

# ---- TRAFFIC LIGHT: plan credits left --------------------------------------
if [ -n "$credits" ]; then
  col=""
  if   [ "$credits" -lt "$RL_CRIT_LEFT" ] 2>/dev/null; then col="$RED"
  elif [ "$credits" -lt "$RL_WARN_LEFT" ] 2>/dev/null; then col="$ORANGE"
  fi
  if [ -n "$col" ]; then out="$out  ${col}cr:${credits}%${RESET}"; else out="$out  cr:${credits}%"; fi
fi

# ---- live subagents --------------------------------------------------------
# Active subagents = Agent tool_use entries without a matching tool_result.
# Stateful per-transcript cache: byte offset already parsed + currently open
# tool_use ids. Each refresh parses only newly appended complete lines, so the
# count is exact for any transcript size and the cost is proportional to the
# new tail. The first refresh parses the whole file. A line without a trailing
# newline may still be written, so it is left for the next pass; fromjson?
# skips any malformed line. Cache invalidates on file truncation/rotation.
agents=0
if [ -n "$transcript" ] && [ -r "$transcript" ]; then
  # The whole block is stderr-silenced: a failing redirection (unwritable
  # cache dir) reports through the shell itself, before any 2>/dev/null
  {
  cache_dir="${TMPDIR:-/tmp}/qoder-statusline-ag"
  mkdir -p "$cache_dir" 2>/dev/null && chmod 700 "$cache_dir" 2>/dev/null
  cache="$cache_dir/$(printf '%s' "$transcript" | cksum | awk '{print $1}').cache"
  size=$(wc -c < "$transcript" 2>/dev/null | tr -d ' ')
  case "$size" in ''|*[!0-9]*) size=0 ;; esac

  offset=0; open_ids=""
  if [ -s "$cache" ]; then
    cached_offset=$(head -n 1 "$cache" 2>/dev/null)
    case "$cached_offset" in ''|*[!0-9]*) cached_offset="" ;; esac
    if [ -n "$cached_offset" ] && [ "$cached_offset" -le "$size" ] 2>/dev/null; then
      offset=$cached_offset
      open_ids=$(tail -n +2 "$cache" 2>/dev/null)
    fi
  fi

  chunk="$cache_dir/chunk.$$"; res_f="$cache_dir/res.$$"; open_f="$cache_dir/open.$$"
  if [ "$offset" -eq 0 ]; then
    cat "$transcript" > "$chunk" 2>/dev/null
  else
    tail -c +$((offset + 1)) "$transcript" > "$chunk" 2>/dev/null
  fi
  chunk_size=$(wc -c < "$chunk" 2>/dev/null | tr -d ' ')
  case "$chunk_size" in ''|*[!0-9]*) chunk_size=0 ;; esac
  complete=$chunk_size
  if [ -n "$(tail -c 1 "$chunk" 2>/dev/null)" ]; then
    partial=$(tail -n 1 "$chunk" 2>/dev/null | wc -c | tr -d ' ')
    case "$partial" in ''|*[!0-9]*) partial=0 ;; esac
    complete=$((chunk_size - partial))
  fi

  events=$(head -c "$complete" "$chunk" 2>/dev/null |
    jq -R 'fromjson?' 2>/dev/null |
    jq -r '
      if .type == "assistant" then
        (.message.content[]? | select(.type=="tool_use" and .name=="Agent")
         | "U " + (.id // ""))
      elif .type == "user" then
        (.message.content[]? | select(.type=="tool_result")
         | "R " + (.tool_use_id // ""))
      else empty end
    ' 2>/dev/null)

  printf '%s\n' "$events" | awk '$1=="R" && $2!="" {print $2}' | sort -u > "$res_f"
  { printf '%s\n' "$open_ids"
    printf '%s\n' "$events" | awk '$1=="U" && $2!="" {print $2}'
  } | awk 'NF' | sort -u | comm -23 - "$res_f" > "$open_f"

  agents=$(wc -l < "$open_f" 2>/dev/null | tr -d ' ')
  case "$agents" in ''|*[!0-9]*) agents=0 ;; esac

  { printf '%s\n' "$((offset + complete))"; cat "$open_f" 2>/dev/null; } > "$cache" 2>/dev/null
  rm -f "$chunk" "$res_f" "$open_f" 2>/dev/null

  # Second source: subagents/task-*.json registry files carry a live status
  # for every agent, including background ones (whose tool_result arrives at
  # launch, invisible to the pair count above). Combine with max, not sum:
  # a foreground agent is visible to both sources at once.
  session_dir="${transcript%.jsonl}"
  if [ -d "$session_dir/subagents" ]; then
    # Per-file slurp: one corrupt or mid-write registry file must not hide
    # the remaining agents (a batched parse aborts the whole batch)
    reg=$(find "$session_dir/subagents" -name 'task-*.json' -exec jq -Rs '
      fromjson?
      | select(type == "object")
      | select(.status as $s
               | (["completed","cancelled","canceled","failed","stopped"]
                  | index($s)) | not)
      | .taskId // .agentId // "x"
    ' {} \; 2>/dev/null | wc -l | tr -d ' ')
    case "$reg" in ''|*[!0-9]*) reg=0 ;; esac
    [ "$reg" -gt "$agents" ] 2>/dev/null && agents=$reg
  fi
  } 2>/dev/null
fi
# Show live subagent count only while some are actually running
if [ "$agents" -gt 0 ] 2>/dev/null; then
  out="$out  ${AGENTS}AG:${agents}${RESET}"
fi

# ---- ACCESS MODE (rightmost segment, color-graded) -------------------------
# Qoder accepts default, accept_edits, auto, bypass_permissions, dont_ask and
# the legacy plan value; yolo / acceptEdits / dontAsk are aliases.
if [ -n "$mode" ]; then
  mode_lc=$(printf '%s' "$mode" | tr '[:upper:]' '[:lower:]')
  m_label="$mode"
  m_col=""
  case "$mode_lc" in
    default|ask|manual|normal)
      m_label="ask"; m_col="$GRAY";;
    plan)
      m_label="plan"; m_col="$MODE_PLAN";;
    accept_edits|acceptedits|accept-edits|edits)
      m_label="accept-edits"; m_col="$MODE_EDIT";;
    auto)
      m_label="auto"; m_col="$MODE_AUTO";;
    bypass_permissions|bypasspermissions|yolo)
      m_label="yolo"; m_col="$MODE_YOLO";;
    dont_ask|dontask|dont-ask)
      m_label="dont-ask"; m_col="$MODE_YOLO";;
    *)
      m_col="$MODE_PLAN";;
  esac
  out="$out  ${m_col}${m_label}${RESET}"
fi

printf '%s' "$out"
