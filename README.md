# Morning Check Agent

A Claude Code agent that runs every weekday morning, scans your Slack, reads yesterday's meeting transcripts, and delivers a prioritized P1/P2/P3 digest to your Slack DM — before you open your laptop.

Built and used by Vihar Parikh at Miro. Presented at AI Product Guild, March 2026.

---

## What it does

- Reads every Slack channel and DM you're active in
- Scans 5 passes of your DMs including messages you sent yourself as reminders
- Pulls yesterday's Google Meet transcripts (via Glean) and extracts decisions and action items
- Checks your calendar for conflicts and gaps (optional — requires GCal MCP)
- Classifies everything: NEEDS_REPLY, NEEDS_MEETING, BLOCKED, WAITING_ON_THEM, FYI
- Tracks what's been pending and for how long — escalates items that have been waiting too long
- Posts a digest to your Slack DM and saves state so tomorrow starts with context

---

## Prerequisites

**Required:**
- [Claude Code](https://claude.ai/code) installed (`claude` CLI)
- Slack MCP configured in your Claude Code settings

**Recommended:**
- Glean MCP (for meeting transcript lookup)

**Optional:**
- Google Calendar MCP (for conflict detection and scheduling gaps)
  - Setup guide: shared in #ai_product_guild at Miro (ask Vihar for the link)

---

## Setup

### 1. Clone and configure

```bash
git clone https://github.com/YOUR_USERNAME/morning-check-agent.git
cd morning-check-agent
cp state.template.json state.json
```

Open `morning-check.md` and edit the two lines at the top:
```
YOUR_NAME: Your Full Name
YOUR_TIMEZONE: Europe/Berlin
```

That's it. The agent discovers your Slack user ID and active channels at runtime.

### 2. Use it interactively (recommended to start)

Copy the skill to your Claude Code commands directory:

```bash
cp morning-check.md ~/.claude/commands/morning-check.md
```

Then in any Claude Code session, run:
```
/morning-check
```

The agent will run interactively, show you the digest, and wait for you to say "send it" before posting to Slack.

### 3. Automate it (optional)

To have it run automatically at 7 AM Mon–Fri:

**macOS (launchd):**
```bash
# Edit the plist — replace YOUR_USERNAME with your macOS username (run: whoami)
# Update the script path to wherever you cloned this repo
cp com.yourname.morning-check.plist ~/Library/LaunchAgents/
launchctl load ~/Library/LaunchAgents/com.yourname.morning-check.plist
```

**Linux (cron):**
```bash
# Add to crontab: crontab -e
0 7 * * 1-5 /path/to/morning-check/run.sh
```

Logs are written to `./logs/YYYY-MM-DD.log`. Failures are logged to `agent-failures.log`.

---

## How it works

```
launchd/cron (7 AM)
    └── run.sh  ← infrastructure, not intelligent
          └── Claude Agent (up to 50 reasoning turns)  ← the intelligence
                ├── Discovers your Slack identity
                ├── Scans channels + DMs
                ├── Reads meeting transcripts (Glean)
                ├── Checks calendar (optional)
                └── Synthesizes, classifies, prioritizes
          └── Posts digest to Slack  ← infrastructure again
          └── Writes state.json (memory for tomorrow)
```

What makes it agentic (not just automation):
- **Persistent memory** — knows what was pending yesterday and escalates items that have been waiting too long
- **Multi-step tool use** — calls tools, reads results, decides what to look at next
- **Cross-source synthesis** — connects a meeting transcript action item to a DM thread to a calendar gap
- **Reasoning under uncertainty** — classifies intent from natural language, checks reply chains, infers resolution

---

## Files

| File | Purpose |
|------|---------|
| `morning-check.md` | The Claude Code skill — copy to `~/.claude/commands/` |
| `run.sh` | Automated runner for cron/launchd |
| `state.json` | Persistent memory (created from template) |
| `state.template.json` | Empty state to initialize |
| `com.yourname.morning-check.plist` | macOS launchd template |

---

## Customizing

The skill is a plain markdown prompt file. Edit `morning-check.md` to:
- Change which channels to prioritize
- Adjust the classification logic
- Modify the digest format
- Add custom sections (e.g. "WAITING ON LEGAL", "BOARD ITEMS")

---

## Credits

Built with [Claude Code](https://claude.ai/code) + Slack MCP + Glean MCP + Google Calendar MCP.
