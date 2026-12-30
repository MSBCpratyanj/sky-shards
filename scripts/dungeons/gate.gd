extends StaticBody3D
## The stone that shuts a doorway. It sinks into the ground when its room is solved. Stands in the middle of the wall.

const Mason = preload("res://scripts/dungeons/mason.gd")
const SECONDS := 2.4

var is_open := false
var _at := 0.0 ## 0 = shut, 1 = down
var _tall := 4.3
var _shape: CollisionShape3D
var _run: Node


func setup(run: Node, room: Node3D, size := Mason.DOOR, sign_ := true) -> void:
	_run = run
	_tall = size.y
	collision_layer = 1
	set_meta("until", true) # the hook does not hold here
	var model: MeshInstance3D = room.piece(func(m: Mason) -> void:
		m.box(m.DARK, Vector3(0, size.y * 0.5, 0), Vector3(size.x, size.y, 0.34), 0.03)
		for z: float in [-1.0, 1.0]:
			for i in 4:
				var y := size.y * (i + 0.5) / 4.0
				for s: float in [-1.0, 1.0]:
					m.box(m.STONE, Vector3(s * size.x * 0.25, y, z * 0.2), Vector3(size.x * 0.5 - 0.05, size.y * 0.25 - 0.04, 0.16), 0.03, 0.0, m.FRONT if z > 0.0 else m.BACK, m.PANEL if i != 2 else m.PLAIN)
			for s: float in [-1.0, 1.0]:
				m.box(m.BRONZE, Vector3(s * (size.x * 0.5 - 0.10), size.y * 0.5, z * 0.26), Vector3(0.18, size.y, 0.12), 0.02, 0.0, m.FRONT if z > 0.0 else m.BACK)
			m.box(m.BRONZE, Vector3(0, size.y * 0.25, z * 0.27), Vector3(size.x, 0.14, 0.12), 0.02, 0.0, m.FRONT if z > 0.0 else m.BACK)
			m.box(m.BRONZE, Vector3(0, size.y * 0.80, z * 0.27), Vector3(size.x, 0.14, 0.12), 0.02, 0.0, m.FRONT if z > 0.0 else m.BACK)
			if sign_:
				m.diamond(Vector3(0, size.y * 0.53, z * 0.34), minf(size.x * 0.24, 0.7), z)
		, "gate %s" % size)
	add_child(model)
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x + 0.2, size.y, 0.6)
	_shape.shape = box
	_shape.position.y = size.y * 0.5
	add_child(_shape)
	set_physics_process(false)


func open(at_once := false) -> void:
	_go(true, at_once)


func shut(at_once := false) -> void:
	_go(false, at_once)


func _go(to: bool, at_once: bool) -> void:
	if to == is_open and not at_once:
		return
	is_open = to
	if at_once:
		_at = 1.0 if to else 0.0
		_place()
		return
	set_physics_process(true)
	_run.sound("remove_stone", global_position + Vector3.UP * 1.5, 4.0, 0.55)


func _physics_process(delta: float) -> void:
	_at = move_toward(_at, 1.0 if is_open else 0.0, delta / SECONDS * (1.0 if is_open else 2.2))
	_place()
	if _at == (1.0 if is_open else 0.0):
		set_physics_process(false)
		_run.sound("place_stone", global_position + Vector3.UP * _tall, 3.0, 0.6)


func _place() -> void:
	var s := smoothstep(0.0, 1.0, _at)
	get_child(0).position.y = -s * (_tall + 0.12)
	_shape.position.y = _tall * 0.5 - s * (_tall + 0.12)
	_shape.disabled = _at > 0.97
	visible = _at < 1.0
