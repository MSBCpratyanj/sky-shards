extends "res://scripts/dungeons/room.gd"
## Chimes of crystal that sound and shine one after the other. Whoever strikes them in the same order hears a longer song,
## until the hall is content. Each has its own colour, height and place, so it can be solved without sound too.

const PITCH := [0.60, 0.675, 0.80, 0.90, 1.0, 1.2]
const COLORS := ["ff8a5c", "ffd45c", "8cff9a", "5cd8ff", "a48cff", "ff8cd0"]
const LISTEN := 5.5 ## metres from the middle

var length := 3 ## of the song that is asked for now
var playing := -1.0 ## >= 0: the hall plays, seconds since it began
var given := 0
var _chimes: Array[Dictionary] = []
var _lights: Array[MeshInstance3D] = []
var _wait := 0.0
var _beats := 0
var _begun := false


static func design(rng: RandomNumberGenerator, hard: float) -> Dictionary:
	var count := 5 if hard < 0.55 else 6
	var most := 5 + roundi(hard * 2.0)
	var song := []
	for i in most:
		var note := rng.randi_range(0, count - 1)
		while not song.is_empty() and note == song[-1] and (song.size() < 2 or song[-2] == note):
			note = rng.randi_range(0, count - 1)
		song.append(note)
	return { "w": 22.0, "d": 22.0, "h": 8.4, "exit": ["back", 0.0, 0.0], "data": { "count": count, "song": song } }


func _place(i: int) -> Vector3:
	var count := int(data["count"])
	var a := lerpf(-1.25, 1.25, float(i) / (count - 1))
	return Vector3(sin(a) * 7.6, 0, 11.5 + cos(a) * 6.0)


func build(m: Mason) -> void:
	m.hall(w, d, h, { "niches": ["fire", "none"], "rise": 5.0 })
	var c := Vector3(0, 0, 11.0)
	m.tier(c, 2.3, 0.0, 0.22, 12, { "inner": 1.0, "carve": m.RUNES })
	m.solid_taper(c, Vector2(5.0, 5.0), Vector2(3.8, 3.8), 0.22) # its edge is a slope for the feet
	m.ring(m.DARK, c, 0.0, 1.05, 0.0, 0.2, 0.0, TAU, 12, 0.0, 0.0)
	m.pedestal(c + Vector3(0, 0.2, 0), 0.9, 0.7)
	m.solid_taper(c + Vector3(0, 0.2, 0), Vector2(0.9, 0.9), Vector2(0.6, 0.6), 1.0)
	m.eye(Vector3(0, h + 4.5, 11.0), 0.2, 1.3, m.energy, 0.4)
	for i in int(data["count"]):
		var at := _place(i)
		var way := (c - at).normalized()
		var before := m.enter(at, atan2(-way.x, -way.z))
		# A frame like a harp: two horns of bronze and a beam, on a stone.
		m.box(m.DARK, Vector3(0, 0.15, 0), Vector3(2.0, 0.34, 1.2), 0.05, 0.0, m.DOWN, m.PANEL)
		for s: float in [-1.0, 1.0]:
			m.pipe(m.BRONZE, PackedVector3Array([Vector3(s * 0.75, 0.3, 0), Vector3(s * 0.98, 1.2, 0), Vector3(s * 0.88, 2.3, 0), Vector3(s * 0.45, 3.1, 0), Vector3(s * 0.62, 3.5, 0)]), PackedFloat32Array([0.13, 0.11, 0.09, 0.07, 0.02]), 7)
			m.gem(m.EMBER, Vector3(s * 0.75, 0.44, -0.45), 0.08, 0.2)
		m.pipe(m.BRONZE, PackedVector3Array([Vector3(-0.72, 2.75, 0), Vector3(0, 2.86, 0), Vector3(0.72, 2.75, 0)]), PackedFloat32Array([0.06, 0.08, 0.06]), 6)
		m.solid_taper(Vector3.ZERO, Vector2(2.1, 1.3), Vector2(1.9, 1.1), 0.36)
		m.leave(before)
	tablet_stone(m, Vector3(-4.4, 0, 0.55), PI)
	_keep.append(Rect2(-9.8, 2.5, 19.6, 17.0))
	_keep.append(Rect2(-6, 0, 12, 3))


func furnish() -> void:
	tablet(Vector3(-4.4, 0, 0.55), PI, run.words("song"))
	device(Vector3(0, 0.2, 11.0), 0.5, 1.2, func() -> String:
		return "" if solved or playing >= 0.0 else ("Hear the song again" if _begun else "Wake the song"), listen)
	var count := int(data["count"])
	for i in count:
		var at := _place(i)
		var way := (Vector3(0, 0, 11) - at).normalized()
		var hang := Node3D.new()
		hang.transform = Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), at + Vector3(0, 2.8, 0))
		add_child(hang)
		var skin: ShaderMaterial = look.duplicate()
		var tone := Color(COLORS[i])
		var tints: PackedColorArray = (look.get_shader_parameter("tints") as PackedColorArray).duplicate()
		tints[Looks.CYAN] = tone
		skin.set_shader_parameter("tints", tints)
		skin.set_shader_parameter("power", 0.1)
		# Each has its own form: longer ones sound deeper.
		var long := 1.75 - i * 0.17
		var bell := piece(func(m: Mason) -> void:
			m.chain(Vector3(0, 0, 0), Vector3(0, -0.3, 0), 0.0, 0.03)
			m.box(m.BRONZE, Vector3(0, -0.34, 0), Vector3(0.34, 0.14, 0.34), 0.03)
			if i % 3 == 0:
				m.gem(m.CYAN, Vector3(0, -0.4 - long * 0.5, 0), 0.26, long)
			elif i % 3 == 1:
				for k in 3:
					m.gem(m.CYAN, Vector3((k - 1) * 0.24, -0.4 - long * (0.5 - 0.09 * absf(k - 1.0)), 0), 0.12, long * (1.0 - 0.2 * absf(k - 1.0)))
			else:
				m.vault(m.CYAN, Vector3(0, -0.4 - long * 0.40, 0), long * 0.22, long * 0.38, 0.16, 0.0, TAU, 8, 0.0, 0.03)
				m.gem(m.CYAN, Vector3(0, -0.4 - long * 0.40, 0), 0.12, 0.42)
			m.box(m.BRONZE, Vector3(0, -0.42 - long * (1.0 if i % 3 != 2 else 0.8), 0), Vector3(0.12, 0.12, 0.12), 0.02)
			, "chime %d" % i, at + Vector3(0, 1.5, -1))
		bell.material_override = skin
		hang.add_child(bell)
		var orb := MeshInstance3D.new()
		var quad := SphereMesh.new()
		quad.radius = 1.0
		quad.height = 2.0
		quad.radial_segments = 16
		quad.rings = 8
		orb.mesh = quad
		var glow := ShaderMaterial.new()
		glow.shader = load("res://shaders/effects/fx_orb.gdshader")
		glow.set_shader_parameter("color", tone)
		orb.material_override = glow
		orb.position = Vector3(0, -1.2, 0)
		orb.scale = Vector3.ZERO
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hang.add_child(orb)
		device(Vector3(0, -2.5, 0), 0.62, 2.4, func() -> String: return "" if solved or playing >= 0.0 or not _begun else "Strike the chime", strike.bind(i), hang)
		_chimes.append({ "hang": hang, "skin": skin, "orb": orb, "ring": 0.0, "tone": tone })
	for i in data["song"].size() - 2: # a light over the door for each verse
		var light := piece(func(m: Mason) -> void:
			m.diamond(Vector3.ZERO, 0.26)
			, "verse", Vector3(0, 6, d - 2))
		light.position = Vector3((i - (data["song"].size() - 3) * 0.5) * 0.95, 6.2, d - 0.42)
		light.material_override = look.duplicate()
		light.material_override.set_shader_parameter("power", 0.03)
		add_child(light)
		_lights.append(light)


## Plays the song as far as it is asked for.
func listen() -> void:
	if solved or playing >= 0.0:
		return
	_begun = true
	playing = 0.0
	_beats = 0
	given = 0


func strike(i: int) -> void:
	if solved or playing >= 0.0 or not _begun or _wait > 0.0:
		return
	_ring(i)
	if int(data["song"][given]) != i:
		run.sound("rock_break", global_position + Vector3.UP, -4.0, 0.6)
		say("The song breaks off. Listen again")
		given = 0
		_wait = 1.3
		return
	given += 1
	if given < length:
		return
	if length - 3 < _lights.size():
		var skin: ShaderMaterial = _lights[length - 3].material_override
		create_tween().tween_method(func(value: float) -> void: skin.set_shader_parameter("power", value), 0.03, 1.0, 0.6)
	if length >= data["song"].size():
		for one in _chimes:
			one["ring"] = 1.0
		solve()
		return
	length += 1
	_wait = 1.2


func _ring(i: int) -> void:
	_chimes[i]["ring"] = 1.0
	run.sound("place_crystal", (_chimes[i]["hang"] as Node3D).global_position + Vector3.DOWN * 1.2, 5.0, PITCH[i])


func step(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			listen()
	if playing >= 0.0:
		var before := playing
		playing += delta
		var pace := 0.72
		var beat := int(playing / pace)
		if playing > 0.35 and (beat != int(before / pace) or before <= 0.35) and _beats < length and beat >= _beats:
			_ring(int(data["song"][_beats]))
			_beats += 1
		if playing > pace * length + 0.55:
			playing = -1.0
	for one in _chimes:
		var ring: float = one["ring"]
		one["ring"] = maxf(ring - delta * 1.7, 0.0)
		(one["skin"] as ShaderMaterial).set_shader_parameter("power", 0.1 + ring * 2.4)
		(one["orb"] as Node3D).scale = Vector3.ONE * (ring * (1.25 - ring * 0.5))
		(one["hang"] as Node3D).get_child(0).rotation = Vector3(sin(clock * 9.0) * 0.12 * ring + sin(clock * 0.8) * 0.02, 0, 0)


func settle() -> void:
	length = data["song"].size()
	for light in _lights:
		light.material_override.set_shader_parameter("power", 1.0)


func clue() -> String:
	if not _begun:
		return "Touch the stone in the middle"
	return "Now it wants %d tones. The next one is the %s from the left" % [length, ["first", "second", "third", "fourth", "fifth", "sixth"][data["count"] - 1 - int(data["song"][given])]]
