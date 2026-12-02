# WayForth 1.2 — Intelligent Adventure Engine

## Scope and design
Forever 1.60.1 only. Independently authored routing using existing WayForth data and APIs. Existing step reader, professions, legacy planner, saved guide IDs, and secure quest-item handling are unchanged. No external addon code or data imported by this change.

## Development gates
- [x] First slice: read-only normalized quest/phase index, duplicate handling, character-aware guide filtering, current actionable frontier, explicit zone selection, capacity and prerequisite gates.
- [ ] Audit database completeness, provenance, alternative chains, reputation, elite/group restrictions, verified XP and phase coordinates.
- [ ] Full 1–60 simulated route, stable persisted itinerary, hub grouping and chapter integration.
- [ ] Measured travel graph (boats, flights, hearthstone, portals); XP/time scoring and constrained second-pass optimization.
- [ ] Live availability and explicit replanning/recovery; never silently abandon a quest.
- [ ] Local-only player pace measurement and XP estimates with confidence indicators.
- [ ] Optional dungeon integration with prerequisites and group constraints.
- [ ] Opt-in community corrections with validation, privacy and provenance; no automatic untrusted overwrite.
- [ ] Illustrated zone picker, route preview UI, step reader integration.
- [ ] Regression tests and real Forever QA before publishing.

## Experimental preview
Run /wfplan for all eligible main zone guides, or /wfplan Westfall, Redridge Mountains to limit zones. Prints up to eight current candidate stops, with observed straight-line distances where the existing navigator can resolve them. Turn-ins precede active objectives and then eligible pickup candidates. Pickups remain unconfirmed until the NPC offers them. Unknown capacity suppresses new pickups; unknown coordinates stay unknown. Does not change guide, saved cursor, completion state, or map pins. Not a 1–60 plan or an XP/hour prediction. Starter stories, specialized optional guides, and dungeon guides remain in existing reader. No trainer or merchant errands in this rebuild.

## Release gate
Development branch/draft pull request only. The production manifest is stamped by the release workflow; do not trigger a release until in-game QA is approved.
