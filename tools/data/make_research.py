"""Writes data/research.json. `gives` are shares added to a value (see progress.gd bonus());
`parts` and `recipes` name what is unlocked: those carry the same id in their "tech" field."""
import json, pathlib
DATA = pathlib.Path(__file__).resolve().parents[2] / "data"

CATS = [("survival","Survival","ff9a5a"),("construction","Construction","d9b98a"),("agriculture","Agriculture","8fdc7a"),
        ("creatures","Creature care","ff8fb8"),("exploration","Exploration","7fd0ff"),("crystal","Crystal energy","5ff0e0"),
        ("automation","Automation","c0a5ff"),("anchor","Anchors and islands","ffd45e"),("environment","Environment","9fe8c8")]
T = []
def t(id, cat, name, about, cost, needs=(), quest=None, price=None, gives=None, parts=(), recipes=(), does=None):
    e = {"id": id, "category": cat, "name": name, "about": about, "cost": cost, "needs": list(needs)}
    if quest: e["quest"] = quest
    if price: e["price"] = price
    if gives: e["gives"] = gives
    if parts: e["parts"] = list(parts)
    if recipes: e["recipes"] = list(recipes)
    if does: e["does"] = does
    T.append(e)

t("foraging","survival","Careful Hands","Take a fifth more from every tree, boulder and bush.",10,gives={"gather":0.2})
t("trail_food","survival","Trail Rations","A meal that heals more than berries do.",15,["foraging"],recipes=["ration"])
t("stout_heart","survival","Stout Heart","A quarter more health.",30,["trail_food"],gives={"health":0.25})
t("soft_landing","survival","Safe Pockets","Falling off an island costs half as much.",25,["foraging"],gives={"keep":0.5})
t("healing","survival","Marsh Medicine","A tonic that heals fully and ends poison.",45,["trail_food"],"marsh_3",recipes=["tonic"])

t("joinery","construction","Fine Joinery","Arches and planters for wooden and stone homes.",15,parts=["arch","planter"])
t("reinforced","construction","Crystal Cores","Pillars with a crystal core, as the builders made them.",35,["joinery"],"quarry_3",parts=["pillar"])
t("storage","construction","Deep Storage","A vault that takes over what you would lose in a fall.",40,["joinery"],parts=["vault"],gives={"keep":0.25})
t("stormproof","construction","Storm Rods","A lightning rod keeps bolts away from everything around it and turns them into energy.",60,["reinforced"],"storm_3",parts=["storm_rod"])

t("seeds","agriculture","Seed Keeping","Make seedlings of native plants for restoring islands.",10,recipes=["seedling"])
t("compost","agriculture","Rich Soil","What you gathered grows back a third faster.",25,["seeds"],"grove_1",gives={"regrow":0.33})
t("greenhouse","agriculture","Garden Beds","A bed that grows berries and fiber by itself. Water makes it faster.",35,["seeds"],"grove_3",parts=["garden_bed"])
t("irrigation","agriculture","Irrigation","Beds bring half as much again.",45,["greenhouse"],"marsh_3",gives={"farm":0.5})

t("kinship","creatures","Kinship","Trust grows a fifth faster.",15,gives={"trust":0.2})
t("training","creatures","Patient Training","Creatures learn a quarter faster, and so does their mastery.",30,["kinship"],gives={"creature_xp":0.25,"mastery":0.25})
t("travellers","creatures","Travellers","One more expedition can be away at a time.",30,["kinship"],gives={"expeditions":1})
t("scouts","creatures","Pathfinders","Expeditions return a quarter sooner.",45,["travellers"],gives={"expedition_time":0.25})
t("outposts","creatures","Outposts","Creatures can keep a camp on a far island.",40,["travellers"],does="Outposts can be founded")

t("surveying","exploration","Surveying","See what is worth looking at from half as far again.",10,gives={"survey":0.5})
t("glider","exploration","Glider","Hold the jump key in the air to glide on foot.",35,["surveying"],"grove_1",price={"wood":10,"fiber":8},does="Glide on foot")
t("wind_reading","exploration","Wind Reading","Sky currents carry you a third faster.",30,["surveying"],gives={"current":0.33})
t("forecast","exploration","Forecast","The sky page shows the weather and events two days ahead.",25,["surveying"],gives={"forecast":2})
t("flight_gear","exploration","Flight Gear","Flying costs a quarter less stamina, and storms push less.",60,["wind_reading"],"storm_3",gives={"flight":0.25,"wind_guard":0.5})

t("sparks","crystal","First Sparks","A crystal generator, a relay and lamps that need energy.",15,parts=["generator","relay","energy_lamp"])
t("cells","crystal","Crystal Cells","Store energy for the night.",30,["sparks"],parts=["battery"])
t("sunleaf","crystal","Sun Leaf","A collector that lives on daylight alone.",35,["sparks"],"grove_3",parts=["sun_leaf"])
t("resonant_core","crystal","Resonant Cores","Everything that makes energy makes a quarter more.",55,["cells"],"hollow_3",gives={"energy":0.25})

t("windcatcher","crystal","Wind Catcher","A wheel that turns the wind into energy, most of all in bad weather.",30,["sparks"],"d_currents",parts=["wind_catcher"])
t("bench","crystal","Crystal Bench","A workbench on the network: everything costs a quarter less there.",35,["cells"],parts=["crystal_bench"])
t("machines","automation","Small Machines","A crusher that turns stone into crystal dust, bit by bit.",35,["sparks"],"quarry_3",parts=["crusher"])
t("lift","automation","Sky Lift","A platform that carries you three floors up and down.",30,["sparks"],parts=["lift"])
t("harvester","automation","Harvester","Gathers what stands around it while it has energy.",50,["machines"],parts=["harvester"])
t("hauling","automation","Efficient Work","Creatures work a quarter faster at base.",40,["machines"],gives={"work":0.25})

t("anchor_reach","anchor","Longer Chains","Anchor towers reach a third further.",20,gives={"anchor_reach":0.33})
t("anchor_winch","anchor","Strong Winch","Islands arrive in half the time and for a fifth less.",40,["anchor_reach"],"quarry_3",gives={"anchor_speed":1.0,"anchor_price":0.2})
t("attunement","anchor","Attunement","Resonance between islands is half as strong again.",60,["anchor_winch"],"hollow_3",gives={"resonance":0.5})
t("skygate","anchor","Sky Gate","A gate of the old kind for your home. It leads to the isles of the outer sky.",25,quest="grove_3",parts=["skygate"])

t("restoration","environment","Restoration","Planting and cleansing heal an island a third more.",20,["seeds"],gives={"restore":0.33})
t("purifier","environment","Purifier","A device that slowly heals the island it stands on.",45,["restoration","sparks"],"marsh_3",parts=["purifier"])
t("skyheart_lore","environment","Voices of the Heart","Everything grows back faster, and rare visitors drift by twice as often.",80,["attunement"],"sky_3",gives={"regrow":0.33,"visitors":1.0})

(DATA/"research.json").write_text('{\n"categories": ' + json.dumps([{"id":a,"name":b,"color":c} for a,b,c in CATS]) + ',\n"techs": [\n' + ",\n".join("  "+json.dumps(x) for x in T) + "\n]}\n", encoding="utf8")
# Checks: ids unique, needs exist, quests exist, total price against what the game gives.
ids=[x["id"] for x in T]; assert len(ids)==len(set(ids))
quests=json.loads((DATA/"quests.json").read_text(encoding="utf8")); q={x["id"] for x in quests}
for x in T:
    assert all(n in ids for n in x["needs"]), x["id"]
    assert x.get("quest") is None or x["quest"] in q, x["id"]
records=json.loads((DATA/"records.json").read_text(encoding="utf8"))
main=sum(x["reward"].get("knowledge",0) for x in quests if x["kind"]=="main")
print(len(T),"techs cost",sum(x["cost"] for x in T),"| story gives",main,"| quests",sum(x["reward"].get("knowledge",0) for x in quests),"| records",sum(x["knowledge"] for x in records))
