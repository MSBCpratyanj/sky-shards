# Supply pods

Now and then a pod falls from the sky on home, or on an island that has docked. A message tells it, a tall light in its colour shows
where it is, by day and night and from other islands, and the map and the compass know it, too.

| Light | Pod | In it |
|---|---|---|
| Orange | Builder's supplies | wood, stone, fiber, crystals, sometimes a repair kit |
| Green | Healer's supplies | balm, tonics, honey, rations, berries, sometimes seedlings |
| Red | Hunter's supplies | bolts, hide, meat, chitin, sometimes armor plates |
| Violet, seldom | A pod of the builders | many crystals, charged crystals, a sky feast, 10 knowledge |

- The first one comes from day 1.3 on, the next ones 0.8 to 1.6 days after the last. One at a time, also in Cozy.
- It lands on open, dry, level ground, 45 to 130 m from the player and at least 24 m from everything that was built.
- Hold E (1.3 s) to open it. What is in it flies to the player.
- By night 6 of 10 pods are guarded: something hostile waits when one comes near, two of them at a violet one. By day and in Cozy nothing does.
- After 0.85 days without a visitor the light goes out and the pod is gone.

## Changing it

Everything is in `data/supply.json`: times (in days), distances, guards, the light, and `kinds` with `weight` (how often), `color`
(light), `gem` (a look in `part_materials.gd`), `cloth` (sail) and `loot`: `[least, most]`, or `[least, most, chance]` for what is
only sometimes in it. A new kind needs no code.

| File | Content |
|---|---|
| `scripts/sky/supply.gd` | when, where, the fall, opening, guards, saving (`main.supply`) |
| `scripts/sky/supply_models.gd` | hull, lid, sail and the icon of the map |
| `shaders/effects/supply_beam.gdshader` | the light; it gets wider with the distance |

Signals `fell(kind)` and `opened(kind, things)`; facts in `progress.gd`: `supplies` (how many were opened) and `supply builder`,
`supply healer`, `supply hunter`, `supply rare`. In a test nothing falls by itself: `main.supply.drop("rare")`, then `land()`.
The save has the pod with its island, place and last day. Without that part, or if something in it is wrong, there is no pod.

Test: `test_supply.gd` (headless). Pictures: `shot_supply.gd` (`--only=pods`, `light`, `fall`, `map`).
