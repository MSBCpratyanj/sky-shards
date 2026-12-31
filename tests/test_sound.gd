extends "res://tests/support/creature_test.gd"
## The sounds: files, buses, volumes, the limit of voices, and that what happens in the game is heard. Nothing comes out
## of the speakers: the game is muted in tests, see silent() in sound.gd.
## godot --headless --fixed-fps 60 --path . --script res://tests/test_sound.gd

const Gfx = preload("res://scripts/core/gfx.gd")
const Land = preload("res://scripts/world/land.gd")

var sound: Node3D
var heard: Array[String] = []
var _kept := PackedByteArray()


func prepare() -> void:
	_kept = FileAccess.get_file_as_bytes("user://graphics.cfg")


func _run() -> void:
	sound = main.sound
	sound.played.connect(func(id: String, _at: Vector3) -> void: heard.append(id))
	for part: String in ["_test_files", "_test_silence", "_test_volumes", "_test_limit", "_test_ground", "_test_player", "_test_building", "_test_weapons", "_test_creatures", "_test_surroundings", "_test_music", "_test_interface", "_test_long", "_test_again"]:
		if only.is_empty() or part.trim_prefix("_test_") in only:
			print("INFO " + part)
			await call(part)
	if _kept.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://graphics.cfg"))
	else:
		FileAccess.open("user://graphics.cfg", FileAccess.WRITE).store_buffer(_kept)


## Whether this was heard since the last call of listen().
func did_hear(id: String) -> bool:
	return id in heard


func listen() -> void:
	heard.clear()
	for id: String in sound.rules:
		sound.rules[id].last = -100.0


func expect(id: String, what: String) -> void:
	check(did_hear(id), "%s: %s%s" % [what, id, "" if did_hear(id) else ", but heard " + str(heard)])


# --- Files and settings -------------------------------------------------------

func _test_files() -> void:
	var missing: Array[String] = []
	var wrong: Array[String] = []
	for id: String in sound.rules:
		var rule: RefCounted = sound.rules[id]
		if rule.files.is_empty() or AudioServer.get_bus_index(rule.bus) < 1:
			wrong.append(id)
		for i in rule.files.size():
			var stream: AudioStreamWAV = sound.stream(rule, i) as AudioStreamWAV
			if stream == null or stream.get_length() < 0.05:
				missing.append(rule.files[i])
			elif (stream.loop_mode != AudioStreamWAV.LOOP_DISABLED) != rule.loop or rule.loop and absf(float(stream.loop_end) / stream.mix_rate - stream.get_length()) > 0.01:
				wrong.append("%s loops %d, %d of %.2f s" % [rule.files[i], stream.loop_mode, stream.loop_end, stream.get_length()])
			elif stream.format != AudioStreamWAV.FORMAT_QOA:
				wrong.append(rule.files[i] + " is not compressed")
	check(missing.is_empty(), "every file is there: %s" % [missing])
	check(wrong.is_empty(), "loops, buses and compression are right: %s" % [wrong])
	var tracks: Dictionary = sound.data["music"]
	var bad: Array[String] = []
	for id: String in tracks:
		for file: String in tracks[id]["bed"] + tracks[id]["phrases"]:
			var stream: AudioStreamWAV = load(sound.FOLDER % file) as AudioStreamWAV
			if stream == null or (stream.loop_mode != AudioStreamWAV.LOOP_DISABLED) != (file in tracks[id]["bed"]):
				bad.append(file)
	check(bad.is_empty(), "the music is there: %s" % [bad])
	var silent := Species.order().filter(func(id: String) -> bool: return not sound.rules.has("voice_%s_idle" % id))
	check(silent.is_empty(), "every species has a voice: %s" % [silent])
	var unused: Array[String] = []
	var known: Array[String] = []
	for id: String in sound.rules:
		known.append_array(sound.rules[id].files)
	for id: String in tracks:
		known.append_array(tracks[id]["bed"] + tracks[id]["phrases"])
	for folder in ["effects", "interface", "ambience", "music", "voices"]:
		for file in ResourceLoader.list_directory("res://assets/audio/" + folder):
			if not folder.path_join(file.get_basename()) in known:
				unused.append(file)
	check(unused.is_empty(), "no file is left over: %s" % [unused])


func _test_silence() -> void:
	check(AudioServer.is_bus_mute(0), "tests are muted")
	check(sound.silent(), "and know why")


func _test_volumes() -> void:
	var gfx: Node = Gfx.instance
	for title: String in sound.BUSES:
		var bus := AudioServer.get_bus_index(title)
		gfx.set_value(sound.BUSES[title], 1.0)
		var loud := AudioServer.get_bus_volume_db(bus)
		gfx.set_value(sound.BUSES[title], 0.5)
		var half := AudioServer.get_bus_volume_db(bus)
		gfx.set_value(sound.BUSES[title], 0.0)
		check(absf(loud) < 0.01 and half < -6.0 and half > -14.0 and AudioServer.is_bus_mute(bus), "%s: 0, %.1f dB, off" % [title, half])
		gfx.set_value(sound.BUSES[title], 0.7)
		check(not AudioServer.is_bus_mute(bus), title + " is back")
	var redrawn := [0]
	gfx.changed.connect(func() -> void: redrawn[0] += 1)
	gfx.set_value("volume_master", 0.35)
	check(redrawn[0] == 0, "a volume does not apply the graphics again")
	gfx.set_value("mute_background", false)
	gfx.save()
	var file := ConfigFile.new()
	file.load("user://graphics.cfg")
	var kept := {}
	for section in file.get_sections():
		for key in file.get_section_keys(section):
			kept[key] = file.get_value(section, key)
	check(is_equal_approx(kept.get("volume_master", 0.0), 0.35) and kept.get("mute_background") == false, "volumes are written")
	gfx._values["volume_master"] = 1.0
	gfx._load()
	check(is_equal_approx(gfx.value("volume_master"), 0.35), "and read again")
	# In the background. silent() keeps it mute here, so only what decides is looked at.
	gfx.set_value("mute_background", true)
	Save.forced = false
	sound._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(AudioServer.is_bus_mute(0) and sound._away, "silent in the background")
	sound._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(not sound._away, "and back in front")
	Save.forced = true
	sound._apply()
	gfx.set_value("volume_master", 0.8)
	check(AudioServer.is_bus_mute(0), "still muted in tests")


# --- Voices ---------------------------------------------------------------------

func _test_limit() -> void:
	var at := player.global_position
	for round in 3:
		for id: String in sound.rules:
			if not sound.rules[id].loop:
				sound.rules[id].last = -100.0
				sound.play(id, at)
	var busy: int = sound._deep.filter(func(v: RefCounted) -> bool: return v.player.playing).size() + sound._flat.filter(func(v: RefCounted) -> bool: return v.player.playing).size()
	check(busy <= sound.FLAT + sound.DEEP and busy > 10, "%d voices for %d kinds of sound" % [busy, sound.rules.size()])
	var children: int = sound.get_child_count()
	for voice: RefCounted in sound._deep + sound._flat:
		voice.player.stop()
	listen()
	for i in 6:
		sound.rules["step_grass"].last = -100.0
		sound.play("step_grass", at)
	var steps: int = sound._deep.filter(func(v: RefCounted) -> bool: return v.player.playing and v.id == "step_grass").size()
	check(steps == sound.rules["step_grass"].most, "%d steps at once" % steps)
	listen()
	sound.play("strike", at)
	check(not sound.play("strike", at), "the same sound again at once is left out")
	check(not sound.play("strike", at + Vector3.RIGHT * 500.0), "far away is not heard")
	check(sound.get_child_count() == children, "no player is added")
	for voice: RefCounted in sound._deep + sound._flat:
		voice.player.stop()


# --- What happens -----------------------------------------------------------------

func _test_ground() -> void:
	var kinds := {}
	for x in range(-120, 121, 6):
		for z in range(-120, 121, 6):
			if main.world.land.inside(x, z, 4.0) and main.world.land.surface_at(x, z) < -900.0:
				var kind: String = main.world.land.kind_at(x, z)
				kinds[kind] = kinds.get(kind, 0) + 1
	check(kinds.size() == 3, "home has %s" % [kinds])
	await wait(20)
	var kind: String = sound.ground(player.global_position)
	check(kind in ["grass", "earth", "stone", "wood"], "under the player is " + kind)


func _test_player() -> void:
	place(open_place(4.0) + Vector3.UP * 0.2)
	await wait(40)
	listen()
	Input.action_press("move_forward")
	await wait(90)
	Input.action_release("move_forward")
	check(heard.any(func(id: String) -> bool: return id.begins_with("step_")), "walking: %s" % [heard])
	await wait(30)
	listen()
	await tap("jump")
	await wait(80)
	expect("jump", "jumping")
	expect("land", "landing")
	listen()
	player.take_damage(12.0, player.global_position + Vector3.RIGHT)
	await wait(5)
	expect("hurt", "a blow")
	listen()
	player.splashed.emit(player.global_position, 0.8)
	expect("splash", "into the water")
	player.fell_hard.emit(20.0)
	expect("land_hard", "a hard landing")
	player.died.emit()
	expect("faint", "knocked out")
	listen()
	player.gliding = 1.0
	sound._watch_player(0.016)
	expect("glider_open", "the glider")
	player.gliding = 0.0
	sound._watch_player(0.016)
	expect("glider_close", "and away")
	main.hook.state = main.hook.State.FLY
	sound._watch_player(0.016)
	expect("hook_shoot", "the hook")
	main.hook._tip = player.global_position
	main.hook.state = main.hook.State.PULL
	sound._watch_player(0.016)
	expect("hook_hold", "it holds")
	check(sound._loops["hook_reel"].goal > 0.0, "it reels in")
	main.hook.state = main.hook.State.IDLE
	sound._watch_player(0.016)
	expect("hook_free", "it lets go")
	await wait(40)
	check(sound.level_of("hook_reel") == 0.0 and not sound._loops["hook_reel"].player.playing, "the reel is still")


func _test_building() -> void:
	rich()
	var at := player.global_position
	listen()
	building.part_placed.emit(at, "wood")
	expect("place_wood", "a wooden part")
	building.part_placed.emit(at, "stone")
	expect("place_stone", "one of stone")
	building.part_placed.emit(at, "crystal")
	expect("place_crystal", "a machine")
	building.part_removed.emit(at, "wood")
	expect("remove_wood", "taken down")
	building.part_removed.emit(at, "crystal")
	expect("remove_stone", "a machine taken down")
	building.part_loosened.emit(at, "wood")
	expect("chip_wood", "a blow on it")
	building.crafted.emit("blade")
	expect("craft", "crafting")
	building.message.emit("No berries left")
	expect("ui_refuse", "not possible")
	listen()
	building.message.emit("Rope made")
	check(not did_hear("ui_refuse"), "good news is no refusal")
	building.inventory["berry"] = 5
	main.survival.hunger = 40.0
	building.consume("berry")
	expect("eat", "eating")
	listen()
	building.harvested.emit("berry", 2, at)
	expect("pick", "berries")
	sound._beamed = sound.clock
	building.harvested.emit("wood", 6, at)
	expect("tree_fall", "a tree")
	sound._beamed = sound.clock
	building.harvested.emit("stone", 6, at)
	expect("rock_break", "a rock")
	creatures.loot.collected.emit("hide", 1, at)
	expect("pickup", "loot")
	main.progress.notice.emit("quest", "a", "b")
	expect("quest_done", "a quest")
	main.progress.notice.emit("tech", "a", "b")
	expect("knowledge", "knowledge")
	main.progress.notice.emit("level", "a", "b")
	expect("level_up", "a level")
	await wait(5)


func _test_weapons() -> void:
	rich()
	for id: String in main.weapons.rules:
		building.inventory[id] = 1
		if main.weapons.rules[id].has("uses"):
			building.inventory[main.weapons.rules[id]["uses"]] = 5
		building.assign(0, id) if id != "fist" else building.assign(0, "")
		building.select(0 if id != "fist" else -1)
		main.weapons._rest = 0.0
		await wait(3)
		listen()
		main.weapons.attack(id)
		await wait(40)
		var rule: Dictionary = main.weapons.rules[id]
		var entry: Dictionary = sound.data["weapons"].get(id, sound.data["weapons"].get(rule["pose"], {}))
		if id == "fist":
			check(not entry.is_empty(), "a fist has a sound")
		else:
			expect(entry.get("use", "?"), id)
		if rule.has("uses"):
			await wait(60)
			building.inventory[rule["uses"]] = 0
			listen()
			main.weapons.attack(id)
			await wait(5)
			expect("weapon_empty", id + " is empty")
	building.select(-1)
	listen()
	creatures.struck.emit(player.global_position)
	check(did_hear("strike") or did_hear("shot_hit"), "a hit")
	sound.attack("spear")
	expect("thrust", "the call for weapons.gd")
	sound._hooked_up = false


func _test_creatures() -> void:
	var at := open_place(4.0)
	place(at)
	await wait(20)
	var pet := friend("mossback", at + Vector3(3, 0, 0))
	await wait(20)
	listen()
	pet.cheer(2.0)
	await wait(12)
	expect("voice_mossback_happy", "petted")
	listen()
	sound.voices._known[pet].next = 0.0
	sound.voices._chat = 0.0
	await wait(12)
	expect("voice_mossback_idle", "with nothing to do")
	var enemy: Creature = creatures._add(Record.make("riftclaw", creatures.new_uid(), creatures._rng, 3), at + Vector3(0, 0, 6))
	await wait(20)
	listen()
	enemy.foe = null
	await wait(10)
	enemy.foe = player
	await wait(12)
	expect("voice_riftclaw_angry", "it attacks")
	listen()
	enemy.hurt(enemy.r.most("health") * 0.2, player.global_position, player)
	await wait(12)
	expect("voice_riftclaw_hurt", "it is hit")
	enemy.queue_free()
	creatures.all.erase(enemy)
	pet.queue_free()
	creatures.all.erase(pet)
	for id: String in kinds():
		var c := friend(id, at + Vector3(2.5, 0, 0))
		listen()
		var good := true
		for mood: String in sound.voices.MOODS:
			good = good and sound.voices.say(c, mood)
		check(good, "%s calls" % id)
		creatures.all.erase(c)
		c.queue_free()
	await wait(5)
	listen()
	creatures.bonded.emit(null)
	expect("new_friend", "a new friend")


func _test_surroundings() -> void:
	main.atmosphere.time_of_day = 12.0
	await wait(400)
	check(sound.level_of("air_day") > 0.2 and sound.level_of("air_night") < 0.05, "day: %.2f, night %.2f" % [sound.level_of("air_day"), sound.level_of("air_night")])
	main.atmosphere.time_of_day = 23.0
	await wait(400)
	check(sound.level_of("air_night") > 0.2 and sound.level_of("air_day") < 0.05, "night: %.2f, day %.2f" % [sound.level_of("air_night"), sound.level_of("air_day")])
	main.atmosphere.time_of_day = 12.0
	main.sky.hold("storm")
	main.sky.weather.snap()
	listen()
	await wait(300)
	check(sound.level_of("rain") > 0.3 and sound.level_of("air_storm") > 0.3, "a storm: rain %.2f, wind %.2f" % [sound.level_of("rain"), sound.level_of("air_storm")])
	main.sky.weather.light_up(player.global_position + Vector3(30, 0, 0), 60.0)
	await wait(120)
	expect("thunder", "a flash")
	main.sky.hold("clear")
	main.sky.weather.snap()
	var falls := 0
	var streams := 0
	for land: Land in main.world.lands():
		falls += land.falls.size()
		streams += land.streams.size()
	print("INFO water: %d places of streams, %d of falls" % [streams, falls])
	check(streams > 10 and falls > 0, "the islands say where water is")
	var home: Land = main.world.land
	if check(not home.streams.is_empty() and not home.falls.is_empty(), "also home"):
		place(home.to_global(home.streams[home.streams.size() / 2]) + Vector3.UP)
		await wait(150)
		check(sound.level_of("stream") > 0.5, "beside a stream")
	var fire := Node3D.new()
	main.add_child(fire)
	fire.global_position = player.global_position + Vector3(2, 0, 0)
	main.survival.cooking.fires[fire] = []
	await wait(120)
	check(sound.level_of("fire") > 0.5, "beside a fire")
	main.survival.cooking.fires.erase(fire)
	fire.queue_free()
	await wait(120)
	check(sound.level_of("fire") == 0.0, "it is out")
	# Under water.
	var player: CharacterBody3D = main.player
	var land: Node3D = main.world.land
	var lake := Vector3.INF
	for x in range(-150, 151, 3):
		for z in range(-150, 151, 3):
			var level: float = land.surface_at(x, z)
			if level > -5.0 and level < 5.0 and level - land.height_at(x, z) > 4.0:
				lake = Vector3(x, level, z)
	var dry_place := player.global_position
	player.global_position = lake + Vector3.DOWN * 3.2
	player.diving = true
	await wait(90)
	var bus := AudioServer.get_bus_index("Effects")
	check(sound.sunk == 1.0 and AudioServer.is_bus_effect_enabled(bus, 0) and sound.level_of("deep") > 0.5, "under water it is dull, with a murmur (%.2f)" % sound.level_of("deep"))
	player.global_position = dry_place
	await wait(150)
	check(sound.sunk == 0.0 and not AudioServer.is_bus_effect_enabled(bus, 0) and sound.level_of("deep") < 0.05, "and clear again above it")


func _test_music() -> void:
	var music: Node = sound.music
	place(open_place(4.0) + Vector3.UP * 0.2)
	main.atmosphere.time_of_day = 12.0
	music.mood = ""
	music.pause = 0.5
	await wait(120)
	check(music.mood == "home_day", "by day at home: " + music.mood)
	var enemy: Creature = creatures._add(Record.make("riftclaw", creatures.new_uid(), creatures._rng, 3), player.global_position + Vector3(0, 0.5, 9))
	for i in 30:
		player.health = 100.0
		enemy.foe = player
		await wait(10)
	check(music.mood == "danger", "an enemy: " + music.mood)
	creatures.all.erase(enemy)
	enemy.queue_free()
	await wait(620)
	check(music.mood == "" and music.pause > 0.0, "it is over: '%s', pause %.0f s" % [music.mood, music.pause])
	check(music._levels[0] <= 0.0 and music._levels[1] <= 0.0 and not music._beds[0].playing and not music._beds[1].playing, "and quiet")
	music._start("explore")
	music._place = "explore"
	music._time = 100000.0
	music._look = 100.0
	music._choose()
	check(music.mood == "" and music.pause > 60.0, "a long pause after some rounds: %.0f s" % music.pause)
	music._look = 0.0


func _test_interface() -> void:
	listen()
	main.hud._bag_open = true
	await process_frame
	await process_frame
	expect("ui_open", "a page")
	var button := Button.new()
	main.hud.add_child(button)
	sound._prepare(button)
	sound._prepare(button)
	listen()
	button.pressed.emit()
	check(heard.count("ui_click") == 1, "a click")
	button.disabled = true
	check(not sound._prepare(button), "a button that cannot be pressed is silent")
	button.queue_free()
	listen()
	main.hud._bag_open = false
	await process_frame
	await process_frame
	expect("ui_close", "closed")
	listen()
	building.selection_changed.emit(1)
	expect("ui_slot", "the hotbar")


# --- For a long time ----------------------------------------------------------------

func _test_long() -> void:
	await wait(10)
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var ids: Array = sound.rules.keys().filter(func(id: String) -> bool: return not sound.rules[id].loop)
	var most := 0
	for i in 1000: # 100 s
		sound.play(ids[i % ids.size()], player.global_position + Vector3(randf_range(-9, 9), 1, randf_range(-9, 9)))
		most = maxi(most, sound.sounding())
		await wait(6)
	var more_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - nodes
	var more := int(Performance.get_monitor(Performance.OBJECT_COUNT)) - objects
	print("INFO at most %d at once, %d more nodes, %d more objects" % [most, more_nodes, more])
	check(most <= sound.FLAT + sound.DEEP + sound._loops.size() + 3, "never too many voices")
	check(absi(more_nodes) < 60 and more < 1500, "nothing is left behind")
	var began := Time.get_ticks_usec()
	for i in 1000:
		sound._process(0.016)
	var each := (Time.get_ticks_usec() - began) / 1000.0
	print("INFO %.0f us per frame" % each)
	check(each < 400.0, "a frame is cheap")


func _test_again() -> void:
	var buses := AudioServer.bus_count
	var limits := AudioServer.get_bus_effect_count(0)
	await start()
	sound = main.sound
	check(AudioServer.bus_count == buses and AudioServer.get_bus_effect_count(0) == limits, "a new game does not add buses: %d" % buses)
