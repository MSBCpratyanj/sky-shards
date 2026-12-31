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
| Sunskipper: the same as the crossbow, as a light sidearm | 38 | 48 m | 0.80 s | 3 | 8 wood, 4 fiber, 4 crystal, 1 hide |
| 10 crystal bolts | | | | | 2 wood, 1 crystal |

- The crossbow and the Sunskipper use the same crystal bolts.
- Models, poses and effects: [WEAPONS.md](WEAPONS.md).
- Without stamina a blow does half the harm.
- Friends are never hit. Peaceful creatures only when a weapon is selected and aimed at them.
- One blow never skips the weak moment in which a hostile creature can be tamed.
- Guardians cannot be fought; their puzzles calm them.

A beaten wild creature falls, dissolves into light and leaves things on the ground. They fly to you within 3 m, and come by themselves
after 26 s, or after 1.5 s when a friend won or you ride. The amounts are random, with a small chance of a rare find.

A blow or shot stops stamina from coming back for 0.7 s, so one can strike about 25 times in a row.

## Hunger and cooking

A full stomach lasts about 27 minutes, less when running and more in the saddle. It stands still while a page is open.

| Hunger | What happens |
|---|---|
| above 70 | stamina comes back a quarter faster |
| below 20 | wounds do not close by themselves, stamina comes back slower |
| 0 | health sinks slowly, but never below 20 |

Hunger never kills. **H** eats what fits best and keeps rare food; the inventory and the hotbar let you choose.

Look at a **campfire** and press **E** to cook. Three dishes fit on a fire, and they go on cooking while you are away. "Any fruit" takes
the kind you have most of. Nothing burns, and a fire that is taken down gives back what lay on it.

| Dish | Needs | Hunger | Does |
|---|---|---|---|
| Roast Meat | 1 meat | 40 | Warmth 4 min: a fifth less harm |
| Fruit Skewer | 3 fruit | 35 | Vigour 4 min: running and swimming take a third less stamina |
| Meadow Tea | 2 fruit, 1 fiber | 10 | Mending 3 min: wounds close twice as fast |
| Baked Honey Fruit | 3 fruit, 1 honey | 45 | Vigour 7 min |
| Honey Roast | 1 meat, 1 honey | 60 | Mending 6 min |
| Hearty Stew | 2 meat, 3 fruit | 80 | Content 10 min: hunger comes half as fast |
| Sky Feast | 2 meat, 4 fruit, 2 honey | 100 | Warmth and Vigour 8 min |
| Glowcap Soup | 2 glowcap, 1 fruit, 1 fiber | 45 | Glow 10 min: a light goes along in the dark |
| Tide Broth | 1 prism salt, 1 meat, 1 fruit | 50 | Tide 8 min: swims half as fast again |
| Amber Tea | 1 resin, 1 silkpetal, 1 honey | 10 | Fresh breath 10 min: the air of the isles does nothing |

## Bed

Build menu, Home: 6 wood and 4 fiber, or 5 stone, 2 wood and 4 fiber. **E** by day chooses it as the place where you wake up after a fall or
a knock-out. **E** at night (18:36 to 5:30) sleeps until 6:30: machines, plants, fires and friends all get those hours. It is not possible
with a dangerous creature within 18 m or a guardian awake.

## Your bag

A fall or a knock-out costs 20 % of what you carry (less with a vault). It now lies in a bag under an orange light, marked on the map
and the compass, until you walk over it. Tools and weapons are never lost. There are at most 3 bags; a fourth takes the things of the
oldest with it. If the place cannot be reached, the bag lies at the shore of home.

## Map and compass

**M** opens the map. The wheel zooms from the whole sky to single trees, dragging moves it, Space goes to you. Islands that were not
discovered are misty shapes; mist also covers what you have not been near. Reading all six marker stones of an island lifts it there.

A click sets a pin: 6 symbols, a name, up to 30. Click a pin or a place and choose **Follow**: the compass shows direction, distance
and height, and a light stands over the place. The list at the right hides kinds of marks.

## Changing it

| File | Content |
|---|---|
| `data/harvesters.json`, `scripts/gathering/gathering.gd` | speed of each harvester, seconds and tier of each thing; the work itself |
| `scripts/gathering/harvest_shapes.gd`, `harvest_beam.gd`, `harvest_art.gd` | models, beam, icons |
| `data/fruits.json`, `scripts/gathering/fruit_crop.gd`, `fruit_shapes.gd` | which trees bear what on which island, growing back, models |
| `data/weapons.json`, `scripts/weapons/weapons.gd`, `weapon_shapes.gd` | numbers and model of each weapon, attacks and shots, building the models; see [WEAPONS.md](WEAPONS.md) |
| `scripts/weapons/weapon_models.gd` | shapes of what creatures leave |
| `data/species.json` `drops`, `colors`; `scripts/weapons/loot.gd`, `creatures/passing.gd` | loot `[least, most]` or `[least, most, chance]`; things on the ground; turning into light |
| `data/survival.json`, `scripts/survival/survival.gd` | numbers of hunger, meals, sleep and bags; hunger itself |
| `data/cooking.json`, `scripts/survival/cooking.gd`, `dishes.gd`, `hud_cook.gd` | dishes; fires, models and icons, page |
| `scripts/survival/bed.gd`, `hud_sleep.gd`, `bags.gd`, `hud_meals.gd` | bed and night, bag, bar and effects in the display |
| `data/items.json` | what food gives: `feeds`, `heals`, `stamina`, `cures`, `effects`; `worth` = how much **H** saves it |
| `scripts/ui/map/atlas.gd` | what is known, pins, places, `mark()` and `unmark()` for other systems |
| `scripts/ui/map/hud_map.gd`, `hud_compass.gd`, `map_picture.gd`, `map_beam.gd`, `map_icons.gd` | page, compass, painted islands, light, icons |

- Which tree bears fruit follows from the name of the tree in the saves, so nothing on the islands moved.
- An own icon: put a PNG with the id as its name into `assets/icons` (`sunplum.png`), run `--import`.
- A new weapon: see [WEAPONS.md](WEAPONS.md).
- Creatures, machines and tests gather with `building.harvest()` or `take()`, which act at once.
- A new dish: an entry in `cooking.json` and `items.json` (`dish: true`), a model and an icon in `dishes.gd`.
- North is -z. The picture of an island is painted once from its land when the map needs it.

Tests: `test_gathering.gd`, `test_weapons.gd` (`--part=1` to `4`), `test_map.gd`, `test_survival.gd`. Pictures: `shot_gathering.gd`,
`shot_weapons.gd`, `shot_arms.gd`, `shot_map.gd`, `shot_survival.gd`.
