extends Node3D
## Everything that is heard. data/sounds.json says which files a sound has, how loud it is and how far it carries;
## tools/assets/make_sounds.py makes the files. See docs/SOUND.md.
##
## play() starts a sound once, hold() keeps a loop going. This file listens to the signals of the other systems, or looks
## at them where there is no signal, so that they need not know about it. scripts/sound/ holds the music, what the
## surroundings sound like, and the creatures.

const Controls = preload("res://scripts/core/controls.gd")
const Gfx = preload("res://scripts/core/gfx.gd")
const Save = preload("res://scripts/saves/save_game.gd")
const Creature = preload("res://scripts/creatures/creature.gd")
const Hook = preload("res://scripts/player/hook.gd")
const SkyIsland = preload("res://scripts/world/world_sky_island.gd")
const Music = preload("res://scripts/sound/music.gd")
const Surroundings = preload("res://scripts/sound/surroundings.gd")
const Voices = preload("res://scripts/sound/voices.gd")

signal played(id: String, at: Vector3) ## `at` is Vector3.INF for what has no place

const PATH := "res://data/sounds.json"
const FOLDER := "res://assets/audio/%s.wav"
const BUSES := { "Music": "volume_music", "Effects": "volume_effects", "Ambience": "volume_ambience", "Interface": "volume_interface" }
const DULLED := { "Effects": 900.0, "Ambience": 520.0, "Music": 1500.0 } ## what one hears under water ends at so many Hz
const LIFT := 6.0 ## dB on everything: the sounds are quiet so that many fit together, and a limiter catches the rest
const FLAT := 10 ## voices for sounds without a place
const DEEP := 20 ## voices for sounds in the world
const LOADS := 3 ## files that are read per frame after the start
const CHIPS := 0.32 ## seconds between two chips under the beam, as in gathering.gd


## One entry of data/sounds.json.
class Rule:
	var files: Array[String] = []
	var streams: Array[AudioStream] = []
	var volume := 0.0
	var low := 1.0
	var high := 1.0
	var distance := 0.0
	var bus := &"Effects"
	var gap := 0.05
	var most := 2
	var rank := 1
	var loop := false
	var before := -1 # the file that was heard last
	var last := -100.0 # when


## A player from the pool, and what it is busy with.
class Voice:
	var player: Node
	var id := ""
	var rank := 0
	var since := 0.0


## A sound that goes on for as long as somebody wants it.
class Loop:
	var rule: Rule
	var player: Node
	var level := 0.0
	var goal := 0.0
	var pitch := 1.0
	var at := Vector3.INF
	var seconds := 0.4 # to fade in or out


var main: Node
var rules := {} ## id -> Rule
var data := {}
var music: Music
var surroundings: Surroundings
var voices: Voices
var sunk := 0.0 ## 1 = the camera is under water
var clock := 0.0 ## seconds since the start

var _flat: Array[Voice] = []
var _deep: Array[Voice] = []
var _loops := {} # id -> Loop
var _to_load: Array[String] = []
var _away := false # another window is in front
var _in_air := 0.0
var _glides := false
var _hook_was := 0
var _step_was := 0
var _rest := 0.0
var _hooked_up := false # weapons.gd calls attack() itself
var _late: Array[Array] = [] # [time, id] of shots that come a moment after the click
var _shot := -10.0 # when the player last fired
var _beamed := -10.0 # when the beam last worked
var _chips := 0.0
var _page := ""
var _crate: Node3D
var _hovered: Control
var _ray := PhysicsRayQueryParameters3D.new()


func setup(game: Node) -> void:
	main = game
	process_mode = PROCESS_MODE_ALWAYS


func _ready() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	for id: String in data["sounds"]:
		rules[id] = _rule(data["sounds"][id])
	for species: String in data["voices"]:
		for mood in Voices.MOODS:
			var rule := _rule(data["voice"])
			rule.files.append("voices/voice_%s_%s" % [species, mood])
			rule.streams.resize(1)
			rules["voice_%s_%s" % [species, mood]] = rule
	for id: String in rules:
		_to_load.append(id)
	_make_buses()
	for i in FLAT:
		_flat.append(_voice(AudioStreamPlayer.new()))
	for i in DEEP:
		_deep.append(_voice(_placed()))
	_ray.collision_mask = 1
	_ray.exclude = [main.player.get_rid()]
	music = Music.new()
	music.setup(self, data["music"])
	add_child(music)
	surroundings = Surroundings.new(self)
	voices = Voices.new(self)
	_connect_player()
	_connect_building()
	_connect_world()
	_connect_news()
	Gfx.instance.sound_changed.connect(_on_setting)
	_apply()


func _exit_tree() -> void:
	for voice in _flat + _deep:
		voice.player.stop()
	for one: Loop in _loops.values():
		one.player.stop()


# --- Volume -----------------------------------------------------------------

## The buses stay when the game starts anew, see switch_to() in homes.gd.
func _make_buses() -> void:
	for title: String in BUSES:
		if AudioServer.get_bus_index(title) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, title)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		limiter.release = 0.15
		AudioServer.add_bus_effect(0, limiter)
	for title: String in DULLED:
		var bus := AudioServer.get_bus_index(title)
		if AudioServer.get_bus_effect_count(bus) == 0:
			AudioServer.add_bus_effect(bus, AudioEffectLowPassFilter.new())
		AudioServer.set_bus_effect_enabled(bus, 0, false)


## Under water one hears everything as if from far away.
func _sink(delta: float) -> void:
	var before := sunk
	sunk = move_toward(sunk, 1.0 if main.underwater and main.underwater.under else 0.0, delta * 3.5)
	if sunk == before:
		return
	for title: String in DULLED:
		var bus := AudioServer.get_bus_index(title)
		(AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter).cutoff_hz = lerpf(9000.0, float(DULLED[title]), sqrt(sunk))
		AudioServer.set_bus_effect_enabled(bus, 0, sunk > 0.0)


## Tests, screenshots and benchmarks play everything, but nobody hears it.
static func silent() -> bool:
	return Save.forced or not Controls.may_capture()


func _apply() -> void:
	var all := float(Gfx.instance.value("volume_master"))
	AudioServer.set_bus_volume_db(0, LIFT + decibels(all))
	AudioServer.set_bus_mute(0, silent() or all <= 0.0 or _away and bool(Gfx.instance.value("mute_background")))
	for title: String in BUSES:
		var share := float(Gfx.instance.value(BUSES[title]))
		var bus := AudioServer.get_bus_index(title)
		AudioServer.set_bus_volume_db(bus, decibels(share))
		AudioServer.set_bus_mute(bus, share <= 0.0)


## The place of a slider as loudness: half way sounds about half as loud.
static func decibels(share: float) -> float:
	return linear_to_db(pow(clampf(share, 0.0001, 1.0), 1.5))


## Lets the player hear what the slider does, also while the menu holds the game.
func _on_setting(key: String) -> void:
	_apply()
	match key:
		"volume_music":
			music.hurry()
		"volume_master", "volume_effects":
			play("place_wood", Vector3.INF, 0.0, 1.0, true)
		"volume_interface":
			play("ui_note")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_away = what == NOTIFICATION_APPLICATION_FOCUS_OUT
		if is_inside_tree() and Gfx.instance:
			_apply()


# --- Files ------------------------------------------------------------------

func _rule(entry: Dictionary) -> Rule:
	var rule := Rule.new()
	rule.files.assign(entry.get("files", []))
	rule.streams.resize(rule.files.size())
	rule.volume = float(entry["volume"])
	rule.low = float(entry["pitch"][0])
	rule.high = float(entry["pitch"][1])
	rule.distance = float(entry["distance"])
	rule.bus = StringName(entry["bus"])
	rule.gap = float(entry["gap"])
	rule.most = int(entry["most"])
	rule.rank = int(entry["rank"])
	rule.loop = entry.get("loop", false)
	return rule


func stream(rule: Rule, i: int) -> AudioStream:
	if rule.streams[i] == null:
		rule.streams[i] = load(FOLDER % rule.files[i])
		if rule.streams[i] == null:
			push_error("Sound: no file " + rule.files[i])
	return rule.streams[i]


## A few per frame, so that the start does not take longer. What is needed earlier is read at once.
func _load_some() -> void:
	var left := LOADS
	while left > 0 and not _to_load.is_empty():
		var rule: Rule = rules[_to_load.back()]
		var i := rule.streams.find(null)
		if i < 0:
			_to_load.pop_back()
			continue
		if stream(rule, i) == null:
			_to_load.pop_back()
		left -= 1


# --- Playing ----------------------------------------------------------------

func _voice(player: Node) -> Voice:
	var voice := Voice.new()
	voice.player = player
	add_child(player)
	return voice


func _placed() -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	player.attenuation_filter_cutoff_hz = 20500.0 # no filter
	player.panning_strength = 0.8
	player.top_level = true
	return player


func _carry(player: AudioStreamPlayer3D, distance: float) -> void:
	player.unit_size = distance * 0.22
	player.max_distance = distance


## Where the player hears from.
func ear() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	return camera.global_position if camera else main.player.global_position


## Plays a sound once. Without a place, or if it has no distance, it is the same everywhere. `louder` is in dB. Returns
## whether it is heard: not when it is too far away, came only a moment ago, or more important sounds take all voices.
func play(id: String, at := Vector3.INF, louder := 0.0, pitch := 1.0, always := false) -> bool:
	var rule: Rule = rules.get(id)
	if rule == null:
		push_error("Sound: there is no " + id)
		return false
	if clock - rule.last < rule.gap:
		return false
	var placed := rule.distance > 0.0 and at.is_finite()
	if placed and ear().distance_squared_to(at) > rule.distance * rule.distance:
		return false
	var voice := _free(_deep if placed else _flat, id, rule)
	if voice == null:
		return false
	var i := randi() % rule.files.size()
	if i == rule.before:
		i = (i + 1) % rule.files.size()
	rule.before = i
	rule.last = clock
	voice.id = id
	voice.rank = rule.rank
	voice.since = clock
	var player := voice.player
	player.stream = stream(rule, i)
	player.volume_db = rule.volume + louder
	player.pitch_scale = maxf(randf_range(rule.low, rule.high) * pitch, 0.1)
	player.bus = rule.bus
	player.process_mode = PROCESS_MODE_ALWAYS if always or rule.bus == &"Interface" else PROCESS_MODE_PAUSABLE
	if placed:
		_carry(player, rule.distance)
		player.global_position = at
	player.play()
	played.emit(id, at if placed else Vector3.INF)
	return true


## A voice for this sound: the oldest of the same kind if there are enough of them, one that is silent, or the oldest of
## those that matter least.
func _free(pool: Array[Voice], id: String, rule: Rule) -> Voice:
	var same: Voice
	var silent_one: Voice
	var least: Voice
	var count := 0
	for voice in pool:
		if not voice.player.playing:
			silent_one = voice
			continue
		if voice.id == id:
			count += 1
			if same == null or voice.since < same.since:
				same = voice
		if least == null or voice.rank < least.rank or voice.rank == least.rank and voice.since < least.since:
			least = voice
	if count >= rule.most:
		return same
	if silent_one:
		return silent_one
	return least if least.rank <= rule.rank else null


## Keeps a loop at this level, 0 to 1, until it is told something else; 0 lets it fade away.
func hold(id: String, level: float, at := Vector3.INF, pitch := 1.0, seconds := 0.4) -> void:
	var one: Loop = _loops.get(id)
	if one == null:
		if level <= 0.0:
			return
		one = Loop.new()
		one.rule = rules[id]
		one.player = _placed() if one.rule.distance > 0.0 else AudioStreamPlayer.new()
		if one.rule.distance > 0.0:
			_carry(one.player, one.rule.distance)
		one.player.bus = one.rule.bus
		one.player.process_mode = PROCESS_MODE_ALWAYS if one.rule.bus == &"Ambience" else PROCESS_MODE_PAUSABLE
		add_child(one.player)
		one.player.stream = stream(one.rule, 0)
		_loops[id] = one
	one.goal = level
	one.seconds = seconds
	if level > 0.0:
		one.pitch = pitch
		if at.is_finite():
			if one.level <= 0.0:
				one.player.global_position = at
			one.at = at


func level_of(id: String) -> float:
	return _loops[id].level if _loops.has(id) else 0.0


## How many sounds are heard at this moment, with loops and music.
func sounding() -> int:
	var count := 0
	for voice in _flat:
		count += int(voice.player.playing)
	for voice in _deep:
		count += int(voice.player.playing)
	for id: String in _loops:
		count += int(_loops[id].player.playing)
	return count + music.sounding()


func _move_loops(delta: float) -> void:
	for id: String in _loops:
		var one: Loop = _loops[id]
		if one.level == 0.0 and one.goal <= 0.0:
			continue
		if one.player.process_mode == PROCESS_MODE_PAUSABLE and get_tree().paused:
			continue
		one.level = move_toward(one.level, one.goal, delta / maxf(one.seconds, 0.01))
		if one.level <= 0.0:
			one.player.stop()
			continue
		one.player.volume_db = one.rule.volume + linear_to_db(one.level)
		one.player.pitch_scale = one.pitch
		if one.at.is_finite():
			one.player.global_position = one.player.global_position.lerp(one.at, minf(delta * 6.0, 1.0))
		if not one.player.playing:
			one.player.play(randf() * one.player.stream.get_length())


# --- Every frame --------------------------------------------------------------

func _process(delta: float) -> void:
	clock += delta
	_load_some()
	_move_loops(delta)
	_watch_interface()
	if get_tree().paused:
		return
	_sink(delta)
	_watch_player(delta)
	_watch_weapon()
	_watch_beam(delta)
	_watch_anchor()
	surroundings.step(delta)
	voices.step(delta)


# --- The player ---------------------------------------------------------------

func _connect_player() -> void:
	var player: CharacterBody3D = main.player
	player.footstep.connect(func(at: Vector3) -> void: play("step_" + ground(at), at, 1.5 if player.hurried else 0.0))
	player.jumped.connect(func() -> void: play("air_jump" if _in_air > 0.25 and not player.swimming else "jump", player.global_position))
	player.landed.connect(func(speed: float) -> void:
		var at := player.global_position
		if player.immersed < 0.3:
			play("land", at, clampf((speed - 9.0) * 0.6, -6.0, 3.0))
			play("step_" + ground(at), at))
	player.fell_hard.connect(func(_harm: float) -> void: play("land_hard", player.global_position))
	player.splashed.connect(func(at: Vector3, strength: float) -> void:
		if strength > 0.2:
			play("splash", at, linear_to_db(clampf(strength, 0.3, 1.0)) * 0.7)
		elif player.swimming:
			play("swim", at))
	player.health_changed.connect(func(_value: float, change: float) -> void:
		if change < -0.5:
			play("hurt", Vector3.INF, clampf(-change * 0.15 - 3.0, -3.0, 2.0)))
	player.died.connect(play.bind("faint"))
	player.fell.connect(play.bind("faint"))


## What is under this place: grass, earth, stone, wood or water.
func ground(at: Vector3) -> String:
	if main.player.immersed > 0.06:
		return "water"
	_ray.from = at + Vector3.UP * 0.6
	_ray.to = at + Vector3.DOWN * 0.5
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return "grass"
	var body: Node3D = hit["collider"]
	var part: Node3D = body.get_meta("belongs_to", body)
	if part.has_meta("part"):
		return "wood" if part.get_meta("style", "stone") == "wood" else "stone"
	if body.has_meta("resource"):
		return "wood" if body.get_meta("resource") == "wood" else "stone"
	for land: Node3D in main.world.lands():
		var here: Vector3 = land.to_local(hit["position"])
		if absf(here.x) < land.half and absf(here.z) < land.half and absf(land.height_at(here.x, here.z) - here.y) < 0.35:
			return land.kind_at(here.x, here.z)
	return "grass" if body is SkyIsland else "stone" # an island without a file, or a ruin


func _watch_player(delta: float) -> void:
	var player: CharacterBody3D = main.player
	_in_air = 0.0 if player.is_on_floor() or player.swimming else _in_air + delta
	var glides: bool = player.gliding > 0.5
	if glides != _glides:
		_glides = glides
		play("glider_open" if glides else "glider_close", player.global_position)
	var speed: float = player.velocity.length()
	var wind := 0.0
	if glides or player.flying:
		wind = clampf(0.35 + speed / 22.0, 0.0, 1.0)
	elif _in_air > 0.5:
		wind = clampf((speed - 12.0) / 20.0, 0.0, 0.9)
	hold("glide_wind", wind, Vector3.INF, clampf(0.85 + speed / 60.0, 0.85, 1.25), 0.7)

	var state: int = main.hook.state
	if state != _hook_was:
		if state == Hook.State.FLY:
			play("hook_shoot", player.global_position)
		elif state == Hook.State.IDLE and _hook_was != Hook.State.FLY:
			play("hook_free", player.global_position)
		elif _hook_was == Hook.State.FLY:
			play("hook_hold", main.hook._tip)
		_hook_was = state
	hold("hook_reel", 1.0 if state == Hook.State.PULL else (0.5 if state == Hook.State.LOWER else 0.0), player.global_position, 1.0 if state == Hook.State.PULL else 0.85, 0.12)


## Called for each attack, with nothing left to shoot or not. weapons.gd can call it itself: main.sound.attack(id, empty).
func attack(id: String, empty := false) -> void:
	_hooked_up = true
	_heard_attack(id, empty)


func _heard_attack(id: String, empty: bool) -> void:
	if empty:
		play("weapon_empty")
		return
	var rule: Dictionary = main.weapons.rules.get(id, {})
	var entry: Dictionary = data["weapons"].get(id, data["weapons"].get(rule.get("pose", ""), {}))
	if entry.is_empty():
		return
	if rule.get("kind") == "ranged":
		_shot = clock
	if entry.get("delay", false):
		_late.append([clock + float(rule.get("wait", 0.0)), entry["use"]])
	else:
		play(entry["use"], main.player.global_position + Vector3.UP * 1.2)


## The pause after an attack begins at once, so its jump tells that there was one.
func _watch_weapon() -> void:
	if not _late.is_empty() and clock >= float(_late[0][0]):
		play(_late.pop_front()[1], main.player.global_position + Vector3.UP * 1.2)
	if _hooked_up:
		return
	var rest: float = main.weapons._rest
	if rest > _rest + 0.05:
		var id: String = main.weapons.ready_one()
		_heard_attack(id, main.weapons.shots_left(id) == 0)
	_rest = rest


func _watch_beam(delta: float) -> void:
	var tool: Node3D = main.gathering
	var works: bool = tool._body != null and not tool._picking
	hold("beam", 1.0 if works else 0.0, main.player.global_position + Vector3.UP * 1.2, 0.94 + 0.16 * float(tool.share), 0.12)
	if not works:
		_chips = CHIPS * 0.6
		return
	_beamed = clock
	_chips -= delta
	if _chips <= 0.0:
		_chips = CHIPS
		_material("chip_", tool._job["resource"], tool._hit)


const GEMS := ["sunglass", "rime", "emberstone"] # sound like crystal


## The sound of this material, if there is one.
func _material(what: String, kind: String, at: Vector3) -> void:
	var id := what + ("crystal" if kind in GEMS else kind)
	play(id if rules.has(id) else what + "stone", at)


# --- Building and things --------------------------------------------------------

func _connect_building() -> void:
	var building: Node3D = main.building
	building.part_placed.connect(func(at: Vector3, kind: String) -> void: _material("place_", kind, at))
	building.part_loosened.connect(func(at: Vector3, kind: String) -> void: _material("chip_", kind, at))
	building.part_removed.connect(func(at: Vector3, kind: String) -> void: _material("remove_", kind, at))
	building.door_used.connect(func(body: Node3D) -> void: play("door", body.global_position + Vector3.UP))
	building.crafted.connect(func(_id: String) -> void: play("craft"))
	building.consumed.connect(func(_id: String) -> void: play("eat"))
	building.selection_changed.connect(func(_index: int) -> void: play("ui_slot"))
	building.tower_used.connect(func(_tower: Node3D) -> void: play("tower_use"))
	building.message.connect(_on_message)
	building.harvested.connect(_on_harvested)
	main.creatures.loot.collected.connect(func(_id: String, _amount: int, _at: Vector3) -> void: play("pickup"))


## Trees fall and rocks break under the beam. The same things also come from machines and from creatures that work.
func _on_harvested(resource: String, _amount: int, at: Vector3) -> void:
	if clock - _beamed < 0.4 and resource in ["wood", "stone", "crystal"] + GEMS:
		_beamed = -10.0
		play({ "wood": "tree_fall", "stone": "rock_break", "crystal": "crystal_break" }.get(resource, "crystal_break"), at)
	else:
		play("pick", at)


## Most of what building.gd and anchor.gd say is why something cannot be done.
func _on_message(text: String) -> void:
	for sign: String in data["good_news"]:
		if sign in text:
			return
	play("ui_refuse")


# --- The world ----------------------------------------------------------------

func _connect_world() -> void:
	var creatures: Node3D = main.creatures
	creatures.bonded.connect(func(_creature: Node3D) -> void: play("new_friend"))
	creatures.hatched.connect(func(_at: Vector3) -> void: play("new_friend"))
	creatures.loved.connect(func(at: Vector3) -> void: play("hearts", at))
	creatures.struck.connect(func(at: Vector3) -> void: play("shot_hit" if clock - _shot < 1.2 else "strike", at))
	main.discovery.read.connect(func(at: Vector3) -> void: play("magic", at))
	main.restoration.mended.connect(func(at: Vector3, _kind: String) -> void: play("magic", at))
	main.ruins.lit.connect(func(at: Vector3, _kind: String) -> void: play("magic", at))
	main.spire.repaired.connect(func(at: Vector3) -> void: play("magic", at))
	main.spire.framed.connect(func(at: Vector3) -> void: play("place_stone", at))
	main.survival.cooking.done.connect(func(_id: String, _fire: Node3D) -> void: play("ui_note"))
	if main.anchor:
		main.anchor.message.connect(_on_message)
		main.anchor.hooked.connect(func(_at: Vector3) -> void: play("chain_hold"))
		main.anchor.docked.connect(func(_island: Node3D, _seam: PackedVector3Array) -> void: play("island_arrive"))


func _watch_anchor() -> void:
	if main.anchor == null:
		return
	var step: int = main.anchor.step
	if step != _step_was:
		_step_was = step
		if step == main.anchor.Step.THROW:
			play("chain_throw")
	hold("island_pull", 1.0 if step == main.anchor.Step.PULL else 0.0, Vector3.INF, 1.0, 1.5)


# --- The interface --------------------------------------------------------------

func _connect_news() -> void:
	main.progress.notice.connect(func(kind: String, _title: String, _text: String) -> void: play(data["notices"].get(kind, "ui_note")))


## Pages have no common signal, and buttons are made in many places, so both are looked at here.
func _watch_interface() -> void:
	var hud: Node = main.hud
	var page := ""
	if hud._menu_open():
		page = "menu"
	elif hud._open_page != "":
		page = hud._open_page
	elif hud._build_open or hud._craft_open or hud._page_open or hud._journal_open or hud._bag_open:
		page = "page"
	if page != _page:
		var crate: bool = "Crate" in [page, _page]
		if page == "Crate":
			_crate = main.storage.here
		var place := _crate.global_position if crate and is_instance_valid(_crate) else Vector3.INF
		if page == "":
			play("crate_close" if crate else "ui_close", place)
		elif _page == "" or page == "menu":
			play("crate_open" if page == "Crate" else "ui_open", place)
		_page = page
	if page == "":
		_hovered = null
		return
	var over := get_viewport().gui_get_hovered_control()
	if over != _hovered:
		_hovered = over
		if _prepare(over):
			play("ui_hover")
	_prepare(get_viewport().gui_get_focus_owner())


## The first time that the mouse or the keys reach a button, its click gets a sound. Returns whether it can be pressed.
func _prepare(what: Control) -> bool:
	var button := what as BaseButton
	if button == null or button.disabled:
		return false
	if not button.pressed.is_connected(_click):
		button.pressed.connect(_click)
	return true


func _click() -> void:
	play("ui_click")
