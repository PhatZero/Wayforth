# WayForth 1.2 — Leveling Route Engine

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
Select Leveling Route (1-60) in the existing guide library. Choose zones using the setup page, select all, or restore skipped quests. Start Route activates the existing tracker. Verified accept/objective/turn-in state advances the current stop; grouped pickups remain together until finished. The player can skip a quest without abandoning it. Pause and Auto Advance are respected. Settings persist per character and the stop is recalculated from game state after reload. No preview-only or slash-command workflow remains. This is a rolling live route, not a simulated full 1–60 itinerary or verified XP/time optimizer. Authored starter stories, professions and dungeon guides remain available separately. No routine training/merchant errands.

## Release gate
Do not merge or publish until remaining route features, automated tests and owner in-game QA are complete.

## 1.2b1 QA candidate
Live route changes: active quests remain eligible outside selected zones, nearby pickups are preferred when feasible, same-NPC stops expose existing visit UI, missing objective phases use live quest-log instructions without fabricated pins, local XP/hour and next-level estimates are measured after one minute, exact observed NPC gossip can warn about an unavailable quest, and automatic side quest cleanup is suppressed while the adaptive guide is active. Remaining limitations: no precomputed end-to-end XP simulation, verified transport network, full dungeon catalog, or community synchronization. In-game QA is required. No public release.

## 1.2b2 QA fixes
Restores an ordered Next Guide Steps list below the live stop. Future phases are informational until live quest evidence makes them actionable. Temporarily hides the tracker and detached arrow whenever the world map opens, without changing the user's saved visibility preference; restores them on close. Automated tests cover both behaviors.

## 1.2b3 compact middle-panel redesign
Dedicated AdventureCenter replaces the old objective card and upcoming card list only for Leveling Route. Retains the WayForth header, tabs, summary, bottom controls and resize grip. Stacked rows show location, travel guidance, NPC actions, grouped pickups/turn-ins, live objective counts, nearby active objectives, upcoming actions and other log quests. XP bar reflects actual level XP, not total route completion. Existing authored and profession views remain unchanged. World-map suppression remains active. Future actions are not clickable navigation targets until eligible. Full 1–60 precomputation remains separate work.

## 1.2b4 local QA polish
Consistent Leveling Route naming; condensed action rows, gold current-action accent, muted upcoming actions, distinct off-route quests, reduced duplicate stat labels and redundant redraws, level-cap state, correct selected-action Skip, safe Previous within a hub, manual Next while auto-advance is off, and adjusted quest-item positioning. Header/tabs/footer and existing map-suppression regression remain. No public release.

## 1.2b5 — Shared quest-route interface
The compact center is now the default for all non-profession guides, including authored starter, zone, chapter and dungeon routes. Uses existing route indices, progress, travel checkpoints, prerequisite recovery, concurrent objectives and next-chapter actions. Existing guide completion progress remains in the top summary while the footer shows player XP. Profession crafting workspace is unchanged. No quest data or authored step ordering is modified.

## 1.2b6 — Visual polish
Replaces literal ASCII markers with native quest artwork and visual checkboxes, separates live objective counts into a right-aligned column, uses cleaner spacing and dividers, and collapses off-route quest details by default. Applies to all existing quest route types; preserves header, footer, guide progress and profession workspace. No public release.

## 1.2b7 — Zone selector redesign
Responsive graphical zone cards with native terrain-themed artwork, actual guide level bands, graphical selection indicators, selection summary and progress bar, and a footer anchored within the page. Card count responds to window dimensions; no changes to selected-zone persistence or route eligibility. No public release.
