# Story and progress

The Skyheart kept the islands in tune. In the Sundering it broke into five pieces. You wake beside the spire that
once held it. The story is told by recordings, journals, reliefs and crystal memories; nobody talks to you.

Chapters: 0 Awakening (home), 1 Living Grove, 2 Lost Builders (Quarry), 3 Silent Wetlands (Marsh),
4 Forgotten Depths (Hollow), 5 Heart of the Storm, 6 The Skyheart, 7 Open Sky (no end).

## Facts

Everything that happens is counted under a name in `scripts/progress.gd`. Quests compare these numbers, so goals can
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

## Changing it

`python tools/data/make_story.py` and `make_research.py` write `data/quests.json`, `records.json` and `research.json`
from tables; the JSON files can also be edited directly. Mistakes in them are printed when the game starts.
The tool prints what everything costs and gives (now: 39 technologies cost 1330, quests give 1500, recordings 228), so everything can be researched.
