extends "res://tests/support/creature_test.gd"
## Writes what the game sounds like into WAV files, without a sound from the speakers: a walk by day, a fight, a night and
## a storm. For looking at the loudness of everything together. It runs in real time, so without --fixed-fps:
## godot --headless --audio-driver Dummy --path . --script res://tests/record_mix.gd -- --to=D:/folder [--only=walk]

var _recorder := AudioEffectRecord.new()


func _run() -> void:
	if AudioServer.get_driver_name() != "Dummy":
		print("FAIL this must not be heard: use --audio-driver Dummy")
		failed += 1
		return
	AudioServer.add_bus_effect(0, _recorder)
	AudioServer.set_bus_mute(0, false)
	main.sound.music.pause = 100.0
	for part: String in ["walk", "fight", "music", "night", "storm"]:
		if only.is_empty() or part in only:
			_recorder.set_recording_active(true)
			await call("_" + part)
			_recorder.set_recording_active(false)
			var file: String = options.get("to", "user://").path_join("mix_%s.wav" % part)
			print("INFO %s, error %d" % [file, _recorder.get_recording().save_to_wav(file)])


func seconds(time: float) -> void:
	await create_timer(time).timeout


func _walk() -> void:
	place(open_place(4.0) + Vector3.UP * 0.2)
	await seconds(4.0)
	Input.action_press("move_forward")
	await seconds(2.5)
	Input.action_press("sprint")
	await seconds(2.0)
	await tap("jump")
	await seconds(1.5)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	var at := player.global_position
	await seconds(1.0)
	building.part_placed.emit(at, "wood")
	await seconds(1.0)
	building.part_placed.emit(at, "stone")
	await seconds(1.0)
	building.crafted.emit("rope")
	await seconds(2.0)
	for i in 5:
		building.part_loosened.emit(at + Vector3.FORWARD * 2.0, "wood")
		await seconds(0.32)
	main.sound._beamed = main.sound.clock
	building.harvested.emit("wood", 5, at + Vector3.FORWARD * 3.0)
	await seconds(3.0)
	main.progress.notice.emit("quest", "Test", "Test")
	await seconds(4.0)


func _fight() -> void:
	var at := open_place(4.0)
	place(at + Vector3.UP * 0.2)
	rich()
	building.inventory["blade"] = 1
	var enemies: Array[Creature] = []
	for i in 3:
		enemies.append(creatures._add(Record.make(["riftclaw", "ashstalker", "thornmaw"][i], creatures.new_uid(), creatures._rng, 5), at + Vector3(i * 3 - 3, 0.3, -8)))
	for i in 40:
		player.health = 100.0
		for c in enemies:
			c.foe = player
		if i % 2 == 0:
			main.weapons.attack("blade")
		await seconds(0.5)
	for c in enemies:
		creatures.all.erase(c)
		c.queue_free()


func _music() -> void:
	main.sound.music._danger = 0.0
	main.sound.music.mood = ""
	main.sound.music._start("home_day")
	await seconds(34.0)
	main.sound.music._stop(100.0)
	await seconds(6.0)


func _night() -> void:
	main.atmosphere.time_of_day = 23.0
	main.sound.music._start("home_night")
	await seconds(20.0)
	main.sound.music._stop(100.0)
	await seconds(3.0)


func _storm() -> void:
	main.sky.hold("storm")
	main.sky.weather.snap()
	await seconds(6.0)
	main.sky.weather.light_up(player.global_position + Vector3(40, 0, 0), 60.0)
	await seconds(12.0)
