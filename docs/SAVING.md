# Saving

The game saves by itself: every 30 seconds, when it is paused (Esc), when an island arrives, and when it is
closed. The next start goes on from there.

**Saved:**

- resources, hotbar, health, stamina, time of day, where you stand
- everything built (also open doors), and pulled islands
- what has been gathered, and how long it takes until it grows back
- all creatures, wild and tamed: level, looks, values, saddle, equipment, bag, task and place. Not the hostile ones that visit at night
- saddles in the store, the bestiary and the rider level
- the journal: quests, knowledge, technologies, recordings, bonuses
- islands: what was surveyed, healed and planted; ruins, puzzles, fragments, guardians, the spire
- energy: charge and level of each device, goods in the machines
- hunger and meals, what cooks, your bed and lost bags, things on the ground, fruit that was picked
- the map: what you have seen, pins and what you follow
- the calendar with its weather and events, expeditions and outposts

**Homes** in the pause menu holds up to 12 homes: play, new, rename, copy, delete. See `docs/HOMES_AND_MODES.md`.

## The files

Folder: `%APPDATA%\Godot\app_userdata\Sky Shards`

| File | Content |
|---|---|
| `home.json` | Your first home |
| `home_backup.json` | The save before that. Used by itself if `home.json` is damaged |
| `home_about.json`, `home_picture.jpg` | Name, mode, day, level and time played, and the small picture for the list. Both may be missing |
| `homes\home_2\` ... | The other homes, each with files of the same names |
| `homes.json` | Which home was played last |
| `deleted\` | Deleted homes. To have one back, move its folder into `homes` |
| `home_old_<date>.json` | A home that "New game" put aside, in versions before there were several homes |
| `home_version_<number>.json` | A copy of a home from an older version of the game, made before it was brought up to date |
| `home_unreadable_<date>.json` | A damaged file, kept in case it can be repaired |

To go back to an old home, close the game and rename that file to `home.json`. To back up your homes, copy the whole folder.

The keys that you have changed are not part of a home. They are in `keys.cfg` in the same folder.

## Homes from when the islands were small

The file has a version number, now 4. In a home of version 3 or older the docked islands lay at the shore of a home of 45 m. Now home
is seven times as wide, and the islands too. When such a home is loaded (`scripts/saves/save_moves.gd`):

- each docked island moves to the free headland nearest to its old place;
- everything that was built on it, the friends that lived there and the player, if there, move and turn with it. The ground in the
  middle of each island is as it was, so houses stand where they stood;
- everything within 23 m of the middle of home stays exactly where it is;
- wild creatures of the docked islands come anew.

Nothing is lost or paid again, and the old file stays as `home_version_<number>.json`.

## Homes from before "The Shattered Sky"

A home of version 2 keeps everything: buildings, islands, creatures and belongings. What it already contains counts for the journal (built parts, docked islands, tamed species).
`tests/test_old_home.gd` loads such a home (`tests/data/home_v2.json`, written by the old version, with houses on three docked
islands), and checks that every house stands at the same place of the same island.

## Homes from before the 24 species

A home of version 1 is brought up to date when it is loaded:

| Before | Now |
|---|---|
| A befriended Puffling | A Skyrill |
| A befriended Rockback | A Mossback |
| A befriended Griffin | A Petalfin |
| Its saddle | A basic saddle of the new species |
| A saddle in the inventory | 3 hides, 6 wood and 2 crystals |
| Gathered things | Grow back 20 minutes after loading |

Friends keep their name, their place, and whether they stay or come along. They start grown up at level 2 with one skill point. Wild creatures are new.

An older version of the game cannot read a newer file: it puts it aside as `home_unreadable`. To go back to an older version,
rename `home_version_<number>.json` to `home.json`.

## For new features

`scripts/saves/save_game.gd` asks each system for `save_data()` and gives it back through `load_data()`. A new system
needs the same two functions and its name in the list `SYSTEMS`; `load_data({})` is what an older home gives it. If the meaning of saved values changes, raise `VERSION`
and convert older files in `_migrate()`, one version at a time.

Everything in the file is checked when it is loaded, because it can be damaged or edited. A creature or a saddle
that is in it twice, or of an unknown species, is left out.

If a part is removed from `data/parts.json`, it is left out when loading, together with what stood on it.
Gathered trees are remembered by their place, so islands with another `seed` grow new ones.

Tests: `test_save.gd`, `test_homes.gd`, `test_old_home.gd`, `test_release_home.gd` (a home of build `8fce8b2` goes to the outer sky), and `test_home_life.gd -- --part=3` for creatures and old homes. Tests never touch the player's own save.
