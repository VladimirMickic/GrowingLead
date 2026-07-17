# Fireflies Transcript Processor Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a Claude Code skill that turns a completed Fireflies meeting transcript into a structured brief — classifying the call as internal or sales, running the matching coaching/recap framework, and always extracting content ideas.

**Architecture:** A single skill (`fireflies-processor`) orchestrates fetch → classify → route → output. A small bash script handles the Fireflies GraphQL call; three static markdown reference files hold the internal-recap, sales-coaching (Hormozi-derived), and content-ideas frameworks that `SKILL.md` loads based on classification.

**Tech Stack:** Claude Code skill (markdown + YAML frontmatter), bash + curl for the Fireflies API call, Fireflies GraphQL API (`https://api.fireflies.ai/graphql`).

## Global Constraints

- `FIREFLIES_API_KEY` must be read from the environment at call time and must never be written to any committed file.
- Only the distilled brief is written to `meeting-briefs/` — raw transcripts are never persisted to disk.
- Classification is mutually exclusive: a call is either `internal` or `sales`, never both.
- Content-ideas extraction runs unconditionally on every transcript, regardless of classification.
- The skill must accept either a Fireflies URL/transcript ID (live fetch) or pasted transcript text.

---

## Design reference

Full design/rationale: `docs/superpowers/specs/2026-07-17-fireflies-processor-design.md`

## File Structure

```
.claude/skills/fireflies-processor/
├── SKILL.md
├── scripts/
│   ├── fetch_transcript.sh
│   └── test_fetch_transcript.sh
└── references/
    ├── internal-recap.md
    ├── sales-coach-hormozi.md
    └── content-ideas.md

meeting-briefs/
└── README.md
```

---

### Task 1: Fireflies fetch script

**Files:**
- Create: `.claude/skills/fireflies-processor/scripts/fetch_transcript.sh`
- Test: `.claude/skills/fireflies-processor/scripts/test_fetch_transcript.sh`

**Interfaces:**
- Produces: `extract_transcript_id(input) -> string` — bash function, strips a Fireflies view-URL down to its trailing `::<id>` segment, or passes a raw ID through unchanged.
- Produces: CLI `fetch_transcript.sh <transcript-id-or-url>` — prints the raw JSON response from the Fireflies `transcript` GraphQL query to stdout on success; exits non-zero with a message on stderr if `FIREFLIES_API_KEY` is unset or the API returns an `errors` field.
- Consumes: environment variable `FIREFLIES_API_KEY`.

- [ ] **Step 1: Write the failing test**

Create `.claude/skills/fireflies-processor/scripts/test_fetch_transcript.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/fetch_transcript.sh"

pass=0
fail=0

assert_eq() {
  local desc="$1" expected="$2" actual="$3"
  if [[ "$expected" == "$actual" ]]; then
    echo "PASS: $desc"
    pass=$((pass+1))
  else
    echo "FAIL: $desc (expected '$expected', got '$actual')"
    fail=$((fail+1))
  fi
}

assert_eq "raw ID passthrough" "abc123" "$(extract_transcript_id "abc123")"
assert_eq "URL with :: separator" "xyz789" "$(extract_transcript_id "https://app.fireflies.ai/view/Team-Sync::xyz789")"
assert_eq "URL with dashes and :: separator" "a1b2-c3d4" "$(extract_transcript_id "https://app.fireflies.ai/view/Weekly-Sales-Call-2026-07-17::a1b2-c3d4")"

echo ""
echo "$pass passed, $fail failed"
[[ "$fail" -eq 0 ]]
```

Make it executable: `chmod +x .claude/skills/fireflies-processor/scripts/test_fetch_transcript.sh`

- [ ] **Step 2: Run test to verify it fails**

Run: `bash .claude/skills/fireflies-processor/scripts/test_fetch_transcript.sh`
Expected: FAIL — `fetch_transcript.sh: No such file or directory` (the sourced file doesn't exist yet)

- [ ] **Step 3: Write the implementation**

Create `.claude/skills/fireflies-processor/scripts/fetch_transcript.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

# Extracts a Fireflies transcript ID from either a raw ID or a Fireflies
# app URL of the form https://app.fireflies.ai/view/<title>::<id>
extract_transcript_id() {
  local input="$1"
  if [[ "$input" =~ ^https?:// ]]; then
    echo "${input##*::}"
  else
    echo "$input"
  fi
}

main() {
  if [[ $# -lt 1 ]]; then
    echo "Usage: fetch_transcript.sh <transcript-id-or-url>" >&2
    exit 1
  fi

  if [[ -z "${FIREFLIES_API_KEY:-}" ]]; then
    echo "Error: FIREFLIES_API_KEY environment variable is not set" >&2
    exit 1
  fi

  local transcript_id
  transcript_id=$(extract_transcript_id "$1")

  local query='query Transcript($transcriptId: String!) { transcript(id: $transcriptId) { id title dateString privacy speakers { id name } sentences { index speaker_name speaker_id text start_time end_time } summary { keywords action_items outline overview gist meeting_type topics_discussed } analytics { sentiments { negative_pct neutral_pct positive_pct } categories { questions date_times metrics tasks } speakers { speaker_id name duration word_count } } meeting_attendees { displayName email phoneNumber location } duration } }'

  local escaped_query
  escaped_query=$(printf '%s' "$query" | python3 -c 'import json,sys; print(json.dumps(sys.stdin.read()))')

  local payload
  payload=$(printf '{"query": %s, "variables": {"transcriptId": "%s"}}' "$escaped_query" "$transcript_id")

  local response
  response=$(curl -sS -X POST "https://api.fireflies.ai/graphql" \
    -H "Authorization: Bearer $FIREFLIES_API_KEY" \
    -H "Content-Type: application/json" \
    -d "$payload")

  if echo "$response" | grep -q '"errors"'; then
    echo "Error: Fireflies API returned an error:" >&2
    echo "$response" >&2
    exit 1
  fi

  echo "$response"
}

# Allow sourcing (for tests) without executing main
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  main "$@"
fi
```

Make it executable: `chmod +x .claude/skills/fireflies-processor/scripts/fetch_transcript.sh`

- [ ] **Step 4: Run test to verify it passes**

Run: `bash .claude/skills/fireflies-processor/scripts/test_fetch_transcript.sh`
Expected: `3 passed, 0 failed`

- [ ] **Step 5: Manual live-API verification (run only if `FIREFLIES_API_KEY` is set in your environment)**

Run: `FIREFLIES_API_KEY=<your-key> .claude/skills/fireflies-processor/scripts/fetch_transcript.sh <a-real-transcript-id>`
Expected: JSON output containing a top-level `"data"` key with a `"transcript"` object. If you don't have a live key/transcript ID available yet, skip this step and note it as unverified — Task 6's end-to-end validation still covers the pasted-text path.

- [ ] **Step 6: Commit**

```bash
git add .claude/skills/fireflies-processor/scripts/fetch_transcript.sh .claude/skills/fireflies-processor/scripts/test_fetch_transcript.sh
git commit -m "feat: add fireflies transcript fetch script"
```

---

### Task 2: Content-ideas reference file

**Files:**
- Create: `.claude/skills/fireflies-processor/references/content-ideas.md`

**Interfaces:**
- Produces: a markdown file with a `### Content Ideas` output-section template that Task 5 (`SKILL.md`) appends to every brief, regardless of classification.

- [ ] **Step 1: Write the file**

Create `.claude/skills/fireflies-processor/references/content-ideas.md`:

```markdown
# Content Ideas Extraction Framework

Use this framework on every transcript, regardless of call type. Content-ideas extraction always runs alongside the internal-recap or sales-coach pathway — never skip it.

## What to Extract

Scan the full transcript for:

- **Quotable one-liners** — sharp, unusual, or memorable phrasing (from any speaker)
- **Contrarian takes** — anything that pushes against conventional wisdom in the space
- **Origin stories / anecdotes** — concrete stories that could anchor a post or case study
- **Numbers and specifics** — stats, dollar figures, timeframes, before/after comparisons
- **Analogies and frameworks** — any named mental model or repeatable framework someone used to explain a concept
- **Questions asked that reveal a common pain point** — good hooks for content that opens with the audience's own question

## Output Section

Append this section to the call's output brief:

\`\`\`
### Content Ideas
1. "[exact quote]" — [speaker], [why it's usable: hook / proof point / framework / story]
2. ...

**Angles worth developing:**
- [2-4 sentence description of a post/content angle, referencing the quote/idea above]
\`\`\`

## Quality Gates
- [ ] Quotes are exact, not paraphrased
- [ ] Each idea names which speaker said it
- [ ] At least one angle is proposed per usable quote, not just a raw quote dump
- [ ] Nothing proprietary/confidential is flagged as a public content angle without noting the sensitivity
```

- [ ] **Step 2: Verify structure**

Run: `grep -c '^## ' ".claude/skills/fireflies-processor/references/content-ideas.md"`
Expected: `3` (matches the three real section headers — `## What to Extract`, `## Output Section`, `## Quality Gates`. The `### Content Ideas` line inside the fenced example block starts with `### ` not `## `, so it's correctly excluded.)

- [ ] **Step 3: Commit**

```bash
git add .claude/skills/fireflies-processor/references/content-ideas.md
git commit -m "feat: add content-ideas reference framework"
```

---

### Task 3: Internal-recap reference file

**Files:**
- Create: `.claude/skills/fireflies-processor/references/internal-recap.md`

**Interfaces:**
- Produces: a markdown file with a decisions/action-items/open-questions/blockers output-section template that Task 5 (`SKILL.md`) uses when a call is classified `internal`.

- [ ] **Step 1: Write the file**

Create `.claude/skills/fireflies-processor/references/internal-recap.md`:

```markdown
# Internal Call Recap Framework

Use this framework when a transcript is classified as an internal team call (no external/prospect attendees).

## What to Extract

- **Decisions made** — anything the group explicitly agreed on
- **Owners** — who is responsible for each decision or follow-up
- **Action items** — concrete next steps, each with an owner and, if stated, a deadline
- **Open questions** — anything raised but not resolved
- **Blockers** — anything explicitly called out as blocking progress

## Output Section

\`\`\`
### Decisions
1. [Decision] — [context/why]

### Action Items
- [ ] [Action item] — [owner] — [deadline if stated, else "no deadline set"]

### Open Questions
- [Question] — [who raised it]

### Blockers
- [Blocker] — [what/who it's blocking]
\`\`\`

## Quality Gates
- [ ] Every action item has an owner (or is flagged "unassigned" if the transcript never named one)
- [ ] Decisions are stated as outcomes, not just topics discussed
- [ ] Blockers section is present even if empty (state "None raised" rather than omitting)
```

- [ ] **Step 2: Verify structure**

Run: `grep -c '^## ' ".claude/skills/fireflies-processor/references/internal-recap.md"`
Expected: `3`

- [ ] **Step 3: Commit**

```bash
git add .claude/skills/fireflies-processor/references/internal-recap.md
git commit -m "feat: add internal-recap reference framework"
```

---

### Task 4: Hormozi sales-coach reference file

**Files:**
- Create: `.claude/skills/fireflies-processor/references/sales-coach-hormozi.md`

**Interfaces:**
- Produces: a markdown file with a Hormozi-derived sales-coaching framework and a `### Sales Coaching` output-section template that Task 5 (`SKILL.md`) uses when a call is classified `sales`.

**Source videos** (fetch these — do not skip):
- https://www.youtube.com/watch?v=StVqS0jD7Ls
- https://www.youtube.com/watch?v=JE2_7elAcxM

- [ ] **Step 1: Fetch video 1**

Use WebFetch with `url: "https://www.youtube.com/watch?v=StVqS0jD7Ls"` and this prompt:

> "Extract Alex Hormozi's sales frameworks, mental models, and specific tactical advice from this video. For each: name the framework/tactic, explain it in 2-3 sentences, and include any exact quotable lines. Focus on things directly applicable to coaching someone on a sales call transcript (objection handling, value framing, closing, discovery questions, offer construction)."

If WebFetch returns only page metadata (no real transcript/caption content), fall back to WebSearch for `"[video title] Alex Hormozi transcript key points"` and use the best available summary sources instead. Note in the file's header whether content came from direct transcript or secondary summary.

- [ ] **Step 2: Fetch video 2**

Use WebFetch with `url: "https://www.youtube.com/watch?v=JE2_7elAcxM"` and the same prompt as Step 1.

- [ ] **Step 3: Synthesize and write the file**

Create `.claude/skills/fireflies-processor/references/sales-coach-hormozi.md` using this exact structure, filling the `## Frameworks` section with what was extracted in Steps 1-2 (minimum 4 named frameworks/tactics, each with a 2-3 sentence explanation and at least one direct quote where available):

```markdown
# Sales Coaching Framework (Hormozi-derived)

Use this framework when a transcript is classified as a sales call. Coach the call the way Alex Hormozi would critique a rep's performance — direct, specific, tied to what was actually said.

Sources:
- https://www.youtube.com/watch?v=StVqS0jD7Ls
- https://www.youtube.com/watch?v=JE2_7elAcxM

## Frameworks

<!-- Replace this comment with 4+ named frameworks/tactics extracted in Steps 1-2 above,
     e.g. value equation, objection reframing, discovery-question depth, closing technique —
     each as its own "### Framework Name" subsection with a 2-3 sentence explanation and a
     direct quote where available. Do not leave this HTML comment in the final file. -->

## How to Coach the Call

For the transcript being reviewed, evaluate against each framework above:

1. **What worked** — cite the specific line/moment where the rep did something that matches a framework above
2. **What to fix** — cite the specific line/moment where the rep missed an opportunity (weak discovery question, unaddressed objection, no clear next step, undersold value), and say exactly what Hormozi-style move should have happened instead
3. **Score the fundamentals** — rate 1-5 on: discovery depth, value framing, objection handling, closing/next-steps clarity

## Output Section

\`\`\`
### Sales Coaching Review

**What worked:**
- "[exact quote from call]" — [which framework this matches, why it worked]

**What to fix:**
- "[exact quote from call]" — [what should have happened instead, referencing the framework]

**Fundamentals scorecard:**
- Discovery depth: [1-5] — [why]
- Value framing: [1-5] — [why]
- Objection handling: [1-5] — [why]
- Closing/next-steps clarity: [1-5] — [why]
\`\`\`

## Quality Gates
- [ ] Every critique cites an exact quote from the call, not a general impression
- [ ] Every "what to fix" ties back to a named framework above, not generic sales advice
- [ ] Scorecard is filled for all four fundamentals
```

- [ ] **Step 4: Verify the frameworks section isn't empty**

Run: `grep -c '<!-- Replace this comment' ".claude/skills/fireflies-processor/references/sales-coach-hormozi.md"`
Expected: `0` (the instructional HTML comment must have been replaced with real framework content, not left in the file)

- [ ] **Step 5: Commit**

```bash
git add .claude/skills/fireflies-processor/references/sales-coach-hormozi.md
git commit -m "feat: add Hormozi-derived sales coaching reference framework"
```

---

### Task 5: SKILL.md orchestration + meeting-briefs output folder

**Files:**
- Create: `.claude/skills/fireflies-processor/SKILL.md`
- Create: `meeting-briefs/README.md`

**Interfaces:**
- Consumes: `extract_transcript_id`/CLI from Task 1 (`scripts/fetch_transcript.sh <transcript-id-or-url>`); the `### Content Ideas` template from Task 2; the `### Decisions`/`### Action Items`/`### Open Questions`/`### Blockers` template from Task 3; the `### Sales Coaching Review` template from Task 4.
- Produces: brief files written to `meeting-briefs/YYYY-MM-DD-<company-or-topic>-<type>.md`.

- [ ] **Step 1: Create the meeting-briefs output folder**

Create `meeting-briefs/README.md`:

```markdown
# Meeting Briefs

Output of the `fireflies-processor` skill. Each file is a distilled brief for one processed call — never the raw transcript.

Naming: `YYYY-MM-DD-<company-or-topic>-<type>.md`, where `<type>` is `internal` or `sales`.
```

- [ ] **Step 2: Write SKILL.md**

Create `.claude/skills/fireflies-processor/SKILL.md`:

```markdown
---
name: fireflies-processor
description: Process a completed Fireflies meeting transcript into a structured brief — classify the call as internal or sales, run the matching coaching/recap framework, and always extract content ideas. Use when the user references a finished meeting, provides a Fireflies URL/transcript ID or pasted transcript, or asks to process/summarize a call.
allowed-tools: Read, Write, Bash
---

## Phase 1: Get the Transcript

Ask the user how to get the transcript, unless they've already provided one:

1. **Fireflies URL or transcript ID** — run:
   `bash .claude/skills/fireflies-processor/scripts/fetch_transcript.sh "<url-or-id>"`
   This requires `FIREFLIES_API_KEY` to be set in the environment. If the script exits non-zero (missing key, bad ID, API error), show the user the error and fall back to option 2.
2. **Pasted transcript text** — use it directly.

Either way, end this phase with the full transcript content (speakers, sentences, attendees, summary) available to read.

## Phase 2: Classify

Read the transcript's attendees and summary/overview content. Classify as exactly one of:

- **`sales`** — external attendees present (email domains different from the internal team), discussion of pricing/product/objections, prospect language
- **`internal`** — all attendees share the internal team's email domain, no prospect/customer present, planning/status language

If the signal is ambiguous (short transcript, unclear attendees), ask the user to confirm the type instead of guessing.

## Phase 3: Route

Always read `.claude/skills/fireflies-processor/references/content-ideas.md` and apply it.

Then, based on Phase 2's classification, additionally read exactly one of:
- `internal` → `.claude/skills/fireflies-processor/references/internal-recap.md`
- `sales` → `.claude/skills/fireflies-processor/references/sales-coach-hormozi.md`

If `sales-coach-hormozi.md` is missing, fall back to generic sales-coaching judgment (discovery depth, value framing, objection handling, next-steps clarity) and tell the user the reference file wasn't found.

## Phase 4: Write the Brief

Combine the pathway-specific output section (from `internal-recap.md` or `sales-coach-hormozi.md`) with the `### Content Ideas` section (from `content-ideas.md`) into one file:

```
# Call Brief: [Company/Topic] — [Date]

**Type:** [internal | sales]
**Attendees:** [names/roles]

[pathway-specific sections here]

[### Content Ideas section here]
```

Write it to `meeting-briefs/YYYY-MM-DD-<company-or-topic>-<type>.md` (use today's date and a short slug of the company/topic).

Never write the raw transcript to disk — only this distilled brief.

## Quality Gates
- [ ] Transcript was actually fetched or pasted, not hallucinated
- [ ] Classification is exactly one of `internal`/`sales`, stated explicitly in the output
- [ ] Content Ideas section is present regardless of classification
- [ ] Pathway-specific section (recap or coaching) is present and matches the classification
- [ ] Output file follows the `YYYY-MM-DD-<company-or-topic>-<type>.md` naming convention
```

- [ ] **Step 3: Commit**

```bash
git add .claude/skills/fireflies-processor/SKILL.md meeting-briefs/README.md
git commit -m "feat: add fireflies-processor skill orchestration"
```

---

### Task 6: End-to-end validation

**Files:**
- None created — this task exercises Tasks 1-5 together.

**Interfaces:**
- Consumes: the full `fireflies-processor` skill built in Tasks 1-5.

- [ ] **Step 1: Build a synthetic sales transcript**

Write a short synthetic transcript (5-10 exchanges) to a scratch file, e.g. `/tmp/synthetic-sales-transcript.txt`, featuring: one internal rep + one prospect with an external email domain, a pricing objection, and a vague next-step ("I'll think about it").

- [ ] **Step 2: Run the skill against it**

Invoke the `fireflies-processor` skill (via the Skill tool or by following `SKILL.md`'s phases manually), pasting the synthetic sales transcript when asked.

Expected:
- Classification is `sales`
- Output file written under `meeting-briefs/` contains a `### Sales Coaching Review` section with a fundamentals scorecard
- Output file contains a `### Content Ideas` section

- [ ] **Step 3: Build a synthetic internal transcript**

Write a second synthetic transcript to `/tmp/synthetic-internal-transcript.txt`: 2-3 teammates on the same email domain, one clear decision made, one action item with an owner, one open question.

- [ ] **Step 4: Run the skill against it**

Invoke the skill again with the synthetic internal transcript.

Expected:
- Classification is `internal`
- Output file contains `### Decisions`, `### Action Items`, `### Open Questions`, `### Blockers` sections
- Output file contains a `### Content Ideas` section

- [ ] **Step 5: Clean up scratch files**

```bash
rm -f /tmp/synthetic-sales-transcript.txt /tmp/synthetic-internal-transcript.txt
```

- [ ] **Step 6: Commit the two generated brief files as validation evidence**

```bash
git add meeting-briefs/
git commit -m "test: validate fireflies-processor with synthetic sales and internal transcripts"
```
