# Creatures

24 species live on the islands: 12 friendly and 12 hostile. All of them can be tamed and ridden.

# Part 1: for the player

## Finding them

- Look at a creature to see its card: level, rarity, health, mood, and what to do to win it over.
- 6 friendly ones live on the home island. The number on the other islands is in [ISLANDS.md](ISLANDS.md). They
  live there before you pull the island home, and come with it.
- An empty place is filled again after 100 seconds. Species that you have not tamed yet come more often.
- After dark, hostile ones come near you, two at most at the same time. They leave in the morning.
- Species that are awake by day sleep at night, and the other way round. Those that hover do not sleep.
- Come within 14 m of a new species and it is added to the bestiary.

Hostile creatures do not walk into the light of a **lamp, campfire or anchor tower** at night. Those that are tamed with light
do. The special ability of a Lanternmoth gives the same light, also by day.

## Taming

Food fills the **Taming** bar. At 100% the creature is your friend. Each species wants something else first; the card says it.

| Bar | Meaning |
|---|---|
| Taming | How far you are. It falls slowly when you go away |
| Gentle hand | How much each piece of food counts. Blows and scaring lower it, time and balm raise it. A high value also gives up to 2 extra levels |
| Trust | Grows with food. From 60 on, running does not scare it any more |

A creature of a higher level needs more food. Food that it likes more counts more.

**Friendly ones.** Do what it likes until the thin bar on the card is full. Then look at it and press **E** to offer food. Wait until
it has eaten, and repeat. Running past scares most of them. Most have to be awake.

| Way | What to do |
|---|---|
| Slow | Stay within 5 m and do not run |
| Still | Stand still within 7 m |
| Lamp | Wait until it is in the light of a lamp or fire, at night |
| Gift | Give it 5 wood (Bramblekin) or 2 crystals (Prismtail) with **E**. Once is enough |
| Race | Run beside it. Again before each meal |
| Bush | Pick a glowberry bush within 14 m of it. This works for 45 seconds |
| Herd | Walk beside it within 8 m, do not run |
| Jump | Jump three times within 8 m. Again before each meal |
| Trees | Stand beside it near a tree. Do not fell trees there |

**Hostile ones.** They eat only while they are **dazed**. Each has its own weak moment. Look at it and press **E** or **F** to feed it before
the time on the card is over. After that you have to wait at least 14 seconds for the next weak moment.

| Way | What to do | Dazed for |
|---|---|---|
| Tire | Let its attacks miss, 3 times (Tempest Kite: 2) | 14 s |
| Weaken | Bring its health below 35%, but do not beat it | 18 s |
| Light | Lure it into the light of a lamp or fire | 13 s |
| Crash | Let it charge into a rock, a tree or a wall | 14 s |
| Silence | Stand still for 3.5 seconds, less than 16 m away. It hears only movement | 14 s |
| Bait | Throw it 1 meat with **E** | 12 s |
| Drain | Let it use its Discharge 3 times. Keep away from it | 15 s |

- Any hostile one also gives up once when its health is below 18%, for 9 seconds. The blows cost a lot of gentle hand.
- **Calming balm** (workbench) is food for a dazed one. It makes the moment 5 seconds longer and raises gentle hand.
- Friends do not attack a dazed creature.

You can have 40 friends.

## Fighting

- **Left mouse button** strikes with bare hands, or with the weapon in the hand, see [SURVIVAL.md](SURVIVAL.md).
- Before an attack a hostile one stops for a moment. A coloured circle on the ground shows where a wide attack will hit.
- Your health comes back 8 seconds after the last blow. **H** eats what fits best, a berry gives 25 health.
- Knocked out or fallen: you wake up at home and lose 20% of what you carry. Friends and their bags are not touched.
- A creature that you or a friend beat falls, turns into light and leaves things on the ground: hide, meat, chitin, crystals and
  others, sometimes a rare find.
- A friend that is beaten is not lost. It comes back at home after 45 seconds, with half its health and in a worse mood.

## Caring

| Value | What it does |
|---|---|
| Food | Empty after 25 minutes. At 0 it does not work, moves 20% slower and grows more slowly |
| Mood | Goes towards 85 when it is well fed, 60 below 40 food, 25 at 0 food. Ornaments add 10 |
| Loyalty | Grows while the mood is above 55. It changes damage from 75% to 115% |

Feed a friend with **F** (hands empty or not holding a foundation), or on its page. It also gains a little health and experience.

It learns by eating, working and fighting, up to level 30. A level adds 4% to health, stamina, damage and load, and gives one skill
point. A point adds 8% to one value (speed: 1.5%).

## Growing up and young ones

A young one is a baby, then a juvenile, then grown up after 7 to 24 minutes, depending on the species. Only grown up ones can wear
things, be ridden, have young, patrol, defend, gather, carry or work.

To have young, open the page of one parent and choose **Have young**. It needs:

- a male and a female of the same species, both grown up, with a mood of at least 55, not more than 15 m apart
- 3 pieces of their favourite food
- a rest of 10 minutes since the last time

The pair lays an **egg** in a nest beside them, in the colours of the parents. The young one that comes out belongs to you. It gets each
talent from one of its parents, a little better or worse.

Look at the egg to see how long it still needs and how warm it is. It needs 2 to 7 minutes, depending on the species, and less when it is warm:

| Beside the egg | How fast it goes |
|---|---|
| Nothing | 1 |
| A parent within 6 m | half as much again |
| A campfire or a burning lamp within 5.5 m | 2.5 times |
| Both | 3 times |

Time that passes while you sleep in a bed counts as well. An egg cannot break or be lost, and it counts as one of your 40 friends.

| Rare variant | Bonus |
|---|---|
| Snow | 10% more stamina |
| Shadow | 10% more damage |
| Golden | Carries 20% more |
| Prismatic | 8% faster, 10% more health |

They shine a little at night. 3 of 100 wild ones are a rare variant, and 8 of 100 young ones. A parent can also hand down its own variant. A variant counts as
one step rarer, Prismatic as two.

## Saddles and equipment

Each species needs its own saddle. Make it at a workbench (**E**, page Saddles). It needs a **rider level** and materials.
Then look at a grown up friend and press **E** to put it on.

| Tier | Rider level | Price |
|---|---|---|
| Basic | See the table of species | Shown at the workbench |
| Reinforced | 2 more | 2 hides, 4 wood, 6 to 14 stone |
| Advanced | 4 more | 2 chitin, 1 honey, 5 to 13 crystals |

A better saddle looks different and is as good as new. Each step also adds 4 % speed, 15 % stamina and 15 % load for its wearer.

A saddle wears when the creature is hurt, not by riding. A worn out one cannot be used until you mend it with a **repair kit**, at a workbench or
on the creature screen. If it breaks while you ride, you are thrown off.

| Made at a workbench | Price | Use |
|---|---|---|
| Calming balm | 3 berries, 2 fiber | Taming hostile ones |
| Repair kit | 1 hide, 2 wood, 1 fiber | Mends one saddle |
| Creature armor | 3 chitin, 6 stone, 2 hides | A quarter less harm |
| Cargo bags | 3 hides, 4 fiber | Carries half as much again |
| Ornaments | 3 fiber, 2 crystals | A better mood, for longer |
| Crystal Blade | 4 wood, 4 stone, 4 crystals | You hit twice as hard |

Fiber comes from trees and berry bushes that you gather yourself.

## Riding

**E** gets on. **E** again gets off; in the air press it twice to jump off. **Shift** goes faster and costs stamina. A heavy bag makes the mount up to 25% slower.

| Way to move | How |
|---|---|
| Runs | **Space** jumps. It stops at the edge of an island by itself |
| Flies | **Space** takes off and goes up, **C** goes down. It flies where you look. Running off the edge with **Shift** also takes off. When it is tired it has to come down |
| Glides | Jump and hold **Space** in the air: 14 m/s forwards, sinking slowly. It does not stop at an edge |
| Climbs | Run against a wall. **W** and **S** go up and down, **Space** lets go |
| Underground | **X** dives into the ground and comes up again. Under the ground it is 45% faster, but cannot jump or use its other attacks |

Each mount has three moves: **left** and **right mouse button** for its attacks, **X** for its special ability. The panel shows when they
are ready. All but the first cost stamina. **Q** is its boost, see below. Mounts that work with wood, stone or crystal also gather that with the left mouse button.

### Boosts

**Q** in the saddle. Each species has its own; it costs stamina and then rests for some seconds. The panel shows its name and when it is ready.

| Boost | What it does | Who |
|---|---|---|
| Burst | Shoots ahead in the air, about twice as fast. Look down to dive much faster | Petalfin, Lanternmoth, Dewbell (short and often), Wyrmcoil, Tempest Kite (the fastest dive) |
| Sprint | Runs faster for 2 to 3.5 s | Coralstrider, Rootling, Riftclaw, Ashstalker, Shardback, Hollowjaw (under the ground too) |
| Wall rush | The same, up walls as well | Prismtail, Sporefang, Gloomskitter |
| Charge | Straight ahead, knocks foes over | Mossback, Bramblekin, Honeydrift, Cloudbison (the longest), Thornmaw, Stormshell |
| Leap | A long jump ahead | Reedhopper, Obsidian Warden, Bloomsnare |
| Spring | 5.5 m high. In the air it shoots ahead, then hold **Space** to glide | Skyrill |

In the water **Q** is a surge for every mount: they all swim faster for a moment, those that are at home there twice as fast.

Reedhopper, Thornmaw, Stormshell, Wyrmcoil and Dewbell are **at home in the water**. They dive with you: **C** goes down, **Space** up. As
friends they also dive after you. The others stay at the surface. Every mount can jump out of the water onto a bank.

## Tasks

Set them on the page of a friend, on Orders. The first line there and the card say what it is doing now, or what it is missing, such as
"No crate nearby".

| Task | What it does |
|---|---|
| Follow | Comes along and fights a hostile one that is near you |
| Defend | The same, but goes further |
| Passive | Comes along and never fights |
| Stay | Stays where it is |
| Patrol | Walks around its place and fights hostile ones |
| Go home | Goes to the workbench, unloads and stays |
| Get wood, stone, crystal, berries | Gathers within 26 m of its place and brings it home. Only species with that work |
| Transport | Fetches things that lie around, what other workers have gathered and what is ready in machines, and puts it into a crate |
| Drive machines | Stands at a machine or generator and gives it its power. Only species with that talent, see below |
| Guard the base | Goes its rounds and fights what comes at night, up to 24 m from its place. It goes back to it afterwards |
| Work here | Does the work of its species, see below |

"Home" is a workbench. Without one it is a place near the middle of the home island.

What they bring home goes into the nearest **crate with room**, up to 32 m from their place or the workbench. If there is none, it goes to you as before.

| Power | Species that can drive machines |
|---|---|
| Lightning | Stormshell, Wyrmcoil, Tempest Kite |
| Fire | Ashstalker |
| Crystals | Shardback, Prismtail, Obsidian Warden |
| Light | Lanternmoth |

A machine within 18 m that a friend drives needs no energy from the net and works half as fast again. A generator gives 3 more energy. Both
are a little more with each level of the creature. It costs no stamina, and the friend learns a little by it.

| Work | What happens |
|---|---|
| Farm | Bushes within 14 m ripen sooner, and ripe ones are picked. Garden beds there grow 6 s faster with each visit and are emptied from 6 things on |
| Make | Honeydrift: 1 honey in 75 seconds. Cloudbison: 2 fiber in 60 seconds |
| Heal | Dewbell: heals friends within 10 m |
| Wood, stone, crystal | Can be told to gather it |
| Haul | Carries half as much again with the task Transport |
| Scout | Finds wood, fiber, berries or a crystal now and then with the task Patrol |
| Guard | Does 30 % more harm with the tasks Defend and Patrol |
| Hunt | What it beats leaves one more of everything |

"Work here" is only offered to species that farm, make or heal.

## Creature screen and rider level

**K** opens the screen, at the creature one looks at; at a wild one its page in the bestiary.

| Page | Content |
|---|---|
| Friends | All friends on the left, the living creature in the middle (drag turns it, the wheel zooms) with its name, Ride, Feed, Stay or Follow and Call. On the right: |
| ... Stats | Level, values with what it was born with, points to give out, food, mood, trust, loyalty |
| ... Bag and gear | Saddle, mending, armor, bags, ornaments; a click moves 10 things, with Shift all |
| ... Orders | The tasks above |
| ... Skills | Its moves with their keys, its craft, what is known about its species |
| ... Family | Parents, colour, comparison with a partner, Have young, Let it go |
| Saddle store | Saddles that nobody wears |
| Bestiary | All species. Those you have not met are dark, but it says where they live |

If you let a friend go, you get back its saddle, its equipment and what it carried.

The **rider level** decides which saddles you can make. You learn by finding new species (15), taming (25 for a common one, up to
125 for a legendary one), beating hostile ones, riding a species for the first time (20), young ones (20) and making saddles (10).
Level 2 needs 55 points, each further level 25 more.

## Keys

They can be changed in the pause menu, on the page Controls.

| Key | On foot | In the saddle |
|---|---|---|
| E | Ride, put on a saddle, offer food, give a gift | Get off |
| F | Feed (the card names it only when it is hungry) | |
| T | Stay or come along (with empty hands) | |
| G | Call everyone who comes along, and the last mount | |
| V | Friends attack the hostile one you look at | The same |
| K | Creature screen | The same |
| X | | Special ability |
| Q | Put away what one holds | Boost |
| Left / right mouse button | Strike / | First / second attack |
| Shift, Space, C | Sprint, jump | Faster, jump or fly up, fly down |
| H | Eat to heal | |

## All species

The number after the way of moving is its highest speed in m/s. Each animal is a little faster or slower.

| Name | Rarity | Lives, awake | Taming | Favourite food | Ridden | Special ability | Work | Saddle (rider level) |
|---|---|---|---|---|---|---|---|---|
| Mossback | Common | Home, Marsh; day | Slow | Honey | Runs 8, jumps 1 m | Bloom: berries around it ripen at once | Farm, haul | Reinforced shell platform (2) |
| Petalfin | Uncommon | Grove, Storm; day | Still | Honey | Flies 21 | Updraft: a burst of speed for 4 s | Scout | Lightweight flying harness (4) |
| Lanternmoth | Uncommon | Grove, Marsh, Hollow; night | Lamp | Honey | Flies 14 | Lantern light: turns its light on or off | Scout | Thorax flying saddle (4) |
| Bramblekin | Common | Home, Grove; day | Gift: 5 wood | Honey | Runs 9, jumps 1.4 m | Timber: fells up to 5 trees, for half as much wood again | Wood, haul | Utility saddle (2) |
| Coralstrider | Uncommon | Grove, Storm; day | Race | Honey | Runs 17, jumps 2 m | Tailwind: faster and without tiring for 8 s | Haul | Lightweight riding saddle (3) |
| Honeydrift | Uncommon | Marsh, Grove; day | Bush | Berries | Runs 9, jumps 1.2 m | Share honey: feeds and cheers friends around it | Make honey, haul | Cargo saddle (3) |
| Skyrill | Common | Home, Grove; day | Still | Honey | Glides 14, runs 11, jumps 3.2 m | Wind leap: 9 m high | Scout | Aerodynamic gliding harness (2) |
| Prismtail | Uncommon | Quarry, Hollow; day and night | Gift: 2 crystals | Crystal | Climbs, runs 10 | Crystal sense: shows crystals within 60 m through rock | Crystal | Flexible climbing saddle (3) |
| Dewbell | Rare | Marsh; day and night | Still | Honey | Flies 11, can hover | Healing rain: heals you and friends | Heal | Suspended riding cradle (5) |
| Cloudbison | Uncommon | Storm, Quarry; day | Herd | Honey | Runs 9.5, jumps 0.9 m | Wool guard: half the harm for you and friends for 12 s | Make fiber, haul | Reinforced cargo saddle (4) |
| Reedhopper | Common | Home, Marsh; day and night | Jump | Honey | Runs 10.5, jumps 6.5 m | Great leap: 13 m ahead, and a blow where it lands | Farm | Shock-absorbing saddle (2) |
| Rootling | Rare | Grove; day | Trees | Honey | Runs 9, jumps 1.3 m | Harvest home: picks ripe berries, and up to 3 gathered things grow back | Farm, wood | Wooden riding platform (4) |
| Riftclaw | Rare | Storm, Grove; night | Tire | Meat | Runs 12.5, jumps 2.2 m | Rift dash: cuts through everything in a line | Guard | Chitin-protected combat saddle (5) |
| Thornmaw | Uncommon | Marsh, Quarry; day and night | Weaken | Meat | Runs 9.5, jumps 1 m | Death roll: a strong bite that stuns | Guard | Reinforced leather saddle (4) |
| Ashstalker | Uncommon | Home, Storm, Hollow; night | Tire | Meat | Runs 15, jumps 2.2 m | Ember pounce: jumps at its prey and burns it | Hunt, guard | Lightweight hunting saddle (4) |
| Sporefang | Rare | Grove, Marsh, Hollow; night | Light | Meat | Climbs, runs 10 | Spore cloud: poisons everything in it for 9 s | Farm, guard | Elevated protective saddle (5) |
| Shardback | Uncommon | Quarry, Hollow; day | Crash | Crystal | Runs 11, jumps 1 m | Breaker charge: breaks rocks and crystals in its way | Stone, crystal | Heavy armored saddle (4) |
| Wyrmcoil | Epic | Storm; day and night | Weaken | Crystal | Flies 25 | Chain lightning: jumps to up to 5 foes | Guard, scout | Segmented flying harness (7) |
| Tempest Kite | Rare | Storm; day | Tire | Meat | Flies 27 | Storm dive: plunges down. Only in the air | Hunt, scout | Aerodynamic combat saddle (6) |
| Hollowjaw | Epic | Hollow, Quarry; day and night | Silence | Meat | Underground, runs 10 | Burrow: dives, and stuns foes when it comes up | Stone | Protective riding capsule (7) |
| Obsidian Warden | Legendary | Hollow; day and night | Weaken | Crystal | Runs 8, jumps 0.8 m | Quake: stuns foes and breaks rocks and crystals around it | Stone, crystal, guard | Reinforced pilot seat (8) |
| Bloomsnare | Rare | Grove, Marsh; day | Bait | Meat | Runs 9, jumps 1.2 m | Root trap: holds every foe around it | Farm, guard | Vine-reinforced saddle (5) |
| Gloomskitter | Common | Home, Marsh, Hollow; night | Light | Meat | Climbs, runs 11 | Twin sting: a strong sting that stuns | Guard, hunt | Armored combat saddle (3) |
| Stormshell | Epic | Storm; day and night | Drain | Crystal | Runs 7, jumps 0.7 m | Discharge: lightning strikes everything around it | Guard, haul | Electrically insulated saddle (6) |

The first 12 are friendly, the last 12 hostile. Hostile ones come to the home island only at night.

# Part 2: for making changes

## Files

| File | Content |
|---|---|
| `data/species.json` | The 24 species, with all their numbers |
| `data/recipes.json` | What a workbench makes, without the saddles. `most` = how many you can own |
| `scripts/creatures/creatures.gd` | All creatures together: filling the islands, night visitors, feeding, saddles, young ones, rider level, saving |
| `scripts/creatures/species.gd` | Reads the data. Names of rarities and tiers, prices of better saddles |
| `scripts/creatures/record.gd` | Who one creature is: everything that is saved. Levels, genes, variants, growth |
| `scripts/creatures/creature.gd` | One creature in the world: what it does, where it walks |
| `scripts/creatures/taming.gd` | The ways of taming, and their hints |
| `scripts/creatures/moves.gd` | Attacks and abilities, and what they look like |
| `scripts/creatures/work.gd` | Tasks: where it walks and what it does there, `says` and `trouble` for the card |
| `scripts/creatures/jobs.gd` | What there is to do at home: crates, machines, things that lie around, plants, foes |
| `scripts/creatures/nests.gd`, `egg.gd`, `shaders/creatures/egg.gdshader` | Eggs: warmth, hatching, card, saving; the model of nest and shell |
| `scripts/creatures/boosts.gd`, `shaders/effects/fx_streak.gdshader` | Boosts of mounts: which one counts now, what it costs, what one sees. `riding.gd` moves the mount |
| `scripts/creatures/rig.gd` | The model and its movement. All poses are calculated, there are no recorded animations |
| `scripts/creatures/riding.gd` | How each kind of mount moves, and where the rider sits |
| `scripts/core/keys.gd` | Keys |
| `scripts/ui/hud_creature.gd`, `scripts/ui/pages/hud_creatures.gd`, `scripts/ui/pages/hud_craft.gd` | Card and mount panel, creature screen, workbench |
| `scripts/ui/pages/hud_friend.gd`, `hud_creature_stage.gd` | The page of one friend, and the living creature on it |
| `tools/creatures` | Makes the models with Blender |
| `assets/creatures` | Models, textures and `portraits` |

## The data of a species

| Field | Meaning |
|---|---|
| `id`, `name`, `about`, `names` | Short name (also the file name of the model), name, text, names for friends |
| `rarity` | `common`, `uncommon`, `rare`, `epic` or `legendary` |
| `temper` | Text only |
| `hostile` | `true` = attacks |
| `active` | Awake: `day`, `night` or `both` |
| `size` | Radius, height, height of its middle, in metres |
| `gait` | `two`, `four`, `six`, `eight`, `hop`, `float`, `serpent` or `worm` |
| `hover` | Always a little above the ground |
| `speed` | Walking and running by itself, in m/s |
| `ride` | `mode` (`walk`, `fly`, `glide`, `climb`, `burrow`), `speed` (normal, fast), and `jump` (m), `air` (normal, fast), `glide` or `climb` (m/s), `hover`, `swim` (share of the speed in water, 0.62 if missing; from 1 on it dives), `boost` |
| `ride.boost` | `kind` (`burst`, `spring`, `sprint`, `scramble`, `charge`, `leap`), `name`, `cost`, `pause`, and its numbers, see the head of `boosts.gd`. `surge`: other numbers for the water. `color` of the lines |
| `power` | It can drive machines: `storm`, `crystal`, `fire` or `light` |
| `egg` | `look` (`spots`, `bands`, `veins`, `scales`) and `minutes` without warmth |
| `health`, `stamina`, `damage`, `carry` | At level 1 |
| `food` | What it eats, and how much it counts. The highest is its favourite (not `balm`) |
| `tame` | `way`, `count` (pieces of food of value 1 at level 1), and `gift` or `tries` |
| `work`, `makes` | Its work. `makes`: what, how many, every how many seconds |
| `primary`, `secondary`, `special` | Its moves, see below |
| `lives` | `home` or an island of `data/islands.json`, and how many at most. For hostile ones at `home` the number is not used |
| `prey` | Species that it hunts when it is hungry |
| `growth` | Minutes until it is grown up |
| `saddle` | `name`, `level` (rider level), `price` |
| `drops` | What it leaves behind: least, most, and if it is rare the chance from 0 to 1 |
| `colors` | Colours of the light it turns into |

| Field of a move | Meaning |
|---|---|
| `move` | The pose: `bite`, `slash`, `slam`, `spit`, `sting`, `spin`, `cast`, `charge`, `flap`, `dive`, `roll`, `shock` |
| `shape` | `hit` (in front), `area` (around), `spit` (a ball), `bolt` (a beam), `dash` |
| `reach`, `power`, `wait` | Metres, damage as a factor, seconds until it hits |
| `pause`, `cost` | Seconds until it can be used again, stamina |
| `does` | `poison`, `burn`, `bleed`, `acid`, `shock`, `stun`, `root` or `knock` |
| `gathers`, `mines` | What a mount gathers with it, and whether it breaks everything it hits |
| `ability` | Only for `special`: a name in `_ability()` in `moves.gd` |

A new way of taming needs a hint and a step in `taming.gd`. A new ability needs a branch in `_ability()`.

## Add a species

1. Add an entry to `data/species.json`. The order in the file is the order in the menus.
2. Put the pictures to work from in `docs/reference`: `<id>.png` and `<id>_saddle.png`.
3. Describe the model in `tools/creatures/species/<id>.py`. Read `tools/creatures/README.md` first. It needs Blender 4.5; another
   place can be given in the environment variable `BLENDER`.
4. Build pictures and compare them, then build the files for the game:

```
python tools/creatures/build.py mossback
python tools/creatures/build.py mossback --full
```

5. Let the game import the new files, make the portraits, and import again:

```
godot --headless --path . --import
powershell -ExecutionPolicy Bypass -File tools\run_hidden.ps1 -Limit 80 -GodotArgs "--script res://tests/pictures/make_portraits.gd -- --only=mossback"
godot --headless --path . --import
```

6. Run the tests for it, see below.

To change only numbers, edit `data/species.json`. After a change to a model, repeat steps 4 to 6.

A species without a model does not appear in the world, but its saddle is in the workbench menu. `test_home_life.gd` expects
exactly 24 species; change the number there.

## Tests

`godot` stands for `Godot_v4.7.2-stable_win64_console.exe`. Run everything from the project folder.

These need no window and run faster than real time:

```
godot --headless --path . --script res://tests/check_scripts.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_taming.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_riding.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_home_life.gd -- --part=1
```

| Test | What it checks |
|---|---|
| `test_taming.gd` | Every species is won over in its own way, and not without it |
| `test_riding.gd` | Every saddle, seat, way to move and move; and who cannot be ridden |
| `test_friend_page.gd` | Every button on the page of a friend, and the card |
| `test_jobs.gd` | Hauling into crates, driving machines, gardens, guarding, and the card. `--only=haul,crates,power,garden,guard,save` |
| `test_eggs.gd` | Laying, warmth, hatching, card, saving |
| `test_boosts.gd` | `--part=1`: the boost of every species, its cost and rest, the panel. `--part=2`: every mount in the deep lake and out of it, diving, friends in the water |
| `test_home_life.gd` | `--part=1`: growing up, young ones, equipment, tasks. `--part=2`: fights, night visitors. `--part=3`: saving, old saves |

Options after `--`: `--only=mossback,riftclaw` for some species (taming, riding, pictures), `--limit=400` for more time than 240 seconds. Riding and taming
with all 24 species take longer than that: give a limit, or run them in groups of 8.

Pictures need a window. `run_hidden.ps1` opens it on a hidden Windows desktop, so nothing appears on the screen or takes the keyboard:

```
powershell -ExecutionPolicy Bypass -File tools\run_hidden.ps1 -Limit 110 -GodotArgs "--script res://tests/pictures/shot_creatures.gd -- --out=C:/folder --only=mossback,skyrill"
powershell -ExecutionPolicy Bypass -File tools\run_hidden.ps1 -Limit 110 -GodotArgs "--script res://tests/pictures/shot_interface.gd -- --out=C:/folder"
```

`shot_creatures.gd` photographs species without a saddle, with it, ridden and moving. `shot_interface.gd` photographs the card, the creature
screen, the workbench, the mount panel and the keys. The folder must exist.

`shot_jobs.gd`, `shot_eggs.gd` and `shot_boosts.gd` photograph friends at work, eggs and boosts; `--hud=1` leaves the display on for the last one.

What creatures cost: `creature_cost.gd` measures the scripts without a window, `creature_frame.gd` the whole picture with twelve of them near.

All of them use their own save folder and never touch the player's save.

## Test results and limits

Last full run: 30 December 2026.

| Test | Result |
|---|---|
| Taming, all 24 species | 24 of 24 won over |
| Riding, all 24 species | 178 checks passed, 0 failed |
| Home life, parts 1, 2, 3 | 29, 18 and 10 passed, 0 failed |
| Page of a friend, parts 1, 2, 3 | 60, 22 and 7 passed, 0 failed |
| Jobs; eggs | 43; 35 passed, 0 failed |
| Boosts, parts 1 and 2 | 29 and 56 passed, 0 failed |
| Saving, also of old saves | 26 passed, 0 failed |
| Islands, building, grid, seams, game, settings | 0 failed |

Speed, average frames per second. "12 creatures" is twelve grown up creatures with advanced saddles, all close in front of the camera.

| Graphics card | Setting | Normal | 12 creatures |
|---|---|---|---|
| Intel UHD 770 (Vulkan) | low | about 100 | 64 |
| Intel UHD 770 (Vulkan) | medium | 72 | 50 |
| Intel UHD 770 (Vulkan) | high | 22 | not measured |
| GeForce GT 730 (OpenGL) | low | 56 | 34 |
| GeForce GT 730 (OpenGL) | medium | 32 | 22 |

The table is from before the creatures were made cheaper. Since then calm and far ones are posed 25 times a second instead of in every frame,
simpler meshes come sooner, and only a creature that fades has the skin that can leave out pixels. `creature_frame.gd` switches between
both in the same run. Intel UHD 770, medium, twelve creatures, while other programs were using the computer, so only the difference counts:

| Run | Before | Now | No creatures |
|---|---|---|---|
| 1 | 34.3 ms (graphics card 26.6) | 28.1 ms (24.7) | 21.2 ms (19.3) |
| 2, computer very busy | 78.2 ms (39.4) | 73.3 ms (39.8) | 34.8 ms (31.4) |
| 3 | 25.8 ms (24.1) | 24.3 ms (22.6) | 19.1 ms (17.8) |

Their scripts take 1.0 to 1.3 ms instead of 1.7 to 2.2 ms. Frames per second on a quiet computer: needs verification.

Pictures of every species without saddle, with saddle and ridden: `docs/showcase/creatures`, joined in `docs/showcase/7_*.jpg`.

What is still limited:

- All movement is made by code (`rig.gd`) from the bones, not by animation clips made by an animator. Steps, bites and wing beats fit
  each body, but they are simpler than hand made ones.
- The models follow the drawings but are not copies. The largest differences: stirrups hang higher, because the rider's legs must reach them;
  saddles have plain panels instead of fine quilting; Skyrill's cheek fur is quieter; Cloudbison's wool lumps are rounder; Bloomsnare's
  leaves are more even and its back rises less; the stance in the game differs from the drawn pose. Wyrmcoil hangs in an S only while it
  rests without a rider (`_coil` in `rig.gd`); in the same way a calm Petalfin spreads and raises its wings and a Coralstrider puts one foot ahead (`_drawn`). Drawing, before and now of each: `docs/showcase/field_guide`.
- Armor, bags and ornaments were designed for this game where the drawings show none.
- The first saddles need hide and chitin, which come from hostile creatures.
- Triangles without saddle: Mossback 49 000, Honeydrift 37 500, Coralstrider 37 000, the grown Rootling 36 500, Bramblekin and Cloudbison 36 000,
  Lanternmoth 33 000, Tempest Kite and Thornmaw 32 500, Skyrill 31 500, Reedhopper and Sporefang 30 000, Bloomsnare 26 000, Petalfin 20 000, the others 7 500 to
  23 500. All follow the field guide and are made with `tools/creatures/sculpt.py`.
- The tests drive the game by program. Nobody has played it for hours yet, so prices, damage and taming times may need tuning.
