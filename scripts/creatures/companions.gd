extends Node
## What friends do beyond the player's side, and how good they get at it. Rules: data/companions.json.
##
## Mastery: each friend has a craft and gets better at it by doing it. deed() counts real things.
## Expeditions: one to three friends are away for some in-game hours. Nothing is simulated on the way;
## the chance is settled when they leave, the result when they are back.
## Outposts: camps on far islets. Their goods are worked out from the time that went by.
##
## A friend that is away has no body: creatures.gd keeps its record in `absent`, and this script knows
## which trip or outpost it belongs to. _settle() makes sure that both agree, whatever a save says.

signal changed ## crews, trips, reports or outposts; for the pages

const Save = preload("res://scripts/saves/save_game.gd")
const Species = preload("res://scripts/creatures/species.gd")
const Charm = preload("res://scripts/creatures/charm.gd")

const PATH := "res://data/companions.json"
const TICK := 1.0
const MEASURE := 0.25 ## seconds between looks at the ridden one
const CHUNK := 0.2 ## days; outposts are worked out in steps of this
const HELP_REACH := 20.0
const WATCH_REACH := 36.0
const MEND_PAUSE := 240.0
const BED_REACH := 14.0 ## metres from its place within which a farmer looks after garden beds
const BED_HELP := 6.0 ## seconds that a bed gains each time
const BED_FULL := 6 ## things in it before the farmer takes them out
const STORMY := 0.5
const KINDS := ["plants", "crystal", "water", "damage"]
const NUMERALS := ["", "I", "II", "III"]

var main: Node
var rules := {}
var clock := 0.0 ## days of the game that went by, whatever the calendar says
var mastery := {} ## uid -> { deeds, rank }
var watching := {} ## uid -> true: told to keep watch at night
var trips: Array[Dictionary] = [] ## { number, type, crew, start, end, chance, seed, items }
var reports: Array[Dictionary] = [] ## of trips that are over: { number, type, good, names, items, seed }
var outposts := {} ## site -> { type, level, crew, store, part, fed, hungry, supplies, wait, auto, learned }

var _types := {}
var _camps := {}
var _sites := {}
var _numbers := 0
var _last_time := -1.0
var _tick := 0.0
var _measure := 0.0
var _last_at := Vector3.INF
var _mend := {} # uid -> seconds until it mends again
var _dew := 0.0
var _gives := {} # what the masters add
var _lights := {} # site -> the light of the camp
var _islets := {} # site -> the far islet it stands on; ruins may push it outward
var _rng := RandomNumberGenerator.new()


func setup(game: Node) -> void:
	main = game
	rules = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	for type: Dictionary in rules["expeditions"]["types"]:
		_types[type["id"]] = type
	for type: Dictionary in rules["outposts"]["types"]:
		_camps[type["id"]] = type
	for site: Dictionary in rules["outposts"]["sites"]:
		_sites[site["id"]] = site
	main.creatures.companions = self
	main.restoration.mended.connect(_on_mended)


func _ready() -> void:
	_rng.randomize()
	for id: String in _sites:
		var light := MeshInstance3D.new()
		light.mesh = ArrayMesh.new()
		light.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, Charm.spark(7.0, Color(1.0, 0.72, 0.36, 0.9)))
		light.mesh.surface_set_material(0, Charm.glow())
		light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		light.position = Vector3(_sites[id]["at"][0], _sites[id]["at"][1], _sites[id]["at"][2])
		light.visible = false
		add_child(light)
		_lights[id] = light
		var best := 0.2
		for entry: Array in main.world.scenery: # they only ever move straight away from home
			var gap: float = (entry[0].position * Vector3(1, 0, 1)).normalized().distance_to((light.position * Vector3(1, 0, 1)).normalized())
			if gap < best:
				best = gap
				_islets[id] = entry[0]


# --- Time -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_measure -= delta
	if _measure <= 0.0:
		_measure = MEASURE
		_watch_ride()
	_tick -= delta
	if _tick <= 0.0:
		_tick = TICK
		main.creatures.storm = storminess()
		pass_time(_days_since())
		_abilities(TICK)
		_settle()
		var dark: bool = main.creatures.night() > 0.25
		for id: String in _lights:
			_lights[id].visible = dark and outposts.has(id)
			if _lights[id].visible and _islets.has(id):
				_lights[id].position = _islets[id].position + Vector3.UP * 7.0


## How many days went by since the last call. The calendar of sky.gd may jump when somebody sleeps.
func _days_since() -> float:
	var now := 0.0
	var gone := 0.0
	if main.sky != null and "day" in main.sky:
		now = float(main.sky.day)
		gone = now - _last_time
	elif main.atmosphere:
		now = main.atmosphere.time_of_day / 24.0
		gone = fposmod(now - _last_time, 1.0)
		if gone > 0.9: # the clock was put back a little
			gone = 0.0
	var first := _last_time < 0.0
	_last_time = now
	return 0.0 if first else clampf(gone, 0.0, 3.0)


func pass_time(days: float) -> void:
	if days <= 0.0:
		return
	while days > 0.0:
		var step := minf(days, CHUNK)
		days -= step
		clock += step
		for id: String in outposts:
			_produce(id, step)
	for trip: Dictionary in trips.duplicate():
		if clock >= trip["end"]:
			_come_back(trip)


func storminess() -> float:
	if main.sky == null:
		return 0.0
	if main.sky.has_method("storminess"):
		return main.sky.storminess()
	return 1.0 if main.sky.thunder() else 0.0


static func time_text(days: float) -> String:
	var minutes := maxi(ceili(days * 24.0 * 60.0), 0)
	if minutes < 60:
		return "%d min" % minutes
	return "%d h %02d" % [minutes / 60, minutes % 60] if minutes < 600 else "%d h" % roundi(minutes / 60.0)


# --- Mastery ----------------------------------------------------------------

func craft(species: String) -> Dictionary:
	return rules["mastery"]["species"].get(species, {})


## The ability of masters of this kind: a key of "extras".
func extra(species: String) -> String:
	return craft(species).get("extra", "")


func extra_info(species: String) -> Dictionary:
	return rules["mastery"]["extras"].get(extra(species), {})


func rank(uid: String) -> int:
	return int(mastery.get(uid, {}).get("rank", 0))


func deeds(uid: String) -> float:
	return float(mastery.get(uid, {}).get("deeds", 0.0))


## Points that the next rank needs; those of the last one for a master.
func needed(species: String, for_rank: int) -> float:
	return float(craft(species)["ranks"][clampi(for_rank, 1, 3) - 1])


## "Skilled Gardener"
func rank_title(r: RefCounted) -> String:
	var name: String = craft(r.species).get("craft", "")
	return name if r.rank == 0 else "%s %s" % [rules["mastery"]["names"][r.rank], name.to_lower()]


## What its rank adds: "work", "tire" or "damage", as a share.
func gain(r: RefCounted, what: String, at_rank := -1) -> float:
	var now: int = r.rank if at_rank < 0 else at_rank
	return 0.0 if now < 1 or not r.tamed else float(rules["mastery"]["focus"][craft(r.species)["focus"]][what][now - 1])


## What a rank brings, in words.
func rank_text(r: RefCounted, at_rank: int) -> String:
	if at_rank < 1 or at_rank > 3:
		return ""
	var parts := PackedStringArray()
	for entry: Array in [["work", "works %d %% faster"], ["tire", "tires %d %% less"], ["damage", "hits %d %% harder"]]:
		var share := gain(r, entry[0], at_rank)
		if share >= 0.05:
			parts.append(entry[1] % roundi(share * 100.0))
	var text := ", ".join(parts)
	return text.left(1).to_upper() + text.substr(1)


## How much stamina it uses, as a factor. For riding.gd and moves.gd.
func stamina_factor(r: RefCounted) -> float:
	if r.rank >= 3 and extra(r.species) == "storm" and main.creatures.storm > STORMY:
		return 0.0
	return 1.0 - gain(r, "tire")


## A friend did something; only what its craft is about counts. The points are in the data.
func deed(r: RefCounted, what: String, amount := 1.0) -> void:
	if r == null or not r.tamed or amount <= 0.0:
		return
	var worth := float(craft(r.species).get("counts", {}).get(what, 0.0))
	if worth <= 0.0:
		return
	var entry: Dictionary = mastery.get_or_add(r.uid, { "deeds": 0.0, "rank": 0 })
	if entry["rank"] >= 3:
		return
	entry["deeds"] += worth * amount * (1.0 + main.progress.bonus("mastery"))
	while entry["rank"] < 3 and entry["deeds"] >= needed(r.species, entry["rank"] + 1):
		entry["rank"] += 1
		_reached(r, entry["rank"])


func _reached(r: RefCounted, now: int) -> void:
	_apply(r)
	main.progress.note("mastery")
	if now == 3:
		main.progress.note("masters")
		_add_up()
		main.progress.notice.emit("tech", "%s is a master" % r.title(), "%s. %s: %s." % [rank_title(r), extra_info(r.species)["name"], extra_info(r.species)["about"].to_lower()])
	else:
		main.progress.message.emit("%s is a %s now. %s" % [r.title(), rank_title(r).to_lower(), rank_text(r, now)])
	var c: Node3D = main.creatures.find(r.uid)
	if c:
		c.show_rank()
		c.cheer(4.0)
		main.creatures.loved.emit(c.middle())
	main.creatures.changed.emit()


func _apply(r: RefCounted) -> void:
	r.rank = rank(r.uid)
	r.might = gain(r, "damage")


## Masters help everyone a little, each by the first thing that its kind is good at.
func _add_up() -> void:
	_gives = {}
	var world: Dictionary = rules["mastery"]["world"]
	for uid: String in mastery:
		var r: RefCounted = main.creatures.known(uid)
		if r == null or mastery[uid]["rank"] < 3:
			continue
		var gifts: Dictionary = world.get(r.info["work"][0], {})
		for key: String in gifts:
			_gives[key] = minf(float(_gives.get(key, 0.0)) + float(gifts[key]), float(world["most"]))
	main.apply_bonuses()


## Shares that masters add, see progress.gd.
func bonus(key: String) -> float:
	return float(_gives.get(key, 0.0))


func _on_mended(at: Vector3, kind: String) -> void:
	var id: String = main.discovery.place_at(at)
	for friend: Node3D in main.creatures.friends():
		if friend.alive() and (friend.global_position.distance_to(at) < HELP_REACH or friend.r.task == "work" and id != "" and main.discovery.place_at(friend.global_position) == id):
			deed(friend.r, "mend " + kind)


## The way that the ridden one covers.
func _watch_ride() -> void:
	var player: CharacterBody3D = main.player
	var c: Node3D = player.mount
	if c == null or player.riding.boarding():
		_last_at = Vector3.INF
		return
	var at := player.global_position
	if _last_at.is_finite():
		var way := at.distance_to(_last_at)
		if way > 0.2 and way < 12.0: # more than that is no ride
			var air: bool = player.flying or player.riding.airborne() and player.riding.gliding() > 0.4
			deed(c.r, "dig" if c.buried else ("fly" if air else "run"), way)
			if main.creatures.storm > STORMY:
				deed(c.r, "storm", way)
	_last_at = at


# --- Abilities of masters ---------------------------------------------------

func _abilities(seconds: float) -> void:
	var dark: float = main.creatures.night()
	_dew += seconds
	for c: Node3D in main.creatures.friends():
		if not c.alive():
			continue
		if c.lantern and dark > 0.5 and c.global_position.distance_to(main.player.global_position) < 40.0:
			deed(c.r, "light", seconds / 60.0)
		if c.r.rank < 3:
			continue
		match extra(c.r.species):
			"evergreen":
				for bush: Node3D in main.creatures.bushes_near(c.global_position, 14.0):
					if not bush.ripe():
						bush.pick(maxf(bush.left - seconds, 0.01))
			"everlight":
				if c.r.task in ["follow", "defend", "passive"] and c.lantern != (dark > 0.5):
					c.lantern = dark > 0.5
			"dew":
				if _dew >= 4.0:
					main.creatures.moves.mend_around(c, 10.0, 0.03)
					var p: CharacterBody3D = main.player
					if p.health > 0.0 and p.health < p.most_health() and p.global_position.distance_to(c.global_position) < 12.0:
						p.heal(minf(3.0, p.most_health() - p.health))
			"mender":
				_mend[c.r.uid] = float(_mend.get(c.r.uid, 30.0)) - seconds
				if _mend[c.r.uid] <= 0.0:
					_mend[c.r.uid] = 10.0
					var id: String = main.discovery.place_at(c.global_position)
					for kind: String in KINDS:
						if main.restoration.help(id, [kind], c.title()) != "":
							_mend[c.r.uid] = MEND_PAUSE
							break
	if _dew >= 4.0:
		_dew = 0.0


## A farmer at work helps the garden beds around it along, and brings home what a full one has grown.
func tend_beds(c: Node3D) -> void:
	var energy: Node3D = main.energy
	if energy == null:
		return
	for bed: Variant in energy._state.keys():
		if not is_instance_valid(bed) or bed.get_meta("part", "") != "garden_bed" or bed.global_position.distance_to(c.nest()) > BED_REACH:
			continue
		if energy.stored(bed) < BED_FULL:
			energy._run_machine(bed, BED_HELP)
			continue
		var store: Dictionary = energy._state[bed]["store"]
		for thing: String in store.keys():
			var left: int = c.r.stow(thing, int(store[thing]))
			var got := int(store[thing]) - left
			if got == 0: # its bag is full
				continue
			c.carried += got
			main.progress.note("gathered " + thing, got)
			deed(c.r, "harvest " + thing, got / 4.0)
			if left > 0:
				store[thing] = left
			else:
				store.erase(thing)
			c.cheer(1.0)


## Whether a friend on watch keeps this place free at night.
func watched(at: Vector3) -> bool:
	for uid: String in watching:
		var c: Node3D = main.creatures.find(uid)
		if c != null and c.alive() and c.r.rank >= 3 and c.global_position.distance_to(at) < WATCH_REACH:
			return true
	return false


## The marker stones of this island that were not read yet.
func stones_here() -> Array[Vector3]:
	var list: Array[Vector3] = []
	for stone: Variant in main.discovery.stones.get(main.discovery.here, []):
		if stone != null:
			list.append(stone.global_position + Vector3.UP * 1.5)
	return list


## The extra command of a master, or "" if its ability works by itself.
func command_text(r: RefCounted) -> String:
	if r.rank < 3:
		return ""
	var text: String = extra_info(r.species).get("command", "")
	return "Stop the watch" if text != "" and watching.has(r.uid) else text


func command(c: Node3D) -> void:
	if command_text(c.r) == "":
		return
	match extra(c.r.species):
		"courier":
			if c.r.bag.is_empty():
				main.creatures.message.emit("%s carries nothing" % c.title())
			else:
				main.creatures.unload(c)
				c.cheer(1.5)
		"look":
			var stones := stones_here()
			if main.discovery.here == "":
				main.creatures.message.emit("Land on an island first")
			elif stones.is_empty():
				main.creatures.message.emit("%s has seen every marker stone here" % c.title())
			else:
				main.creatures.moves.show_marks([] as Array[Vector3], Color.WHITE, 40.0, stones)
				main.creatures.message.emit("%s sees %d marker stones here" % [c.title(), stones.size()])
		"watch":
			if not watching.erase(c.r.uid):
				watching[c.r.uid] = true
			main.creatures.message.emit("%s keeps watch at night" % c.title() if watching.has(c.r.uid) else "%s ends its watch" % c.title())
			main.creatures.changed.emit()


# --- Who is where -----------------------------------------------------------

## The trip that a friend is on, or {}.
func trip_of(uid: String) -> Dictionary:
	for trip in trips:
		if uid in trip["crew"]:
			return trip
	return {}


## The site where a friend works, or "".
func post_of(uid: String) -> String:
	for id: String in outposts:
		if uid in outposts[id]["crew"]:
			return id
	return ""


## Where a friend that is away is, in words.
func where(uid: String) -> String:
	var trip := trip_of(uid)
	if not trip.is_empty():
		return "%s trip, back in %s" % [_types[trip["type"]]["name"], time_text(trip["end"] - clock)]
	var site := post_of(uid)
	return "%s at %s" % [_camps[outposts[site]["type"]]["name"], _sites[site]["name"]] if site != "" else "On its way home"


## Why a friend cannot be sent, or "".
func send_problem(uid: String) -> String:
	if main.creatures.away(uid) != null:
		return "%s is away" % main.creatures.away(uid).title()
	var c: Node3D = main.creatures.find(uid)
	var problem: String = main.creatures.leave_problem(c)
	if problem != "":
		return problem
	if c.r.health < c.r.most("health") * float(rules["expeditions"]["least_health"]):
		return "%s is hurt" % c.title()
	if c.r.hunger < 15.0:
		return "%s is too hungry" % c.title()
	return ""


## Everyone who is away belongs to exactly one trip or outpost. Those that belong to none come home.
func _settle() -> void:
	var taken := {}
	for list: Array in trips.map(func(t: Dictionary) -> Array: return t["crew"]) + outposts.values().map(func(o: Dictionary) -> Array: return o["crew"]):
		for uid: String in list.duplicate():
			if taken.has(uid) or main.creatures.away(uid) == null:
				list.erase(uid)
			taken[uid] = true
	for trip: Dictionary in trips.duplicate():
		if trip["crew"].is_empty():
			trips.erase(trip)
	for r: RefCounted in main.creatures.absent.duplicate():
		if not taken.has(r.uid):
			main.creatures.come_home(r.uid)
	var lost := mastery.keys().filter(func(uid: String) -> bool: return main.creatures.known(uid) == null)
	for uid: String in lost:
		mastery.erase(uid)
		watching.erase(uid)
	if not lost.is_empty():
		_add_up()


# --- How well somebody fits -------------------------------------------------

func fit(r: RefCounted, table: Dictionary) -> float:
	var best := 0.2
	for job: String in r.info["work"]:
		best = maxf(best, float(table.get(job, 0.0)))
	return best


## About 1 for somebody who is made for it: species, level, health, mood, mastery and equipment.
func strength(r: RefCounted, type: Dictionary) -> float:
	var value: float = fit(r, type["fit"]) * (1.0 + 0.03 * (r.level - 1)) * (1.0 + 0.12 * r.rank)
	value *= lerpf(0.5, 1.0, clampf(r.health / r.most("health"), 0.0, 1.0)) * lerpf(0.85, 1.05, r.happiness / 100.0)
	value *= 1.0 + (0.05 * (int(r.saddle["tier"]) + 1) if not r.saddle.is_empty() else 0.0) + (0.08 if type.get("danger", false) and r.worn["armor"] else 0.0)
	return value


static func _together(values: Array, helps: Array) -> float:
	values.sort()
	values.reverse()
	var sum := 0.0
	for i in mini(values.size(), helps.size()):
		sum += values[i] * float(helps[i])
	return sum


# --- Expeditions ------------------------------------------------------------

func slots() -> int:
	return 1 + roundi(main.progress.bonus("expeditions"))


## What a crew can expect: { chance, days, items, teams }.
func plan(type_id: String, uids: Array) -> Dictionary:
	var type: Dictionary = _types[type_id]
	var crew := uids.map(main.creatures.known).filter(func(r: Variant) -> bool: return r != null)
	var result := { "chance": 0.0, "days": 0.0, "items": {}, "teams": [] }
	var days: float = float(type["days"]) * maxf(1.0 - main.progress.bonus("expedition_time"), 0.4)
	result["days"] = days
	if crew.is_empty():
		return result
	var power := _together(crew.map(func(r: RefCounted) -> float: return strength(r, type)), rules["expeditions"]["helps"])
	for team: Dictionary in rules["expeditions"]["teams"]:
		if _forms(crew, team["needs"]):
			power += float(team["adds"])
			result["teams"].append(team["text"])
	if crew.all(func(r: RefCounted) -> bool: return r.info["ride"]["mode"] == "fly"):
		result["days"] = days * 0.85
	result["chance"] = clampf(0.2 + 0.78 * (1.0 - exp(-1.5 * power / float(type["hard"]))), 0.05, 0.97)
	var carry := 0.6 + 0.4 * power
	for r: RefCounted in crew:
		carry += (0.15 if "haul" in r.info["work"] else 0.0) + (0.1 if r.worn["bags"] else 0.0)
	for thing: String in type["items"]:
		result["items"][thing] = maxi(roundi(float(type["items"][thing]) * minf(carry, 2.5)), 1)
	return result


func _forms(crew: Array, needs: Array) -> bool:
	if crew.size() < 2:
		return false
	if needs[0] == "same":
		return range(crew.size()).any(func(i: int) -> bool: return crew.slice(i + 1).any(func(r: RefCounted) -> bool: return r.species == crew[i].species))
	for i in crew.size(): # two different ones
		for k in crew.size():
			if i != k and needs[0] in crew[i].info["work"] and needs[1] in crew[k].info["work"]:
				return true
	return false


## Why these cannot leave now, or "".
func trip_problem(type_id: String, uids: Array) -> String:
	if not _types.has(type_id):
		return "Unknown"
	if uids.is_empty():
		return "Choose who goes"
	if uids.size() > int(rules["expeditions"]["crew"]):
		return "Three at most"
	if trips.size() >= slots():
		return "All trips are taken. Wait until somebody is back"
	if reports.size() >= int(rules["expeditions"]["reports"]):
		return "Read the reports first"
	for i in uids.size():
		var problem := send_problem(uids[i])
		if problem != "":
			return problem
		if uids[i] in uids.slice(i + 1):
			return "Nobody goes twice"
	return ""


func send(type_id: String, uids: Array) -> bool:
	if trip_problem(type_id, uids) != "":
		return false
	var expected := plan(type_id, uids)
	_numbers += 1
	var names := PackedStringArray()
	for uid: String in uids:
		names.append(main.creatures.known(uid).title())
	trips.append({ "number": _numbers, "type": type_id, "crew": uids.duplicate(), "start": clock, "end": clock + expected["days"], "chance": expected["chance"], "seed": _rng.randi() % 1000000, "items": expected["items"] })
	for uid: String in uids:
		main.creatures.send_off(main.creatures.find(uid))
	main.progress.message.emit("%s left: %s" % [_and(names), _types[type_id]["name"].to_lower()])
	changed.emit()
	return true


static func _and(names: PackedStringArray) -> String:
	return names[0] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " and " + names[names.size() - 1]


## The trip is over: they are home, and there is a report to be taken.
func _come_back(trip: Dictionary) -> void:
	trips.erase(trip)
	var type: Dictionary = _types[trip["type"]]
	var luck := RandomNumberGenerator.new()
	luck.seed = int(trip["seed"])
	var good := luck.randf() < float(trip["chance"])
	var items := {}
	for thing: String in trip["items"]:
		var amount: int = trip["items"][thing] if good else floori(int(trip["items"][thing]) / 3.0)
		if amount > 0:
			items[thing] = amount
	var names := []
	for uid: String in trip["crew"]:
		var c := _home_again(uid, trip["end"] - trip["start"])
		if c == null:
			continue
		names.append(c.title())
		var well := fit(c.r, type["fit"]) >= 0.7
		if not good:
			c.r.health = maxf(c.r.health * float(rules["expeditions"]["bad_health"]), c.r.most("health") * 0.2)
			c.r.happiness = maxf(c.r.happiness - float(rules["expeditions"]["bad_mood"]), 5.0)
		else:
			c.r.health = c.r.most("health")
			c.r.happiness = minf(c.r.happiness + 6.0, 100.0)
		main.creatures._gain(c, float(rules["expeditions"]["xp"]) * (1.0 + float(type["days"])) * (1.0 if good else 0.5))
		if well:
			deed(c.r, "expedition", 1.0 if good else 0.4)
	if names.is_empty():
		return
	reports.append({ "number": trip["number"], "type": trip["type"], "good": good, "names": names, "items": items, "seed": trip["seed"] })
	main.progress.message.emit("%s back from the trip. The journal has the report" % (_and(PackedStringArray(names)) + (" is" if names.size() == 1 else " are")))
	changed.emit()


func _home_again(uid: String, days: float) -> Node3D:
	var c: Node3D = main.creatures.come_home(uid)
	if c:
		c.r.hunger = maxf(c.r.hunger - float(rules["expeditions"]["tires"]), 5.0)
		c.r.rest = maxf(c.r.rest - days * 1200.0, 0.0)
	return c


## They turn around. Resources only, and little of them.
func cancel(number: int) -> bool:
	for trip: Dictionary in trips:
		if trip["number"] != number:
			continue
		trips.erase(trip)
		var share: float = float(rules["expeditions"]["cancel_share"]) * clampf((clock - trip["start"]) / maxf(trip["end"] - trip["start"], 0.001), 0.0, 1.0)
		var items := {}
		for thing: String in trip["items"]:
			if floori(trip["items"][thing] * share) > 0:
				items[thing] = floori(trip["items"][thing] * share)
				main.progress.give(thing, items[thing])
		for uid: String in trip["crew"]:
			_home_again(uid, 0.0)
		main.progress.message.emit("They are home early%s" % (", with " + main.progress.price_text(items) if not items.is_empty() else ""))
		changed.emit()
		return true
	return false


## Gives what a trip brought, once. Returns what it was, line by line.
func take(number: int) -> PackedStringArray:
	var lines := PackedStringArray()
	for report: Dictionary in reports:
		if report["number"] != number:
			continue
		reports.erase(report)
		var type: Dictionary = _types[report["type"]]
		for thing: String in report["items"]:
			main.progress.give(thing, report["items"][thing])
		if not report["items"].is_empty():
			lines.append(main.progress.price_text(report["items"]))
		if report["good"]:
			if type.has("knowledge"):
				main.progress.learn(int(type["knowledge"]))
				lines.append("%d knowledge" % int(type["knowledge"]))
			match type.get("finds", ""):
				"survey":
					for i in int(type["stones"]):
						lines.append(_scout())
				"record":
					lines.append(_relic())
				"friend":
					lines.append(_rescue(int(report["seed"])))
		main.progress.note("expeditions")
		main.progress.message.emit("Report: " + ("; ".join(lines) if not lines.is_empty() else "nothing found this time"))
		changed.emit()
		break
	return lines


## A new island, a marker stone, or news. Whatever is still missing.
func _scout() -> String:
	var places: Array = main.discovery.places()
	for id: String in places:
		if not main.progress.has("discovered " + id):
			main.discovery._sight(id)
			return "found %s" % main.discovery.title(id)
	var least := ""
	for id: String in places:
		var left: int = main.discovery.stones[id].size() - main.discovery.found(id)
		if left > 0 and (least == "" or left > main.discovery.stones[least].size() - main.discovery.found(least)):
			least = id
	if least != "":
		for i in main.discovery.stones[least].size():
			if main.discovery.stones[least][i] != null:
				main.discovery._read(least, i)
				return "read a marker stone, %s" % main.discovery.title(least)
	main.progress.learn(2)
	return "2 knowledge about the winds" + _news()


## What will drift by next.
func _news() -> String:
	if not main.sky.has_method("visits"):
		return ""
	var now: float = main.sky.day
	for visit: Dictionary in main.sky.visits(now, 3.0):
		if visit["start"] > now:
			return ", and that a %s comes in %s" % [str(main.sky.rules["visitors"][visit["kind"]]["name"]).to_lower(), time_text(visit["start"] - now)]
	return ""


func _relic() -> String:
	for id: String in rules["expeditions"]["records"]:
		var record: Dictionary = main.progress.record(id)
		if not record.is_empty() and not main.progress.has("record " + id) and main.progress.has("discovered " + str(record["place"])):
			if main.progress.find_record(id):
				return "an old writing: %s" % record["title"]
	main.progress.learn(4)
	return "4 knowledge from worn carvings"


## Somebody who was lost, already half a friend. It comes to the home island and wants one good meal.
func _rescue(number: int) -> String:
	var luck := RandomNumberGenerator.new()
	luck.seed = number + 1
	var kinds := []
	var weights := PackedFloat32Array()
	for id in Species.order():
		var info := Species.get_info(id)
		if Species.hostile(info) or Species.rank(info) > 2 or not Species.has_model(id):
			continue
		if not info["lives"].keys().any(func(place: String) -> bool: return main.progress.has("discovered " + place)):
			continue
		kinds.append(id)
		weights.append(3.0 if int(main.creatures.seen.get(id, {}).get("tamed", 0)) == 0 else 1.0)
	if kinds.is_empty():
		return "nobody was there any more"
	var id: String = kinds[luck.rand_weighted(weights)]
	var at: Vector3 = main.world.open_spot(luck)
	var c: Node3D = main.creatures.add_wild(id, "home", at, luck.randi_range(2, 5))
	c.r.trust = 85.0
	c.r.progress = 70.0
	c.r.effect = 100.0
	c.r.hunger = 25.0
	c.taming.charm = 1.0
	c.taming.gift_given = true
	c.cheer(4.0)
	main.creatures.dust.emit(c.middle(), true)
	return "a lost %s waits at home, and trusts you" % c.info["name"]


# --- Outposts ---------------------------------------------------------------

func site(id: String) -> Dictionary:
	return _sites.get(id, {})


func camp(type_id: String) -> Dictionary:
	return _camps.get(type_id, {})


func trip_type(type_id: String) -> Dictionary:
	return _types.get(type_id, {})


## Why a site cannot be used yet, or "".
func site_problem(id: String) -> String:
	if not _sites.has(id):
		return "Unknown"
	if not main.progress.knows("outposts"):
		return "Research Outposts first"
	var after := int(_sites[id]["after"])
	if main.progress.fact("islands discovered") < after:
		return "Discover %d islands first" % after
	return ""


func found_problem(id: String, type_id: String, uid: String) -> String:
	if site_problem(id) != "":
		return site_problem(id)
	if outposts.has(id):
		return "There is a camp already"
	if not _camps.has(type_id):
		return "Choose what it is for"
	var short: String = main.progress.have(rules["outposts"]["price"][0])
	if short != "":
		return "Not enough " + short
	return "Choose who goes there" if uid == "" else send_problem(uid)


func found(id: String, type_id: String, uid: String) -> bool:
	if found_problem(id, type_id, uid) != "" or not main.progress.pay(rules["outposts"]["price"][0]):
		return false
	outposts[id] = { "type": type_id, "level": 1, "crew": [uid], "store": {}, "part": {}, "fed": clock + 1.0, "hungry": false, "supplies": true, "wait": clock, "auto": clock + 1.0, "learned": 0 }
	main.creatures.send_off(main.creatures.find(uid))
	if main.progress.claim("outpost " + id):
		main.progress.note("outposts")
	main.progress.notice.emit("island", "A light on %s" % _sites[id]["name"], "%s. It sends home what it makes." % _camps[type_id]["name"])
	main.progress.find_record("outpost_1")
	changed.emit()
	return true


func assign_problem(id: String, uid: String) -> String:
	if not outposts.has(id):
		return "There is no camp"
	if outposts[id]["crew"].size() >= int(outposts[id]["level"]):
		return "The camp is full. A larger one holds more"
	return send_problem(uid)


func assign(id: String, uid: String) -> bool:
	if assign_problem(id, uid) != "":
		return false
	outposts[id]["crew"].append(uid)
	main.creatures.send_off(main.creatures.find(uid))
	changed.emit()
	return true


func recall(uid: String) -> bool:
	var id := post_of(uid)
	if id == "":
		return false
	outposts[id]["crew"].erase(uid)
	var c: Node3D = main.creatures.come_home(uid)
	main.progress.message.emit("%s is home from %s" % [c.title(), _sites[id]["name"]])
	changed.emit()
	return true


func upgrade_price(id: String) -> Dictionary:
	var level: int = outposts[id]["level"]
	return rules["outposts"]["price"][level] if level < int(rules["outposts"]["levels"]) else {}


func upgrade(id: String) -> bool:
	if not outposts.has(id) or upgrade_price(id).is_empty() or not main.progress.pay(upgrade_price(id)):
		return false
	outposts[id]["level"] += 1
	main.progress.message.emit("%s is larger now: %d friends, room for %d" % [_sites[id]["name"], outposts[id]["level"], room(id)])
	changed.emit()
	return true


## Gives the camp up. Everyone and everything comes home, with half of what it cost.
func abandon(id: String) -> bool:
	if not outposts.has(id):
		return false
	_deliver(id)
	for uid: String in outposts[id]["crew"].duplicate():
		recall(uid)
	for level in int(outposts[id]["level"]):
		for thing: String in rules["outposts"]["price"][level]:
			main.progress.give(thing, floori(float(rules["outposts"]["price"][level][thing]) / 2.0))
	outposts.erase(id)
	changed.emit()
	return true


func _storehouses() -> int:
	return outposts.values().filter(func(o: Dictionary) -> bool: return o["type"] == "storage" and not o["crew"].is_empty()).size()


func room(id: String) -> int:
	return roundi(float(rules["outposts"]["room"][outposts[id]["level"] - 1]) * (1.0 + float(rules["outposts"]["store_room"]) * _storehouses()))


## What a thing may pile up to there.
func _room_for(id: String, thing: String) -> int:
	var post: Dictionary = outposts[id]
	var type: Dictionary = _camps[post["type"]]
	var inside := int(post["store"].get(thing, 0))
	if type.get("holds", {}).has(thing):
		var most := int(type["holds"][thing]) * int(post["level"])
		if thing == "knowledge":
			most = mini(most, int(type["knowledge_most"]) - int(post["learned"]))
		return maxi(most - inside, 0)
	return maxi(room(id) - stored(id), 0)


## Goods in the store; knowledge and maps weigh nothing.
func stored(id: String) -> int:
	var sum := 0
	for thing: String in outposts[id]["store"]:
		if thing not in ["knowledge", "map"]:
			sum += int(outposts[id]["store"][thing])
	return sum


## What it makes in a day, by its crew, level and place.
func output(id: String) -> Dictionary:
	var post: Dictionary = outposts[id]
	var type: Dictionary = _camps[post["type"]]
	var crew: Array = post["crew"].map(main.creatures.away).filter(func(r: Variant) -> bool: return r != null)
	var power := _together(crew.map(func(r: RefCounted) -> float: return strength(r, type)), rules["outposts"]["helps"])
	power *= float(rules["outposts"]["power"][post["level"] - 1]) * (1.0 + main.progress.bonus("work"))
	if _sites[id]["good"] == post["type"]:
		power *= 1.0 + float(rules["outposts"]["site_bonus"])
	if post["hungry"]:
		power *= float(rules["outposts"]["unfed"])
	var makes := {}
	for thing: String in type["makes"]:
		makes[thing] = float(type["makes"][thing]) * power
	return makes


func _produce(id: String, days: float) -> void:
	var post: Dictionary = outposts[id]
	if post["crew"].is_empty():
		return
	if clock >= post["fed"]:
		_feed(id)
	var makes := output(id)
	for thing: String in makes:
		var part: float = float(post["part"].get(thing, 0.0)) + makes[thing] * days
		var whole := mini(floori(part), _room_for(id, thing))
		if whole > 0:
			post["store"][thing] = int(post["store"].get(thing, 0)) + whole
		post["part"][thing] = minf(part - whole, 1.0)
	var type: Dictionary = _camps[post["type"]]
	for uid: String in post["crew"]:
		var r: RefCounted = main.creatures.away(uid)
		if r and fit(r, type["fit"]) >= 0.7:
			deed(r, "outpost", days)
	if clock >= post["auto"]:
		post["auto"] = clock + float(rules["outposts"]["auto_wait"])
		if carrier(id) != null and not post["store"].is_empty():
			_deliver(id)


## The upkeep of a day: from its own store, then from the player's things.
func _feed(id: String) -> void:
	var post: Dictionary = outposts[id]
	var own := {}
	var price := {}
	for thing: String in rules["outposts"]["upkeep"]:
		var need := int(rules["outposts"]["upkeep"][thing])
		own[thing] = mini(need, int(post["store"].get(thing, 0)))
		if need > own[thing]:
			price[thing] = need - own[thing]
	if not price.is_empty() and not (post["supplies"] and main.progress.pay(price)):
		if not post["hungry"]:
			post["hungry"] = true
			main.progress.message.emit("%s has no supplies left and works at half speed" % _sites[id]["name"])
			changed.emit()
		return
	for thing: String in own:
		if own[thing] > 0:
			post["store"][thing] -= own[thing]
			if post["store"][thing] <= 0:
				post["store"].erase(thing)
	post["hungry"] = false
	post["fed"] = clock + 1.0


func set_supplies(id: String, on: bool) -> void:
	outposts[id]["supplies"] = on
	changed.emit()


## The one of the crew that brings things home by itself, or null.
func carrier(id: String) -> RefCounted:
	for uid: String in outposts[id]["crew"]:
		var r: RefCounted = main.creatures.away(uid)
		if r and (r.info["ride"]["mode"] == "fly" or "haul" in r.info["work"]):
			return r
	return null


func bring_problem(id: String) -> String:
	if outposts[id]["store"].is_empty():
		return "Nothing there yet"
	return "Again in " + time_text(outposts[id]["wait"] - clock) if clock < outposts[id]["wait"] else ""


## On demand, with a pause after it.
func bring(id: String) -> bool:
	if not outposts.has(id) or bring_problem(id) != "":
		return false
	outposts[id]["wait"] = clock + float(rules["outposts"]["bring_wait"]) * (0.5 if _storehouses() > 0 else 1.0)
	_deliver(id)
	return true


func _deliver(id: String) -> void:
	var post: Dictionary = outposts[id]
	var goods: Dictionary = post["store"]
	post["store"] = {} # emptied first, so nothing can be given twice
	var lines := PackedStringArray()
	for thing: String in goods:
		if thing == "knowledge":
			post["learned"] += int(goods[thing])
			main.progress.learn(int(goods[thing]))
			lines.append("%d knowledge" % int(goods[thing]))
		elif thing == "map":
			for i in int(goods[thing]):
				lines.append(_scout())
		else:
			main.progress.give(thing, int(goods[thing]))
			lines.append("%d %s" % [int(goods[thing]), thing])
	if not lines.is_empty():
		main.progress.message.emit("From %s: %s" % [_sites[id]["name"], ", ".join(lines)])
	changed.emit()


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	return { "clock": clock, "numbers": _numbers, "mastery": mastery, "watching": watching.keys(), "trips": trips, "reports": reports, "outposts": outposts }


## Creatures were put back before this. Nothing is given or counted here.
func load_data(data: Dictionary) -> void:
	clock = clampf(Save.number(data.get("clock"), 0.0), 0.0, 1e6)
	_numbers = clampi(int(Save.number(data.get("numbers"), 0)), 0, 1 << 30)
	_last_time = -1.0
	mastery = {}
	watching = {}
	trips.clear()
	reports.clear()
	outposts = {}
	if data.get("mastery") is Dictionary:
		for uid: Variant in data["mastery"]:
			var entry: Variant = data["mastery"][uid]
			var r: RefCounted = main.creatures.known(uid) if uid is String else null
			if r != null and entry is Dictionary:
				mastery[uid] = { "deeds": clampf(Save.number(entry.get("deeds"), 0.0), 0.0, 1e6), "rank": clampi(int(Save.number(entry.get("rank"), 0)), 0, 3) }
	for uid: Variant in Save.list(data.get("watching")):
		if uid is String and rank(uid) >= 3:
			watching[uid] = true
	for row: Variant in Save.list(data.get("trips")):
		if row is Dictionary and _types.has(row.get("type")):
			var start := clampf(Save.number(row.get("start"), clock), 0.0, clock)
			trips.append({ "number": _number(row.get("number")), "type": row["type"], "crew": _crew(row.get("crew"), int(rules["expeditions"]["crew"])), "start": start,
					"end": clampf(Save.number(row.get("end"), clock), start, clock + 2.0), "chance": clampf(Save.number(row.get("chance"), 0.5), 0.0, 1.0), "seed": int(clampf(Save.number(row.get("seed"), 1), 0, 1e6)), "items": _goods(row.get("items"), 200) })
	for row: Variant in Save.list(data.get("reports")).slice(0, 20):
		if row is Dictionary and _types.has(row.get("type")):
			reports.append({ "number": _number(row.get("number")), "type": row["type"], "good": row.get("good") == true, "names": Save.list(row.get("names")).filter(func(n: Variant) -> bool: return n is String).slice(0, 3),
					"items": _goods(row.get("items"), 200), "seed": int(clampf(Save.number(row.get("seed"), 1), 0, 1e6)) })
	if data.get("outposts") is Dictionary:
		for id: String in _sites:
			var row: Variant = data["outposts"].get(id)
			if not row is Dictionary or not _camps.has(row.get("type")):
				continue
			var level := clampi(int(Save.number(row.get("level"), 1)), 1, int(rules["outposts"]["levels"]))
			var part := {}
			for thing: String in _camps[row["type"]]["makes"]:
				part[thing] = clampf(Save.number(row["part"].get(thing), 0.0) if row.get("part") is Dictionary else 0.0, 0.0, 1.0)
			outposts[id] = { "type": row["type"], "level": level, "crew": _crew(row.get("crew"), level), "store": _goods(row.get("store"), 400), "part": part, "fed": clampf(Save.number(row.get("fed"), clock), 0.0, clock + 1.0),
					"hungry": row.get("hungry") == true, "supplies": row.get("supplies") != false, "wait": clampf(Save.number(row.get("wait"), clock), 0.0, clock + 1.0), "auto": clampf(Save.number(row.get("auto"), clock), 0.0, clock + 1.0),
					"learned": clampi(int(Save.number(row.get("learned"), 0)), 0, 100000) }
	_settle()
	for c: Node3D in main.creatures.friends():
		_apply(c.r)
		c.show_rank()
	for r: RefCounted in main.creatures.absent:
		_apply(r)
	_add_up()
	changed.emit()


## Each trip has a number of its own, also when the file says something else.
func _number(value: Variant) -> int:
	var number := int(clampf(Save.number(value, 0), 0, 1e9))
	if number < 1 or (trips + reports).any(func(t: Dictionary) -> bool: return t["number"] == number):
		_numbers += 1
		return _numbers + 1000000
	return number


func _crew(value: Variant, most: int) -> Array:
	var list := []
	for uid: Variant in Save.list(value):
		if uid is String and uid not in list and list.size() < most:
			list.append(uid)
	return list


static func _goods(value: Variant, most: int) -> Dictionary:
	var list := {}
	if value is Dictionary:
		for thing: Variant in value:
			var amount := clampi(int(Save.number(value[thing], 0)), 0, most)
			if thing is String and amount > 0:
				list[thing.left(24)] = amount
	return list
