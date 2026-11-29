#!/usr/bin/env bash
# Install or remove the agent hooks that drive the Omarchy bar icons.
#   ./install.sh [--all] [--only claude,codex,...]   install (idempotent)
#   ./install.sh --uninstall                         remove everything this script added
# Existing config files are backed up once (*.bak.agent-activity) before being edited.
set -euo pipefail

ROOT=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
ALL=0; ONLY=""; UNINSTALL=0
while [ $# -gt 0 ]; do
  case "$1" in
    --all) ALL=1 ;;
    --only) ONLY=",$2,"; shift ;;
    --uninstall) UNINSTALL=1 ;;
    -h|--help) sed -n 2,6p "$0"; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 1 ;;
  esac
  shift
done

# agent id -> binary and config dir used to detect it
declare -A BIN=( [claude]=claude [opencode]=opencode [codex]=codex [cursor]=cursor-agent
                 [copilot]=copilot [qwen]=qwen [grok]=grok [pi]=pi )
declare -A DIR=( [claude]=$HOME/.claude [opencode]=$HOME/.config/opencode [codex]=$HOME/.codex
                 [cursor]=$HOME/.cursor [copilot]=$HOME/.copilot [qwen]=$HOME/.qwen
                 [grok]=$HOME/.grok [pi]=$HOME/.pi )

want() {
  local a=$1
  [ -n "$ONLY" ] && { [[ "$ONLY" == *",$a,"* ]]; return; }
  [ "$ALL" = 1 ] && return 0
  command -v "${BIN[$a]}" >/dev/null 2>&1 || [ -d "${DIR[$a]}" ]
}

# Back up a pre-existing file once, and never our own earlier output.
backup() { [ -e "$1" ] && [ ! -e "$1.bak.agent-activity" ] && ! grep -q "activity" "$1" && cp "$1" "$1.bak.agent-activity" || true; }

# Edit a JSON hooks file. style: "claude" ({hooks:{Ev:[{hooks:[{type,command}]}]}}, used by
# Claude Code, Codex, Qwen) or "cursor" ({version,hooks:{ev:[{command}]}}).
json_hooks() { # file style add|remove  event=command ...
  local file=$1 style=$2 mode=$3; shift 3
  mkdir -p "$(dirname "$file")"
  [ "$mode" = add ] && backup "$file"
  python3 - "$file" "$style" "$mode" "$@" <<'PY'
import json, os, sys
file, style, mode, *pairs = sys.argv[1:]
d = json.load(open(file)) if os.path.exists(file) and os.path.getsize(file) else {}
hooks = d.setdefault("hooks", {})
if style == "cursor": d.setdefault("version", 1)
def cmds(ev):
    out = []
    for e in hooks.get(ev, []):
        out += [h.get("command") for h in e.get("hooks", [])] if style == "claude" else [e.get("command")]
    return out
for p in pairs:
    ev, cmd = p.split("=", 1)
    if mode == "add":
        if cmd in cmds(ev): continue
        hooks.setdefault(ev, []).append(
            {"hooks": [{"type": "command", "command": cmd, "timeout": 5}]} if style == "claude"
            else {"command": cmd, "timeout": 5})
    else:
        keep = []
        for e in hooks.get(ev, []):
            if style == "claude":
                e["hooks"] = [h for h in e.get("hooks", []) if h.get("command") != cmd]
                if e["hooks"]: keep.append(e)
            elif e.get("command") != cmd: keep.append(e)
        if keep: hooks[ev] = keep
        else: hooks.pop(ev, None)
if mode == "remove" and not hooks: d.pop("hooks", None)
if mode == "remove" and not [k for k in d if k != "version"] :
    os.remove(file); sys.exit(0)
json.dump(d, open(file, "w"), indent=2); open(file, "a").write("\n")
PY
}

link() { # source target add|remove
  if [ "$3" = add ]; then mkdir -p "$(dirname "$2")"; ln -sfn "$1" "$2"
  else [ -L "$2" ] && rm -f "$2"; fi
}

do_agent() { # agent mode
  local a=$1 m=$2
  case "$a" in
    claude)
      json_hooks "$HOME/.claude/settings.json" claude "$m" \
        "UserPromptSubmit=claude-activity start" "PostToolUse=claude-activity start" "Stop=claude-activity stop" ;;
    qwen)
      json_hooks "$HOME/.qwen/settings.json" claude "$m" \
        "UserPromptSubmit=agent-activity start qwen" "PostToolUse=agent-activity start qwen" "Stop=agent-activity stop qwen" ;;
    codex) # Codex asks you to trust new hooks once: run /hooks inside Codex
      json_hooks "$HOME/.codex/hooks.json" claude "$m" \
        "UserPromptSubmit=agent-activity start codex" "PostToolUse=agent-activity start codex" \
        "Stop=agent-activity stop codex; echo '{}'" ;;
    cursor)
      json_hooks "$HOME/.cursor/hooks.json" cursor "$m" \
        "beforeSubmitPrompt=agent-activity start cursor; echo '{\"continue\": true}'" \
        "postToolUse=agent-activity start cursor" "stop=agent-activity stop cursor" ;;
    copilot) link "$ROOT/hooks/copilot/agent-activity.json" "$HOME/.copilot/hooks/agent-activity.json" "$m" ;;
    grok)    link "$ROOT/hooks/grok/agent-activity.json" "$HOME/.grok/hooks/agent-activity.json" "$m" ;;
    opencode) link "$ROOT/hooks/opencode/bar-activity.js" "$HOME/.config/opencode/plugins/bar-activity.js" "$m" ;;
    pi)      link "$ROOT/hooks/pi/bar-activity.ts" "$HOME/.pi/agent/extensions/bar-activity.ts" "$m" ;;
  esac
}

if [ "$UNINSTALL" = 1 ]; then
  for a in "${!BIN[@]}"; do do_agent "$a" remove; done
  link "" "$HOME/.local/bin/agent-activity" remove
  link "" "$HOME/.local/bin/claude-activity" remove
  echo "Removed hooks and command links. Config backups (*.bak.agent-activity) were left in place."
  exit 0
fi

link "$ROOT/bin/agent-activity"  "$HOME/.local/bin/agent-activity"  add
link "$ROOT/bin/claude-activity" "$HOME/.local/bin/claude-activity" add
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) echo "note: add ~/.local/bin to PATH for the hooks to work" ;; esac

for a in claude opencode codex cursor copilot qwen grok pi; do
  if want "$a"; then do_agent "$a" add && echo "hooks installed: $a"; else echo "skipped (not found): $a"; fi
done
echo "Kimi needs a manual step (its config.toml is created on first run): see README.md"
echo "Enable the widget:  omarchy plugin enable agent-activity.bar right"
