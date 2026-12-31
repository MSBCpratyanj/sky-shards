# The two large extensions: where they stand

"Done" means: its test passes and its pictures were looked at. How to run the tests: `memory/coding_standards.md`.

## 1. The Shattered Sky (`reference/EXPANSION_SPEC.md`)

| Phase | State | Test |
|---|---|---|
| 0 Audit, baseline, documents | done | - |
| 1 Journal and quests | done | `test_progress`, `test_story` |
| 2 Restoration | done | `test_restoration` |
| 3 Research tree | done | `test_progress` |
| 4 Ruins | done | `test_ruins` |
| 5 Resonance | done | `test_story` |
| 6 Calendar, weather, events, currents | done | `test_sky` |
| 7 Mastery, expeditions, outposts | done | `test_companions` |
| 8 Wrecks | done | `test_wrecks` |
| 9 Energy network | done | `test_energy` |
| 10 Guardians, Skyheart, endgame | done | `test_guardians` |

## 2. World scale, terrain and structures (`reference/OVERHAUL_SPEC.md`)

| Part | State | Where it is described |
|---|---|---|
| Audit, copies of old homes, pictures of before | done | below; `showcase/before_expansion` |
| Large islands, terrain, caves, roads | done | [WORLD.md](WORLD.md), [ISLANDS.md](ISLANDS.md) |
| Docking of large islands, old homes | done | [ISLANDS.md](ISLANDS.md), [SAVING.md](SAVING.md) |
| Wooden and stone parts | done | [BUILDING.md](BUILDING.md) |
| Energy devices, conduits, machines | done | [BUILDING.md](BUILDING.md) |
| Ancient architecture, anchor sanctuary | done | [ANCIENT.md](ANCIENT.md) |
| Light, haze, water | done | [WORLD.md](WORLD.md) |
| Speed | measured | [PERFORMANCE_BASELINE.md](PERFORMANCE_BASELINE.md) |

### What the audit found, and what was done with it

| Found | Decision |
|---|---|
| Islands of 23 to 45 m, one mesh each | kept as the middle of the new islands, because homes stand on them; new land of 320 to 400 m around them |
| Ruins on small pieces of land behind the islands | moved onto the large islands; puzzles and records unchanged |
| The anchor hook reached 150 m, islands docked at any angle | 1000 m; five headlands, because islands of 400 m need room beside each other |
| Parts and machines from boxes and cylinders | new models, with the same cells, prices, collisions and ids |
| Quests, research, creatures, weather, energy, saving | kept; only places and distances changed |

### Limits

- The game is made in code; models are simpler than the concept pictures.
- See "Limits" in the documents above and `memory/known_issues.md`.

## 3. Issue 1 of the repository

| Part | State | Tests |
|---|---|---|
| Seven bugs | done | `test_water`, `test_build` and others |
| Stamina, inventory, hotbar, size of the display | done | `test_inventory` |
| Round 1: gathering, weapons and loot, hunger and cooking, bed and bag, map | done, [SURVIVAL.md](SURVIVAL.md) | `test_gathering`, `test_weapons`, `test_survival`, `test_map` |
| Round 2: levels, creature menu, building, sky | done, [STORY_AND_PROGRESSION.md](STORY_AND_PROGRESSION.md), [CREATURES.md](CREATURES.md), [BUILDING.md](BUILDING.md), [SKY_GEAR.md](SKY_GEAR.md) | `test_levels`, `test_friend_page`, `test_storage`, `test_hook` |
| Weapon models: blade, spear, Dawn Blade, crossbow, Sunskipper | done, [WEAPONS.md](WEAPONS.md) | `test_weapons` part 4 |
| Round 3: new menus, sound, several homes, game modes, photo mode | done, [MENUS.md](MENUS.md), [SOUND.md](SOUND.md), [HOMES_AND_MODES.md](HOMES_AND_MODES.md), [PHOTO_MODE.md](PHOTO_MODE.md) | `test_menus`, `test_sound`, `test_homes`, `test_modes`, `test_photo` |
| Diving and the view under water | done, [WORLD.md](WORLD.md#under-water) | `test_water` |

## 4. The rest of issue 1 and the outer sky

| Part | State | Tests |
|---|---|---|
| Round 4: work at home, eggs, boosts, crystal parts, supply pods, tips | done, [CREATURES.md](CREATURES.md), [BUILDING.md](BUILDING.md), [SUPPLY.md](SUPPLY.md), [TIPS.md](TIPS.md) | see `memory/coding_standards.md` |
| Outer sky: nine isles, gates, climate, finds | done, [OUTER_SKY.md](OUTER_SKY.md), [OUTER_ADVENTURE.md](OUTER_ADVENTURE.md) | `test_outer`, `test_biomes`, `test_islands` |
| Dungeons: six kinds of rooms, combined anew for each isle and clear | done, [DUNGEONS.md](DUNGEONS.md) | `test_dungeons` |
| Six bosses with three phases, trophies, charms, tiers | done, [BOSSES.md](BOSSES.md), [BOSSES_OF_CAP_REEF_LIGHT.md](BOSSES_OF_CAP_REEF_LIGHT.md) | `test_bosses` |

## Creatures and bosses after the field guide

Done on 31 December 2026: new models of all 24 species and six bosses. Tests: `test_taming`, `test_riding`, `test_friend_page`, `test_home_life`, `test_bosses`. Pictures: `showcase/field_guide`, `showcase/bosses/*_remade.jpg`.
