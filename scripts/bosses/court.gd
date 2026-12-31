extends Node3D
## The place of a boss fight and everything in it that is not the boss: warnings on the floor, blows and whom they reach,
## things that fly or fall, burning pools, waves, pillars to hide behind, small helpers. This node stands in the middle of
## the court; places are Vector2(x, z) in it and the floor is at y = 0.
##
## A blow never comes without its warning: every function here that hurts later shows where, and how long until then.

const Marks = preload("res://scripts/bosses/marks.gd")
const Target = preload("res://scripts/bosses/target.gd")
const Modes = preload("res://scripts/saves/modes.gd")
const Gfx = preload("res://scripts/core/gfx.gd")
const Pieces = preload("res://scripts/bosses/pieces.gd")

const FRIENDS := 0.35 ## share of a blow that friends feel: they do not step aside
const MOUNT := 0.7
const LOW := 0.38 ## a wave does not reach somebody whose feet are higher than this
const STREAKS := { "dust": [Color("d8b57a"), 0.55, 0.16], "frost": [Color("d6f1ff"), 0.6, 0.20], "ember": [Color("ffb04a"), 1.0, 0.09] } ## colour, strength, width
const POOL_BEAT := 0.55 ## seconds between two burns of a pool

var main: Node
var boss: Node3D ## boss.gd
var radius := 20.0
var marks := Marks.new()
var hits := 0 ## how often the player was hurt here
var pillars: Array[Dictionary] = [] ## { at, wide, high, body, node, left }
var targets: Array[Target] = []

var _player: CharacterBody3D
var _things: Array[Dictionary] = [] # that fly
var _pools: Array[Dictionary] = []
var _timers: Array[Dictionary] = []
var _looks := {} # kind -> { mesh, material, shadow }
var _spare := {} # kind -> nodes that are not used now
var _rings: Array[Dictionary] = [] # bodies of the waves
var _pull := Vector2.INF
var _pull_strength := 0.0
var _pull_left := 0.0


func setup(game: Node, reach: float) -> void:
	main = game
	radius = reach
	_player = game.player


func _ready() -> void:
	add_child(marks)
	marks.lay(radius + 3.0)


func _exit_tree() -> void:
	clear()


# --- Where things are -------------------------------------------------------

## The player in the court.
func here() -> Vector2:
	var at := to_local(_player.global_position)
	return Vector2(at.x, at.z)


## How high the feet of the player are above the floor.
func above() -> float:
	return to_local(_player.global_position).y


func lift(at: Vector2, up := 0.0) -> Vector3:
	return Vector3(at.x, up, at.y)


func place(at: Vector2, up := 0.0) -> Vector3:
	return to_global(lift(at, up))


## The nearest place inside of the court, `gap` metres from its edge.
func inside(at: Vector2, gap := 1.0) -> Vector2:
	return at.limit_length(maxf(radius - gap, 0.5))


func anywhere(gap := 2.0) -> Vector2:
	return Vector2.from_angle(randf() * TAU) * sqrt(randf()) * (radius - gap)


# --- Harm -------------------------------------------------------------------

## Hurts everybody of the player's side for whom `reached` (Vector2 in the court) is true and whose feet are below `tall`.
## `does`: burn, root, shock ... `push`: metres per second away from `from`.
func strike(from: Vector2, reached: Callable, harm: float, tall := 3.2, does := "", push := 0.0) -> bool:
	var any := false
	if _player.mount == null:
		if _player.health > 0.0 and above() < tall and above() > -1.5 and reached.call(here()):
			any = _hurt_player(harm, from, does, push)
	else:
		var mount: Node3D = _player.mount
		var at := to_local(mount.global_position)
		if mount.alive() and at.y < tall and reached.call(Vector2(at.x, at.z)):
			any = mount.hurt(harm * MOUNT * Modes.number("friends_harm"), place(from, 1.0), boss, does)
			hits += int(any)
	for friend: Node3D in main.creatures.friends():
		if friend == _player.mount or not friend.alive() or friend.buried:
			continue
		var at := to_local(friend.global_position)
		if at.length() < radius + 4.0 and at.y < tall and reached.call(Vector2(at.x, at.z)):
			friend.hurt(harm * FRIENDS * Modes.number("friends_harm"), place(from, 1.0), boss, does)
	return any


func _hurt_player(harm: float, from: Vector2, does: String, push: float) -> bool:
	if not _player.take_damage(harm, place(from, 1.0)):
		return false
	hits += 1
	main.creatures.struck.emit(_player.global_position + Vector3.UP)
	if does != "":
		_player.afflict(does)
	if push > 0.0 and _player.mount == null and _player.health > 0.0:
		var way := (here() - from).normalized()
		_player.velocity = global_basis * Vector3(way.x, 0, way.y) * push + Vector3.UP * minf(push * 0.45, 5.0)
	return true


func strike_circle(at: Vector2, reach: float, harm: float, tall := 3.2, does := "", push := 0.0) -> bool:
	return strike(at, func(p: Vector2) -> bool: return p.distance_to(at) < reach + 0.2, harm, tall, does, push)


func strike_strip(from: Vector2, to: Vector2, half: float, harm: float, tall := 3.2, does := "", push := 0.0) -> bool:
	return strike(from, func(p: Vector2) -> bool: return beside(p, from, to) < half + 0.2, harm, tall, does, push)


# --- Warnings that end in a blow ----------------------------------------------

## A circle that fills up and then hurts. `more`: tall, does, push, inner (safe inside of it), done (Callable), look
## ("dust", "stone", "fire", "ice", "" for nothing), shake.
func circle(at: Vector2, reach: float, seconds: float, harm: float, more := {}) -> Dictionary:
	var inner: float = more.get("inner", 0.0)
	return marks.circle(at, reach, seconds, _color(more), func() -> void:
		strike(at, func(p: Vector2) -> bool: return p.distance_to(at) < reach + 0.2 and p.distance_to(at) >= inner, harm, more.get("tall", 3.2), more.get("does", ""), more.get("push", 0.0))
		_effect(at, reach, more), inner)


func strip(from: Vector2, to: Vector2, half: float, seconds: float, harm: float, more := {}) -> Dictionary:
	return marks.strip(from, to, half, seconds, _color(more), func() -> void:
		if not more.get("harmless", false):
			strike_strip(from, to, half, harm, more.get("tall", 3.2), more.get("does", ""), more.get("push", 0.0))
		_effect(to, half, more))


## `wide`: half of its angle in degrees. Whoever stands behind a pillar is safe when `cover` is set.
func fan(at: Vector2, way: Vector2, wide: float, reach: float, seconds: float, harm: float, more := {}) -> Dictionary:
	var angle := deg_to_rad(wide)
	return marks.fan(at, way, angle, reach, seconds, _color(more), func() -> void:
		strike(at, func(p: Vector2) -> bool: return in_fan(p, at, way, angle, reach) and not (more.get("cover", false) and covered(at, p)), harm, more.get("tall", 4.0), more.get("does", ""), more.get("push", 0.0))
		_effect(at + way.normalized() * reach * 0.5, 1.0, more))


## A low ring that runs outwards over the floor: one jumps over it. `kind`: look of its body ("sand", "fire", "ice").
func wave(at: Vector2, speed: float, harm: float, kind := "sand", more := {}) -> Dictionary:
	var mark := marks.wave(at, speed, more.get("far", radius + 2.0), more.get("color", (RING_COLORS.get(kind, RING_COLORS["sand"])[1] as Color).lerp(RING_COLORS.get(kind, RING_COLORS["sand"])[0], 0.3)), harm, more.get("tall", LOW))
	mark["does"] = more.get("does", "")
	mark["push"] = more.get("push", 0.0)
	_rings.append({ "mark": mark, "node": _take_ring(kind) })
	return mark


static func in_fan(p: Vector2, at: Vector2, way: Vector2, angle: float, reach: float) -> bool:
	var to := p - at
	return to.length() < reach and (to.length() < 0.6 or absf(way.angle_to(to)) < angle)


func _color(more: Dictionary) -> Color:
	return more.get("color", boss.mark_color if boss else Color(1.0, 0.36, 0.26))


func _effect(at: Vector2, reach: float, more: Dictionary) -> void:
	if more.get("shake", 0.0) > 0.0:
		_player.shake(more["shake"] * clampf(1.6 - here().distance_to(at) / 14.0, 0.2, 1.0))
	var kind: String = more.get("look", "dust")
	if kind != "":
		puff(kind, at, reach)
	if more.has("sound"):
		sound(more["sound"], at)
	if (more.get("done", Callable()) as Callable).is_valid():
		(more["done"] as Callable).call()


# --- Things that fly ----------------------------------------------------------

## Tells how a kind of thing looks: once, in setup of the boss. Each node is used again.
func look(kind: String, mesh: Mesh, material: Material = null, shadow := false) -> void:
	_looks[kind] = { "mesh": mesh, "material": material, "shadow": shadow }


## Sends a thing from a place in the court (Vector3) to the floor. Where it lands a circle fills up meanwhile, and whoever
## stands in it then is hurt. `more` as for circle(), and: arc (metres), size, wait (seconds that it hangs where it starts),
## health (it can be shot out of the air: then nothing lands), pool { reach, seconds, harm, color }.
func hurl(kind: String, from: Vector3, at: Vector2, seconds: float, reach: float, harm: float, more := {}) -> Dictionary:
	var node := take(kind)
	node.basis = Basis.from_scale(Vector3.ONE * float(more.get("size", 1.0)))
	node.position = from
	var thing := { "node": node, "kind": kind, "from": from, "to": lift(at, 0.2), "time": 0.0, "wait": more.get("wait", 0.0), "length": seconds, "arc": more.get("arc", 3.0), "turn": Vector3(randf(), randf(), randf()) * 6.0 * float(more.get("spin", 1.0)), "on": true, "mark": {}, "target": null }
	var then := more.duplicate()
	then["done"] = func() -> void:
		if more.has("pool"):
			var p: Dictionary = more["pool"]
			pool(at, p["reach"], p["seconds"], p["harm"], p.get("color", _color(more)), p.get("does", "burn"))
		if (more.get("done", Callable()) as Callable).is_valid():
			(more["done"] as Callable).call()
	thing["mark"] = circle(at, reach, seconds, harm, then)
	if more.has("health"):
		var target := target_at(from, float(more.get("wide", 0.8)), float(more["health"]))
		thing["target"] = target
		target.broken.connect(func(_by_player: bool) -> void:
			marks.forget(thing["mark"])
			puff(more.get("look", "dust"), Vector2(target.spot.x, target.spot.z), 0.6, target.spot.y)
			sound("boss_break", Vector2(target.spot.x, target.spot.z))
			_land(thing))
	_things.append(thing)
	return thing


## Something that falls out of the air above: first the circle, then the thing.
func fall(kind: String, at: Vector2, seconds: float, reach: float, harm: float, more := {}) -> Dictionary:
	var flight := minf(0.55, seconds)
	return hurl(kind, lift(at, 15.0), at, seconds, reach, harm, more.merged({ "wait": seconds - flight, "arc": 0.0, "straight": true }))


## A streak of dust or light that flies from one place in the court to another and does nothing.
func stream(from: Vector2, to: Vector2, seconds: float, up := 1.2, end := 2.0, kind := "dust") -> void:
	var key := "streak " + kind
	if not _looks.has(key):
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/bosses/boss_streak.gdshader")
		paint.set_shader_parameter("color", STREAKS[kind][0])
		paint.set_shader_parameter("strength", STREAKS[kind][1])
		look(key, Pieces.streak(1.9, STREAKS[kind][2]), paint)
	var node := take(key)
	var a := lift(from, up * randf_range(0.2, 1.6))
	var b := lift(to, end)
	node.position = a
	node.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	_things.append({ "node": node, "kind": key, "from": a, "to": b, "time": 0.0, "wait": 0.0, "length": seconds, "arc": 0.0, "turn": Vector3.ZERO, "on": true, "mark": {}, "target": null })


func _fly(delta: float) -> void:
	for thing: Dictionary in _things.duplicate():
		thing["time"] += delta
		var node: MeshInstance3D = thing["node"]
		var flight: float = maxf(float(thing["length"]) - float(thing["wait"]), 0.05)
		var t: float = clampf((float(thing["time"]) - float(thing["wait"])) / flight, 0.0, 1.0)
		node.visible = thing["time"] >= thing["wait"] or thing["target"] != null
		var from: Vector3 = thing["from"]
		var to: Vector3 = thing["to"]
		if thing["arc"] <= 0.0:
			node.position = from.lerp(to, t * t)
		else:
			node.position = from.lerp(to, t) + Vector3.UP * sin(t * PI) * float(thing["arc"])
			node.rotation += thing["turn"] * delta
		if thing["target"] != null and is_instance_valid(thing["target"]):
			thing["target"].place(node.position)
		if thing["time"] >= thing["length"]:
			_land(thing)


func _land(thing: Dictionary) -> void:
	if not thing["on"]:
		return
	thing["on"] = false
	_things.erase(thing)
	give(thing["kind"], thing["node"])
	if thing["target"] != null:
		remove(thing["target"])


# --- Pools, pillars, targets ----------------------------------------------------

## A place that burns whoever stands in it.
func pool(at: Vector2, reach: float, seconds: float, harm: float, color: Color, does := "burn") -> Dictionary:
	var one := { "at": at, "reach": reach, "left": seconds, "harm": harm, "does": does, "beat": 0.45, "mark": marks.pool(at, reach, seconds, color) }
	_pools.append(one)
	return one


func _burn(delta: float) -> void:
	for one: Dictionary in _pools.duplicate():
		one["left"] -= delta
		one["beat"] -= delta
		if one["left"] <= 0.3:
			_pools.erase(one)
		elif one["beat"] <= 0.0:
			one["beat"] = POOL_BEAT
			strike_circle(one["at"], float(one["reach"]) - 0.35, one["harm"], 0.5, "")


func clear_pools() -> void:
	for one in _pools:
		marks.forget(one["mark"])
	_pools.clear()


## Something solid to hide behind or to lure the boss into. `node` is its look, with its foot at the origin.
func pillar(at: Vector2, wide: float, high: float, node: Node3D, seconds := INF) -> Dictionary:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var round_ := CylinderShape3D.new()
	round_.radius = wide
	round_.height = high
	shape.shape = round_
	shape.position.y = high * 0.5
	body.add_child(shape)
	body.position = lift(at)
	if node:
		body.add_child(node)
	add_child(body)
	var one := { "at": at, "wide": wide, "high": high, "body": body, "node": node, "left": seconds }
	pillars.append(one)
	return one


func fell(one: Dictionary, look_ := "stone") -> void:
	if not one in pillars:
		return
	pillars.erase(one)
	for i in 3:
		puff(look_, one["at"], one["wide"], float(one["high"]) * (0.2 + 0.3 * i))
	sound("boss_break", one["at"])
	one["body"].queue_free()


## Whether a pillar stands between two places.
func covered(from: Vector2, to: Vector2) -> bool:
	return pillars.any(func(one: Dictionary) -> bool: return beside(one["at"], from, to) < float(one["wide"]) * 0.9 and from.distance_to(one["at"]) < from.distance_to(to))


## Something small that can be hit, see target.gd. `node` is its look, or null.
func target_at(at: Vector3, wide: float, health: float, node: Node3D = null) -> Target:
	var target := Target.new()
	target.court = self
	target.make(main.creatures, _player, "target", { "name": "Target", "prompt": "Break it", "size": [wide, wide * 2.0, 0.0] }, health, 1)
	if node:
		target.add_child(node)
	add_child(target)
	target.place(at)
	target.set_reach(wide)
	targets.append(target)
	main.creatures.all.append(target)
	return target


func remove(target: Target) -> void:
	if not is_instance_valid(target) or not target in targets:
		return
	targets.erase(target)
	target.state = Target.Do.OUT
	main.creatures.gone(target)


# --- Wind, time ---------------------------------------------------------------

## Draws the player towards a place (or away with a negative strength), in metres per second, for some seconds.
func pull(toward: Vector2, strength: float, seconds: float) -> void:
	_pull = toward
	_pull_strength = strength
	_pull_left = seconds


## Calls something after some seconds, unless the fight is over by then.
func later(seconds: float, what: Callable) -> void:
	_timers.append({ "left": seconds, "what": what })


func _physics_process(delta: float) -> void:
	for timer: Dictionary in _timers.duplicate():
		timer["left"] -= delta
		if timer["left"] <= 0.0:
			_timers.erase(timer)
			(timer["what"] as Callable).call()
	_burn(delta)
	_fly(delta)
	marks.step(delta)
	_run_waves()
	for one: Dictionary in pillars.duplicate():
		one["left"] -= delta
		if one["left"] <= 0.0:
			fell(one)
	if _pull_left > 0.0:
		_pull_left -= delta
		if _player.mount == null and _player.health > 0.0:
			var way := _pull - here()
			if way.length() > 0.8:
				var step := way.normalized() * _pull_strength * delta
				_player.nudge(global_basis * Vector3(step.x, 0, step.y))


func _run_waves() -> void:
	for mark: Dictionary in marks.waves:
		if mark["hit"].is_empty():
			var reach: float = mark["reach"]
			var gap := here().distance_to(mark["at"]) - reach
			var before: float = mark.get("gap", gap)
			mark["gap"] = gap
			if gap > 0.0 or before <= 0.0: # it counts only in the moment when it passes, also for one who runs with it
				continue
			if strike(mark["at"], func(p: Vector2) -> bool: return absf(p.distance_to(mark["at"]) - reach) < 0.45, mark["harm"], mark["tall"], mark["does"], mark["push"]):
				mark["hit"].append(1) # each wave hurts once
	for ring: Dictionary in _rings.duplicate():
		var mark: Dictionary = ring["mark"]
		var node: MeshInstance3D = ring["node"]
		if not mark in marks.waves:
			_rings.erase(ring)
			node.queue_free()
			continue
		var reach: float = mark["reach"]
		node.position = lift(mark["at"])
		node.scale = Vector3(reach, clampf(minf(reach * 0.5, (float(mark["far"]) - reach) * 0.6), 0.05, 1.0), reach)
		(node.material_override as ShaderMaterial).set_shader_parameter("reach", reach)


# --- Looks ----------------------------------------------------------------------

func take(kind: String) -> MeshInstance3D:
	var spare: Array = _spare.get_or_add(kind, [])
	if not spare.is_empty():
		return spare.pop_back()
	var node := MeshInstance3D.new()
	var how: Dictionary = _looks.get(kind, {})
	if how.is_empty():
		push_error("Bosses: nothing is known of how a %s looks, see look()" % kind)
	node.mesh = how.get("mesh")
	node.material_override = how.get("material")
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if how.get("shadow", false) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	return node


func give(kind: String, node: MeshInstance3D) -> void:
	node.visible = false
	_spare.get_or_add(kind, []).append(node)


static var _ring_mesh: ArrayMesh
static var _ring_looks := {}

const RING_COLORS := { "sand": [Color("b07f42"), Color("ecc888"), 0.10], "fire": [Color("ff5a1a"), Color("ffe08a"), 2.2], "ice": [Color("5fb4e8"), Color("d8f3ff"), 0.35], "wind": [Color("8fdcc8"), Color("f0fff8"), 0.45] }


## Look of a wave of another kind: dark colour, light colour, how much it shines.
static func ring_look(kind: String, low: Color, high: Color, shine: float) -> void:
	RING_LOOKS[kind] = [low, high, shine]

static var RING_LOOKS := RING_COLORS.duplicate()


## A low, breaking wave of radius 1 and height 1.
func _take_ring(kind: String) -> MeshInstance3D:
	if _ring_mesh == null:
		var points := PackedVector3Array()
		var uvs := PackedVector2Array()
		var indices := PackedInt32Array()
		var around := 96
		# Radius away from the front (metres, the shader takes the size of the ring out again) and height.
		var profile := [Vector2(-1.5, 0.0), Vector2(-0.8, 0.12), Vector2(-0.3, 0.34), Vector2(0.02, 0.56), Vector2(0.20, 0.50), Vector2(0.26, 0.28), Vector2(0.16, 0.0)]
		for i in around + 1:
			var way := Vector2.from_angle(TAU * i / around)
			for k in profile.size():
				points.append(Vector3(way.x, profile[k].y, way.y))
				uvs.append(Vector2(profile[k].x, float(i) / around))
				if i > 0 and k > 0:
					var n := i * profile.size() + k
					indices.append_array([n, n - 1, n - profile.size(), n - 1, n - profile.size() - 1, n - profile.size()])
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = points
		data[Mesh.ARRAY_TEX_UV] = uvs
		data[Mesh.ARRAY_INDEX] = indices
		_ring_mesh = ArrayMesh.new()
		_ring_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		_ring_mesh.custom_aabb = AABB(Vector3(-1.3, -0.5, -1.3), Vector3(2.6, 2.0, 2.6))
	var node := MeshInstance3D.new()
	node.mesh = _ring_mesh
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/bosses/boss_wave.gdshader")
	var look_: Array = RING_LOOKS.get(kind, RING_LOOKS["sand"])
	material.set_shader_parameter("low_color", look_[0])
	material.set_shader_parameter("high_color", look_[1])
	material.set_shader_parameter("shine", look_[2])
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


## Dust and sparks where something happens. Large ones are made of several.
func puff(kind: String, at: Vector2, reach := 1.0, up := 0.3) -> void:
	var e: Node3D = main.effects
	if e == null:
		return
	var spots: Array[Vector2] = [at]
	if reach > 1.8:
		for i in mini(int(reach), 4):
			spots.append(at + Vector2.from_angle(TAU * (i + randf() * 0.5) / mini(int(reach), 4)) * reach * 0.6)
	for i in spots.size():
		var there := place(spots[i], up)
		match kind:
			"dust": e.landed(there, 11.0)
			"stone":
				e.gather(there, "stone")
				if i == 0: e.landed(there, 11.0)
			"ice", "crystal": e.gather(there, "crystal")
			"fire":
				e.zap(there, 1.0, 1.2 if i == 0 else 0.0, "blaze")
				if i == 0: e.struck(there)
			"spark": e.zap(there, 1.0, 1.0 if i == 0 else 0.0)
			"smoke": e.smoke(there)
			"glints": e.creature_dust(there, true)
			"leaves": e.leaves(there)
			"splash": e.splash(there, 0.8)


func sound(id: String, at := Vector2.INF, louder := 0.0, pitch := 1.0) -> void:
	if main.get("sound") and main.sound.rules.has(id):
		main.sound.play(id, place(at, 1.5) if at.is_finite() else Vector3.INF, louder, pitch)


# --- Putting away ---------------------------------------------------------------

## Takes away everything that could still hurt.
func clear() -> void:
	marks.clear()
	_timers.clear()
	_pools.clear()
	_pull_left = 0.0
	for thing: Dictionary in _things.duplicate():
		_land(thing)
	for target: Target in targets.duplicate():
		remove(target)
	for ring in _rings:
		if is_instance_valid(ring["node"]):
			ring["node"].queue_free()
	_rings.clear()


# --- For tests: what somebody who looks would see ---------------------------------

## Whether a place is going to be hit in the next `ahead` seconds (waves are asked with wave_in()).
func safe(at: Vector2, ahead := 1.5, gap := 0.7, seen := 0.0) -> bool:
	for mark in marks.circles:
		var far := at.distance_to(mark["at"])
		if _counts(mark, ahead, seen) and far < float(mark["reach"]) + gap and (mark["inner"] <= 0.0 or far > float(mark["inner"]) - gap):
			return false
	for mark in marks.strips:
		if _counts(mark, ahead, seen) and beside(at, mark["from"], mark["to"]) < float(mark["half"]) + gap:
			return false
	for mark in marks.fans:
		if _counts(mark, ahead, seen) and in_fan(at, mark["at"], mark["way"], float(mark["wide"]) + 0.12, float(mark["reach"]) + gap):
			return false
	return true


func _counts(mark: Dictionary, ahead: float, seen: float) -> bool:
	return mark["stays"] or float(mark["left"]) < ahead and float(mark["length"]) - float(mark["left"]) >= seen


## Seconds until a wave reaches this place, or INF.
func wave_in(at: Vector2) -> float:
	var least := INF
	for mark in marks.waves:
		var gap: float = at.distance_to(mark["at"]) - float(mark["reach"])
		if gap > -0.4 and mark["hit"].is_empty():
			least = minf(least, gap / float(mark["speed"]))
	return least


static func beside(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
