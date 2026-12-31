# Story and progress

The Skyheart kept the islands in tune. In the Sundering it broke into five pieces. You wake beside the spire that
once held it. The story is told by recordings, journals, reliefs and crystal memories; nobody talks to you.

Chapters: 0 Awakening (home), 1 Living Grove, 2 Lost Builders (Quarry), 3 Silent Wetlands (Marsh),
4 Forgotten Depths (Hollow), 5 Heart of the Storm, 6 The Skyheart, 7 Open Sky (no end).

## Facts

Everything that happens is counted under a name in `scripts/progress/progress.gd`. Quests compare these numbers, so goals can
be met in any order and in old saves.

| Fact | Meaning |
|---|---|
| `gathered <thing>`, `gathered any` | amount taken |
| `built <part>`, `built any`, `built base` | parts placed |
| `seen/tamed/rode <species>`, `species seen/tamed/ridden`, `tamed any`, `rode any`, `bred any` | creatures |
| `discovered/visited/docked/connected/restored <island>`, `islands discovered/restored`, `docked any` | islands |
| `survey <island>` | percent of its points of interest found |
| `cleansed <island>`, `planted any` | restoring |
| `puzzle/fragment/guardian <island>`, `fragments`, `guardians`, `relics` | ruins |
| `record <id>`, `records`, `techs`, `tech <id>`, `knowledge` | the journal |
| `visited spire`, `repaired spire`, `frame`, `spire powered`, `skyheart` | the spire at home |
| `resonance any`, `resonant <island>`, `powered any`, `powered most` | connections and energy |
| `rings`, `races`, `events`, `wrecks`, `visitor boarded`, `expeditions`, `outposts`, `mastery`, `masters` | the rest |

## Levels

Almost everything one does gives experience: gathering, crafting, cooking, building, exploring, puzzles, guardians, restoring, taming, riding,
beating hostile creatures, quests, events and wrecks. The badge at the bottom right shows the level and what came in.

- There are 30 levels. From level L to the next it takes 40 + 15 x (L - 1) points: 40 for level 2, 900 in all for level 10, 7250 for level 30.
- Each level gives 10 **knowledge**, each fifth one 20: 350 in all. All technologies cost about 1355, quests give 1960.
  There is no second kind of points; one chooses on the Research page, which lists what can be unlocked now.
- The first of a kind gives more, repeats give less and less. A part counts only beyond the most that ever stood. What machines and
  creatures gather by themselves gives nothing.
- A home from before gets its level from what was done in it, once. Each level is paid once (`progress.claimed`, "level 7").
- The **rider level** of the creatures is something else: it only decides which saddles can be made.

All numbers are in `data/levels.json`: `each` for one thing, `first` more for the first of its kind, `fresh` = after so many a repeat is worth
half, down to the share `least`. A rule `docked *` fits every fact that begins with that word. Code: `scripts/progress/levels.gd`; other systems
can call `main.levels.earn(kind, amount)`. Test: `test_levels.gd`, pictures: `shot_levels.gd`.

## Changing it

`python tools/data/make_story.py` and `make_research.py` write `data/quests.json`, `records.json` and `research.json`
from tables; the JSON files can also be edited directly. Mistakes in them are printed when the game starts.
The tool prints what everything costs and gives (now: 40 technologies cost 1355, quests give 1960, recordings 313), so everything can be researched.
