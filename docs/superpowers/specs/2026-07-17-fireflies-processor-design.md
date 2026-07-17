# Fireflies Transcript Processor — Skill Design

## Purpose

After a meeting ends, process the Fireflies transcript through the correct lens automatically: classify the call as internal or sales, run the matching coaching/recap framework, and always extract content ideas — producing a structured brief saved to the repo.

## Architecture

```mermaid
flowchart TD
    A[Meeting ends] --> B[User invokes fireflies-processor skill]
    B --> C{Input type?}
    C -->|Fireflies URL/ID| D[scripts/fetch_transcript.sh<br/>GraphQL API call]
    C -->|Pasted transcript| E[Use text directly]
    D --> F[Full transcript:<br/>speakers, sentences, summary]
    E --> F
    F --> G[Classify call type]
    G -->|Internal| H[references/internal-recap.md]
    G -->|Sales| I[references/sales-coach-hormozi.md]
    F --> J[references/content-ideas.md<br/>always runs]
    H --> K[Write output brief]
    I --> K
    J --> K
```

Classification picks exactly **one** of {internal, sales} → runs that reference file. Content-ideas extraction runs unconditionally on every transcript, regardless of classification.

## Components & Files

```
.claude/skills/fireflies-processor/
├── SKILL.md                          # orchestration: fetch → classify → route → output
├── scripts/
│   └── fetch_transcript.sh           # Fireflies GraphQL call (needs FIREFLIES_API_KEY env var)
└── references/
    ├── internal-recap.md             # decisions/owners/action-items/blockers framework
    ├── sales-coach-hormozi.md        # Hormozi-derived coaching framework (built once, from 2 YouTube videos)
    └── content-ideas.md              # quotable-moment / unique-angle extraction framework

meeting-briefs/                       # NEW top-level folder in GrowingLead repo
└── YYYY-MM-DD-<company-or-topic>-<type>.md   # one output file per processed call
```

### SKILL.md responsibilities

Follows the Phase 1/2/3 pattern already used by `call-context`, `youtube-transcript`, etc. in this project:

- **Phase 1 — Get transcript**: ask for a Fireflies URL/ID or pasted text; if URL/ID, run `fetch_transcript.sh`
- **Phase 2 — Classify**: read the transcript, decide `internal` vs `sales` (single-choice, using attendee domains + summary content as signals)
- **Phase 3 — Route**: load the matching reference file (internal-recap or sales-coach-hormozi) + always load content-ideas.md
- **Phase 4 — Output**: write a structured brief to `meeting-briefs/`, using whichever framework(s) were loaded

### fetch_transcript.sh

Takes a transcript ID (or extracts it from a pasted Fireflies URL), POSTs the GraphQL query documented at `docs.fireflies.ai/graphql-api/query/transcript` (speakers, sentences, summary, analytics, meeting_attendees) with `Authorization: Bearer $FIREFLIES_API_KEY`, and prints the transcript as text/JSON to stdout for the skill to read.

### sales-coach-hormozi.md

Built once during implementation by running the existing `youtube-transcript` skill against these two source videos, then distilling frameworks/heuristics into a static reference (not fetched live per call):

- https://www.youtube.com/watch?v=StVqS0jD7Ls
- https://www.youtube.com/watch?v=JE2_7elAcxM

## Classification Logic

No separate ML step — a judgment call made directly in Phase 2 of the skill using the transcript's `meeting_attendees` emails and `summary.meeting_type`/`overview` fields as primary signals:

- **Sales**: external attendees (different email domains from the team), discussion of pricing/product/objections, prospect language
- **Internal**: all attendees on the same internal domain, no prospect/customer present, planning/status language

## Data Flow

Raw transcript (from script or paste) → held in context only, never written to disk raw → classification decision (one word: internal/sales) → reference file(s) loaded → final brief written to `meeting-briefs/`. Only the distilled brief is persisted, not the raw transcript, to avoid duplicating potentially sensitive call content into the repo.

## Error Handling

- **Fireflies API errors** (bad transcript ID, expired/missing `FIREFLIES_API_KEY`, network failure): `fetch_transcript.sh` exits non-zero with a clear stderr message; skill surfaces this to the user and offers the paste-transcript fallback instead of failing silently.
- **Ambiguous classification**: if the transcript doesn't clearly read as internal or sales (e.g., very short, unclear attendees), the skill asks the user to confirm the type rather than guessing.
- **Missing Hormozi reference at runtime**: if `sales-coach-hormozi.md` is somehow missing, skill falls back to generic sales-coaching heuristics and flags this to the user.

## Testing / Validation

Prompt-driven skill, so validation is:

- `fetch_transcript.sh` tested directly against a real Fireflies transcript ID to confirm it returns valid transcript data
- End-to-end dry run: paste a synthetic sales transcript → confirm "sales" classification and a Hormozi-flavored coaching brief; paste a synthetic internal transcript → confirm "internal" classification and a decisions/action-items brief; confirm content-ideas output appears both times

## Out of Scope

- Live/real-time transcript streaming during an active meeting (Fireflies `active_meetings` query) — this skill only processes completed transcripts
- Automatic webhook-triggered processing on meeting completion — invocation is manual (user runs the skill after a meeting)
- Multi-label classification (a call being both internal and sales) — mutually exclusive by design
