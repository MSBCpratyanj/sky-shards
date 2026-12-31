extends "res://scripts/creatures/creature.gd"
## A creature that guards a room. It always knows where one is, and something may protect it, see rooms/guards.gd. It is never
## saved: whoever comes back finds the room as it was before the fight.

var room: Node3D
var shield := 0.0 ## 0..1, how much of each blow it does not feel
var _shell: MeshInstance3D


static func add(main: Node, in_room: Node3D, id: String, at: Vector3, level: int) -> Node3D:
	var creatures: Node3D = main.creatures
	var record: RefCounted = load("res://scripts/creatures/record.gd").make(id, creatures.new_uid(), creatures._rng, level)
	record.island = "dungeon" # when a home is loaded, creatures of unknown islands are left out
	record.mutation = ""
	var one: Node3D = load("res://scripts/dungeons/foe.gd").new()
	one.room = in_room
	one.setup(creatures, main.player, record)
	creatures.add_child(one)
	one.global_position = at
	one.set_nest(at)
	creatures.all.append(one)
	return one


func nest() -> Vector3:
	return room.to_global(Vector3(0, 0, room.d * 0.5)) if is_instance_valid(room) else global_position


func hurt(amount: float, from: Vector3, by: Node3D, does := "") -> bool:
	return super(amount * (1.0 - shield), from, by, does)


func show_shield(value: float) -> void:
	shield = value
	if _shell == null and value > 0.0:
		_shell = MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = 18
		ball.rings = 9
		_shell.mesh = ball
		var look := ShaderMaterial.new()
		look.shader = load("res://shaders/effects/fx_orb.gdshader")
		look.set_shader_parameter("color", Color(0.45, 0.4, 0.9))
		_shell.material_override = look
		_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_shell)
		var size: Array = info["size"]
		_shell.scale = Vector3(float(size[0]) * 1.5, float(size[1]) * 0.62, float(size[0]) * 1.5) * r.scale()
		_shell.position.y = float(size[2]) * r.scale() * 0.8
	if _shell:
		_shell.visible = value > 0.02 and alive()
		(_shell.material_override as ShaderMaterial).set_shader_parameter("strength", value * 0.45)


## Away without a trace.
func vanish() -> void:
	_m.dust.emit(middle(), true)
	_m.gone(self)
