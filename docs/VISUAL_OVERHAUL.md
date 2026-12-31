# Sky Shards visual overhaul

## 1. Audit (before)

| Item | Finding |
|---|---|
| Engine | Godot 4.7.2, all content generated in GDScript |
| Renderer | Compatibility (OpenGL 3.3) on the GeForce GT 730 |
| Better option | Forward+ (Vulkan) runs on this PC's Intel UHD 770. The GT 730 is not offered as a Vulkan device |
| Materials | One vertex-colour material for the whole world, plain colours on blocks and character |
| Lighting | One sun, orthogonal shadow map, flat ambient colour, no tonemapping |
| Terrain | 40 x 12 flat-shaded polar grid, hard triangles |
| Baseline, 1280x720, vsync off | Forward+ / UHD 770: 168 fps. Compatibility / GT 730: 122 fps |

**Decision:** Forward+ is the main renderer. Compatibility stays as the automatic fallback, with
the Forward+ only effects switched off.

## 2. Art direction

Stylized, semi-realistic fantasy science fiction. Keep the identity: teal grass, violet moss, pink soil,
purple rock, pink/orange/violet trees, cyan and magenta crystals, warm peach horizon, ringed planet,
orange-suited explorer. Rounded, smooth silhouettes with real surface detail. No flat single-colour
surface, no hard facets except on crystals. Restrained bloom, no crushed blacks, readable at night.

## 3. Phases and owners

| Phase | Files | Contents |
|---|---|---|
| Foundation | gfx.gd, materials.gd, main.gd, tools/, tests/ | presets, PBR textures, wiring, benchmark |
| A Terrain | world.gd, shaders/world/terrain*, foliage*, grass* | smooth terrain, blending, grass, trees, props, islands |
| B Atmosphere | atmosphere.gd, shaders/sky/* | sun, moon, day/night, clouds, fog, Environment |
| C Building and effects | building.gd, effects.gd, shaders/block*, ghost*, crystal* | blocks, previews, particles |
| D Character and camera | player.gd, shaders/player/character* | model, animation, IK, camera |
| E HUD | hud.gd, assets/icons (if any) | hotbar, prompts, settings menu |

## 4. Contracts

General: `res://` scripts are created by `main.gd` with `.new()`; read it. Everything is original and
generated in code or by tools/. Use `gfx.gd` for quality and `materials.gd` for surfaces.
All collision is on layer 1. The area within 4 units of the origin is flat at y = 0.
Every effect needs to work, or be cleanly absent, on Compatibility (`Gfx.is_forward()` is false).

Shader globals (declare with `global uniform`): `float night_amount` (0 day, 1 night),
`vec3 wind` (xy = direction on xz, z = strength), both set by atmosphere.gd;
`vec3 player_position`, set by main.gd.

**gfx.gd**: `Gfx.instance.value(key)`, `.changed` signal, `set_value`, `apply_preset`, `save`, `PRESETS`.

**atmosphere.gd** (Node3D): `var time_of_day := 16.5` (hours), `var day_minutes := 20.0` (0 freezes),
`func night_amount() -> float`. Owns the only WorldEnvironment and every DirectionalLight3D.

**world.gd** (Node3D): `get_spawn_point() -> Vector3` = (0, 0.05, 0); `ground_height(x, z) -> float`.
Harvestables: StaticBody3D in group `harvestable`, meta `resource` (wood, stone, crystal), meta `amount`,
meta `display_name`; the visible MeshInstance3D nodes are descendants of the body.

**effects.gd** (Node3D): `gather(at: Vector3, resource: String)`, `block_placed(at, id)`,
`block_broken(at, id)`, `footstep(at: Vector3)`, `landed(at, speed: float)`. Ambient dust as well.

**player.gd** (CharacterBody3D): `spawn_point`, `get_camera()`, group `player`;
signals `fell`, `footstep(at: Vector3)`, `jumped`, `landed(speed: float)`;
`play_action(kind: String)` with "gather" or "place". Tests set `_pivot.rotation.x` (camera pitch,
negative looks down) and expect jump height above 1.0. Does not handle Esc: hud.gd does.

> Blocks were replaced by snapping parts on 2026-12-29. What follows about building.gd, blocks and
> `block_*` describes the old version; see [BUILDING.md](BUILDING.md) for the current one.

**building.gd** (Node3D): `setup(player, world)`, `inventory`, `types` (Array of block Dictionaries),
`selected` (int), `select(index)`, `try_place(cell, id)`, `remove_block(cell)`, `has_block(cell)`,
`harvest(body)`; signals `inventory_changed`, `selection_changed(index: int)`,
`aim_changed(info: Dictionary)`, `block_placed(cell: Vector3i, id: String)`, `block_broken(cell, id)`,
`harvested(resource: String, amount: int, at: Vector3)`, `message(text: String)`.
`aim_changed` fires only when the target changes: `{ "kind": "none"|"ground"|"block"|"harvestable",
"name": String, "resource": String, "amount": int, "can_place": bool }`. Contains no HUD.

**hud.gd** (CanvasLayer): `setup(player, building, atmosphere)`. Owns Esc, the menu and the pause.

Later addition: `main.gd` binds `block_1` to `block_9`.

## 5. What changed

| Area | Done | Different from the request, and why |
|---|---|---|
| Textures, materials | 11 original seamless PBR sets (albedo + height, normal, AO/roughness/metallic), triplanar mapping, height-blended terrain, anti-tiling, emissive crystal shader, per-block variation | No texture atlases: surfaces tile, and shared materials already batch |
| Lighting | Moving sun and moon, soft shadows, 1 to 4 cascades, SSAO, SSIL, sky ambient, volumetric fog | SDFGI is off on Intel (it turns surfaces white, also in an empty test scene); stronger SSIL replaces it. Godot 4.7 has no contact shadows; finer SSAO and foot shadows replace them |
| Terrain | Smooth procedural hills, valley, cliffs, grass/moss/dirt/rock blend, instanced wind-blown grass, flowers, ferns, mushrooms, smooth trees and boulders, 8 distant islands, waterfalls | |
| Sky | Procedural sky, ringed planet, moon, stars, nebula, layered clouds, cloud sea, 20 minute day, height and distance fog | God rays show in the sky; separate shafts between trees were not achieved |
| Post-processing | HDR, ACES, restrained glow, FXAA/TAA/MSAA, SSR, far depth of field, colour correction | SSR and depth of field only in Ultra |
| Character | Smooth skinned explorer, idle/walk/run/jump/land/gather/place, foot IK, secondary motion | |
| Camera | Smoothed spring arm, collision, Ctrl+wheel zoom, FOV, sprint and landing feedback | A very fast swing past a corner can still jump up to 1 m |
| Effects | Pooled GPU particles for gathering, breaking, placing, footsteps, landing, dust, fireflies | |
| Building | Bevelled blocks, hologram preview (cyan/red), grid footprint, outline, place/break animations | |
| HUD | Icons, hotbar, prompts, toasts, day clock, pause menu, graphics settings | |
| Performance | Instancing, frustum culling, LODs, 4 presets, render scale, automatic 3D resolution in large windows | No occlusion culling or chunk loading: one small open island has little to hide or stream |

## 6. Measurements

Vsync off, `tests/speed/bench.gd`, opening view. "1% low" is the slowest 1% of frames.

| Setup | Average fps | 1% low |
|---|---|---|
| Before, Forward+ / UHD 770, 1280x720 | 168 | 105 |
| Low, UHD 770, 1280x720 | 129 | 114 |
| **Medium (default), 1280x720** | **72-74** | **60-68** |
| Medium at midnight, 1280x720 | 70 | 60 |
| Medium, 1920x1080 fullscreen (3D at 60%) | 59 | 54 |
| High, 1280x720 | 26 | 24 |
| Ultra, 1280x720 | 17 | 15 |
| Low, Compatibility / GT 730, 1280x720 | 59 | 56 |
| Low, Compatibility / GT 730, 1920x1080 fullscreen | 50 | 48 |

High and Ultra are meant for computers with a modern graphics card and were not tested on one.
Loading takes about 2.5 s.

## 7. Tests

- `tests/test_game.gd`: movement, jumping, placing, breaking, gathering, falling. Passes on both renderers.
- `tests/test_settings.gd`: loading time, saving settings, fullscreen. Passes.
- `tests/speed/bench.gd`: speed. `tests/pictures/shot.gd`: screenshots from any camera.

## 8. Known limits

- The renderer chosen in the menu stays chosen: Godot reads `user://renderer.cfg` before it opens the window
  (`application/config/project_settings_override`). `scripts/core/renderer_choice.gd` writes it 8 seconds after the restart,
  and only if that renderer really runs. Picture black? Delete the file, or start with `--rendering-method forward_plus`.
- Not tested on a display faster than 60 Hz.
