# Hook, gliders, charms and what the weather does

What helps to get around between the islands. All numbers: `data/sky_gear.json`.

## Gliders

Hold Space in the air. The best glider one owns is used by itself. The better ones are made at a workbench, after the technology Glider.

| | Speed | Sinks | Metres forward for one down | Rising air and currents |
|---|---|---|---|---|
| First glider | 9 m/s | 2.2 m/s | 4 | x1 |
| Leaf Wing | 10.5 m/s | 1.7 m/s | 6 | x1.25 |
| Storm Wing | 12.5 m/s | 1.2 m/s | 10 | x1.5 |

The Storm Wing is made from the Leaf Wing and two charged crystals.

## Grappling hook

**Z** shoots it at what is in the crosshair. Brackets with the key appear where it is of use: in the air, for something high, across a gap.
In the air the aim is forgiving. One needs no technology for it.

| | Reach | Pull |
|---|---|---|
| Grappling Hook | 18 m | 16 m/s |
| Storm Line (from the first and two charged crystals) | 30 m | 21 m/s |

- A shot costs 14 stamina. The hook pulls over edges and around bulges. Without an edge one hangs for 4 s and is then let down; above
  empty air one hangs as long as the breath lasts and can shoot again. Space lets go and keeps the speed, C lets the rope down.
- It does nothing in the saddle, on a page, in the view from above, asleep and while an island is pulled. It finds no hold while a guardian
  is awake, nor on the parts of a ruin above 1.6 m before its puzzle is solved. In the ground below it does not stop a fall.
- 14 of 16 falls around the shore of home ended on the island in the test; the other two hang at the rock and can shoot again.

## Weather

| | |
|---|---|
| Rain | Garden beds without a roof are watered: full speed without energy |
| Wind | From behind it carries the glider and lessens the sinking, from the front it slows it; less with a better one |
| Lightning | Leaves up to 4 **charged crystals** for each storm. They glow, are picked up with E and fade after 0.9 days. A storm rod takes the bolt, and nothing is left |

## Charms

Each guardian that is calmed and each ruin that is opened leaves one, once. Two can be worn: inventory, tab Charms, or the two round
places beside the hotbar. An older home gets on loading what it has earned.

| Island | From the guardian | From the ruin |
|---|---|---|
| Grove | running takes 45 % less stamina | light in the dark |
| Quarry | blows do not push, half the harm from landing | jumps nearly twice as high |
| Marsh | poison, burns and roots do not hold | swims 1.7 times as fast without stamina |
| Hollow | shows the nearest unread marker stone | standing still for 3 s heals 5 times as fast |
| Storm | a second jump in the air | falls slowly; C falls as usual |
| Skyheart | once a day it catches a fall, and nothing is lost | - |

Four more are made at a workbench from what grows on the far isles: [ISLE_GOODS.md](ISLE_GOODS.md).

## Changing it

| File | Content |
|---|---|
| `scripts/player/hook.gd` | looking for a hold, rope, pull; owns the parts below |
| `scripts/sky/charms.gd` | who gives which charm, what is worn. The sum is in `player.wears`: name -> number |
| `scripts/sky/charged.gd` | charged crystals |
| `scripts/sky/glider.gd`, `gear_models.gd`, `hud_hook.gd` | flight and wing, models and icons, brackets |

A new charm is an entry in `sky_gear.json` (`from` is a fact of `progress.gd`; without it the charm is made by a recipe) and in `items.json` (`group: charm`), and the place that reads its
name in `player.wears`. Test: `test_hook.gd` (`--only=gliders`, `hook`, `shore`, `limits`, `weather`, `charms`, `save`). Pictures: `shot_hook.gd`.

**Needs verification:** how it feels in the hands (nobody has played it yet), and the hook at the shores of the other large islands.
