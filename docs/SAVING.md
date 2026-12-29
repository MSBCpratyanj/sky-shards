# Saving

The game saves by itself: every 30 seconds, when it is paused (Esc), when an island arrives, and when it is
closed. The next start goes on from there.

**Saved:**

- resources, hotbar, health, time of day, where you stand
- everything built (also open doors), and pulled islands
- what has been gathered, and how long it takes until it grows back
- all creatures, wild and tamed: level, looks, values, saddle, equipment, bag, task and place. Not the hostile ones that visit at night
- saddles in the store, the bestiary and the rider level

**New game** in the pause menu starts over. The old home stays as a file.

## The files

Folder: `%APPDATA%\Godot\app_userdata\Sky Shards`

| File | Content |
|---|---|
| `home.json` | Your home |
| `home_backup.json` | The save before that. Used by itself if `home.json` is damaged |
| `home_old_<date>.json` | A home that "New game" put aside |
| `home_unreadable_<date>.json` | A damaged file, kept in case it can be repaired |

To go back to an old home, close the game and rename that file to `home.json`. To back up your home, copy `home.json`.

The keys that you have changed are not part of a home. They are in `keys.cfg` in the same folder.

## Homes from before the 24 species

The file has a version number, now 2. A home of version 1 is brought up to date when it is loaded:

| Before | Now |
|---|---|
| A befriended Puffling | A Skyrill |
| A befriended Rockback | A Mossback |
| A befriended Griffin | A Petalfin |
| Its saddle | A basic saddle of the new species |
| A saddle in the inventory | 3 hides, 6 wood and 2 crystals |
| Gathered things | Grow back 20 minutes after loading |

Friends keep their name, their place, and whether they stay or come along. They start grown up at level 2 with one skill point. Wild creatures are new.

The old file is `home_backup.json` after the first save, and is gone after the second one, half a minute later. Copy `home.json` before
you start if you want to keep it. An older version of the game cannot read a file of version 2: it puts it aside as `home_unreadable`.

## For new features

`scripts/save_game.gd` asks each system for `save_data()` and gives it back through `load_data()`. A new system
needs the same two functions and a line in `save()` and in `restore()`. If the meaning of saved values changes, raise `VERSION`
and convert older files in `_migrate()`, one version at a time.

Everything in the file is checked when it is loaded, because it can be damaged or edited. A creature or a saddle
that is in it twice, or of an unknown species, is left out.

If a part is removed from `data/parts.json`, it is left out when loading, together with what stood on it.
Gathered trees are remembered by their place, so islands with another `seed` grow new ones.

Tests: `test_save.gd`, and `test_home_life.gd -- --part=3` for creatures and old homes. Tests never touch the player's own save.
