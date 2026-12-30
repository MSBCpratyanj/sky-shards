extends Node
## The music: a bed of chords that repeats, and now and then a melody over it that begins on the beat. After a few rounds
## it is quiet for a minute or two, so that it stays welcome. Danger and guardians have a track that begins at once and
## goes when they are over. "music" in data/sounds.json describes the tracks.

const Creature = preload("res://scripts/creatures/creature.gd")

const FOLDER := "res://assets/audio/%s.wav"
const CALM := 7.0 ## seconds without an enemy until the music believes it
const ALARM := 1.0 ## seconds that a danger has to last
const AFTER := [18.0, 40.0] ## the pause after a danger, or when day turns into night

var mood := "" ## the track that plays, "" in a pause
var pause := 12.0 ## seconds until the next calm track

var _sound: Node
var _tracks := {}
var _beds: Array[AudioStreamPlayer] = [] # the old one fades while the new one begins
var _levels := [0.0, 0.0]
var _now := 0 # the one of `_beds` that plays `mood`
var _melody := AudioStreamPlayer.new()
var _streams := {}
var _time := 0.0 # that the track has been playing
var _rounds := 0
var _bar := -1
var _last := "" # melody
var _danger := 0.0
var _calm := 100.0
var _look := 0.0
var _place := "home_day"
var _fade := 4.0


func setup(sound: Node, tracks: Dictionary) -> void:
	_sound = sound
	_tracks = tracks


func _ready() -> void:
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = &"Music"
		add_child(player)
		_beds.append(player)
	_melody.bus = &"Music"
	add_child(_melody)


func _exit_tree() -> void:
	for player in _beds:
		player.stop()
	_melody.stop()


func sounding() -> int:
	return int(_beds[0].playing) + int(_beds[1].playing) + int(_melody.playing)


## Ends a pause, so that the slider in the menu has something to show.
func hurry() -> void:
	pause = 0.0


func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		if not get_tree().paused:
			_look_around(0.5)
		_choose()
	_time += delta
	for i in 2:
		var goal := 1.0 if i == _now and mood != "" else 0.0
		if _levels[i] == goal and goal == 0.0:
			continue
		_levels[i] = move_toward(_levels[i], goal, delta / _fade)
		if _levels[i] <= 0.0:
			_beds[i].stop()
		else:
			_beds[i].volume_db = float(_beds[i].get_meta("volume")) + linear_to_db(_levels[i])
	if mood == "":
		pause -= delta
		return
	_sing()


# --- Which track ------------------------------------------------------------------

func _look_around(seconds: float) -> void:
	var main: Node = _sound.main
	_danger = _danger + seconds if _in_danger() else 0.0
	_calm = 0.0 if _danger > 0.0 else _calm + seconds
	var here: String = main.discovery.here
	if here != "": # in the air it stays as it was
		_place = "explore"
		if here == "home" or main.discovery.island(here).get("docked") == true:
			_place = "home_night" if main.atmosphere.night_amount() > 0.5 else "home_day"


## Somebody is after the player.
func _in_danger() -> bool:
	var player: Node3D = _sound.main.player
	for c: Creature in _sound.main.creatures.all:
		if c.foe == player and c.dangerous() and c.global_position.distance_squared_to(player.global_position) < 900.0:
			return true
	return false


func _choose() -> void:
	var wish := _place
	if _sound.main.bosses and _sound.main.bosses.busy():
		wish = "boss" if _tracks.has("boss") else "guardian"
	elif _sound.main.guardians.busy():
		wish = "guardian"
	elif _danger >= ALARM or mood == "danger" and _calm < CALM:
		wish = "danger"
	if wish == mood:
		if _rounds > 0 and _time >= _rounds * _beds[_now].stream.get_length() - _fade:
			var rest: Array = _tracks[mood]["pause"]
			_stop(randf_range(rest[0], rest[1]))
	elif _urgent(wish):
		_start(wish)
	elif _urgent(mood):
		_stop(randf_range(AFTER[0], AFTER[1]))
	elif mood != "":
		if wish == "explore" or mood == "explore" or _time > 20.0:
			_stop(randf_range(AFTER[0], AFTER[1]) * 0.5)
	elif pause <= 0.0:
		_start(wish)


func _urgent(track: String) -> bool:
	return track != "" and int(_tracks[track]["rounds"][1]) == 0


func _start(track: String) -> void:
	var rule: Dictionary = _tracks[track]
	mood = track
	_now = 1 - _now
	_fade = float(rule["fade"])
	_time = 0.0
	_rounds = randi_range(int(rule["rounds"][0]), int(rule["rounds"][1]))
	_bar = -1
	_levels[_now] = 0.0
	_beds[_now].stream = _stream(rule["bed"].pick_random())
	_beds[_now].set_meta("volume", float(rule["volume"]))
	_beds[_now].volume_db = -80.0
	_beds[_now].play()
	_sound.played.emit("music_" + track, Vector3.INF)


func _stop(rest: float) -> void:
	_fade = float(_tracks[mood]["fade"])
	mood = ""
	pause = rest


# --- Melodies --------------------------------------------------------------------

func _stream(file: String) -> AudioStream:
	if not _streams.has(file):
		_streams[file] = load(FOLDER % file)
	return _streams[file]


## A new bar is the moment for a melody, but not for each of them.
func _sing() -> void:
	var rule: Dictionary = _tracks[mood]
	if not _beds[_now].playing or rule["phrases"].is_empty():
		return
	var bar := int((_beds[_now].get_playback_position() + 0.03) / float(rule["bar"]))
	if bar == _bar:
		return
	_bar = bar
	if bar % 2 == 1 or _melody.playing or _time < float(rule["bar"]) or randf() < 0.4:
		return
	var phrase: String = rule["phrases"].pick_random()
	if phrase == _last:
		return
	_last = phrase
	_melody.stream = _stream(phrase)
	_melody.volume_db = float(rule["melody"])
	_melody.play()
