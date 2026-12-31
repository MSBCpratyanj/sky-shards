# The outer sky: gates, climate, finds

What makes the isles of [OUTER_SKY.md](OUTER_SKY.md) an adventure. Numbers and contents are in `data/outer.json`.

| Part | Files |
|---|---|
| Gates, journey, the gate one builds (`skygate`) | `scripts/outer/gates.gd`, `gate_model.gd`, `passage.gd`, `travel_page.gd`, `shaders/outer/gate_*.gdshader` |
| Air of each isle and its rule | `scripts/outer/climate.gd`, `shaders/outer/climate_air.gdshader`, `air_*` in `atmosphere.gd` |
| Chests, camp, shrine, lookout | `scripts/outer/finds.gd`, `find_models.gd` |
| Places, colours, coming to, saving | `scripts/outer/outer.gd` |
| Drawn picture of an isle without a file in `assets/pictures/` | `scripts/outer/isle_picture.gd` |

## Gates

The gate of an isle sleeps until somebody puts a hand on it (free, once 15 knowledge). From then on every awake gate leads to it and home.
At home one builds the part `skygate` after researching it (needs `grove_3`); without one the way home ends at the starting place.
For 40 crystals a gate leads to an isle whose gate still sleeps: the nearest undiscovered one, else the nearest unvisited one. One arrives at its `landing`.
`gates.travel(to, paid)` covers the screen, completes the land behind it, waits until there is ground, then puts player, mount and following friends
there and saves. In the saddle one rides into the light. From the map one can travel while standing at an awake gate.

## Being there

- Who falls or is knocked out on an isle comes to at its awake gate, else at `landing`; a bed on that isle comes first.
- `outer.prepare(data)` runs before anything of a save is put back and completes each isle on which the player, a friend or a building stands.
  `island.rests()` (docked or outer) is the question to ask for everything that needs ground that never moves; `docked` is only for the islands of home.
- Who was in a dungeon when the game was saved wakes up outside, as its rooms are gone.

## Climate

`climate` of an isle: heat, cold, ash, spores (each with a rule and cures), mist, petals, wind, glare, rain (only to be seen). It fades over the shore.
How strong the rules are is `climate` in `data/modes.json`: 0 in Cozy, 1, 1.5 in Hard. All that floats is one mesh around the camera.
Charms, a tea, a brazier and a fountain made of the materials of the isles help against them: [ISLE_GOODS.md](ISLE_GOODS.md).

## Finds

`finds.plan(isle)` follows from `info["dice"]` and the shape of the isle only: three to five chests (the first high up, the second near a place with a name,
the rest far from roads), a camp, a shrine, a lookout. Found things are facts; only the rest times of the shrines are saved with `outer`.

## Facts

`isles visited`, `isles surveyed`, `gate <isle>`, `courts reached` (counted from `dungeon <isle>`), `cleared <isle>` (set when `dungeons cleared` is counted
while the player is over that isle), `chest <isle> <n>`, `isle treasures`, `camp <isle>`, `camps found`, `shrine <isle>`, `shrines`, `lookout <isle>`, `lookouts`.
Quests that count isles never ask for more than there are in the sky (`outer.COUNTED`).

Test: `test_outer.gd` (`--only=` plan, isle, save, gates, travel, wake, base, finds, climate, story, pages). Pictures: `shot_outer.gd`.
