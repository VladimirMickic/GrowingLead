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
