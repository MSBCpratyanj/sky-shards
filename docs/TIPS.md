# Tips

Short hints that show themselves once each, at the moment when they are of use: before the first night, when hungry with food in the
bag, beside the first creature, after the first tower. The card stands in the lower left corner for 9 to 16 seconds.

- One at a time, with at least 75 seconds between two, or 12 for those that cannot wait (hurt, hungry, night, supply pod ...).
- Never in a fight, asleep, over the list of keys, on a page or while an island is pulled. If a fight begins, a tip that was hardly
  read comes again later.
- Journal, page **Tips**: a short guide for each of the 9 themes, and every tip that was seen, to read again.
- Esc, Graphics, Interface, **Tips** turns them off. What was seen is kept with the home.
- While a home is made, a picture shows its name, its last view and one of the tips.

## A new tip

A line in `tips` of `data/tips.json`; no code. The order matters: of those that fit now the first one comes.

```
{"id": "crate", "topic": "build", "title": "What crates are good for", "text": "... {use} ...",
 "when": [{"fact": "built crate"}], "unless": [{"value": "stone_parts", "least": 50}], "soon": true, "anytime": true}
```

| Field | Meaning |
|---|---|
| `topic` | one of `guides`: `start`, `body`, `fight`, `build`, `friends`, `sky`, `weather`, `mind`, `far` |
| `title`, `text` | at most 26 and 170 letters. `{use}`, `{journal}`, `{hook}` ... become the keys that the player has chosen (names in `scripts/core/keys.gd`) |
| `when` | all of these conditions have to be true |
| `unless` | none of these: usually that the player knows it already |
| `soon` | cannot wait for its turn and the long pause |
| `anytime` | makes sense without its moment, so it may stand on the loading picture |

| Condition | True when |
|---|---|
| `{"fact": "built crate", "least": 1}` | a fact of `progress.gd` has this number; all facts: [STORY_AND_PROGRESSION.md](STORY_AND_PROGRESSION.md) |
| `{"item": "meat", "least": 3}` | that many are in the bag |
| `{"tech": "glider"}` | the technology is known |
| `{"seen": "crate"}` | another tip was shown |
| `{"event": "gate opened", "within": 20}` | it happened in the last 20 seconds |
| `{"value": "health", "most": 0.4}` | a number of the moment, see below |

`least` is 1 if it is left out. `most` can be used with each of them, alone or with `least`. What is unknown is never true.

| Values | |
|---|---|
| 0 to 1 | `health`, `breath`, `fed`, `food` (something to eat is there), `friend_food` (the hungriest), `friend_load` (the fullest) |
| yes = 1 | `swimming`, `running`, `hook` (it finds a hold), `edge` (of home), `away` (on another island), `ruin`, `rain`, `storm`, `wind`, `visitor`, `pod`, `can_learn`, `pairs`, `friend_hurt`, `isle` (of the outer sky), `climate` (that harms here), `door` (of a dungeon), `halls` (in one) |
| numbers | `minutes` (played here), `idle` (minutes since a quest), `hour`, `to_night` (hours), `air` (seconds of falling), `friends`, `wild_near`, `friend_points`, `carried`, `bags`, `charms`, `level`, `eaten`, `cooked`, `hits`, `falls`, `stone_parts`, `crystal_parts`, `item <id>` |

## For a new system

Mostly nothing is needed: count what happens with `progress.note("visited dungeon")` and use that fact. Otherwise:

```gdscript
main.tips.values["boss_awake"] = func() -> float: return 1.0 if boss.awake else 0.0 # asked twice a second at most
main.tips.happened("gate opened")   # for {"event": ...}
main.tips.tell("gate")              # shows it now, whatever its conditions say
```

A new theme is an entry in `guides` with `id`, `name`, `picture` (of `assets/pictures/`) and `text`, one paragraph for each line.

## Files

| File | Content |
|---|---|
| `data/tips.json` | all tips and guides, pauses, how long a card stays (`stays`: seconds, and seconds for each letter) |
| `scripts/progress/tips.gd` | when: conditions, pauses, fights, saving (`main.tips`) |
| `scripts/ui/hud_tip.gd` | the card |
| `scripts/ui/journal/tips.gd` | the page of the journal |
| `scripts/ui/loading.gd` | the picture while a home is made |

In tests and pictures nothing shows itself (`tips.quiet`), and the game starts without the picture.
Test: `test_tips.gd` (headless; also checks every line of the file and that the card covers nothing in 9 sizes). Pictures: `shot_tips.gd`.
