# Tools, weapons, food and the map

What the player carries and needs. Building is in [BUILDING.md](BUILDING.md), creatures are in [CREATURES.md](CREATURES.md).

## Gathering

Hold the **left mouse button** on a tree, rock or crystal. A ring fills at the crosshair; letting go or looking away starts again.
Berries and fruit are picked by hand with a short press. The harvester comes into the hand by itself, or lies in the hotbar.

| Harvester | Speed | Gets more | Price at a workbench | Strong enough for |
|---|---|---|---|---|
| Twig | 1 | - | everybody has it | everything else |
| Brass | 1.6 | 15 % | Twig Harvester, 20 wood, 20 stone, 8 crystal, 6 fiber | Elder Trees, Great Skystones, Great Lumen Crystals |
| Prism | 2.5 | 35 % | Brass Harvester, 30 wood, 40 stone, 30 crystal, 4 hide | Storm Crystals |

With the Twig Harvester normal things take 1.2 to 1.8 s. With a weapon in the hand the button belongs to the weapon.

## Fruit trees

About a quarter of the Bloomwood and Broadleaf trees bear fruit, seen from 40 m. The first press picks it and the tree stays; it grows
back in 7 minutes. Felling gives the wood and what hangs on the tree.

| Fruit | Health | Stamina | Hunger | Most common on |
|---|---|---|---|---|
| Sunplum | 8 | 80 | 14 | Home |
| Emberfig | 45 | 10 | 18 | Grove |
| Mistpear, ends poison and burns | 15 | 20 | 12 | Marsh |
| Duskmelon | 25 | 30 | 25 | Hollow, Quarry |

## Weapons

Made at a workbench. Put one in the hotbar and select it; the left button attacks, also into the air. With empty hands the best blade
comes by itself when a dangerous creature is in front of you.

| Weapon | Harm | Reach | Pause | Stamina | Price |
|---|---|---|---|---|---|
| Bare hands | 20 | 2.6 m | 0.45 s | - | - |
| Crystal Blade, up to 3 at once | 40 | 2.8 m | 0.42 s | 4 | 4 wood, 4 stone, 4 crystal |
| Dawn Blade, up to 4 at once | 58 | 3.0 m | 0.42 s | 5 | Crystal Blade, 10 crystal, 4 chitin, 2 hide |
| Crystal Spear, pushes back | 66 | 4.2 m | 0.90 s | 9 | 8 wood, 3 fiber, 3 crystal |
| Crystal Crossbow | 38 | 48 m | 0.80 s | 3 | 8 wood, 4 fiber, 4 crystal, 1 hide |
| 10 crystal bolts | | | | | 2 wood, 1 crystal |

- Without stamina a blow does half the harm.
- Friends are never hit. Peaceful creatures only when a weapon is selected and aimed at them.
- One blow never skips the weak moment in which a hostile creature can be tamed.
- Guardians cannot be fought; their puzzles calm them.

A beaten wild creature falls, dissolves into light and leaves things on the ground. They fly to you within 3 m, and come by themselves
after 26 s, or after 1.5 s when a friend won or you ride. The amounts are random, with a small chance of a rare find.

<!-- SURVIVAL -->

## Map and compass

**M** opens the map. The wheel zooms from the whole sky to single trees, dragging moves it, Space goes to you. Islands that were not
discovered are misty shapes; mist also covers what you have not been near. Reading all six marker stones of an island lifts it there.

A click sets a pin: 6 symbols, a name, up to 30. Click a pin or a place and choose **Follow**: the compass shows direction, distance
and height, and a light stands over the place. The list at the right hides kinds of marks.

## Changing it

| File | Content |
|---|---|
| `data/harvesters.json`, `scripts/gathering.gd` | speed of each harvester, seconds and tier of each thing; the work itself |
| `scripts/harvest_shapes.gd`, `harvest_beam.gd`, `harvest_art.gd` | models, beam, icons |
| `data/fruits.json`, `scripts/fruit_crop.gd`, `fruit_shapes.gd` | which trees bear what on which island, growing back, models |
| `data/weapons.json`, `scripts/weapons.gd`, `weapon_models.gd` | numbers of each weapon, attacks and shots, models and icons |
| `data/species.json` `drops`, `colors`; `scripts/loot.gd`, `creatures/passing.gd` | loot `[least, most]` or `[least, most, chance]`; things on the ground; turning into light |
| `scripts/atlas.gd` | what is known, pins, places, `mark()` and `unmark()` for other systems |
| `scripts/hud_map.gd`, `hud_compass.gd`, `map_picture.gd`, `map_beam.gd`, `map_icons.gd` | page, compass, painted islands, light, icons |

- Which tree bears fruit follows from the name of the tree in the saves, so nothing on the islands moved.
- An own icon: put a PNG with the id as its name into `assets/icons` (`sunplum.png`), run `--import`.
- A new weapon: an entry in `weapons.json`, `items.json` (`hand: true`) and `recipes.json`, a model and an icon in `weapon_models.gd`.
- Creatures, machines and tests gather with `building.harvest()` or `take()`, which act at once.
- North is -z. The picture of an island is painted once from its land when the map needs it.

Tests: `test_gathering.gd`, `test_weapons.gd` (`--part=1`, `2`, `3`), `test_map.gd`, `test_survival.gd`. Pictures: `shot_gathering.gd`,
`shot_weapons.gd`, `shot_map.gd`, `shot_survival.gd`.
