extends RefCounted
## The 24 species of data/species.json, and everything that follows from them: names of rarities,
## progress a food gives, prices of saddles.

const PATH := "res://data/species.json"
const RARITIES := ["common", "uncommon", "rare", "epic", "legendary"]
const RARITY_COLOR := { "common": Color("c9d2dc"), "uncommon": Color("7fdc9a"), "rare": Color("6fb8ff"), "epic": Color("cf93ff"), "legendary": Color("ffc45c") }
const TIERS := ["Basic", "Reinforced", "Advanced"]
## What each better saddle adds to the one before, as a part of the value (see record.gd).
const TIER_BONUS := { "speed": 0.04, "stamina": 0.15, "carry": 0.15 }
## What a kind is good at, in words. record.gd, work.gd and creatures.gd carry it out.
const WORKS := {
	"wood": "gathers wood", "stone": "gathers stone", "crystal": "gathers crystal", "farm": "tends berry bushes and garden beds", "heal": "heals friends at work",
	"make": "makes things at work", "haul": "carries half as much again when it transports", "scout": "finds things while it patrols",
	"guard": "hits harder when it defends, patrols or guards", "hunt": "brings home more from what it beats",
}
const FOODS := ["berry", "honey", "meat", "fiber", "crystal", "stone", "wood", "balm"]
const EXTRAS := { "armor": "armor_plates", "bags": "cargo_bags", "decor": "ornaments" } ## what is worn -> the item it is made from

static var _all := {}
static var _order: Array[String] = []


static func all() -> Dictionary:
	if _all.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if not data is Array:
			push_error("Species: cannot read " + PATH)
			return {}
		for info: Dictionary in data:
			_all[info["id"]] = info
			_order.append(info["id"])
	return _all


static func order() -> Array[String]:
	all()
	return _order


static func get_info(id: String) -> Dictionary:
	return all().get(id, {})


static func hostile(info: Dictionary) -> bool:
	return info.get("hostile", false)


static func rank(info: Dictionary) -> int:
	return RARITIES.find(info["rarity"])


## "Gathers wood, carries half..." for the creature page.
static func good_at(info: Dictionary) -> String:
	var parts := PackedStringArray()
	for job: String in info["work"]:
		parts.append(WORKS[job])
	var text := ", ".join(parts)
	return text.left(1).to_upper() + text.substr(1)


## Whether it has something to do when it is told to work at the base.
static func works_at_base(info: Dictionary) -> bool:
	return ["farm", "heal", "make"].any(func(job: String) -> bool: return job in info["work"])


static func tier_text(tier: int) -> String:
	return "" if tier < 1 else "+%d %% speed, +%d %% stamina and load" % [roundi(TIER_BONUS["speed"] * tier * 100.0), roundi(TIER_BONUS["stamina"] * tier * 100.0)]


## What a saddle of this tier costs. Better ones are made from the one before.
static func saddle_price(id: String, tier: int) -> Dictionary:
	var price: Dictionary = get_info(id)["saddle"]["price"].duplicate()
	if tier == 1:
		return { "stone": 6 + 2 * rank(get_info(id)), "hide": 2, "wood": 4 }
	if tier == 2:
		return { "crystal": 5 + 2 * rank(get_info(id)), "chitin": 2, "honey": 1 }
	return price


## The rider level that is needed to make it, see creatures.gd.
static func saddle_level(id: String, tier: int) -> int:
	return int(get_info(id)["saddle"]["level"]) + tier * 2


static func food_of(info: Dictionary) -> String:
	var best := ""
	for food: String in info["food"]:
		if food != "balm" and (best == "" or info["food"][food] > info["food"][best]):
			best = food
	return best


static func title(word: String) -> String:
	return word.replace("_", " ").capitalize()


## Whether its model is there. A species without one does not appear in the world.
static func has_model(id: String) -> bool:
	return ResourceLoader.exists("res://assets/creatures/%s/%s.glb" % [id, id])
