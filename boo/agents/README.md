# Agent status in the sidebar

Boo marks a tab working, waiting, done or failed from what programs already send: progress
reports (OSC 9;4), desktop notifications (OSC 9 / 777), the bell, and finished commands.

For Claude Code, add to `~/.claude/settings.json`, with the path to your checkout:

```json
{
  "hooks": {
    "UserPromptSubmit": [{ "hooks": [{ "type": "command", "command": "~/dev/at/boo/boo/agents/claude-state.sh working" }] }],
    "Notification": [{ "matcher": "permission_prompt|idle_prompt", "hooks": [{ "type": "command", "command": "~/dev/at/boo/boo/agents/claude-state.sh waiting" }] }],
    "PostToolUse": [{ "hooks": [{ "type": "command", "command": "~/dev/at/boo/boo/agents/claude-state.sh working" }] }],
    "Stop": [{ "hooks": [{ "type": "command", "command": "~/dev/at/boo/boo/agents/claude-state.sh done" }] }]
  }
}
```

`PostToolUse` turns a tab back to working after you answer a permission prompt. Interrupting
with Esc runs no hook, so that tab shows working until the next prompt.

Needs a Claude Code version with the `terminalSequence` hook output. Not yet done: native
OSC 7501 status reporting, which would need no hooks.
