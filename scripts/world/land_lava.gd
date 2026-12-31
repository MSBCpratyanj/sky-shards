extends Node3D
## The lava of a large island. land.gd makes this node when the file of the island has a grid "hot". Lava is no water: nobody
## swims in it. Whoever touches it is hurt, burns for a moment and is thrown towards the nearest shore. Creatures do not go
## there, see ground() in creatures/creature.gd.
##
## The lakes themselves are drawn by shaders/world/land_lava.gdshader, the streams by land_lava_flow.gdshader.

const HARM := 14.0 ## of one touch
const DEEP := 4.0 ## so far below the surface it still counts
const HEARD := 34.0

var _land: Node3D
var _world: Node3D
var _rest := 0.0
var _look := 0.0
var _heard := false


func _ready() -> void:
	name = "Lava"
	_land = get_parent()
	_world = _land.field._world


func _physics_process(delta: float) -> void:
	var player: Node3D = _world.get_node_or_null("../Player")
	if player == null:
		return
	var at: Vector3 = _land.to_local(player.global_position)
	if Vector2(at.x, at.z).length() > _land.radius + HEARD:
		_hear(Vector3.INF)
		return
	_rest -= delta
	_look -= delta
	if _look < 0.0:
		_look = 0.4
		_hear(_nearest(at))
	var level: float = _land.lava_at(at.x, at.z)
	if _rest > 0.0 or at.y > level + 0.12 or at.y < level - DEEP:
		return
	_rest = 0.35
	throw(player, at)


## Hurts and throws one out. `at` is measured on the island.
func throw(player: Node3D, at: Vector3) -> void:
	var way := shore(at)
	if player.take_damage(HARM, player.global_position):
		player.afflict("burn")
		var effects: Node3D = _world.get_parent().get("effects")
		if effects:
			effects.struck(player.global_position)
	var push: Vector3 = _land.global_basis * way.normalized() * clampf(way.length() * 0.9 + 3.5, 5.0, 13.0)
	player.velocity = push + Vector3.UP * 8.5


## The way to the nearest place that is not hot, on the island.
func shore(at: Vector3) -> Vector3:
	for reach in range(1, 60):
		for i in 16:
			var way := Vector3(cos(TAU * i / 16.0), 0, sin(TAU * i / 16.0)) * reach
			if _land.lava_at(at.x + way.x, at.z + way.z) < -900.0 and _land.inside(at.x + way.x, at.z + way.z, 2.0):
				return way
	return Vector3(-at.x, 0, -at.z)


## Some lava close by, to hear it from there.
func _nearest(at: Vector3) -> Vector3:
	for reach: float in [0.0, 4.0, 8.0, 13.0, 19.0, 26.0]:
		for i in 12 if reach > 0.0 else 1:
			var spot := Vector2.from_angle(TAU * i / 12.0) * reach + Vector2(at.x, at.z)
			var level: float = _land.lava_at(spot.x, spot.y)
			if level > -900.0:
				return _land.to_global(Vector3(spot.x, level, spot.y))
	return Vector3.INF


func _hear(at: Vector3) -> void:
	var sound: Node3D = _world.get_parent().get("sound")
	if sound and (at.is_finite() or _heard):
		_heard = at.is_finite()
		sound.hold("lava", float(_heard), at, 0.55, 0.8)
