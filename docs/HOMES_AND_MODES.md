# Homes and game modes

Esc, then **Homes**. Each home has its own islands, friends, things and calendar.

- **Play** saves the home you are in and opens the other one. If saving fails you stay where you are, and it says why.
- **New home** asks for a name and a game mode. There can be 12 homes.
- **Options**: rename, copy, delete, game mode.
- **Delete** asks first. The files are not destroyed: they move into the folder `deleted` beside your saves. Move the folder
  from there into `homes` to have the home back.
- The game opens the home that you played last.

The small picture is taken when the game saves: at most every 20 seconds when you pause, every 5 minutes while you play.

## Game modes

Change it at any time under Options. It counts from that moment; what you own and have built stays.

| | Cozy | Standard | Hard |
|---|---|---|---|
| Harm to you by creatures, poison and other dangers | 35 % | 100 % | 150 % |
| Harm to your friends | 50 % | 100 % | 125 % |
| Harm by falls | none | 100 % | 125 % |
| Hunger | none, no bar | 100 % | 140 % |
| Breath used by running and the like | 75 % | 100 % | 130 % |
| Things left in a bag after a knock-out | none | a fifth | about a third |
| Hostile creatures that come at night by themselves | none | yes | yes |

Standard is the balance of before there were modes; every home from before is played in it.

## For changes

| File | Task |
|---|---|
| `scripts/saves/homes.gd` | The files of all homes. Static functions, knows nothing of the game |
| `scripts/saves/save_game.gd` | Plays one home: `open_home`, `new_home`, `copy_home`, `rename_home`, `set_mode`, `delete_home`. Each returns the reason if it refuses |
| `scripts/ui/pages/hud_homes.gd` | The page |
| `scripts/saves/home_picture.gd` | The small picture |
| `data/modes.json`, `scripts/saves/modes.gd` | The modes and the one place that reads them |

- The first home is `home.json` in the save folder, exactly where it was. A version of the game from before finds and reads it
  (the save version is still 4; the new key `home` in it only repeats name, mode and time played). That version does not see the other homes.
- `Save.folder` is the folder of all homes, `save_game.place()` that of the home being played.
- Going to another home saves, then loads the whole scene again. Nothing is taken over from one world to the next.
- `home_about.json` counts for name, mode and time played. If it is missing or broken, the save is asked.
- To let a mode change something, add a number to all three modes in `modes.json` (1 in Standard) and multiply by
  `Modes.number("its_name")` where the value is used. No `if` for a single mode.

Tests: `test_homes.gd`, `test_modes.gd`. Pictures: `shot_homes.gd -- --out=<folder>`.
