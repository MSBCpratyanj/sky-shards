# Current progress

Snapshot: 29 December 2026, evening, branch `creature-updates`. Trust `git log` and the code more than this file.

## Now

The five findings of the [playtest of c281223](../docs/qa/c281223/README.md) are fixed.

30 December 2026, night: **new weapon models, diving and round 3 of issue 1 are done** and put together: sound and music, several homes,
game modes, photo mode, new menus. The user approved the look; it is merged into `main`. Nobody has listened to the sounds yet.
The packed game in `play/` is older (commit `ba902a3`) and has none of rounds 1 to 3. When it is made again, change the note in `README.md`.

30 December 2026, evening: **round 2 of issue 1 is done**: levels, page and card of creatures, crates, rebuilding in stone, view from above,
better gliders, grappling hook, weather that matters, charms. See [completed_work.md](completed_work.md).

30 December 2026: the seven bugs of issue 1 are fixed (trees, High/Ultra, waterfalls, lake edges, swimming, fall damage, holding to
take down, C). Stamina, the inventory, food and tools in the hotbar, the size of the display and round 1 (gathering, weapons, survival, map;
`docs/SURVIVAL.md`) are done too. Next: [next_tasks.md](next_tasks.md).

The expansion "The Shattered Sky" and the overhaul "World scale, terrain and structures" are complete and tested; nothing is half
done. Tracker with tests and limits: `docs/IMPLEMENTATION_PROGRESS.md`. Speed: `docs/PERFORMANCE_BASELINE.md`.
Pictures: `docs/showcase/README.md`.

The packed game is in `play/` (pieces that `PLAY.bat` joins), made with `tools/make_game.py` and `tools/share_game.py`.

## Good to know before changing something

- The large islands are files made by `tools/world/*.py`. Change the design and build it again, see `docs/WORLD.md`.
- Drifting islands are simple until the player is within 210 m of their shore. Tests call `island.dock(true)` or
  `island.land.finish()` to have them complete.
- The save version is 4. `scripts/save_moves.gd` moves docked islands of older homes.
- Two helpers were used for `scripts/machines/` and `scripts/ancient/`; their documents are `docs/BUILDING.md` and `docs/ANCIENT.md`.

## Dependencies and blockers

None known.
