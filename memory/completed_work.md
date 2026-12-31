# Completed work

Only what is finished and tested. Work in progress: [current_progress.md](current_progress.md). How things
work is in the linked documents.

## State at commit `a74db95` (29 December 2026)

| Area | Done | Document |
|---|---|---|
| Look | terrain, sky, day and night, 11 surface texture sets, effects, 4 presets, settings menu | `docs/VISUAL_OVERHAUL.md` |
| Player | movement, camera, animated body, health, falling, strike | - |
| Building | 17 parts in wood and stone (5 of them in one style), support rules, doors, lights, build menu | `docs/BUILDING.md` |
| Gathering | wood, stone, crystal, berries, fiber; everything grows back | `docs/ISLANDS.md` |
| Islands | 5 islands that can be pulled home and docked, with their own creatures; a cave on Hollow | `docs/ISLANDS.md` |
| Creatures | 24 species with models and saddles, 15 ways of taming (`tame.way`), growth, breeding, rare variants, skills, equipment, tasks, fights, night visitors | `docs/CREATURES.md` |
| Riding | walking, flying, gliding, climbing, burrowing; three moves for each mount | `docs/CREATURES.md` |
| Crafting | workbench, 6 recipes, saddles in 3 tiers, rider level | `docs/CREATURES.md` |
| Saving | automatic, backup, repair of damaged files, version 1 -> 2 | `docs/SAVING.md` |
| Interface | HUD, build, craft and creature pages, pause menu, keys that can be changed | - |
| Package | `tools/make_game.py` | [project_overview.md](project_overview.md) |

## The Shattered Sky and the large islands (29 December 2026)

| Area | Done | Document |
|---|---|---|
| Journal, quests, research, records | page J, tracker, 58 quests, 36 technologies | `docs/STORY_AND_PROGRESSION.md` |
| Healing the islands | sites, visible change, help by friends | `docs/ISLANDS.md` |
| Ruins, resonance, spire | five puzzles, relics, five pairs, five repair stages | `docs/ISLANDS.md`, `docs/STORY_AND_PROGRESSION.md` |
| Guardians | five and the Skyheart | same |
| Sky | calendar, weather, events, currents with rings, glider | `docs/TECHNICAL_ARCHITECTURE.md` |
| Companions | mastery, expeditions, outposts | `docs/CREATURES.md` |
| Wrecks | five kinds that drift by | `docs/TECHNICAL_ARCHITECTURE.md` |
| Energy | generators, batteries, conduits, machines | `docs/BUILDING.md` |
| Large islands | six islands of 320 to 400 m, caves in the Hollow, docking at five headlands | `docs/WORLD.md` |
| Wooden and stone parts | new models, same grid, prices and collision | `docs/BUILDING.md` |
| Ancient architecture | five ruins, the spire and the anchor tower from one kit of stone modules | `docs/ANCIENT.md` |
| Energy devices | new models with states and cables | `docs/BUILDING.md` |
| Saving | versions 3 and 4, islands move with everything on them | `docs/SAVING.md` |

## Bugs of issue 1 (30 December 2026)

| Bug | Done | Where |
|---|---|---|
| Trees looked different far away | all four versions of a tree come from the same random numbers and colours; High and Ultra change them later and melt one into the other | `world_props.gd`, `land_field.gd`, `gfx.gd` `reach()`, `shaders/world/seen_range.gdshaderinc` |
| High and Ultra | presets are read from the game and not from an old settings file; Ultra without SDFGI (a switch in the menu) | `gfx.gd` |
| Thin waterfalls, hanging lake edges | streams and falls are bodies whose water speeds up as it drops, with foam and mist; lakes end at their shore; six footbridges at the outlets | `tools/world/land.py` `_stream()`, `docs/WORLD.md` |
| No swimming | swimming on foot and in the saddle, friends swim too, wild ones stay out of deep water | `player.gd`, `riding.gd`, `creature.gd` `ground()`; test `test_water.gd` |
| No fall damage | from 17 m/s (6.5 m); not in the saddle, under the glider or into water | `player.gd` `_fall_harm()` |
| One click took a part down | 3 s of holding, with a ring at the crosshair | `building.gd` `_loosen()` |
| No key to stop building | C (the key for flying down) and Q, with a hint above the hotbar | `building.gd`, `hud.gd` |

## Wishes of issue 1, first part (30 December 2026)

| Wish | Done | Where |
|---|---|---|
| Stamina (FEAT-01) | 100; running takes 8 per second, swimming fast 9; comes back after 0.7 s; whoever has none left walks until 25. Bar beside health | `player.gd` `_hurries()` |
| Inventory (FEAT-08) | page on I or Tab with groups, text, eating and the hotbar; saddles are shown too. Counters appear for 5 s after a change and while the part in the hands needs them | `hud_inventory.gd`, `hud.gd` `_refresh_counters()` |
| Hotbar for food and tools (GENRE-06) | right button eats; seen in the hand | `building.gd` `assign()`, `consume()` |
| Size of the display, hiding (FEAT-09) | Graphics > Interface: 70 to 140 %, counters, "Show less" | `hud.gd` `_fit()`, `_show_less()` |

## Wishes of issue 1, round 1 (30 December 2026)

Everything is explained in `docs/SURVIVAL.md`.

| Wish | Done |
|---|---|
| Harvest tool | three harvesters, holding to gather, stronger things need better ones |
| Fruit trees | four fruits with different uses, picked without felling |
| Weapons | Crystal Blade, Dawn Blade, spear, crossbow with bolts; a blow takes stamina and pauses its recovery |
| Weapon models | the approved models of blade, Dawn Blade, spear, crossbow and Sunskipper (its own weapon, same values as the crossbow), with grips, poses, effects, icons and values in the inventory; `docs/WEAPONS.md` |
| Death of creatures, loot | a fall, turning into light, things on the ground with random amounts and rare finds |
| Hunger and cooking | third bar, seven dishes with effects, campfire |
| Bed, death bag | place to wake up, sleeping through the night; what is lost can be fetched |
| Map | page on M, mist, pins, following, compass |

## Details worth knowing

- The interface has no scenes or image files of its own: icons are SVG texts in `hud_style.gd`, pictures of parts are
  taken at start by `hud_part_icons.gd`. Only the creature portraits are files.
- A species without a model does not appear in the world. `test_home_life.gd` expects exactly 24.
- Friends that are beaten come back after 45 seconds; they are never lost.
- A docked island cannot be moved again.

## Wishes of issue 1, round 2 (30 December 2026)

| Wish | Done | Document |
|---|---|---|
| Levels | 30, from almost everything one does; each gives knowledge points for the research page | `docs/STORY_AND_PROGRESSION.md` |
| Creature menu and card | the living creature in 3D, five tabs, one key at most beside K on the card; farmers tend garden beds; three fast swimmers | `docs/CREATURES.md` |
| Building | crates with 500 places, paying from crates within 20 m, wood to stone in place, view from above | `docs/BUILDING.md` |
| Sky | two better gliders, two grappling hooks, rain waters beds, wind carries, lightning leaves crystals, 11 charms | `docs/SKY_GEAR.md` |

## Wishes of issue 1, round 3 (30 December 2026)

| Wish | Done | Document |
|---|---|---|
| Sound and music (GENRE) | 285 files made by a Python tool, 24 species with a voice, ambience by place and weather, five pieces of music, Audio page | `docs/SOUND.md` |
| Several homes (GENRE-07) | up to 12, with picture, name, mode, copy, delete into a folder; the first is still `home.json` | `docs/HOMES_AND_MODES.md` |
| Game modes (SUGG-10) | Cozy, Standard, Hard as numbers in `data/modes.json` | `docs/HOMES_AND_MODES.md` |
| Photo mode (SUGG-12) | F9: free camera, hour, weather, poses, frames; pictures go to `Pictures\Sky Shards` | `docs/PHOTO_MODE.md` |
| New menus | every page after `docs/showcase/menu_concept.png` | `docs/MENUS.md` |
| Under water | diving with C, haze, light, surface from below, weed, fish, bubbles, dull sound | `docs/WORLD.md` |

The hints "F1 Controls" and "I Inventory" in the lower left corner are gone (wish of the user); both are in the list of controls.

## The rest of issue 1, round 4 (30 December 2026)

| Wish | Done | Document |
|---|---|---|
| Friends work at home (SUGG-04) | haul loot, harvests and goods into crates, drive machines, go from plant to plant, guard by night; the card says what they do | `docs/CREATURES.md` |
| Eggs, glowing young (SUGG-05) | a pair lays an egg in a nest; warmth of a fire, lamp or parent speeds it up; rare ones shine at night | same |
| Boosts (SUGG-06) | Q in the saddle, all 24 species; five species dive with the rider | same |
| Crystal as building material (SUGG-08) | 13 parts, rebuilding in place, keeps night creatures away and heals | `docs/BUILDING.md` |
| Supply pods (SUGG-11) | four kinds with a tall beam, on map and compass, sometimes guarded | `docs/SUPPLY.md` |
| Renderer is remembered (GENRE-07) | `user://renderer.cfg`, written only after 8 s of really running with it | `docs/VISUAL_OVERHAUL.md` |
| Tips | 56 short hints at the right moment, a page in the journal, a picture while a home is made | `docs/TIPS.md` |

## The outer sky (30 December 2026)

| Area | Done | Document |
|---|---|---|
| Isles | nine kinds; each home has its own mix and places, that follow from its number | `docs/OUTER_SKY.md`, `docs/ISLES_*.md` |
| Gates, journey, map, journal | ancient gates, the Sky Gate one builds, travel from the map | `docs/OUTER_ADVENTURE.md` |
| Climate, finds, story | nine climates, four with a rule and cures; chests, camps, shrines, lookouts; chapter 8 | same |
| Lava, ice, sand | lava is no water: it burns and throws one ashore | `docs/ISLES_SAND_ICE_FIRE.md` |

- **Uses of the nine isle materials**: four charms against climates, three dishes, six building parts. `docs/ISLE_GOODS.md`, `test_isle_goods`.

## Test results

30 December 2026, weapon models, diving and round 3 together, all with 0 failed: 2728 checks in 80 groups without a window, and in a hidden window
save 26, build 29, game 7, anchor 19, settings 3. A save from before the new weapons loads with weapon, bolts and slot. Looked at with Vulkan and OpenGL,
weapons and water also on low, high and ultra. Speed: `docs/PERFORMANCE_BASELINE.md`.
**Needs verification:** how it sounds (nobody has listened yet), how Cozy and Hard feel in hours of play, dragging with a real mouse in the new menus,
photos in the real `Pictures` folder, the RTX 4060 of the user.

30 December 2026, round 2 with all four parts together, all with 0 failed: 2184 checks in 73 groups without a window (every test of the list in
[coding_standards.md](coding_standards.md)), and in a hidden window save 26, build 29, game 7, anchor 19, settings 3. Looked at with Vulkan and OpenGL.
**Needs verification:** hours of play: how the hook feels, how fast levels come.

30 December 2026, round 1 with all four parts together, all with 0 failed: gathering 75, weapons 146 in three parts, survival 129 in two,
map 67, inventory 52, grid 20, seams 10, stuck 3, water 20, old home 42, story 12, progress 41, ruins 71, restoration 31, energy 81,
companions 115, home life 56, guardians 107 in eight parts, sky 119 in six, wrecks 351 in nine, islands (all six), taming 24 of 24,
riding 178, save 26, build 29, game 7, anchor 19, settings. Looked at with Vulkan and OpenGL.
**Needs verification:** hours of play (balance), and all of this on the RTX 4060 of the user.

30 December 2026: all tests of the list below again with 0 failed (build has 30 checks now), and the new `test_water` with 20. After the inventory: `test_inventory` 52, riding, taming, build, save, game, settings and most
others again with 0 failed. Looked at
with Vulkan on low to ultra and with OpenGL. **Needs verification:** High and Ultra on the RTX 4060 of the user.

29 December 2026, after the last change, all with 0 failed: `check_scripts`, grid 20, seams 10, build 25, anchor 19, stuck 3, game 7,
settings, save 26, old home 42, story 12, progress 41, ruins 71, restoration 31, energy 81, companions 115, guardians 107 in eight
parts, sky 111, wrecks 351, islands (all six), home life 56, taming 24 of 24, riding 178.

The packed game was started with an empty profile: it runs on Vulkan and has all six islands.

`test_riding.gd` can miss by chance: E is pressed while the creature takes a step or hops. Skyrill missed once, then passed ten times.

## Fixed problems

The git history has three commits (`init`, `remaining`, `Add missing creature assets...`) and does not list single
fixes. Add important ones here from now on.

- A walker stopped at the upright edge of the entrance slab of the ruins in the Grove and the Quarry: the slab has sloping sides now
  (`ruin_builder.gd`, `way_in()`).
- The player could be caught between two solids at the spire: `player.gd`, `_get_free()`; test `test_stuck.gd`.

## Dungeons and bosses (30 December 2026)

- **Dungeons** below all nine isles: 3 to 5 of six kinds of rooms (light, weights, water, leaps, song, guards), hidden chambers, great door, court,
  treasure. Combined differently on each isle and after each clear; back after three days, harder. `docs/DUNGEONS.md`, `test_dungeons`.
- **Six bosses**, three phases each: Sandmaw (dunes, bones), Rimehorn (frost), Cinderjaw (ember), the Mycel Matron (mushroom, jungle), Tidecrown
  (coral), Facet (salt, blossom). Health bar, warnings on the floor, weak points; trophies with small bonuses, four charms, two lasting edges.
  `docs/BOSSES.md`, `docs/BOSSES_OF_CAP_REEF_LIGHT.md`, `test_bosses`.
- Joined: the court gets bright and its pillar of light goes while a boss fights (`rooms/court.gd` `fight_light`), news of the sky waits outside
  (`sky.out_of_sight()`), all weapons are drawn once out of sight at the start (`weapons.gd` `_prewarm`).

## Found by playing and reading, and fixed (30 December 2026)

Two reviews of the new systems and 31 runs of `play_bot.gd` (all isles, their dungeons, on mounts, at home; no script errors). Each has a test now
(`test_mishaps.gd`, `test_outer.gd` parts `caves`, `egg`, `finds`):

- A dungeon that was cleared was often not noted for its isle, as its halls reach beyond the rim. "Every isle" could be reached by one isle.
- A friend beaten before one entered a dungeon, and a guard tamed inside, stayed invisible afterwards. One told to stay inside walked away.
- Leaving the game while the boss turned into light lost the victory; leaving it in the treasure chamber did not finish the dungeon.
- Facet's images stayed for ever if its phase changed while they stood there.
- Chests and shrines of Emberfell could stand in the lava. A bag could lie in it.
- The cave of Frostcrown was not dark for the rest of the game. An egg left on an isle moved home after loading.
- A picture taken during the fade left the player unable to act. The whistle called mounts into the halls that are too large.
- Every home lacked one of the nine materials for good: it lies in the great chests now.
- Ten tips and a guide tell of the outer sky, dungeons and rulers.
- A cliff rock reached into the free ground at the landing of Sporewood (`tools/world/mushroom.py`; the test found it only at some turns of the isle).

31 December 2026: all headless groups (`tools/test_all.py`, 165 groups, 4,641 checks) with that one fault, which is fixed and was tested 15 times;
`test_old_home.gd` was run again on its own (42 checks). All six bosses were beaten by the scripted player in Cozy and in Hard. 31 bots with new
seeds: no script errors, no fault; where one stood still, there was always a way on (`play_bot.gd` tries all directions now).

## Folders by feature (31 December 2026)

527 files moved (scripts, shaders, creature models, tests, tools), every path changed with them; no model, picture or sound changed. All headless groups
ran afterwards: 166 groups, 4,683 checks. Two had a fault, neither from the move: a fight with Rimehorn took 321 s instead of at most 320 (172 to 285 s
in four more runs, old and new folders alike), and a light copy of Facet that was gone could still shoot (fixed in `facet.gd`). The tests with a window (save 26, build 29, game 7,
anchor 19, settings 3) and a trial package (Vulkan and OpenGL) passed. `play/` was not made again: the game is the same.

## Creatures and bosses made again (31 December 2026)

| Done | Tested with | Document |
|---|---|---|
| New models, saddles and textures of all 24 species, after the drawings of the field guide | `test_taming`, `test_riding` (all 24), `test_friend_page`, `test_home_life` parts 1 to 3; pictures of each | `docs/CREATURES.md`, `tools/creatures/README.md` |
| New models of the six bosses and their trophies | `test_bosses` (all six fights); pictures of phases and weak points | `docs/BOSSES.md` |
| Clay and paint library `sculpt.py`; colours corrected for the light of the game; skin that was unfolded onto itself gets its own place (`apart()` in `kit.py`) | all models built with it | `tools/creatures/README.md` |
| Wyrmcoil hangs in an S at rest; Lanternmoth folds its wings as drawn; what is in the way of a rider is hidden | same tests | `rig.gd` |
| New portraits; Hollowjaw's is cut at the ground | looked at | `tests/pictures/make_portraits.gd` |
