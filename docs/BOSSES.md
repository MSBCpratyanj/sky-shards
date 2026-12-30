# Bosses

Six large creatures wait in the dungeons of the outer sky. A dungeon wakes one in its court with
`main.bosses.awaken(id, court, radius, level, tier)` and hears `beaten(id, tier)` or `withdrew(id)`.

## For the player

- **Watch the floor.** Whatever fills up on the floor hurts when it is full. A bright ring that runs outwards is jumped over.
- **Watch the boss.** Before each blow it takes a pose. Small helpers and stones in the air can be hit.
- **The weak point.** After a large attack it stands still for some seconds and a part of it glows. Blows there count twice
  and fill the thin line below its health. When that is full it falls and stays open longer.
- **Three phases.** At two thirds and one third of its health it roars and changes: new attacks, faster, brighter.
- Friends and mounts help, but the last blow of a phase has to be yours.
- Whoever leaves the court, falls or is knocked out has lost nothing: the boss withdraws and heals. After two defeats it
  becomes a little easier, after four a little more.
- It always leaves its **trophy**, resources, knowledge and experience, and the first time something that exists only once.
  A trophy can be put up at home (build menu) and gives a small bonus while it stands.

## Files

| File | Content |
|---|---|
| `scripts/bosses.gd` | The system: awaken, busy, title, leaving the court, what is won, saving (`tries` only) |
| `scripts/bosses/boss.gd` | Base of every boss: entrance, phases, choice of attacks, weak point, stagger, end |
| `scripts/bosses/court.gd` | The court: warnings, whom a blow reaches, things that fly, pools, waves, pillars, helpers |
| `scripts/bosses/marks.gd` | Warnings on the floor, one mesh (`shaders/boss_mark.gdshader`) |
| `scripts/bosses/boss_rig.gd` | Body: the rig of the creatures, poses from the data, single bones, parts with their own light |
| `scripts/bosses/foe.gd`, `target.gd` | What can be hit but is no wild creature; small things that can be hit |
| `scripts/bosses/<id>.gd` | One boss |
| `scripts/hud_boss.gd` | Name and bar at the top |
| `data/bosses.json` | All numbers and texts |
| `tools/creatures/species/<id>.py` | The model |

## Make a boss

1. **Model**: `tools/creatures/species/<id>.py`, as for a creature (`tools/creatures/README.md`), 5 to 9 m large, +Y ahead,
   feet on z = 0. A mesh that is named `weak` gets the light of the weak point by itself; other named meshes can be lit or
   hidden with `body.light(name, strength)` and `body.show_part(name, on)`. Then `--full`, and import.
2. **Data**: an entry in `data/bosses.json`, see below. Not in `species.json`.
3. **Script**: `scripts/bosses/<id>.gd` with `extends "res://scripts/bosses/boss.gd"`. `tests/boss_trial.gd` is a small
   complete example.
4. **Gifts**: the trophy and the gift in `data/items.json`, the building part `trophy_<id>` in `data/parts.json` with a shape in
   `scripts/bosses/trophies.gd`. A charm needs only a line in `data/sky_gear.json` with `"from": "boss <id>"` (it is given by itself).
5. **Test**: `tests/test_bosses.gd -- --only=<id>` plays it. A special way of playing it goes into `_play_<id>()` there.

### Functions to override

| Function | When |
|---|---|
| `prepare()` | Before the entrance: `court.look(kind, mesh, material)` for what it throws, pillars, first pose |
| `entrance(t)` | Every step of the entrance, `t` up to `wake` seconds |
| `attack(id, t) -> bool` | Every step of an attack; true when it is over |
| `roam(delta)` | Between attacks. The base keeps the distance `keep` |
| `turned(phase)` | Phase 2 or 3 begins: change looks here, `queue(id)` for a first attack |
| `opened()`, `closed()` | The weak point |
| `soften(zone, amount, mine)`, `blow_felt(zone, amount)` | Armour, shields; what a blow does |
| `pose_more(delta)` | Every frame before the bones are set: `body.bend[bone]`, `shift`, `swell`, `light()` |
| `place_zones()` | Where it can be hit, if that is not simply a bone |
| `ending(t)` | Its end |

### In an attack

`t` runs in seconds of the attack; after defeats the time runs slower, so give warnings as `secs(1.2)`.

| Call | Does |
|---|---|
| `now(0.8)`, `each(0.3, 0.5, 2.0)` | True in the one step where a moment passes; every 0.3 s between two moments |
| `pose("rear", 0.8)`, `pose("hit", 0.15, "strike")`, `pose("")` | A pose of the data (`soft`, `strike`, `heavy`); standing again |
| `power()` | Harm of the running attack by level, tier and gentleness. The game mode counts by itself |
| `court.circle(at, reach, secs(1.2), power(), {...})` | Warning, then a blow. More: `tall`, `does`, `push`, `inner` (safe inside), `look`, `shake`, `sound`, `done`, `color` |
| `court.strip(from, to, half, ...)`, `court.fan(at, way, wide, reach, ...)` | The same as a line and as a cone (`cover`: pillars protect) |
| `court.wave(at, speed, harm, "fire")` | A ring to jump over. Kinds: sand, fire, ice, wind, or `Court.ring_look()` |
| `court.hurl(kind, from, at, seconds, reach, harm, {...})`, `court.fall(...)` | Something flies and lands in its circle. `health`: it can be shot; `pool`: it leaves a burning place |
| `court.pool()`, `court.pillar()`, `court.fell()`, `court.covered(a, b)` | Burning places; pillars to hide behind |
| `court.target_at(at, wide, health, node)` | A helper or shard that can be hit; its signal `broken` |
| `court.pull(at, speed, seconds)` | Draws the player |
| `court.later(seconds, what)` | Something later, unless the fight is over |
| `court.strike_circle()`, `strike_strip()`, `strike()` | A blow at once: only where a warning was shown before |
| `turn_to(at, degrees)`, `walk(to, speed)`, `stand()`, `jump_to(at)`, `high` | Moving |
| `expose(seconds)`, `open_weak(seconds)`, `close_weak()` | The weak point; an attack with `opens` in its data does it by itself |
| `court.here()`, `court.above()`, `spot`, `ahead2()`, `bone_at(bone)` | Where the player and it are |

Places are `Vector2(x, z)` from the middle of the court, the floor is y = 0. `yaw` 0 looks to -z.
Every blow needs a warning of at least 0.7 s (the test measures it). `buried = true` means nothing can hit it.

### Data of a boss

| Key | Meaning |
|---|---|
| `name`, `title` | "Sandmaw", "the Dune That Hunts" |
| `level`, `health` | Health at this level; more by the rules in `all` |
| `size` | Radius, height, height of the middle |
| `gait`, `speed`, `turn`, `keep`, `looks` | Rig and walking; degrees per second; nearest and farthest distance; how much the head follows (0 = not) |
| `zones` | Where it can be hit: `bone`, `r`, `off`, `part`, `weak`, `solid` |
| `weak_size`, `weak_color`, `stagger`, `staggered` | Sign of the weak point; share of its health that makes it fall; seconds that it lies |
| `poses` | `{ name: { bone: [x, y, z degrees], "@bone": [x, y, z metres] } }`. Known to the base: `roar`, `open`, `stagger` |
| `attacks` | `{ id: { harm, cool, rest, opens, near, far, weight, phases } }`. Health of a player is 100 at first |
| `glow` | Light in the three phases |
| `mark`, `bar`, `colors` | Colour of its warnings, of its bar, and of the light it turns into |
| `say` | Lines: `weak`, `stagger`, `phase2`, `phase3`, and your own with `say(key)` |
| `drops`, `trophy`, `unique`, `trophy_gives`, `knowledge` | What it gives. `unique`: `name`, `about` and `item` (given once) or `harm` (more harm of all blows) |

### Sounds

`voice_<id>_idle`, `_angry`, `_hurt` in `data/sounds.json` as for creatures; missing ones are silent. For all:
`boss_roar`, `boss_weak`, `boss_weak_hit`, `boss_stagger`, `boss_phase`, `boss_break`, `boss_end`; music `boss`.

## Tests

`test_bosses.gd` (`--only=base` or a boss; `--level=`, `--tier=`, `--weapon=`, `--rounds=`, `--talk` tells every hit),
pictures and cost: `shot_bosses.gd`.
