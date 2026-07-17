# Call Brief: Keller GTM Weekly Product Sync — 2026-07-16

**Type:** internal
**Attendees:** Priya Shah (priya@kellergtm.com, Head of Product), Diego Ramirez (diego@kellergtm.com, Engineering Lead), Alex Chen (alex@kellergtm.com, Customer Success Lead)

### Decisions
1. Ship the list-enrichment revamp behind a feature flag to 10% of accounts instead of a full rollout, then revisit full rollout after a week of match-rate/error data — decided because Diego had only tested the new enrichment vendor against ~200 sample records and didn't yet trust its match-rate numbers at scale ("I don't think we should do a full rollout Monday... let's ship it behind a feature flag to like 10% of accounts first" — Priya Shah [00:25]).

### Action Items
- [ ] Configure the feature flag and enable the first 10% of accounts — Diego Ramirez — by Friday (this week)
- [ ] Push the enrichment vendor for production API access (currently sandbox-only) — Priya Shah — no deadline stated, described as "today"

### Open Questions
- Will the improved enrichment be bundled into existing pricing tiers, or sold as a separate add-on SKU? — raised by Alex Chen [01:20], urgent because two renewal conversations next week are expected to raise it directly; Priya confirmed no firm answer yet and flagged it to resolve before those renewals.

### Blockers
- The enrichment vendor has not yet granted production API access (sandbox access only), which blocks Diego from enabling real accounts and puts the Friday timeline at risk — raised by Diego Ramirez [01:42]. Priya is following up with the vendor rep to push on access.

### Content Ideas
1. "I don't fully trust their match-rate numbers yet — I've only tested against about 200 sample records." — Diego Ramirez, proof point: an honest, specific example of engineering caution before a vendor swap — useful as a story beat for content about not over-trusting vendor claims, though the vendor and product specifics are internal and shouldn't be published as-is (flagged: proprietary/pre-release detail).
2. "Ship it behind a feature flag to like 10% of accounts first, watch match-rate and error data for a week, then decide on full rollout." — Priya Shah, framework: a clean, repeatable staged-rollout pattern (flag → sample % → measure → decide) that generalizes well beyond this specific feature — usable as a standalone "how we ship risky changes" post.
3. "A few customers already asked me when enrichment accuracy would improve, so even a partial rollout gives me something to tell them." — Alex Chen, hook: shows a real customer pain point already surfacing in the wild, which is a strong opening line for content about closing the loop between customer feedback and shipped fixes — customer identities would need to stay anonymized.

**Angles worth developing:**
- A short "how we de-risk vendor swaps" post built around the staged-rollout framework (quote 2), using the honest engineering caveat (quote 1, kept anonymized/generalized rather than naming the vendor) as the reason a gradual rollout beat a full launch — positions the team's process rather than any proprietary detail.
- A customer-responsiveness angle using quote 3 as the hook: "customers were already asking before we shipped anything" — a short piece on treating a partial rollout as a way to close the loop on live customer feedback, without naming which customers asked.
