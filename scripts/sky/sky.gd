extends Node3D
## The sky as a whole: counts the days and knows what they bring. calendar.gd says what will happen
## (a pure function of the seed and the day), sky/weather.gd shows the weather, sky/currents.gd has
## the rings and updrafts, sky/events.gd the island events. Everything tunable is in data/sky.json.
##
## Tests: the weather stays clear and no event starts by itself while `calm` is true, which it is in
## every run of a script. hold("storm") forces a weather, hold("") ends that.

signal weather_changed(id: String)
signal event_started(id: String)
signal event_ended(id: String, won: bool)
signal visitor_came(visit: Dictionary)
signal visitor_left(id: String)

const Controls = preload("res://scripts/core/controls.gd")
const Save = preload("res://scripts/saves/save_game.gd")
const Calendar = preload("res://scripts/sky/calendar.gd")
const Weather = preload("res://scripts/sky/weather.gd")
const Currents = preload("res://scripts/sky/currents.gd")
const Events = preload("res://scripts/sky/events.gd")

const PATH := "res://data/sky.json"
const ALIAS := { "thunder": "storm", "thunderstorm": "storm", "crystal shower": "crystal", "shower": "crystal", "crystals": "crystal", "aurora": "celestial" }
const SKIP := 6.0 ## hours; when the clock is set back by more than this, it is another day

var main: Node
var rules := {}
var calendar := Calendar.new()
var weather: Weather
var currents: Currents
var events: Events
var calm := not Controls.may_capture()
var held := ""
## Days since the home was started. The part behind the point is the time of day.
var day: float:
	get:
		return _days + _hour() / 24.0
	set(value):
		_days = maxi(floori(value), 0)
		if main and main.atmosphere:
			main.atmosphere.time_of_day = fposmod(value, 1.0) * 24.0
		_last_hour = _hour()

var _days := 0
var _last_hour := -1.0
var _wait := 0.0
var _guest := {} # a visit that a test has asked for
var _seen := "" # the visitor of the last look
var _now := "clear"
var _bar_of := ""
var _good := {} # islands with a good current now


func setup(game: Node) -> void:
	main = game
	rules = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	calendar.rules = rules
	calendar.seed_number = randi() & 0x7fffffff if Controls.may_capture() else 1


func _ready() -> void:
	weather = Weather.new()
	weather.setup(self)
	add_child(weather)
	currents = Currents.new()
	currents.setup(self)
	add_child(currents)
	events = Events.new()
	events.setup(self)
	add_child(events)
	main.player.sky = self
	main.progress.changed.connect(_note_bonus)


func _hour() -> float:
	return float(main.atmosphere.time_of_day) if main and main.atmosphere else 12.0


func _physics_process(delta: float) -> void:
	_count_days()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.5
	look()


func _count_days() -> void:
	var hour := _hour()
	if _last_hour >= 0.0 and hour < _last_hour - SKIP:
		_days += 1
	_last_hour = hour


## Compares now with the last look and tells what is new. Twice a second.
func look() -> void:
	var id := weather_now()
	if id != _now:
		_now = id
		weather_changed.emit(id)
		var told: String = { "storm": "A thunderstorm comes up. Bolts look for open ground", "wind": "The wind freshens. It carries a glider along, and mounts fly harder", "crystal": "Crystals fall from the sky", "celestial": "The sky begins to shine" }.get(id, "")
		if told != "":
			tell(told)
	var visit := visitor()
	var who: String = visit.get("id", "")
	if who != _seen:
		if _seen != "":
			visitor_left.emit(_seen)
		_seen = who
		if who != "":
			visitor_came.emit(visit) # wrecks.gd tells about it
	for number: int in calendar.booked.keys():
		if number < _days - 3:
			calendar.booked.erase(number)
	for island: Node3D in main.world.sky_islands:
		if island.outer:
			continue
		var place: String = island.info["id"]
		var good := pull_discount(place) > 0.0
		if good and not _good.get(place, true) and main.progress.has("discovered " + place) and main.progress.has("journal"):
			tell("A good current for %s: pulling it costs a third less now" % main.discovery.title(place))
		_good[place] = good


func tell(text: String) -> void:
	if not out_of_sight():
		main.progress.message.emit(text)


## In a dungeon nobody sees the sky, and news of it would cover what matters there.
func out_of_sight() -> bool:
	return main.dungeons != null and main.dungeons.inside()


## The bar in the upper middle belongs to one thing at a time; title "" gives it back.
func bar(owner_name: String, title: String, value := 1.0, color := Color("ff9e42")) -> void:
	if title == "" and _bar_of != owner_name or _bar_of == "race" and owner_name != "race":
		return
	if owner_name != "race" and main.guardians and main.guardians.get("fight") != null: # that bar matters more
		_bar_of = ""
		return
	_bar_of = owner_name if title != "" else ""
	if main.hud:
		main.hud.show_challenge(title, value, color)


# --- Weather ----------------------------------------------------------------

func weather_now() -> String:
	if held != "":
		return held
	return "clear" if calm else calendar.weather(calendar.block_of(day))


## Forces a weather, "" lets the calendar decide again. `at_once`: without the slow change.
func hold(id: String, at_once := true) -> void:
	id = ALIAS.get(id, id)
	held = id if rules["weather"]["kinds"].has(id) else ""
	if at_once:
		weather.snap()
	look()


## 0 = clear, 1 = dark sky. For sun leaves.
func cloud() -> float:
	return clampf(weather.now("cloud"), 0.0, 1.0)


## Whether rain falls on this place: there is enough of it and no roof above.
func rains_on(at: Vector3) -> bool:
	return weather.now("rain") > 0.3 and open_above(at)


func thunder() -> bool:
	return _now == "storm"


## How fast the air moves a flyer, in metres per second.
func wind_push() -> Vector3:
	return weather.push()


func regrow_factor() -> float:
	return weather.now("regrow")


func farm_factor() -> float:
	return weather.now("farm")


## 1 = far, 0.35 = thick fog.
func visibility() -> float:
	return weather.now("visibility")


func storminess() -> float:
	return clampf(weather.now("storminess"), 0.0, 1.0)


# --- The air, for riding.gd and player.gd -------------------------------------

## What currents and updrafts add to the speed of whoever flies or glides at this place.
func flow(at: Vector3) -> Vector3:
	return currents.flow(at)


## The wind of the weather at this place. Weak near the ground, so one can always land.
func wind_on(at: Vector3, body: CollisionObject3D) -> Vector3:
	var push := wind_push()
	if push.length_squared() < 0.01:
		return Vector3.ZERO
	push *= 1.0 - clampf(main.progress.bonus("wind_guard"), 0.0, 0.9)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 6.0, 1, [body.get_rid()]))
	return push * (1.0 if hit.is_empty() else 0.25 + 0.75 * at.distance_to(hit["position"]) / 6.0)


## How much stamina flying takes, 1 = as usual.
func effort(in_current: bool) -> float:
	var share := 1.0 - clampf(main.progress.bonus("flight"), 0.0, 0.8)
	share *= 1.0 + float(rules["flight"]["wind_cost"]) * storminess() * (1.0 - clampf(main.progress.bonus("wind_guard"), 0.0, 0.9))
	return share * (float(rules["flight"]["in_current"]) if in_current else 1.0)


## Free, dry ground on an island, `from` to `to` metres from a place in the world. INF if there is none.
## Small islands are searched whole. What grows there is made real first, so rays can find it.
func spot_near(island: Node3D, around: Vector3, from: float, to: float, rng: RandomNumberGenerator) -> Vector3:
	if island != main.world:
		return island.to_global(island.open_spot(rng, 0.6))
	var middle := Vector2(around.x, around.z)
	var at: Vector3 = main.world.land.open_spot(rng, from, to, middle)
	if not main.world.land.inside(at.x, at.z, 3.0) or Vector2(at.x, at.z).distance_to(middle) < from * 0.9:
		return Vector3.INF
	main.world.wake(at, 4.0)
	return at


## Whether nothing is above: no roof, no cave.
func open_above(at: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.UP * 30.0, 1, [main.player.get_rid()])).is_empty()


# --- Calendar ---------------------------------------------------------------

func visits(from_day: float, days: float) -> Array[Dictionary]:
	return calendar.visits(from_day, days)


## What drifts by now: { id, kind, seed, start, end, hours, t } or {}.
func visitor() -> Dictionary:
	var now := day
	var one := _guest
	if one.is_empty() or now >= one["end"] or now < one["start"]:
		var list := calendar.visits(now, 0.0)
		one = list[-1] if not list.is_empty() else {}
	if one.is_empty():
		return {}
	one = one.duplicate()
	one["hours"] = (one["end"] - now) * 24.0
	one["t"] = clampf((now - one["start"]) / (one["end"] - one["start"]), 0.0, 1.0)
	return one


## For tests: this kind is here from now on, "" ends that.
func invite(kind: String, days := 0.7) -> void:
	_guest = {} if kind == "" else { "id": "%s_test%d" % [kind, floori(day * 1000.0)], "kind": kind, "seed": 77, "start": day, "end": day + days, "number": -1 }
	look()


func _note_bonus() -> void:
	var bonus: float = main.progress.bonus("visitors")
	var last: float = calendar.rich[-1][1] if not calendar.rich.is_empty() else 0.0
	if is_equal_approx(bonus, last):
		return
	calendar.rich.append([day, bonus])
	if calendar.rich.size() > 12:
		calendar.rich.pop_front()


## Days that the sky page looks ahead.
func foresight() -> float:
	return 1.0 + main.progress.bonus("forecast")


## The part of the price of pulling an island that is saved now, see anchor.gd.
func pull_discount(island: String) -> float:
	return float(rules["calendar"]["discount"]) if not calendar.good_currents(island, day, 0.0).is_empty() else 0.0


func tower() -> Node3D:
	for part: Node3D in main.building.placed_parts():
		if part.get_meta("part") == "anchor_tower":
			return part
	return null


## The visit that was asked to stay longer and has not left yet, or {}.
func booking() -> Dictionary:
	for number: int in calendar.booked:
		var one := calendar.visit(number)
		if one["end"] > day:
			return one
	return {}


## Why this visit cannot be booked, or "".
func booking_problem(visit: Dictionary) -> String:
	if visit.is_empty() or calendar.visit(int(visit.get("number", -1))).is_empty():
		return "Nobody comes then"
	if visit["start"] <= day:
		return "It is already here"
	if tower() == null:
		return "Needs an anchor tower"
	if not booking().is_empty():
		return "Only one can be booked at a time"
	var short: String = main.progress.have(rules["calendar"]["booking_price"])
	return "Not enough " + short if short != "" else ""


## The anchor will hold this one for a while, so it stays half as long again.
func book(visit: Dictionary) -> bool:
	if booking_problem(visit) != "" or not main.progress.pay(rules["calendar"]["booking_price"]):
		return false
	calendar.booked[int(visit["number"])] = true
	return true


## Until it has arrived the price comes back.
func cancel_booking() -> bool:
	var one := booking()
	if one.is_empty() or one["start"] <= day:
		return false
	calendar.booked.erase(one["number"])
	for thing: String in rules["calendar"]["booking_price"]:
		main.progress.give(thing, int(rules["calendar"]["booking_price"][thing]))
	return true


## Short text under the clock, "" for nothing special.
func headline() -> String:
	if events.running():
		return events.title()
	var visit := visitor() if main.progress.has("journal") else {}
	if not visit.is_empty() and visit["hours"] < 6.0:
		return "%s leaves in %d h" % [rules["visitors"][visit["kind"]]["name"], maxi(ceili(visit["hours"]), 1)]
	var short: String = rules["weather"]["kinds"][_now].get("short", "")
	if short != "":
		return short
	if not visit.is_empty():
		return "%s drifts by" % rules["visitors"][visit["kind"]]["name"]
	return ""


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	return { "seed": calendar.seed_number, "day": day, "booked": calendar.booked.keys(), "rich": calendar.rich, "weather": weather.save_data(), "currents": currents.save_data(), "events": events.save_data() }


func load_data(data: Dictionary) -> void:
	calendar.seed_number = clampi(int(Save.number(data.get("seed"), calendar.seed_number)), 0, 0x7fffffff)
	calendar.forget()
	_days = floori(clampf(Save.number(data.get("day"), 0.0), 0.0, 1e6))
	_last_hour = _hour()
	calendar.booked.clear()
	for value: Variant in Save.list(data.get("booked")):
		var number := int(Save.number(value, -1.0))
		if number > 0 and absi(number - _days) < 30 and calendar.booked.size() < 4:
			calendar.booked[number] = true
	calendar.rich.clear()
	for entry: Variant in Save.list(data.get("rich")):
		if entry is Array and entry.size() == 2 and calendar.rich.size() < 12:
			calendar.rich.append([Save.number(entry[0], 0.0), clampf(Save.number(entry[1], 0.0), 0.0, 5.0)])
	_note_bonus()
	weather.load_data(Save._dictionary(data.get("weather")))
	currents.load_data(Save._dictionary(data.get("currents")))
	events.load_data(Save._dictionary(data.get("events")))
	_seen = visitor().get("id", "")
	_now = weather_now()
	_good.clear()
	weather.snap()
