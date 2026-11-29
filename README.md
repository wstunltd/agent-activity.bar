# agent-activity.bar

An [Omarchy](https://omarchy.org) bar widget that shows one animated icon for every AI coding
agent that is working right now, and sends a "Finished" notification when it stops.

Claude Code · OpenCode · Codex · Cursor · Copilot CLI · Qwen Code · Devin · Kimi · Grok · Pi

- Several agents at once show as several icons, each with its own motion (spin, pulse or blink).
- Idle: a single dim Claude mark, so the widget keeps its place in the bar.
- Marks follow the bar colour (light or dark) and respect `omarchy toggle animations`.

## Requirements

- Omarchy with the shell (Quickshell) bar, and `omarchy plugin` support
- `bash` and standard coreutils (`stat`, `date`, `readlink`, `basename`), always present on Omarchy
- `python3`: only for `install.sh`, to merge JSON hook files
- `notify-send` (libnotify): optional, for the "Finished" notification
- The agents themselves are optional; install hooks only for the ones you use

The widget makes no network requests and has no other dependencies.

## License

MIT, see [LICENSE](LICENSE). The icons in `icons/` are original simple glyphs made for this plugin
(not the agents' logos) and are covered by the same licence.

## Install

```bash
omarchy plugin add <git-url-of-this-repo> --enable     # clones to ~/.config/omarchy/plugins/agent-activity.bar
~/.config/omarchy/plugins/agent-activity.bar/install.sh
omarchy restart shell                                  # needed once to load the widget code
```

`install.sh` links two commands into `~/.local/bin` (`agent-activity`, `claude-activity`) and adds
hooks for each agent it finds (an agent is "found" if its CLI is on `PATH` or its config directory
exists). Options:

```bash
./install.sh --all                 # install for every supported agent
./install.sh --only claude,codex   # just these
./install.sh --uninstall           # remove everything it added (your own hooks are kept)
```

Existing config files are backed up once as `*.bak.agent-activity` and edited by merging, never
overwriting. Running it twice changes nothing.

## Remove

```bash
~/.config/omarchy/plugins/agent-activity.bar/install.sh --uninstall   # hooks and command links
omarchy plugin remove agent-activity.bar                              # the widget itself
```

Your own hooks are untouched, and the `*.bak.agent-activity` backups it made are left in place.

## How it works

Each agent runs `agent-activity start <agent>` / `agent-activity stop <agent>` from its own hook
system. That creates or removes `/run/user/$UID/agent-working/<agent>`. The widget polls that
directory twice a second; a flag older than 180 s is treated as stale and removed, so a crashed or
interrupted agent clears itself. Long turns stay alive because the hooks also fire after every tool
call.

| Agent | Hook mechanism | Notes |
|---|---|---|
| Claude Code | `~/.claude/settings.json` | `UserPromptSubmit`, `PostToolUse`, `Stop` |
| Devin | reads Claude Code's hooks | told apart by `DEVIN_PROJECT_DIR` |
| Codex | `~/.codex/hooks.json` | run `/hooks` in Codex once to trust them |
| Cursor | `~/.cursor/hooks.json` | `beforeSubmitPrompt` may not fire in the CLI; tool calls also start the icon |
| Copilot CLI | `~/.copilot/hooks/agent-activity.json` | `agentStop` / `sessionEnd` end it |
| Qwen Code | `~/.qwen/settings.json` | |
| Grok | `~/.grok/hooks/agent-activity.json` | |
| OpenCode | `~/.config/opencode/plugins/bar-activity.js` | uses `session.status` / `session.idle` |
| Pi | `~/.pi/agent/extensions/bar-activity.ts` | `/reload` or restart Pi |
| Kimi | manual: append `hooks/kimi.toml` to `~/.kimi-code/config.toml` | the file only exists after Kimi's first run |

Crush (only a `PreToolUse` hook) and Amp (no documented global plugin directory) are not supported.

## Adding an agent

1. Add its mark to `icons/<id>.svg` (and `<id>-light.svg` if it has a variant for light bars).
2. Add a line to the `agents` map in `BarWidget.qml`:
   `dk` / `lt` are the file suffixes to use on a dark / light bar; `spin`, `pulse`, `blink` pick the motion.
3. Add its display name to the `case` in `bin/agent-activity`.
4. Wire the agent's hook to `agent-activity start <id>` and `agent-activity stop <id>`.

## Notes

- The icons are original glyphs, not the agents' logos. Agent names are trademarks of their owners.
- After editing `BarWidget.qml`, run `omarchy restart shell`; hot-reload does not always replace
  an already-loaded widget.
