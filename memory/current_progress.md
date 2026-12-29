# Current progress

**The tracker for each phase is `docs/IMPLEMENTATION_PROGRESS.md`.** This file adds what a new session has to know
around it. Snapshot: 29 December 2026, about 18:15, branch `creature-updates`, last commit `a74db95`.
The work was going on at that moment: trust `git status` and the code more than this list.

## Now: the expansion "The Shattered Sky"

Requirements: `docs/reference/EXPANSION_SPEC.md` (phases 0 to 10; read the section of a phase before starting it).
Built by another Claude session ("Open world game research"), directly in this folder and **not committed**. Ask the
user whether it is still active before changing the files below.

| Phase | Seen in the working copy |
|---|---|
| 0 Audit, baseline, documents | done |
| 1 Journal and quests | in work, see below |
| 3 Research | data in `data/research.json`; purchase logic in `progress.gd`; no page yet |
| 4 Ruins | only texts in `data/records.json` |
| 2, 5 to 10 | not started |

### Phase 1, what is there

| File | State |
|---|---|
| `scripts/progress.gd` | new: facts, quests, knowledge, technologies, records, bonuses |
| `scripts/discovery.gd` | new: sighting and visiting islands, marker stones to survey them |
| `scripts/spire.gd` | new: the monument at home, its repair |
| `main.gd` | creates the three and turns signals into facts (`_connect_progress()`) |
| `save_game.gd` | version 3, list `SYSTEMS`, migration from 2 with `recognise()` |
| `building.gd` | locked parts and recipes, bonuses, `make_usable()` for things that can be used, new signals |
| `creatures.gd`, `player.gd`, `world.gd`, `world_sky_island.gd`, `keys.gd`, `hud.gd` | small hooks; key J for the journal |
| `tests/test_progress.gd` | new; not run by the session that wrote this file |

### Incomplete

- No journal page and no quest tracker (`hud_journal.gd` did not exist).
- `research.json` names 14 parts and 3 recipes that do not exist in `parts.json` and `recipes.json` yet:
  arch, planter, pillar, vault, storm_rod, garden_bed, generator, relay, energy_lamp, battery, sun_leaf, crusher,
  harvester, purifier; ration, tonic, seedling. (`building.gd` can already eat rations and tonics.)
- Most goals of chapters 1 to 7 need facts that nothing reports yet (`puzzle ...`, `cleansed ...`, `fragment ...`,
  `resonance any`, `wrecks`...), so the story cannot be finished.
- Speed after the expansion: not measured (`docs/PERFORMANCE_BASELINE.md`).

## Everything else

The game up to `a74db95` is complete and playable, see [completed_work.md](completed_work.md). The package in `build/` was
made on 29 December 2026, 17:45, before the expansion.

## Dependencies and blockers

- No external blockers are known.
- Two sessions in one folder can overwrite each other. Commit or finish the running work before starting other work
  on the same files.
