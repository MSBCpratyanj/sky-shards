"""Writes data/quests.json, data/records.json. Edit the tables here or the JSON files directly."""
import json, pathlib
OUT = pathlib.Path(__file__).resolve().parents[2] / "data"

def g(fact, text, need=1, **more):
    return {"fact": fact, "need": need, "text": text, **more}

Q = []
def q(id, kind, title, about, goals, needs=(), knowledge=0, chapter=None, after=None, **reward):
    entry = {"id": id, "kind": kind}
    if chapter is not None: entry["chapter"] = chapter
    entry.update({"title": title, "about": about, "needs": list(needs), "goals": goals})
    r = dict(reward)
    if knowledge: r = {"knowledge": knowledge, **r}
    entry["reward"] = r
    if after: entry["after"] = after
    Q.append(entry)

# --- Story ---------------------------------------------------------------
q("wake", "main", "Awakening", "You wake beside a broken spire. Something in it still hums.",
  [g("visited spire", "Look at the broken spire on your island")], knowledge=5, chapter=0, record="spire_1")
q("hands", "main", "What the Island Gives", "The spire needs material, and so do you.",
  [g("gathered wood", "Gather wood from trees", 10), g("gathered stone", "Gather stone from boulders", 6)], ["wake"], 5, 0)
q("shelter", "main", "A Place to Stay", "Nights are cooler, and not everything that walks in the dark is friendly.",
  [g("built base", "Build a foundation (build menu)"), g("built workbench", "Build a workbench"), g("built lamp", "Put up a crystal lamp", optional=True)], ["hands"], 10, 0, items={"berry": 5})
q("friend", "main", "Not Alone", "Look at a gentle creature. The card beside it says what it likes.",
  [g("tamed any", "Win over your first creature")], ["shelter"], 10, 0, record="companions")
q("spire", "main", "The Anchor Spire", "Give the spire back its strength. It once held all islands together.",
  [g("repaired spire", "Repair the spire (15 wood, 15 stone, 5 crystal)")], ["friend"], 20, 0, record="spire_2", fact="journal",
  after="The spire is awake. Your journal shows the islands now, and technologies can be researched.")

CH = [
 ("grove", 1, "The Living Grove", "Grove", "A garden that forgot how to bloom.",
  "Pull Grove home with an anchor tower, or fly there", "Turn the lenses so that the light reaches the great bloom", "Wake the Grove's soil",
  "The bloom opens. The first fragment of the Skyheart is yours."),
 ("quarry", 2, "The Lost Builders", "Quarry", "The people who raised the ruins cut their stone here.",
  "Reach Quarry", "Tune the three resonators to one note", "Clear what still poisons the stone",
  "The halls of the builders hum again. The second fragment is yours."),
 ("marsh", 3, "The Silent Wetlands", "Marsh", "The frogs stopped singing when the water turned.",
  "Reach Marsh", "Open the sluices in the order that the wall tells", "Give the Marsh clean water",
  "The water runs clear. The third fragment is yours."),
 ("hollow", 4, "The Forgotten Depths", "Hollow", "Under the stone, something still counts the hours.",
  "Reach Hollow", "Light all five relays around the pool", "Restore the crystal gardens",
  "The dormant relay shines. The fourth fragment is yours."),
 ("storm", 5, "The Heart of the Storm", "Storm", "The storm did not come to this island. It was put here, to guard something.",
  "Reach Storm", "Charge the three conductors before the storm lets go", "Calm the ground of Storm",
  "The storm bows. The fifth fragment is yours."),
]
prev = "spire"
for id, n, title, name, about, arrive, puzzle, restore, end in CH:
    q(f"{id}_1", "main", title, about, [g(f"discovered {id}", f"Sight {name}"), g(f"visited {id}", arrive)], [prev], 10, n, record=f"{id}_1")
    q(f"{id}_2", "main", f"The Ruin of {name}", "Behind the island lies what the builders left. Read what you find there.",
      [g(f"survey {id}", f"Survey a third of {name}", 34), g(f"puzzle {id}", puzzle)], [f"{id}_1"], 15, n, record=f"{id}_2")
    goals = [g(f"cleansed {id}", f"{restore}: cleanse two blighted crystals", 2), g(f"fragment {id}", "Take the fragment of the Skyheart from the core")]
    if id == "storm":
        goals.append(g("guardian storm", "Face the guardian of the storm"))
    q(f"{id}_3", "main", f"The {['First','Second','Third','Fourth','Fifth'][n-1]} Fragment", end.split(". ")[0] + ".", goals, [f"{id}_2"], 25, n, after=end, record=f"{id}_3")
    prev = f"{id}_3"
q("sky_1", "main", "Five Pieces", "The spire on your island was made to hold the Skyheart.",
  [g("fragments", "Hold all five fragments", 5), g("docked any", "Bring three islands home", 3), g("resonance any", "Wake a resonance between two islands")], [prev], 30, 6)
q("sky_2", "main", "The Frame", "The Skyheart needs a frame, and a steady flow of energy.",
  [g("frame", "Raise the frame at the spire (40 stone, 20 crystal, 20 wood)"), g("spire powered", "Connect the spire to a working energy network")], ["sky_1"], 30, 6)
q("sky_3", "main", "The Skyheart", "One guardian is left. It was made to stop exactly this, once, when it was the wrong thing to do.",
  [g("guardian skyheart", "Convince the last guardian"), g("skyheart", "Put the Skyheart together")], ["sky_2"], 100, 6, record="skyheart",
  after="The sky holds together again. What you do with it is up to you.")
q("after_1", "main", "Open Sky", "The islands are yours to shape. Rare lands drift by more often now.",
  [g("wrecks", "Explore drifting wrecks", 3), g("islands restored", "Restore all five islands", 5), g("species tamed", "Befriend 24 species", 24)], ["sky_3"], 100, 7)

# --- Learning ------------------------------------------------------------
q("t_ride", "tutorial", "In the Saddle", "A workbench makes saddles. Each fits one species.", [g("rode any", "Ride a creature")], ["friend"], 10)
q("t_research", "tutorial", "Knowing How", "Open the journal and spend what you know.", [g("techs", "Research a technology")], ["spire"], 10)
q("t_dock", "tutorial", "Hook and Chain", "An anchor tower pulls islands to your shore.", [g("built anchor_tower", "Build an anchor tower"), g("docked any", "Pull an island home")], ["shelter"], 15)
q("t_plan", "tutorial", "Reading the Sky", "The journal's sky page shows what drifts by and when.", [g("visitor boarded", "Set foot on something that only passes by")], ["spire"], 10)

# --- Exploring -----------------------------------------------------------
q("d_all", "discovery", "Five Shadows", "Look around from high ground.", [g("islands discovered", "Sight all five islands", 5)], ["spire"], 20)
for id, name in [("grove","Grove"),("quarry","Quarry"),("marsh","Marsh"),("hollow","Hollow"),("storm","Storm")]:
    q(f"d_{id}", "discovery", f"{name}, All of It", f"There is more on {name} than one walk shows.", [g(f"survey {id}", f"Survey {name} completely", 100)], [f"{id}_1"], 25)
q("d_home", "discovery", "Knowing Home", "You have walked past some of it every day.", [g("survey home", "Survey your home island completely", 100)], ["wake"], 15)
q("d_currents", "discovery", "Rivers of Air", "Rings of light mark where the wind is strong enough to carry.", [g("rings", "Fly through ten current rings", 10)], ["spire"], 15)
q("d_race", "discovery", "Faster than the Wind", "Every current has a time to beat.", [g("races", "Finish a current in time", 3)], ["d_currents"], 30)

# --- Collecting ----------------------------------------------------------
q("k_records", "collection", "Voices", "The builders left recordings in all their ruins.", [g("records", "Find ten records", 10)], ["spire"], 20)
q("k_records2", "collection", "The Whole Story", "Some of it is only told by those who drift past.", [g("records", "Find twenty records", 20)], ["k_records"], 50)
q("k_species", "collection", "Naturalist", "See them in the wild.", [g("species seen", "Meet twelve species", 12)], ["friend"], 20)
q("k_species2", "collection", "All That Walks and Flies", "", [g("species seen", "Meet all 24 species", 24)], ["k_species"], 50)
q("k_friends", "collection", "Many Friends", "", [g("species tamed", "Befriend eight species", 8)], ["friend"], 30)

# --- Creatures -----------------------------------------------------------
q("c_young", "creature", "New Life", "Two grown up creatures of a kind, happy and fed.", [g("bred any", "Let two friends have young")], ["friend"], 15)
q("c_master", "creature", "Mastery", "Creatures get better at what they are made for by doing it.", [g("mastery", "Reach a first mastery")], ["friend"], 20)
q("c_master2", "creature", "Old Hands", "", [g("masters", "Bring three friends to full mastery", 3)], ["c_master"], 60)
q("c_send", "creature", "Off They Go", "Friends can travel without you. The journal sends them.", [g("expeditions", "Complete three expeditions", 3)], ["spire"], 25)
q("c_outpost", "creature", "A Light Out There", "", [g("outposts", "Found an outpost on a far island")], ["c_send"], 30)

# --- Building ------------------------------------------------------------
q("b_house", "building", "Four Walls", "", [g("built wall", "Build walls", 6), g("built roof", "Build roofs", 4), g("built doorway", "Build a doorway")], ["shelter"], 10)
q("b_energy", "building", "First Light", "Generators, relays and machines find each other when they stand close enough.", [g("powered any", "Power a device")], ["spire"], 20)
q("b_grid", "building", "Humming Home", "", [g("powered most", "Run six devices in one network", 6)], ["b_energy"], 40)

# --- Restoring -----------------------------------------------------------
q("r_first", "restoration", "Green Again", "Plant, cleanse and mend. Creatures that farm or heal help when they work there.", [g("islands restored", "Restore an island")], ["grove_1"], 30)
q("r_all", "restoration", "A Living Sky", "", [g("islands restored", "Restore all five islands", 5)], ["r_first"], 80)
q("r_plants", "restoration", "Gardener", "", [g("planted any", "Plant twenty native plants", 20)], ["spire"], 20)
q("r_resonance", "restoration", "In Tune", "Two docked islands with awake cores can help each other.", [g("resonance any", "Wake three resonances", 3)], ["sky_1"], 40)

# --- Technology and events -------------------------------------------------
q("e_ten", "technology", "Well Read", "", [g("techs", "Know twelve technologies", 12)], ["t_research"], 30)
q("v_events", "event", "Something in the Air", "Follow the lights when something unusual happens.", [g("events", "Take part in three island events", 3)], ["spire"], 20)
q("v_guardians", "event", "What the Builders Left Behind", "Each ruin has a guardian. None of them is evil.", [g("guardians", "Calm four guardians", 4)], ["grove_2"], 60)
q("v_wrecks", "event", "Driftwood", "", [g("wrecks", "Explore a drifting wreck")], ["t_plan"], 20)

R = []
def rec(id, kind, place, title, text, knowledge=4):
    R.append({"id": id, "kind": kind, "place": place, "title": title, "text": text, "knowledge": knowledge})

rec("spire_1", "recording", "home", "Under the Spire", "\"...if anyone hears this: the heart broke at the third bell. We felt it in our teeth before we heard it. Stay near the spire. It remembers how to hold on.\"")
rec("companions", "journal", "home", "On Companions", "We never owned them. The Mossbacks came for the shade, the Skyrills for the crumbs, and stayed because we listened. Write that down, Ivo said, or they will think we were clever.")
rec("spire_2", "recording", "home", "What the Anchor Is", "\"The chains are only for show. It is the note that holds an island. Five islands, five voices, one heart to keep them in tune. Now there are five pieces, and nobody singing.\"")
rec("home_1", "crystal", "home", "The Long Stairs", "A memory in crystal: children running down steps that no longer exist, towards a bridge that ends in the air.")
rec("home_2", "relief", "home", "Relief of the Five", "Five figures hold a ring. One plants, one builds, one pours, one listens, one looks up. The ring is whole.")
rec("grove_1", "journal", "grove", "The Gardener's Book", "Day 9 after. The bloom has closed. I have turned the lenses, but alone I cannot hold three and watch the fourth. The Rootlings sit around it and wait. So do I.")
rec("grove_2", "recording", "grove", "Light as Water", "\"You do not push light. You offer it a way. Lens to lens to lens, and at the end something opens.\"")
rec("grove_3", "crystal", "grove", "First Fragment", "Warm. It remembers leaves. For a moment you know the name of every plant on this island.", 6)
rec("grove_4", "relief", "grove", "The One Who Plants", "A figure kneels, and where the hands touch the ground, the stone itself is carved as moss.")
rec("grove_5", "journal", "grove", "Root Guardian", "We made it of old wood and patience. It does not guard the fragment from thieves. It guards the garden from hurry.")
rec("quarry_1", "journal", "quarry", "Foreman's Slate", "Load 212: six blocks for the ring. The Shardbacks pull better when someone hums. Nobody can say why. Everybody hums.")
rec("quarry_2", "recording", "quarry", "One Note", "\"Turn one, and its neighbour turns as well, the way a crowd turns its head. Do not fight it. Count.\"")
rec("quarry_3", "crystal", "quarry", "Second Fragment", "Heavy. It remembers weight, and hands, and that no block was ever dropped.", 6)
rec("quarry_4", "relief", "quarry", "The One Who Builds", "A figure carries a stone twice its size. A child walks beside it and touches the stone with one finger, helping.")
rec("quarry_5", "journal", "quarry", "The Last Order", "Order cancelled. The ring in the sky is finished, and it cracked on the same evening. We went up to look. Some of us are still up there.")
rec("marsh_1", "journal", "marsh", "Water Log", "Clear. Clear. Clear. Violet at the third gate. Clear. Violet. Violet. No frogs tonight.")
rec("marsh_2", "recording", "marsh", "Opening Song", "\"First the open eye, then the leaf, then the eye again, and last of all the stone. My mother sang it. I open the gates with my eyes shut.\"")
rec("marsh_3", "crystal", "marsh", "Third Fragment", "Cool. It remembers rain, and everything the rain has touched.", 6)
rec("marsh_4", "relief", "marsh", "The One Who Pours", "Water runs from a figure's hands into the mouths of small animals. The figure looks tired and content.")
rec("marsh_5", "journal", "marsh", "The Keeper in the Pool", "It comes up when the gates are tried by strangers. It hates the violet water more than strangers. Remember that.")
rec("hollow_1", "journal", "hollow", "Descent", "We leave lamps for the Lanternmoths and they leave light for us. It is the oldest contract we have, and nobody ever signed it.")
rec("hollow_2", "recording", "hollow", "Five Relays", "\"Touch one and it wakes its neighbours, or puts them to sleep. It has moods. All five, together, and the depths can speak to the sky.\"")
rec("hollow_3", "crystal", "hollow", "Fourth Fragment", "Silent. It remembers the dark before there were islands, and does not mind it.", 6)
rec("hollow_4", "relief", "hollow", "The One Who Listens", "A figure with closed eyes lays an ear against the ground. Far below, something is carved so small that you need light from the side to see it: a heart.")
rec("hollow_5", "journal", "hollow", "Counting", "The great relay counts. It has counted every night since. We asked what it is counting to. It said: company.")
rec("storm_1", "journal", "storm", "Why There Is a Storm", "We put the storm here ourselves. If the heart ever breaks, we said, let the last piece be hard to reach. We thought we were being careful.")
rec("storm_2", "recording", "storm", "Conductors", "\"The lightning does not want you. It wants the ground. Give it a better way down, three times, quickly, and it will thank you.\"")
rec("storm_3", "crystal", "storm", "Fifth Fragment", "Bright. It remembers falling, and being caught.", 6)
rec("storm_4", "relief", "storm", "The One Who Looks Up", "The last figure has no tool. It points. The others are all looking where it points.")
rec("storm_5", "journal", "storm", "The Bird of Rings", "It circles because it was told to circle. If you ever meet it, do not fight it. Let it land.")
rec("skyheart", "crystal", "home", "The Skyheart", "It was never one thing. It was five that agreed. You can hear them now, all the time, just under the wind.", 20)
rec("wreck_station", "recording", "wreck", "Research Station Teal", "\"Sample forty: singing. Sample forty-one: also singing. We are not studying the crystals any more. I think it is the other way round.\"")
rec("wreck_transport", "journal", "wreck", "Cargo List", "Seeds, six kinds. Rope. One Honeydrift, which is not cargo, and has made this very clear.")
rec("wreck_platform", "recording", "wreck", "Platform Nine", "\"The lights went out one island at a time, and we could count them. Then somebody lit a lamp. Then somebody else. We counted those too.\"")
rec("wreck_settlement", "journal", "wreck", "The Table", "We set the table every evening for everyone who left. It is not sad. It is only that there should be a place for them.")
rec("wreck_garden", "crystal", "wreck", "A Garden Adrift", "Nobody planted this. The wind brought it seed by seed, and it has been going round the sky ever since.")
rec("outpost_1", "journal", "far", "From the Far Isles", "Your friends found a cairn, and under it a note: \"If you can read this, the islands are close enough to visit again. Good.\"")
rec("guardian_1", "relief", "ruins", "On Guardians", "Six guardians were made, and all of them were given the same order: until someone comes who mends things.")

# Relics: small things hidden beside the ruins.
rec("relic_grove", "relic", "grove", "The Seed That Waits", "A golden seed, warm to the touch. The gardeners carried one each and never planted it: \"In case we have to begin again.\"", 10)
rec("relic_quarry", "relic", "quarry", "Plumb Line", "A gold weight on nothing at all. It still hangs straight down, wherever you hold it. The builders trusted it more than their eyes.", 10)
rec("relic_marsh", "relic", "marsh", "Cup of the First Rain", "It is never quite empty. On its rim, in very small letters: \"Pass it on.\"", 10)
rec("relic_hollow", "relic", "hollow", "Miner's Lamp", "The flame is a splinter of crystal. It gets brighter when somebody else is near.", 10)
rec("relic_storm", "relic", "storm", "Feather of Gold", "From a wing that was never built. A note says: \"Let it be a bird, then. Something that enjoys the job.\"", 10)

pathlib.Path(OUT/"quests.json").write_text("[\n" + ",\n".join("  " + json.dumps(x, ensure_ascii=False) for x in Q) + "\n]\n", encoding="utf8")
pathlib.Path(OUT/"records.json").write_text("[\n" + ",\n".join("  " + json.dumps(x, ensure_ascii=False) for x in R) + "\n]\n", encoding="utf8")
print(len(Q), "quests,", len(R), "records")
