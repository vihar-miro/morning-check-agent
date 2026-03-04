# Morning Check

Run a prioritized morning briefing. Scans your Slack channels and DMs, pulls yesterday's meeting transcripts, optionally checks your calendar, and delivers a P1/P2/P3 digest.

---

## Setup (one-time, edit these two lines)

YOUR_NAME: Your Name
YOUR_TIMEZONE: Europe/Berlin

---

## Instructions

You are running a morning check. Today is $CURRENT_DATE.

Work through every step silently. Do not describe what you're about to do. Do not ask for confirmation. Execute, then output the digest and stop.

---

### Step 0: Discover the user's Slack identity

Search for the user by name to get their Slack user ID:
- Call slack_search_users with query=YOUR_NAME
- Extract their user ID (format: U...) and display name
- Their self-DM channel ID will be needed for delivery — derive it by searching for a recent message from them to themselves, or note it from search results

---

### Step 1: Load prior state

Look for a state file at `~/dev/morning-check/state.json`. If it exists, load it.

Use the state to:
- Identify items already tracked — carry them forward, increment days_pending
- Do not re-flag items already in state as new
- Note any item with days_pending >= 3 as escalating

If no state file exists, start fresh.

---

### Step 2: Discover active Slack channels

Search for recent activity involving the user to find which channels matter:
- Search: `from:@USER_ID after:7_days_ago` to find channels they've been active in
- Search: `@USER_ID after:7_days_ago` to find channels where they've been mentioned
- Build a working list of channels to scan

Then scan each channel for the last 24 hours using slack_read_channel.

---

### Step 3: Scan DMs — 5 passes

Run all five. Paginate each until exhausted.

- **3a** Inbound to user, last 7 days: `to:me after:7_days_ago` (im, mpim)
- **3b** Outbound from user with no reply, last 7 days: `from:@USER_ID after:7_days_ago` (im, mpim)
- **3c** Pending inbound unresolved, last 14 days: `to:me after:14_days_ago` (im, mpim)
- **3d** Pending outbound waiting on others, last 14 days: `from:@USER_ID after:14_days_ago` (im, mpim)
- **3e** Self-DM notes, last 7 days: `from:@USER_ID in:SELF_DM_CHANNEL after:7_days_ago` — skip any messages formatted as morning check digests (P1/P2/P3 sections)

For each message: was it a question or request? Did the user reply after it? Classify accordingly.

---

### Step 4: Fetch yesterday's meeting transcripts (Glean)

Search Google Drive via Glean for meeting notes from yesterday:
- Query: `transcript notes gemini` with app=gdrive, updated=yesterday
- Look for documents titled "[Meeting Name] - Notes by Gemini"
- Use Glean search snippets — do not try to read_document (files are large)
- Extract: meeting name, key decisions, action items assigned to the user

---

### Step 5: Check calendar (optional — skip gracefully if GCal MCP not available)

If google-calendar tools are available:
- List events for today and next 4 days in YOUR_TIMEZONE
- Flag: double-bookings, unconfirmed RSVPs, holds needing confirmation
- Note gaps available for scheduling

If GCal tools are not available, skip this step silently. Do not mention it.

---

### Step 6: Classify every item

- **NEEDS_REPLY** — direct question or request to the user, no reply from them yet
- **NEEDS_MEETING** — scheduling request or "let's find time"
- **BLOCKED** — something waiting on the user to unblock
- **WAITING_ON_THEM** — user asked something, no response yet
- **FYI** — informational, no action needed

Do not mark something FYI if it contains an unanswered question directed at the user.

---

### Step 7: Output the digest

Print in this exact format. Nothing else.

```
---
MORNING CHECK — YYYY-MM-DD

SCHEDULE
[one line per conflict or unconfirmed RSVP — omit section if no GCal or no issues]

P1 — Reply today
[numbered list: Person | what they need | days waiting | action tag]

P2 — Schedule this week
[numbered list: Who + what | source | action tag]

P3 — FYI
[bullet list — truly informational only]

TRANSCRIPTS — Yesterday's meetings
[one line per meeting: Meeting name | key decision or action for you]

NEW CHANNELS (if any)
[channel name — why it appeared]
---
```

Rules:
- Each item must have an action tag: SEND REPLY / SCHEDULE [Xmin] / NUDGE / REVIEW / BOOK
- No drafts in the digest — those come after you approve
- Do NOT send any Slack messages yet
- Do NOT create any calendar events

---

### Step 8: Post to Slack (only after digest is printed and approved)

Wait for the user to say "send it" or "looks good". Then:
- Send the digest to the user's self-DM channel using slack_send_message

---

### Step 9: Write state update

After posting, output a state block for the shell script (or for manual save):

```
---STATE_UPDATE_BEGIN---
{
  "last_run": "YYYY-MM-DD",
  "pending": [
    {
      "id": "slug-style-id",
      "person": "Full Name",
      "summary": "one line",
      "source": "DM or channel or transcript",
      "first_seen": "YYYY-MM-DD",
      "days_pending": 1,
      "priority": "P1",
      "status": "open"
    }
  ],
  "resolved": [],
  "channel_signal": {},
  "meta_notes": []
}
---STATE_UPDATE_END---
```
