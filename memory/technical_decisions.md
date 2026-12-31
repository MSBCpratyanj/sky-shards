# Technical decisions

New entries: decision, reason, alternatives (only if known), source. "Not documented" = nobody wrote it down.

## In force

| Decision | Why | Alternatives | Source |
|---|---|---|---|
| Forward+ is the main renderer, OpenGL the automatic fallback | Vulkan runs on the UHD 770; the GT 730 is not offered as a Vulkan device | Compatibility only (before) | `docs/VISUAL_OVERHAUL.md` 1 |
| Default preset by hardware: OpenGL low, integrated medium, dedicated high | keeps weak PCs playable | - | `gfx.gd` `_detect_preset()` |
| In larger windows integrated graphics draw 3D at about 720p | speed, while the HUD stays sharp | the player can set a scale | `gfx.gd` `_apply_scale()` |
| No SDFGI on Intel, stronger SSIL instead | it turned surfaces white, also in an empty scene | - | `docs/VISUAL_OVERHAUL.md` 5 |
| No texture atlases | surfaces tile, and shared materials already batch | atlases | same |
| Islands in chunks of 32 m with four levels of detail; drifting ones as one simple mesh until somebody comes near | 320 to 400 m of ground each on a UHD 770 | building it in the game (too slow) | `docs/WORLD.md` |
| Saves are JSON, not Godot resources | loading a resource that anyone can edit could run code | Resource files | `save_game.gd` |
| Write under another name, check, keep a backup, put unreadable files aside | a crash or power cut cannot destroy a home | - | `save_game.gd` |
| Creature animation is calculated (IK), no clips | all poses blend and fit each body; simpler than handmade ones | recorded clips | `rig.gd`, `docs/CREATURES.md` |
| Creature models are described in Python and built by Blender | not documented | - | `tools/creatures/README.md` |
| Bodies are one skin of clay (`sculpt.py`) in the colours of the field guide | the user wants the creatures to look like the drawings: thick, alive, with real moss, fur and shell | plates and tubes put together (before; looked lifeless) | user; `tools/creatures/README.md` |
| The bake makes creams, purples and teals warmer (`k.warm`, `k.green`) | the light of the game is cool: cream looked grey, plum violet, green blue | changing the light, which would change the whole game | `kit.py` `warmed()` |
| Creature data (`record.gd`) without nodes | not documented; it is what the save contains | - | `record.gd` |
| One save folder per test, controls forced by a flag | tests never touch the player's save or mouse | - | `tests/support/creature_test.gd` |
| Tests with a window run on a hidden Windows desktop | the user works on the same PC and must not be disturbed | virtual desktops still take the focus | `tools/run_hidden.ps1`; user |
| The package is a copy of the Godot program plus a `.pck` | the user declined downloading export templates | templates make a smaller file | `tools/make_game.py`; user |
| Medium has no SSAO; far trees are one group per kind | the large islands must stay above 60 fps on the UHD 770 | fewer trees, less grass | `docs/PERFORMANCE_BASELINE.md` |
| Water is opaque from above and has a view of its own from below | cheap from above; the picture over the screen costs only while one dives | see-through lakes, which would show the ground of all lakes at all times | `player.gd`, `underwater.gd` |
| C stops building without an action of its own | it is "fly down" in the air, and nobody builds while flying | a new key | `building.gd` `_read_keys()` |
| Levels of the player will use knowledge points | decided by the user | separate points | user |
| Hunger never kills and is slow | the game is calm by day; meals should be worth it and not a duty | hunger that kills | `survival.gd` |
| Only the player holds to gather; creatures, machines and tests take at once | jobs and saves stay as they were | one way for all | `gathering.gd` |
| Which tree bears fruit follows from its name in the saves | no random call of an island changes, homes stay | new trees | `gathering.gd` |
| The Sunskipper is a weapon of its own, not the look of the crossbow | both were ordered for the id `crossbow`; so both approved models are in the game, and old crossbows stay crossbows | one replaces the other | `data/weapons.json` |
| Weapon files are put together in the game when first needed | the files stay as approved, and a weapon is one draw call | merging them in Blender | `weapon_shapes.gd` |
| Guardians cannot be hit | they are puzzles | - | `weapons.gd` |
| Large features are made in several git worktrees and merged one at a time by one session | the user wants speed without chaos; shared files are only changed by that session | all in one folder | user |
| The player frees themself when wedged between two solids | such corners cannot all be found by hand | - | `player.gd` `_get_free()` |
| The packed game is in git, in pieces, in `play/` | the user wants to fetch it at home from the branch; `gh` is not installed | release page, LFS, USB | user |

No autoloads or `class_name`, all nodes in code: used throughout, reason not documented.

| Lava is not a water | swimming, fishing and creatures need no exceptions | `"lava": true` on a water | `land_lava.gd` |
| Q in the saddle is the boost | it is the key "empty hands", which nobody needs there; no new key | a key of its own | `boosts.gd` |
| Eggs count as friends (40 at most) | an egg can always hatch | a limit of their own | `nests.gd` |
| Crystal needs crystals, no technology | the price is enough | a technology | `data/parts.json` |

## Changes of direction

| Change | Reason |
|---|---|
| Blocks -> 17 snapping parts | wish of the user: infrastructure instead of blocks. The block contracts in `docs/VISUAL_OVERHAUL.md` 4 are history |
| 4 first creatures (Puffling, Rockback, Griffin, Gloomfang) -> 24 species | specification of the user. Save version 2 turns old friends into their successors |
| Flat-shaded, plain-coloured look -> smooth PBR surfaces | specification of the user |

## Decided for the expansion

Written in `docs/TECHNICAL_ARCHITECTURE.md` and `scripts/progress/progress.gd`:

- Systems report **facts** to `progress.gd` and ask it for `bonus("key")`; they do not know each other. Quests compare
  facts, so goals can be met in any order and in old saves. Nothing is checked per frame.
- Rewards are handed out once (`claim()`).
- Save version 3; what an older home contains counts as done (`recognise()`).
- The ground in the old middle of each island never changes, because homes stand on it. Around it the islands were made
  large on request of the user (`docs/WORLD.md`); save version 4 moves docked islands with everything on them.
- Levels of the player give the knowledge points that exist already, no second kind of points (decided by the user).
- Every price is checked and paid by `building.missing()` and `pay()`, so crates work everywhere. Research, machines and quests use the inventory
  only, so that nothing is taken from a crate unasked.
- Rebuilding in stone has no way back: one sweep could undo a house.
- The rewards of guardians and ruins are called charms, because "relic" is already a kind of record in the story.
- No new per-instance shader values: OpenGL allows about 256.
- Lights only in the Vulkan renderer and at night. Pools instead of new nodes in play.

From notes of the session that builds it, not in the documents yet. **Needs verification in the code before use:**

- Ruins stand on level ground in the far part of the large islands (before: on a piece of land of their own).
- Things of the story are not kept in the inventory, because a fall costs 20% of it.
- One journal page (key J) with tabs, instead of one page for each system.

## Dungeons and bosses

- **Rooms far above the isle, not below it:** no shadow, terrain or water of the isle is in the way, and the world can be hidden, which makes dungeons cheap.
- **Trophies have a build group of their own:** more cards in "Decoration" pushed the build page out of its frame.
- **22 % more health per tier:** with 35 % the fights became too long.
- **A double of a boss can always be told by its light.** Only the last blow of the crusher roots, because more could not be avoided.
- **`--limit` is game time in tests, `run.py` limits real time.**
- **The prism lamp has shadows on with `shadow_caster_mask = 0`:** Godot shows a `light_projector` only on lights with shadows.

## Folders

Read before deciding: [project organization](https://docs.godotengine.org/en/stable/tutorials/best_practices/project_organization.html) and
the GDScript style guide of Godot. Godot demands no structure; it recommends folders by feature, `snake_case`, and assets close to what uses them.

- **Folders by feature inside `scripts/` and `shaders/`, with the same names in both.** 107 scripts lay loose, and each system was split between a file outside and a folder.
- **`scripts`, `shaders`, `data` and `assets` stay apart at the top.** The game has one scene; models, sounds and islands are written by `tools/`, and
  many assets serve several features. Folders with everything of a feature in them pay off with many scenes.
- **One folder for each creature in `assets/creatures`**, as in the example of the documentation: up to eight files each.
- **File names did not change**, so old notes and commits can still be followed by the name.
- **`FOLDERS` in `main.gd` instead of a search:** it is an index one can read, and a wrong name shows at the start.
