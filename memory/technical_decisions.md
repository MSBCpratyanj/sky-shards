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
| No occlusion culling or chunk loading | one small open island has little to hide | - (the expansion spec asks for streaming) | same |
| Saves are JSON, not Godot resources | loading a resource that anyone can edit could run code | Resource files | `save_game.gd` |
| Write under another name, check, keep a backup, put unreadable files aside | a crash or power cut cannot destroy a home | - | `save_game.gd` |
| Creature animation is calculated (IK), no clips | all poses blend and fit each body; simpler than handmade ones | recorded clips | `rig.gd`, `docs/CREATURES.md` |
| Creature models are described in Python and built by Blender | not documented | - | `tools/creatures/README.md` |
| Creature data (`record.gd`) without nodes | not documented; it is what the save contains | - | `record.gd` |
| One save folder per test, controls forced by a flag | tests never touch the player's save or mouse | - | `tests/creature_test.gd` |
| Tests with a window run on a hidden Windows desktop | the user works on the same PC and must not be disturbed | virtual desktops still take the focus | `tools/run_hidden.ps1`; user |
| The package is a copy of the Godot program plus a `.pck` | the user declined downloading export templates | templates make a smaller file | `tools/make_game.py`; user |

No autoloads or `class_name`, all nodes in code: used throughout, reason not documented.

## Changes of direction

| Change | Reason |
|---|---|
| Blocks -> 17 snapping parts | wish of the user: infrastructure instead of blocks. The block contracts in `docs/VISUAL_OVERHAUL.md` 4 are history |
| 4 first creatures (Puffling, Rockback, Griffin, Gloomfang) -> 24 species | specification of the user. Save version 2 turns old friends into their successors |
| Flat-shaded, plain-coloured look -> smooth PBR surfaces | specification of the user |

## Decided for the expansion

Written in `docs/TECHNICAL_ARCHITECTURE.md` and `scripts/progress.gd`:

- Systems report **facts** to `progress.gd` and ask it for `bonus("key")`; they do not know each other. Quests compare
  facts, so goals can be met in any order and in old saves. Nothing is checked per frame.
- Rewards are handed out once (`claim()`).
- Save version 3; what an older home contains counts as done (`recognise()`).
- Meshes and collisions of existing islands never change, because homes stand on them.
- No new per-instance shader values: OpenGL allows about 256.
- Lights only in the Vulkan renderer and at night. Pools instead of new nodes in play.

From notes of the session that builds it, not in the documents yet. **Needs verification in the code before use:**

- Large ruins go on an added piece of land behind each island, on the side away from home, so the old ground stays.
- Things of the story are not kept in the inventory, because a fall costs 20% of it.
- One journal page (key J) with tabs, instead of one page for each system.
