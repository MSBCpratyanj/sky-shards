extends "res://scripts/dungeons/room.gd"
## A chasm with stones that come and go in a rhythm. Every third stone stays. A lever on the near side slows the rhythm.
## With the grappling hook one can swing over by the rings high above, with the glider one can sail.
## Whoever falls comes to at the start of the room again.
##
## Data: `stones` [{ at: [x, y, z], beat }], beat -1 = always there; `pace` seconds of a round.

const FROM := 4.6
const DEEP := -10.0
const SIZE := 2.3
const THERE := 0.62 ## the part of a round in which a stone is there
const WARNING := 0.7

var slow := false
var _stones: Array[Dictionary] = []
var _arm: Node3D
var _time := 0.0
var _said := false


static func far(depth: float) -> float:
	return depth - 5.0


static func design(rng: RandomNumberGenerator, hard: float) -> Dictionary:
	var depth := 31.0
	for attempt in 200:
		var stones := []
		var at := Vector3(0, 0, FROM)
		var beat := 0
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		while at.z < far(depth) - 3.4:
			var ahead := rng.randf_range(2.5, 3.1) if stones.is_empty() else rng.randf_range(3.2, 3.6)
			var aside := side * rng.randf_range(0.8, 2.2 + hard * 0.5)
			if rng.randf() < 0.6:
				side = -side
			at += Vector3(aside, 0, ahead)
			at.x = clampf(at.x, -5.5, 5.5)
			at.y = clampf(at.y + rng.randf_range(-0.35, 0.35), -0.5, 0.5)
			var rests := stones.size() % 3 == 2
			stones.append({ "at": at, "beat": -1 if rests else beat })
			beat = 1 - beat
		var puzzle := { "stones": stones, "pace": lerpf(5.2, 4.2, hard) }
		if absf(at.x) < 4.0 and not schedule(puzzle, puzzle["pace"]).is_empty():
			return { "w": 19.0, "d": depth, "h": 9.0, "exit": ["back", 0.0, 0.0], "data": puzzle }
	return {}


## Whether a stone is there; `ahead`: also in so many seconds.
static func is_there(beat: int, time: float, pace: float) -> bool:
	return beat < 0 or fposmod(time / pace + beat * 0.5, 1.0) < THERE


static func stays(beat: int, time: float, pace: float) -> float: ## for how long
	return 99.0 if beat < 0 else maxf(THERE - fposmod(time / pace + beat * 0.5, 1.0), 0.0) * pace


## When to jump to each stone and at last to the far side, for a player who needs `hop` seconds for a jump and `rest` on
## each stone. Empty if there is no such way.
static func schedule(puzzle: Dictionary, pace: float, from := 0.0, hop := 0.95, rest := 0.35) -> Array:
	var stones: Array = puzzle["stones"]
	var times := []
	var now := from
	for i in stones.size() + 1:
		var found := false
		for k in 200: # wait on the stone before until the next one will be there long enough
			var land := now + hop
			if i > 0 and stays(stones[i - 1]["beat"], now, pace) <= 0.12:
				break
			if i == stones.size() or is_there(stones[i]["beat"], land - 0.25, pace) and stays(stones[i]["beat"], land - 0.25, pace) > rest + 0.45:
				times.append(now)
				now = land + rest
				found = true
				break
			now += 0.05
		if not found:
			return []
	return times


func build(m: Mason) -> void:
	var end := far(d)
	m.hall(w, d, h, { "low": DEEP, "path": false, "rise": 5.0, "floors": [[-w * 0.5, w * 0.5, 0.0, FROM, 0.0], [-w * 0.5, w * 0.5, end, d, 0.0]] })
	for bank in 2:
		var before := m.enter(Vector3(0, DEEP, FROM if bank == 0 else end), PI if bank == 0 else 0.0)
		for row in 9:
			var x := -w * 0.5
			while x < w * 0.5 - 0.02:
				var to := minf(x + m.random(1.5, 2.8), w * 0.5)
				if w * 0.5 - to < 0.6:
					to = w * 0.5
				m.box(m.STONE if m.random(0, 1) < 0.7 else m.DARK, Vector3((x + to) * 0.5, row * 1.1 + 0.55, m.random(0.05, 0.3)), Vector3(to - x - 0.014, 1.09, 0.6), 0.04, 0.0, m.BACK)
				x = to
		m.leave(before)
		var z := FROM - 0.4 if bank == 0 else end + 0.4
		m.box(m.PALE, Vector3(0, 0.0, z), Vector3(w, 0.2, 0.9), 0.04)
		m.box(m.BRONZE, Vector3(0, 0.02, z + (0.46 if bank == 0 else -0.46)), Vector3(w, 0.2, 0.1), 0.02)
		m.solid(Vector3(0, DEEP * 0.5 - 0.5, z - (1.2 if bank == 0 else -1.2)), Vector3(w, -DEEP, 3.2))
		for s: float in [-1.0, 1.0]:
			m.brazier(Vector3(s * 6.6, 0, 2.2 if bank == 0 else d - 2.2), 1.3, 0.62)
	# What waits below: spikes, and light from the depth.
	for i in 26:
		var at := Vector3(m.random(-w * 0.5 + 0.8, w * 0.5 - 0.8), DEEP - 0.5, m.random(FROM + 0.8, end - 0.8))
		m.taper(m.DARK if i % 3 != 0 else m.STONE, at, Vector2(1.2, 1.2) * m.random(0.6, 1.0), Vector2(0.08, 0.08), m.random(1.8, 4.2), 0.03, m.DOWN, m.PLAIN, Vector3(m.random(-0.3, 0.3), 0, m.random(-0.3, 0.3)))
	m.box(m.DARK, Vector3(0, DEEP - 0.4, (FROM + end) * 0.5), Vector3(w, 0.2, end - FROM), 0.0)
	for i in 4:
		m.cluster(Vector3(m.random(-6, 6), DEEP - 0.2, FROM + 3.0 + i * 5.0), 1.5, m.CYAN, true, 12.0)
	for s: float in [-1.0, 1.0]: # columns that rise from below
		for i in 3:
			m.pillar(Vector3(s * 7.4, DEEP, FROM + 3.5 + i * 6.8), -DEEP + 1.2 + i % 2 * 1.4, 1.5, 0.0, { "broken": 0.86, "faces": [0.0, PI] })
	m.chandelier(Vector3(0, 7.2, d * 0.5), h + 4.8, 1.6, true)
	tablet_stone(m, Vector3(5.0, 0, 0.55), PI)
	m.feet.clear()
	m.corners.assign([Vector3(-w * 0.5, 0, 0), Vector3(w * 0.5, 0, 0), Vector3(-w * 0.5, 0, d), Vector3(w * 0.5, 0, d)])
	_keep.append(Rect2(-6.2, 0, 12.4, d))


func furnish() -> void:
	tablet(Vector3(5.0, 0, 0.55), PI, run.words("leaps"))
	for i in data["stones"].size():
		var one: Dictionary = data["stones"][i]
		var beat := int(one["beat"])
		var body := StaticBody3D.new()
		body.set_meta(DEVICE, true)
		var shape := CollisionShape3D.new()
		var form := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for level: Vector2 in [Vector2(SIZE * 0.5, 0.0), Vector2(SIZE * 0.34, -0.7)]:
			for k in 8:
				var a := TAU * (k + 0.5) / 8.0
				points.append(Vector3(cos(a) * level.x * 1.05, level.y, sin(a) * level.x * 1.05))
		form.points = points
		shape.shape = form
		body.add_child(shape)
		var model := piece(func(m: Mason) -> void:
			m.tier(Vector3.ZERO, SIZE * 0.5, -0.26, 0.0, 8, { "inner": 0.45, "rim": 0.09, "carve": m.PLAIN })
			m.ring(m.ENERGY if beat >= 0 else m.BRONZE, Vector3.ZERO, 0.0, 0.44, -0.2, -0.012, PI / 8.0, TAU + PI / 8.0, 8, 0.0, 0.0)
			for k in 5: # broken stone below
				var a := TAU * k / 5.0
				m.taper(m.DARK, Vector3(cos(a) * 0.42, -0.24, sin(a) * 0.42), Vector2(0.62, 0.62), Vector2(0.10, 0.10), -m.random(0.5, 1.1), 0.03, 0)
			, "stone %d" % signi(beat), Vector3(0, 1, d * 0.5))
		model.material_override = look.duplicate()
		body.add_child(model)
		body.position = one["at"]
		add_child(body)
		_stones.append({ "body": body, "model": model, "shape": shape, "beat": beat, "at": one["at"], "there": true })
	# Rings of bronze on chains, for the hook. They are the only thing in the dungeon on which it holds.
	for i in 3:
		var ring := StaticBody3D.new()
		ring.name = "Ring%d" % i
		ring.position = Vector3([-2.6, 2.6, 0.0][i], 5.6, [11.0, 17.5, far(d) + 1.4][i])
		var shape := CollisionShape3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.75
		shape.shape = ball
		ring.add_child(shape)
		var model := piece(func(m: Mason) -> void:
			m.vault(m.BRONZE, Vector3.ZERO, 0.46, 0.66, 0.2, 0.0, TAU, 12, 0.0, 0.03)
			m.gem(m.CYAN, Vector3.ZERO, 0.17, 0.5)
			m.chain(Vector3(0, 0.6, 0), Vector3(0, 7.5, 0), 0.0, 0.05)
			, "ring", ring.position)
		var skin: ShaderMaterial = look.duplicate()
		skin.set_shader_parameter("power", 1.0)
		model.material_override = skin
		ring.add_child(model)
		add_child(ring)
	_arm = lever(Vector3(-4.6, 0, 3.0), PI, func() -> String: return "Let the stones hurry again" if slow else "Slow the rhythm of the stones", func() -> void:
		slow = not slow
		throw(_arm, 0.7 if slow else -0.7))


func pace() -> float:
	return float(data["pace"]) * (1.45 if slow else 1.0)


## The time of the rhythm, as is_there() wants it.
func beat_time() -> float:
	return _time


func step(delta: float) -> void:
	_time += delta * (1.0 / 1.45 if slow else 1.0)
	var round_ := float(data["pace"])
	for one in _stones:
		var beat: int = one["beat"]
		if beat < 0:
			continue
		var there := is_there(beat, _time, round_) or solved
		var left := stays(beat, _time, round_) if not solved else 99.0
		var model: MeshInstance3D = one["model"]
		if there != one["there"]:
			one["there"] = there
			(one["shape"] as CollisionShape3D).disabled = not there
			if player_at().distance_to(one["at"]) < 7.0:
				run.sound("place_crystal" if there else "crystal_break", to_global(one["at"]), -7.0, 0.7)
		var age := fposmod(_time / round_ + beat * 0.5, 1.0) * round_
		var grown := smoothstep(0.0, 0.25, age) if there and not solved else (1.0 if there else 0.0)
		var gone := smoothstep(0.0, 0.3, age - THERE * round_) if not there else 0.0
		model.visible = there or gone < 1.0
		model.scale = Vector3.ONE * (lerpf(0.3, 1.0, grown) if there else 1.0 - 0.7 * gone)
		model.position.y = -1.2 * gone
		var power := 0.75
		if there and left < WARNING:
			power = 0.2 + 0.8 * (0.5 + 0.5 * sin(_time * 30.0))
			model.position.x = 0.02 * sin(_time * 60.0)
		(model.material_override as ShaderMaterial).set_shader_parameter("power", power)
	var p := player_at()
	if p.y < -4.0 and p.z > FROM - 0.5 and p.z < far(d) + 0.5:
		run.put_back(self, float(run.rules.get("fall_harm", 8)))
		if not _said:
			_said = true
			say("The stones that shine come and go. Watch their rhythm for a round")
	if not solved and p.z > far(d) + 0.6 and p.y > -0.3 and main.player.is_on_floor():
		solve()


func bottom() -> float:
	return DEEP


func settle() -> void:
	for one in _stones:
		one["there"] = true
		(one["shape"] as CollisionShape3D).disabled = false


func clue() -> String:
	return "The lever on the left makes the stones slower" if not slow else "Jump when the next stone has just come. Every third one stays"
