extends RefCounted
## Who a creature is: everything about it that is kept in the save, wild or tamed. It knows no
## nodes. creature.gd shows it in the world, creatures.gd owns all of them.

const Species = preload("res://scripts/creatures/species.gd")
const Save = preload("res://scripts/saves/save_game.gd")

const BABY := 0.34 ## growth below this
const MOST_LEVEL := 30
const SKILLS := ["health", "stamina", "damage", "speed", "carry"]
const TASKS := ["follow", "stay", "patrol", "defend", "passive", "gather", "transport", "work", "return", "power", "guard"]
const MUTATIONS := {
	"": { "name": "", "chance": 0.0 },
	"albino": { "name": "Snow", "shift": Vector3(0.0, 0.12, 1.45), "boost": { "stamina": 1.1 } },
	"shadow": { "name": "Shadow", "shift": Vector3(0.02, 0.7, 0.42), "boost": { "damage": 1.1 } },
	"golden": { "name": "Golden", "shift": Vector3(-0.45, 1.35, 1.2), "boost": { "carry": 1.2 } },
	"prismatic": { "name": "Prismatic", "shift": Vector3(0.5, 1.45, 1.1), "boost": { "speed": 1.08, "health": 1.1 } },
}

var uid := ""
var species := ""
var info: Dictionary
var name := ""
var tamed := false ## belongs to the player
var female := true
var level := 1
var xp := 0.0
var points := 0 ## skill points to give out
var skills := { "health": 0, "stamina": 0, "damage": 0, "speed": 0, "carry": 0 }
var genes := { "health": 1.0, "stamina": 1.0, "damage": 1.0, "speed": 1.0, "carry": 1.0 }
var hue := 0.0
var shade := 1.0
var mutation := ""
var size := 1.0
var growth := 1.0
var health := 1.0
var stamina := 1.0
var hunger := 80.0 ## 100 = full
var happiness := 60.0
var trust := 0.0
var loyalty := 0.0
var progress := 0.0 ## of taming, 0..100
var effect := 100.0 ## taming effectiveness; harm and bad food lower it
var saddle := {} ## { uid, species, tier, wear } or empty
var worn := { "armor": false, "bags": false, "decor": false }
var bag := {} ## resource -> amount
var task := "follow"
var gathers := "" ## what it looks for when the task is "gather"
var passive := false ## never fights
var home := Vector3.INF
var place := Vector3.INF ## last known, for the save
var yaw := 0.0
var island := "home"
var parents: Array = []
var rest := 0.0 ## seconds until it can have young again
var rank := 0 ## of its mastery; companions.gd knows it and keeps it
var might := 0.0 ## what the mastery adds to its blows
var dead_for := 0.0 ## a friend that was knocked out recovers at home


static func make(id: String, own_uid: String, rng: RandomNumberGenerator, at_level := 1) -> RefCounted:
	var r = load("res://scripts/creatures/record.gd").new()
	r.uid = own_uid
	r.species = id
	r.info = Species.get_info(id)
	r.female = rng.randf() < 0.5
	r.level = clampi(at_level, 1, MOST_LEVEL)
	for skill: String in SKILLS:
		r.genes[skill] = snappedf(rng.randf_range(0.88, 1.14), 0.01)
	r.hue = snappedf(rng.randfn(0.0, 0.028), 0.001)
	r.shade = snappedf(rng.randf_range(0.92, 1.1), 0.01)
	r.size = snappedf(rng.randf_range(0.93, 1.06), 0.01)
	if rng.randf() < 0.03:
		r.mutation = MUTATIONS.keys()[rng.randi_range(1, 4)]
	r.health = r.most("health")
	r.stamina = r.most("stamina")
	r.happiness = 60.0
	r.hunger = rng.randf_range(45.0, 85.0)
	return r


## Young one of two parents: each gene comes from one of them, sometimes a little better or worse.
static func child(mother: RefCounted, father: RefCounted, own_uid: String, rng: RandomNumberGenerator) -> RefCounted:
	var r = make(mother.species, own_uid, rng, 1)
	for skill: String in SKILLS:
		r.genes[skill] = snappedf(clampf((mother if rng.randf() < 0.5 else father).genes[skill] + rng.randf_range(-0.03, 0.05), 0.8, 1.45), 0.01)
	r.hue = snappedf(lerpf(mother.hue, father.hue, rng.randf()) + rng.randfn(0.0, 0.012), 0.001)
	r.shade = snappedf(lerpf(mother.shade, father.shade, rng.randf()), 0.01)
	r.size = snappedf(clampf(lerpf(mother.size, father.size, rng.randf()) + rng.randf_range(-0.02, 0.02), 0.9, 1.12), 0.01)
	var handed: String = [mother.mutation, father.mutation][rng.randi() % 2]
	r.mutation = handed if handed != "" and rng.randf() < 0.5 else (MUTATIONS.keys()[rng.randi_range(1, 4)] if rng.randf() < 0.08 else "")
	r.growth = 0.02
	r.tamed = true
	r.trust = 70.0
	r.loyalty = 60.0
	r.progress = 100.0
	r.parents = [mother.name, father.name]
	r.health = r.most("health")
	r.stamina = r.most("stamina")
	return r


func title() -> String:
	return name if name != "" else info["name"]


func full_name() -> String:
	var kind: String = MUTATIONS[mutation]["name"]
	return (kind + " " if kind != "" else "") + info["name"]


## Rare colours make a creature rarer than its species.
func rarity() -> String:
	return Species.RARITIES[mini(Species.rank(info) + (1 if mutation != "" else 0) + (1 if mutation == "prismatic" else 0), 4)]


func stage() -> String:
	return "Baby" if growth < BABY else ("Juvenile" if growth < 1.0 else "Adult")


func adult() -> bool:
	return growth >= 1.0


## How large it is drawn, 1 = the adult size of its species.
func scale() -> float:
	return size * lerpf(0.34, 1.0, smoothstep(0.0, 1.0, growth))


## A skill as every page shows it.
func whole(skill: String) -> int:
	return roundi(most(skill))


## The value of a skill now: base x genes x level x skill points x age x saddle and mood.
func most(skill: String) -> float:
	var base: float = 1.0 if skill == "speed" else float(info[skill])
	var value := base * float(genes[skill]) * float(MUTATIONS[mutation].get("boost", {}).get(skill, 1.0))
	value *= 1.0 + float(Species.TIER_BONUS.get(skill, 0.0)) * int(saddle.get("tier", 0))
	if skill == "speed":
		value *= 1.0 + 0.015 * int(skills[skill])
		return value * (1.0 if hunger > 0.0 else 0.8) * lerpf(0.75, 1.0, growth)
	value *= 1.0 + 0.04 * (level - 1) + 0.08 * int(skills[skill])
	value *= lerpf(0.25, 1.0, growth)
	if skill == "carry" and worn["bags"]:
		value *= 1.5
	if skill == "carry" and task == "transport" and "haul" in info["work"]:
		value *= 1.5
	if skill == "damage" and tamed and task in ["defend", "patrol", "guard"] and "guard" in info["work"]:
		value *= 1.3
	if skill == "damage" and tamed:
		value *= lerpf(0.75, 1.15, loyalty / 100.0) * (1.0 + might)
	return value


func load_weight() -> float:
	var sum := 0.0
	for resource: String in bag:
		sum += bag[resource]
	return sum


func room() -> int:
	return maxi(floori(most("carry") - load_weight()), 0)


## Puts something into its bag. Returns how much did not fit.
func stow(resource: String, amount: int) -> int:
	var fits := mini(amount, room())
	if fits > 0:
		bag[resource] = int(bag.get(resource, 0)) + fits
	return amount - fits


func needed_xp() -> float:
	return 30.0 * pow(level, 1.35)


## Returns how many levels it gained.
func learn(amount: float) -> int:
	if level >= MOST_LEVEL or amount <= 0.0:
		return 0
	xp += amount
	var gained := 0
	while xp >= needed_xp() and level < MOST_LEVEL:
		xp -= needed_xp()
		level += 1
		points += 1
		gained += 1
	if gained > 0:
		health = most("health")
	return gained


func improve(skill: String) -> bool:
	if points < 1 or not skills.has(skill):
		return false
	points -= 1
	skills[skill] = int(skills[skill]) + 1
	return true


## Why it cannot be ridden, or "".
func ride_problem() -> String:
	if not tamed:
		return "Tame it first"
	if not adult():
		return "%s is still too young to ride" % title()
	if saddle.is_empty():
		return "Needs a %s" % info["saddle"]["name"].to_lower()
	if saddle["species"] != species:
		return "This saddle does not fit"
	if float(saddle["wear"]) <= 0.0:
		return "The saddle is broken. Mend it with a repair kit"
	return ""


## Hunger, mood, growth. `delta` in seconds. Returns true when it grew into its next age.
func live(delta: float) -> bool:
	var before := stage()
	if growth < 1.0:
		growth = minf(growth + delta / (float(info["growth"]) * 60.0) * (1.0 if hunger > 0.0 else 0.4), 1.0)
	rest = maxf(rest - delta, 0.0)
	if tamed:
		hunger = maxf(hunger - delta * 100.0 / 1500.0, 0.0)
		var mood := 25.0 if hunger <= 0.0 else (60.0 if hunger < 40.0 else 85.0)
		happiness = move_toward(happiness, mood + (10.0 if worn["decor"] else 0.0), delta * (0.05 if worn["decor"] and mood < happiness else 0.12))
		loyalty = move_toward(loyalty, 100.0 if happiness > 55.0 else (happiness if happiness < 40.0 else loyalty), delta * 0.03)
	return stage() != before


# --- Saving -----------------------------------------------------------------

func to_data() -> Dictionary:
	return {
		"uid": uid, "species": species, "name": name, "tamed": tamed, "female": female, "level": level, "xp": snappedf(xp, 0.1), "points": points,
		"skills": skills, "genes": genes, "look": [hue, shade, size, mutation], "growth": snappedf(growth, 0.0001),
		"health": snappedf(health, 0.1), "stamina": snappedf(stamina, 0.1), "hunger": snappedf(hunger, 0.1), "happiness": snappedf(happiness, 0.1),
		"trust": snappedf(trust, 0.1), "loyalty": snappedf(loyalty, 0.1), "progress": snappedf(progress, 0.1), "effect": snappedf(effect, 0.1),
		"saddle": saddle, "worn": worn, "bag": bag, "task": task, "gathers": gathers, "passive": passive, "island": island, "parents": parents,
		"rest": snappedf(rest, 0.1), "out": snappedf(dead_for, 0.1),
		"at": [place.x, place.y, place.z, yaw] if place.is_finite() else null, "home": [home.x, home.y, home.z, 0.0] if home.is_finite() else null,
	}


## null if this is not a creature that can exist. Every number is checked, as the file can be edited or damaged.
static func from_data(data: Variant) -> RefCounted:
	if not data is Dictionary or not data.get("species") is String or Species.get_info(data["species"]).is_empty() or not data.get("uid") is String or data["uid"] == "":
		return null
	var r = load("res://scripts/creatures/record.gd").new()
	r.uid = data["uid"].left(40)
	r.species = data["species"]
	r.info = Species.get_info(r.species)
	r.name = data["name"].left(24) if data.get("name") is String else ""
	r.tamed = data.get("tamed") == true
	r.female = data.get("female") == true
	r.level = clampi(int(Save.number(data.get("level"), 1)), 1, MOST_LEVEL)
	r.xp = clampf(Save.number(data.get("xp"), 0), 0, 100000)
	r.points = clampi(int(Save.number(data.get("points"), 0)), 0, MOST_LEVEL)
	var given: Variant = data.get("skills")
	var own: Variant = data.get("genes")
	for skill: String in SKILLS:
		r.skills[skill] = clampi(int(Save.number(given.get(skill) if given is Dictionary else 0, 0)), 0, MOST_LEVEL)
		r.genes[skill] = clampf(Save.number(own.get(skill) if own is Dictionary else 1, 1), 0.5, 1.5)
	var look := Save.list(data.get("look"))
	if look.size() == 4:
		r.hue = clampf(Save.number(look[0], 0), -0.5, 0.5)
		r.shade = clampf(Save.number(look[1], 1), 0.5, 1.5)
		r.size = clampf(Save.number(look[2], 1), 0.8, 1.2)
		r.mutation = look[3] if look[3] is String and MUTATIONS.has(look[3]) else ""
	r.growth = clampf(Save.number(data.get("growth"), 1), 0, 1)
	for key: String in ["hunger", "happiness", "trust", "loyalty", "progress", "effect"]:
		r.set(key, clampf(Save.number(data.get(key), r.get(key)), 0, 100))
	r.health = clampf(Save.number(data.get("health"), 1e9), 1, r.most("health"))
	r.stamina = clampf(Save.number(data.get("stamina"), 1e9), 0, r.most("stamina"))
	r.saddle = check_saddle(data.get("saddle"))
	if r.saddle.get("species", r.species) != r.species or not r.tamed:
		r.saddle = {}
	var worn_things: Variant = data.get("worn")
	for thing: String in r.worn:
		r.worn[thing] = r.tamed and worn_things is Dictionary and worn_things.get(thing) == true
	if data.get("bag") is Dictionary:
		for resource: Variant in data["bag"]:
			var amount := clampi(int(Save.number(data["bag"][resource], 0)), 0, 99999)
			if resource is String and amount > 0:
				r.bag[resource.left(24)] = amount
	r.task = data["task"] if data.get("task") in TASKS else "follow"
	r.gathers = data["gathers"] if data.get("gathers") in ["wood", "stone", "crystal", "berry"] else ""
	r.passive = data.get("passive") == true
	r.island = data["island"].left(24) if data.get("island") is String else "home"
	r.parents = Save.list(data.get("parents")).filter(func(p: Variant) -> bool: return p is String).slice(0, 2)
	r.rest = clampf(Save.number(data.get("rest"), 0), 0, 3600)
	r.dead_for = clampf(Save.number(data.get("out"), 0), 0, 600)
	var at: Variant = Save.to_place(data.get("at"))
	if at != null:
		r.place = at.origin
		r.yaw = at.basis.get_euler().y
	var nest: Variant = Save.to_place(data.get("home"))
	if nest != null:
		r.home = nest.origin
	return r


## A saddle as { uid, species, tier, wear }, or {} if it is none.
static func check_saddle(data: Variant) -> Dictionary:
	if not data is Dictionary or not data.get("uid") is String or not data.get("species") is String or Species.get_info(data["species"]).is_empty():
		return {}
	return { "uid": data["uid"].left(40), "species": data["species"], "tier": clampi(int(Save.number(data.get("tier"), 0)), 0, 2), "wear": clampf(Save.number(data.get("wear"), 100), 0, 100) }
