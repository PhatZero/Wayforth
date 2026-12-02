# WayForth 1.2 — Intelligent Adventure Engine

## Scope and design
Forever 1.60.1 only. Independently authored routing using existing WayForth data and APIs. Existing step reader, professions, legacy planner, saved guide IDs, and secure quest-item handling are unchanged. No external addon code or data imported by this change.

## Development gates
- [x] First slice: normalized quest/phase index, duplicate handling, character-aware guide filtering, live playable adaptive guide, explicit zone selection, capacity and prerequisite gates.
- [ ] Audit database completeness, provenance, alternative chains, reputation, elite/group restrictions, verified XP and phase coordinates.
- [ ] Full 1–60 simulated route, stable persisted itinerary, hub grouping and chapter integration.
- [ ] Measured travel graph (boats, flights, hearthstone, portals); XP/time scoring and constrained second-pass optimization.
- [ ] Live availability and explicit replanning/recovery; never silently abandon a quest.
- [ ] Local-only player pace measurement and XP estimates with confidence indicators.
- [ ] Optional dungeon integration with prerequisites and group constraints.
- [ ] Opt-in community corrections with validation, privacy and provenance; no automatic untrusted overwrite.
- [ ] Illustrated zone picker, route preview UI, step reader integration.
- [ ] Regression tests and real Forever QA before publishing.

## Live adaptive guide
Select Intelligent Adventure (1-60) in the existing guide library or run /wfadventure. Use /wfadventure Westfall, Redridge Mountains for selected zones, /wfadventure all for all main zones, or /wfadventure reset to restore skipped candidates. The existing tracker displays the current stop and navigation uses existing phase-specific locations. Verified accept/objective/turn-in state advances the current stop; grouped pickups remain together until finished. The player can skip a quest without abandoning it. Pause and Auto Advance are respected. Settings persist per character and the stop is recalculated from game state after reload. No preview-only command remains. This is a rolling live route, not a simulated full 1–60 itinerary or verified XP/time optimizer. Authored starter stories, professions and dungeon guides remain available separately. No routine training/merchant errands.

## Release gate
Do not merge or publish until remaining route features, automated tests and owner in-game QA are complete.
