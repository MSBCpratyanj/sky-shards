# Current progress

Snapshot: 31 December 2026, night, branch `creature-updates`. Trust `git log` and the code more than this file.

## Now

31 December 2026, latest: **all 24 creatures and the six bosses have new models** that follow the drawings of the field guide (thick bodies of one
skin, real moss, fur, feathers, stone). The first six (Mossback to Honeydrift) got a second round, and on 31 December 2026 a third
(soft moss, knee of the Coralstrider, honey like glass, see-through wings; speed not measured again),
closer still to the drawings. In the game, all tests of creatures and bosses pass. Committed on `creature-updates` and merged into `main`. The packed game in `play/`
(545 MB, most of it textures of the creatures) was made from `67ce8f1`; it unpacks with `PLAY.bat`, starts with Vulkan (UHD 770) and saves. Later small changes to Mossback, Petalfin and Coralstrider (colours, moss, gills, one horn, tail, stance at rest) are only in the source. Not tried again: OpenGL. Pictures: `docs/showcase/README.md`, "The field guide". The user has not judged the last 18 and the bosses yet.

31 December 2026, later: **all files were sorted into folders by feature** (scripts, shaders, creatures, tests, tools). Nothing in the game
changed. The map is "Where things are" in [CLAUDE.md](../CLAUDE.md), the reasons are in [technical_decisions.md](technical_decisions.md).
Old names in commits before this one: `scripts/x.gd` is now `scripts/<feature>/x.gd`.

31 December 2026: **the outer sky (nine isles), dungeons, six bosses, round 4 and uses for the materials of the isles are done** and on `main`.
They were played by a bot and read through by two reviews; what these found is fixed, see "Found by playing and reading" in
[completed_work.md](completed_work.md). The packed game before it (395 MB, from `21db097`) was tested with Vulkan (UHD 770) and OpenGL (GT 730): all isles of a home, a dungeon,
a boss, saving, and `PLAY.bat` over an older unpacked version. The user has not played them yet: expect remarks on difficulty, prices and looks.

The five findings of the [playtest of c281223](../docs/qa/c281223/README.md) are fixed.

30 December 2026, night: **new weapon models, diving and round 3 of issue 1 are done** and put together: sound and music, several homes,
game modes, photo mode, new menus. The user approved the look; it is merged into `main`. Nobody has listened to the sounds yet.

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
- The save version is 4. `scripts/saves/save_moves.gd` moves docked islands of older homes.
- Two helpers were used for `scripts/machines/` and `scripts/ancient/`; their documents are `docs/BUILDING.md` and `docs/ANCIENT.md`.

## Dependencies and blockers

None known.
