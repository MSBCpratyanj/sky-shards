extends StaticBody3D
## A chest of the ancient builders. Its lid opens, light comes out, and what is in it jumps out.

const Mason = preload("res://scripts/dungeons/mason.gd")

var _lid: Node3D
var _glow: MeshInstance3D
var is_open := false


## `taken`: whether it was emptied before. `take` gives what is in it.
func setup(run: Node, room: Node3D, size: float, text: String, taken: Callable, take: Callable) -> void:
	collision_layer = 1
	set_meta("until", true)
	var at := position + Vector3.UP
	var box: MeshInstance3D = room.piece(func(m: Mason) -> void:
		m.place = Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)
		m.taper(m.DARK, Vector3(0, 0, 0), Vector2(1.75, 1.1), Vector2(1.95, 1.25), 0.82, 0.05)
		for x: float in [-0.93, -0.32, 0.32, 0.93]:
			for z: float in [-1.0, 1.0]:
				m.block(m.BRONZE, PackedVector3Array([Vector3(x * 0.92 - 0.07, -0.02, z * 0.57), Vector3(x * 0.92 + 0.07, -0.02, z * 0.57), Vector3(x * 0.92 + 0.07, -0.02, z * 0.45), Vector3(x * 0.92 - 0.07, -0.02, z * 0.45),
						Vector3(x - 0.07, 0.86, z * 0.67), Vector3(x + 0.07, 0.86, z * 0.67), Vector3(x + 0.07, 0.86, z * 0.5), Vector3(x - 0.07, 0.86, z * 0.5)]), 0.015)
		m.box(m.BRONZE, Vector3(0, 0.80, 0), Vector3(2.04, 0.12, 1.34), 0.025)
		m.ring(m.EMBER, Vector3(0, 0.83, 0), 0.0, 0.5, 0.0, 0.04, 0.0, TAU, 8, 0.0, 0.0)
		m.diamond(Vector3(0, 0.45, -0.66), 0.2)
		, "chest %s" % size, at)
	add_child(box)
	_lid = Node3D.new()
	_lid.position = Vector3(0, 0.86, 0.62) * size
	add_child(_lid)
	_lid.add_child(room.piece(func(m: Mason) -> void:
		m.place = Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)
		var line := PackedVector2Array()
		var steps := 5
		for i in steps:
			var a := PI * i / steps
			var b := PI * (i + 1) / steps
			var p := [Vector2(cos(a) * 0.64, sin(a) * 0.5), Vector2(cos(b) * 0.64, sin(b) * 0.5)]
			m.block(m.DARK, PackedVector3Array([Vector3(-0.96, 0, -0.62), Vector3(0.96, 0, -0.62), Vector3(0.96, 0, -0.60), Vector3(-0.96, 0, -0.60),
					Vector3(-0.96, p[0].y, p[0].x - 0.62), Vector3(0.96, p[0].y, p[0].x - 0.62), Vector3(0.96, p[1].y, p[1].x - 0.62), Vector3(-0.96, p[1].y, p[1].x - 0.62)]), 0.0, m.DOWN)
			line.append(p[0])
			for x: float in [-0.93, 0.0, 0.93]:
				m.block(m.BRONZE, PackedVector3Array([Vector3(x - 0.08, p[0].y * 0.9, p[0].x * 0.9 - 0.62), Vector3(x + 0.08, p[0].y * 0.9, p[0].x * 0.9 - 0.62), Vector3(x + 0.08, p[1].y * 0.9, p[1].x * 0.9 - 0.62), Vector3(x - 0.08, p[1].y * 0.9, p[1].x * 0.9 - 0.62),
						Vector3(x - 0.08, p[0].y * 1.09, p[0].x * 1.05 - 0.62), Vector3(x + 0.08, p[0].y * 1.09, p[0].x * 1.05 - 0.62), Vector3(x + 0.08, p[1].y * 1.09, p[1].x * 1.05 - 0.62), Vector3(x - 0.08, p[1].y * 1.09, p[1].x * 1.05 - 0.62)]), 0.0)
		m.box(m.BRONZE, Vector3(0, 0.0, -1.27), Vector3(0.36, 0.34, 0.1), 0.03)
		m.gem(m.CYAN, Vector3(0, 0.0, -1.33), 0.09, 0.2)
		, "lid %s" % size, at))
	var shape := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = Vector3(1.95, 1.25, 1.3) * size
	shape.shape = form
	shape.position.y = 0.6 * size
	add_child(shape)
	_glow = room.shaft(position + Vector3(0, 3.0 * size, 0), 0.9 * size, 2.4 * size, Color(1.0, 0.78, 0.4), 0.0)
	_glow.rotation.x = PI
	if taken.call():
		is_open = true
		_lid.rotation.x = 1.75
	run.main.building.make_usable(self, func() -> String: return "" if is_open else text, func() -> void:
		if is_open:
			return
		is_open = true
		var tween := create_tween()
		tween.tween_property(_lid, "rotation:x", 1.75, 0.9).set_trans(Tween.TRANS_BACK)
		tween.parallel().tween_method(func(value: float) -> void: (_glow.material_override as ShaderMaterial).set_shader_parameter("strength", value), 0.0, 0.9, 0.7)
		tween.tween_interval(2.0)
		tween.tween_method(func(value: float) -> void: (_glow.material_override as ShaderMaterial).set_shader_parameter("strength", value), 0.9, 0.12, 2.5)
		run.sound("remove_stone", global_position + Vector3.UP, 0.0, 1.4)
		run.sound("discovery", global_position + Vector3.UP, 3.0, 1.0)
		take.call())
