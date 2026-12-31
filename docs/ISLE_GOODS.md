# What the far isles are good for

Each of the nine isles of the outer sky has a material of its own. This is what is made of them. Prices are in the files below;
every material has at least two uses, and each charm needs those of two isles or more.

A sky has eight of the nine isles. The material of the ninth lies in every great chest at the end of a dungeon (`far` in `data/dungeons.json`).

## Charms

Made at a workbench, one of each. A new one is worn at once if a place is free. Two can be worn, like the others ([SKY_GEAR.md](SKY_GEAR.md)).

| Charm | Of | Does |
|---|---|---|
| Rime Pendant | rime, marrowstone | no heat, no burns |
| Hearth Pendant | emberstone, resin | no cold, stamina comes back a quarter faster everywhere |
| Silk Mask | silkpetal, glowcap, resin | no spores, no ash, no poison |
| Petal Sail | silkpetal, sunglass, pearl | a glider sinks a third less and flies 12 % faster |

## Dishes

| Dish | Of | Does |
|---|---|---|
| Glowcap Soup | 2 glowcap, 1 fruit, 1 fiber | Glow 10 min: a light goes along in the dark |
| Tide Broth | 1 prism salt, 1 meat, 1 fruit | Tide 8 min: swims half as fast again, the same way costs a third less stamina |
| Amber Tea | 1 resin, 1 silkpetal, 1 honey | Fresh breath 10 min: heat, cold, ash and spores do nothing |

## Building parts, group "Far isles"

| Part | Of | Special |
|---|---|---|
| Glowcap Lamp | glowcap, wood | cold light |
| Ember Brazier | emberstone, marrowstone, stone | counts as a fire within 7 m: against cold and spores |
| Prism Lamp | prism salt, sunglass, stone | throws the colours of the rainbow by night; they turn once in two minutes |
| Silk Canopy | silkpetal, resin, wood | a roof: shade, and out of ash and wind; the cloth moves in the wind |
| Pearl Fountain | pearl, rime, stone | counts as water within 7 m: against heat and ash |
| Marrow Arch | marrowstone, resin, stone | one walks through it |

## How it works

| What | Where |
|---|---|
| Models, coloured light of the prism lamp | `scripts/outer/goods.gd` (called by `scripts/building/part_shapes.gd` and `scripts/building/building.gd`) |
| Cloth; rays | `shaders/building/part_silk.gdshader`; `shaders/building/part_rays.gdshader` |
| `gives` of a charm | `data/sky_gear.json`: `no_<climate>` and `no_<harm>` are read by `outer/climate.gd` and `player.afflict()`, `recovery`, `sink`, `glide` by `player.gd` |
| `effects` of a dish | `data/survival.json`; `fresh` is in the cures of `data/outer.json`, `glow` in `sky/charms.gd`, `swim` becomes `player.tide` |
| `eases` of a part (`fire`, `water`) | `data/parts.json`, read by `outer/climate.gd`, and by `sound/surroundings.gd` for its sound. One cannot cook at a brazier |

A charm without `from` in `sky_gear.json` is one that is made; it needs a recipe with `"most": 1`.

With Vulkan the prism lamp uses a `light_projector`. Godot shows that only on lights with shadows, so shadows are on, but
`shadow_caster_mask` is 0 and nothing is drawn for them. OpenGL has no projectors: there the fan of colours on the floor is stronger,
the light itself weaker, and walls stay plain.

Cost of all six, the glowcap lamp twice, in one view (`--only=bench`, Intel UHD 770, medium preset, Vulkan, other programs running at the
same time): under 1 ms by day, about 4 ms by night (15.4 instead of 11.3 ms). Most of the 4 ms are the seven lights.

Test: `test_isle_goods.gd -- --isles=1` (`--only=` data, charms, climate, dishes, parts, saved). Pictures and cost: `shot_isle_goods.gd`
(`--only=` yard, each, icons, menus, bench).
