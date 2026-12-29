# Next tasks

Order and content come from `docs/reference/EXPANSION_SPEC.md` (section 7) and `docs/EXPANSION_ROADMAP.md`. The spec
wants the phases in this order, each one tested and playable before the next. State:
[current_progress.md](current_progress.md).

## Planned

| Priority | Phase | Content | Needs |
|---|---|---|---|
| 1 | 1 Journal and quests | journal page (key J), quest tracker, notices; finish and run `test_progress.gd`; try a copy of an old home | - |
| 2 | 2 Restoration | health of each island, planting, cleansing, visible change, help from creatures | 1 |
| 3 | 3 Research tree | page with search and filters; missing parts and recipes, as far as their systems exist | 1 |
| 4 | 4 Ruins | a ruin and a puzzle for each island, records, Skyheart fragments | 1 |
| 5 | 5 Resonance | bonuses between docked and restored islands | 2, 4 |
| 6 | 6 Sky | drift calendar, weather, island events, sky currents | 1 |
| 7 | 7 Companions | mastery, expeditions, outposts | 1, 3 |
| 8 | 8 Drifting wrecks | temporary places with rewards | 4, 6 |
| 9 | 9 Energy network | generators, storage, machines, page | 3 |
| 10 | 10 Guardians and Skyheart | guardians, finale, what comes after | 4, 5, 9 |
| 11 | Finish | all tests, speed, pictures, new package | all |

"Needs" is derived from the goals in `data/quests.json` and `data/research.json`; the documents only give the order.
**Needs verification** when a phase is planned.

For every phase: its acceptance criteria in the spec, a test, the old tests again, a benchmark compared with
`docs/PERFORMANCE_BASELINE.md`, before and after pictures, and the documents.

## Recommended next steps

1. Finish phase 1 and commit it when the user agrees. Until then all of it exists only in the working copy.
2. Bring `docs/SAVING.md` up to date with version 3.
3. Then phase 2.

## Small, any time (suggestions, not requested)

| Task | Priority |
|---|---|
| Correct the outdated texts in [known_issues.md](known_issues.md) | low |
| Give the crate a function, or remove it from the menu | low; ask the user |
| Try the package on another PC | medium; only the user can |

## Not planned

Spacecraft, multiplayer, talking characters (`docs/EXPANSION_ROADMAP.md`).
