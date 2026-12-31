extends RefCounted
## Wind, rain, thunder and birds, and what stands around: fires, water and machines. Of each kind only the nearest is
## heard. A few times per second one kind after the other is looked for, so that it costs little.

const Land = preload("res://scripts/world/land.gd")

const LOOK := 0.1 ## seconds until the next kind is looked at
const REACH := 1.15 ## how much further than a sound carries things are looked for, so that it fades in

var edge := 0.0 ## 0 = in the middle of an island, 1 = at its shore or in the air
var shelter := 0.0 ## 1 = under a roof

var _sound: Node
var _main: Node
var _wait := 0.0
var _was_below := false
var _turn := 0
var _bird := 4.0
var _call := 10.0
var _flash := -1.0
var _thunder: Array[Array] = [] # [when, how loud, pitch]


func _init(sound: Node) -> void:
	_sound = sound
	_main = sound.main


func step(delta: float) -> void:
	if _main.dungeons and _main.dungeons.inside():
		_below()
		return
	if _was_below:
		_was_below = false
		_sound.hold("stream", 0.0)
	_watch_sky(delta)
	_sound.hold("deep", float(_main.underwater != null and _main.underwater.under), Vector3.INF, 1.0, 0.5)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = LOOK
	_turn = (_turn + 1) % 5
	match _turn:
		0:
			_air()
		1:
			_nearest_of("fire", _fires())
		2:
			var fountains := _built("water")
			if fountains.is_empty():
				_water("stream", false)
			else:
				_nearest_of("stream", fountains)
		3:
			_water("waterfall", true)
		4:
			_machines()


## In a dungeon nothing of the sky is heard: only a hum from the deep, and the nearest fire.
func _below() -> void:
	_was_below = true
	_wait = 0.0
	_thunder.clear()
	for id: String in ["air_day", "air_night", "air_storm", "rain", "air_high", "waterfall", "machine_hum", "machine_work"]:
		_sound.hold(id, 0.0, Vector3.INF, 1.0, 0.8)
	_sound.hold("deep", 1.0 if _main.underwater != null and _main.underwater.under else 0.42, Vector3.INF, 1.0, 0.8)
	var fire: Vector3 = _main.dungeons.run.nearest_fire(_sound.ear())
	_sound.hold("fire", 1.0 if fire.is_finite() else 0.0, fire, 1.0, 0.6)


# --- The air ----------------------------------------------------------------------

func _air() -> void:
	var ear: Vector3 = _sound.ear()
	edge = _edge(_main.player.global_position)
	shelter = move_toward(shelter, 0.0 if _main.sky.open_above(ear) else 1.0, 0.35)
	var night: float = _main.atmosphere.night_amount()
	var open: float = (1.0 - 0.6 * shelter) * (1.0 - 0.75 * float(_main.atmosphere.cave))
	var storm: float = clampf(float(_main.sky.weather.now("wind")), 0.0, 1.0)
	var rain: float = _main.sky.weather.now("rain")
	var calm: float = (1.0 - 0.5 * storm) * (1.0 - 0.4 * rain) * open
	_sound.hold("air_day", calm * (1.0 - night), Vector3.INF, 1.0, 3.0)
	_sound.hold("air_night", calm * night, Vector3.INF, 1.0, 3.0)
	_sound.hold("air_storm", storm * open, Vector3.INF, 1.0, 3.0)
	_sound.hold("rain", rain * lerpf(1.0, 0.45, shelter) * (1.0 - 0.8 * float(_main.atmosphere.cave)), Vector3.INF, 1.0, 2.5)
	_sound.hold("air_high", edge * open, Vector3.INF, 1.0, 2.5)


## How close the shore of the island below is.
func _edge(at: Vector3) -> float:
	if _main.discovery.here == "":
		return 1.0
	var gap := 1000.0
	for land: Land in _main.world.lands():
		var here := land.to_local(at)
		if absf(here.x) < land.half and absf(here.z) < land.half:
			gap = land.rim(atan2(here.z, here.x)) - Vector2(here.x, here.z).length()
	return clampf(1.0 - gap / 16.0, 0.0, 1.0)


func _watch_sky(delta: float) -> void:
	var weather: Node = _main.sky.weather
	var flash: float = weather._flash
	if flash >= 0.0 and (_flash < 0.0 or flash < _flash):
		var gap: float = weather._bolt.global_position.distance_to(_sound.ear())
		_thunder.append([_sound.clock + clampf(gap / 110.0, 0.12, 3.5), lerpf(2.0, -9.0, clampf(gap / 230.0, 0.0, 1.0)), 1.1 if gap < 40.0 else 0.92])
	_flash = flash
	if not _thunder.is_empty() and _sound.clock >= float(_thunder[0][0]):
		var one: Array = _thunder.pop_front()
		_sound.play("thunder", Vector3.INF, one[1] - 5.0 * shelter, one[2])

	_bird -= delta
	_call -= delta
	if _bird > 0.0 and _call > 0.0:
		return
	var night: float = _main.atmosphere.night_amount()
	var quiet: bool = _main.discovery.here != "" and weather.now("rain") < 0.2 and weather.now("wind") < 0.6 and _main.atmosphere.cave < 0.3
	if _bird <= 0.0:
		_bird = randf_range(3.5, 11.0)
		if quiet and night < 0.3:
			_sound.play("bird", _around(10.0, 34.0))
	if _call <= 0.0:
		_call = randf_range(14.0, 36.0)
		if quiet and night > 0.7:
			_sound.play("night_call", _around(20.0, 50.0))


func _around(from: float, to: float) -> Vector3:
	var turn := randf() * TAU
	return _sound.ear() + Vector3(cos(turn), 0.0, sin(turn)) * randf_range(from, to) + Vector3.UP * randf_range(2.0, 8.0)


# --- Things nearby ----------------------------------------------------------------

func _nearest_of(id: String, things: Array) -> void:
	var ear: Vector3 = _sound.ear()
	var best := Vector3.INF
	var least := pow(_sound.rules[id].distance * REACH, 2.0)
	for thing: Variant in things:
		if is_instance_valid(thing) and thing.is_inside_tree():
			var gap: float = ear.distance_squared_to(thing.global_position)
			if gap < least:
				least = gap
				best = thing.global_position + Vector3.UP * 0.5
	_sound.hold(id, 1.0 if best.is_finite() else 0.0, best, 1.0, 0.8)


func _fires() -> Array:
	return _main.survival.cooking.fires.keys() + _built("fire")


## Parts close by that burn or splash like the real thing: `eases` in data/parts.json.
func _built(kind: String) -> Array:
	var reach: float = _sound.rules["fire" if kind == "fire" else "stream"].distance * REACH
	return _main.building.placed_parts().filter(func(part: Node3D) -> bool:
		return _main.building.definition(part.get_meta("part")).get("eases", "") == kind and part.global_position.distance_to(_sound.ear()) < reach)


## Large islands say where their water is (land.gd). Small ones have one fall, over the shore.
func _water(id: String, falls: bool) -> void:
	var ear: Vector3 = _sound.ear()
	var best := Vector3.INF
	var reach: float = _sound.rules[id].distance * REACH
	var least := reach * reach
	for land: Land in _main.world.lands():
		if not land.is_inside_tree():
			continue
		var here := land.to_local(ear)
		if absf(here.x) > land.half + reach or absf(here.z) > land.half + reach:
			continue
		for at in land.falls if falls else land.streams:
			var gap := here.distance_squared_to(at)
			if gap < least:
				least = gap
				best = land.to_global(at)
	_sound.hold(id, 1.0 if best.is_finite() else 0.0, best, 1.0, 1.0)


## The nearest machine that works, and the nearest thing that only makes or stores energy.
func _machines() -> void:
	var ear: Vector3 = _sound.ear()
	var energy: Node = _main.energy
	var hum := Vector3.INF
	var work := Vector3.INF
	var least := [pow(_sound.rules["machine_hum"].distance * REACH, 2.0), pow(_sound.rules["machine_work"].distance * REACH, 2.0)]
	for net: Dictionary in energy.networks:
		for device: Variant in net["nodes"]:
			if not is_instance_valid(device):
				continue
			var gap: float = ear.distance_squared_to(device.global_position)
			if gap < least[1] and not energy.machine_of(device).is_empty() and energy._state.has(device) and energy.works(device):
				least[1] = gap
				work = device.global_position + Vector3.UP
			elif gap < least[0] and energy.makes(device) > 0.0:
				least[0] = gap
				hum = device.global_position + Vector3.UP
	_sound.hold("machine_hum", 1.0 if hum.is_finite() else 0.0, hum, 1.0, 0.8)
	_sound.hold("machine_work", 1.0 if work.is_finite() else 0.0, work, 1.0, 0.8)
