#!/bin/bash
# Morning Check Agent — automated cron runner
# Runs daily at 7 AM Mon-Fri via launchd (macOS) or cron (Linux)
# Manual run: bash run.sh

set -euo pipefail

export PATH="$HOME/.local/bin:/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:/usr/bin:/bin:$PATH"
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR="$SCRIPT_DIR/logs"
LOG_FILE="$LOG_DIR/$(date +%Y-%m-%d).log"
STATE_FILE="$SCRIPT_DIR/state.json"
FAILURES_FILE="$SCRIPT_DIR/agent-failures.log"
SKILL_FILE="$SCRIPT_DIR/morning-check.md"

mkdir -p "$LOG_DIR"
echo "=== Morning Check started at $(date) ===" | tee -a "$LOG_FILE"

# Failure handler
AGENT_SUCCESS=false
on_failure() {
  if [ "$AGENT_SUCCESS" = false ]; then
    local msg="Morning Check FAILED on $(date +%Y-%m-%d) at $(date +%H:%M). Log: $LOG_FILE"
    echo "=== FAILED: $msg ===" | tee -a "$LOG_FILE"
    echo "{\"agent\":\"morning-check\",\"date\":\"$(date +%Y-%m-%d)\",\"time\":\"$(date +%H:%M)\",\"log\":\"$LOG_FILE\",\"acknowledged\":false}" >> "$FAILURES_FILE"
  fi
}
trap on_failure EXIT

# Resolve claude binary
CLAUDE_BIN=$(command -v claude 2>/dev/null || true)
if [ -z "$CLAUDE_BIN" ]; then
  echo "ERROR: claude binary not found. Install Claude Code first." | tee -a "$LOG_FILE"
  exit 1
fi

# Load prior state
if [ -f "$STATE_FILE" ]; then
  CURRENT_STATE=$(cat "$STATE_FILE")
else
  CURRENT_STATE='{"last_run":"none","pending":[],"resolved":[],"channel_signal":{},"meta_notes":[]}'
fi

# Build prompt from skill file + inject state + date
PROMPT="$(cat "$SKILL_FILE")

---
RUNTIME CONTEXT (injected by run.sh):
Today's date: $(date +%Y-%m-%d)
Prior state: $CURRENT_STATE
---

IMPORTANT: This is an automated run. Skip Step 8 (waiting for approval) — post the digest to the user's self-DM immediately after generating it. Then output the state update block.
"

# Run agent
FULL_OUTPUT=$(unset CLAUDECODE && "$CLAUDE_BIN" --print -p "$PROMPT" \
  --max-turns 50 \
  --allowedTools "mcp__plugin_slack_slack__slack_read_channel,mcp__plugin_slack_slack__slack_search_public_and_private,mcp__plugin_slack_slack__slack_read_thread,mcp__google-calendar__list-events,mcp__google-calendar__get-freebusy,mcp__glean__search,mcp__glean__read_document" \
  2>&1)

# Split digest from state block
DIGEST=$(echo "$FULL_OUTPUT" | awk '/^---STATE_UPDATE_BEGIN---/{exit} {print}')
NEW_STATE=$(echo "$FULL_OUTPUT" | awk '/^---STATE_UPDATE_BEGIN---/{found=1; next} /^---STATE_UPDATE_END---/{exit} found{print}')

echo "$DIGEST" | tee -a "$LOG_FILE"

if [ -n "$NEW_STATE" ]; then
  echo "$NEW_STATE" > "$STATE_FILE"
  echo "=== State updated ===" | tee -a "$LOG_FILE"
else
  echo "=== Warning: no state update block found ===" | tee -a "$LOG_FILE"
fi

AGENT_SUCCESS=true
echo "=== Morning Check completed at $(date) ===" | tee -a "$LOG_FILE"
