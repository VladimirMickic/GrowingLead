# Internal Call Recap Framework

Use this framework when a transcript is classified as an internal team call (no external/prospect attendees).

## What to Extract

- **Decisions made** — anything the group explicitly agreed on
- **Owners** — who is responsible for each decision or follow-up
- **Action items** — concrete next steps, each with an owner and, if stated, a deadline
- **Open questions** — anything raised but not resolved
- **Blockers** — anything explicitly called out as blocking progress

## Output Section

```
### Decisions
1. [Decision] — [context/why]

### Action Items
- [ ] [Action item] — [owner] — [deadline if stated, else "no deadline set"]

### Open Questions
- [Question] — [who raised it]

### Blockers
- [Blocker] — [what/who it's blocking]
```

## Quality Gates
- [ ] Every action item has an owner (or is flagged "unassigned" if the transcript never named one)
- [ ] Decisions are stated as outcomes, not just topics discussed
- [ ] Blockers section is present even if empty (state "None raised" rather than omitting)
