# Sky Shards: before and after

## 1. New look
![New look](1_new_look.png)

## 2. From blocks to building parts
![Blocks to parts](2_blocks_to_parts.png)

## 3. Pulling islands home
![Island pulling](3_island_pulling.png)

![An island on the chain](islands_pulling.png)

## 4. Saving: what you see after starting again
![Saving](4_saving.png)

## 5. Pufflings
![Pufflings](5_pufflings.png)

![Close](puffling_close.png)

![By night](puffling_night.png)

## 6. Riding, flying and the night
![Riding, flying and the night](6_riding.png)

![Flying](beasts_flying.png)

![A Gloomfang by night](beasts_night.png)

## 7. The 24 creatures
![The 24 creatures](7_creatures.png)

Each one without a saddle, with it, and ridden:

![Friendly 1](7_friendly_1.jpg)
![Friendly 2](7_friendly_2.jpg)
![Hostile 1](7_hostile_1.jpg)
![Hostile 2](7_hostile_2.jpg)

The large pictures are in [creatures](creatures).

The single pictures without labels are in this folder too (`*_before.png`, `*_after.png`).

## Adding the next step

Take the "before" picture **before** changing anything, then the same view afterwards, and join them:

```
python tools/before_after.py before.png after.png docs/showcase/8_name.png "8. Title"
```

`tests/shot_showcase.gd` takes the house and island pictures again (run it with `tools/run_hidden.ps1`).

`tests/shot_creatures.gd` and `tests/shot_group.gd` take the creature pictures, `tools/creature_sheets.py` joins them.
