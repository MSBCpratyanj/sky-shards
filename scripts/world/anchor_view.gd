extends Node3D
## What the anchor shows: a shimmer over the island that is looked at, the hologram of the
## place it would get, and the hook with its chain.

const Builder = preload("res://scripts/building/part_builder.gd")
const SkyIsland = preload("res://scripts/world/world_sky_island.gd")
const LINK := 0.36 ## metres of chain per link
const MAX_LINKS := 320

var _mark: MeshInstance3D
var _goal: MeshInstance3D
var _goal_place := Transform3D.IDENTITY
var _goal_valid := true
var _chain := MultiMesh.new()
var _chain_node := MultiMeshInstance3D.new()
var _hook: MeshInstance3D
var _iron: StandardMaterial3D


func _ready() -> void:
	_mark = _hologram(0.22)
	_goal = _hologram(0.75)

	_iron = StandardMaterial3D.new()
	_iron.albedo_color = Color(0.40, 0.42, 0.54)
	_iron.roughness = 0.45
	_iron.emission_enabled = true
	_iron.emission = Color(0.25, 1.0, 0.92)
	_iron.emission_energy_multiplier = 0.12
	var link := TorusMesh.new()
	link.inner_radius = 0.10
	link.outer_radius = 0.19
	link.rings = 10
	link.ring_segments = 5
	link.material = _iron
	_chain.transform_format = MultiMesh.TRANSFORM_3D
	_chain.mesh = link
	_chain.instance_count = MAX_LINKS
	_chain_node.multimesh = _chain
	_chain_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_chain_node.custom_aabb = AABB(Vector3.ONE * -120.0, Vector3.ONE * 240.0)
	_chain_node.visible = false
	add_child(_chain_node)

	# An anchor that points along -Z, with its ring at the origin.
	var b := Builder.new(5)
	b.tube("metal", Vector3.ZERO, Vector3(0, 0, -1.5), 0.10, 0.12)
	b.tube("metal", Vector3(-0.45, 0, -0.25), Vector3(0.45, 0, -0.25), 0.07)
	for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.UP, Vector3.DOWN]:
		b.tube("metal", Vector3(0, 0, -1.5), way * 0.55 + Vector3(0, 0, -1.25), 0.11, 0.09)
		b.tube("metal", way * 0.55 + Vector3(0, 0, -1.25), way * 0.78 + Vector3(0, 0, -0.75), 0.09, 0.015)
	_hook = MeshInstance3D.new()
	_hook.mesh = b.mesh()
	_hook.material_override = _iron
	_hook.visible = false
	add_child(_hook)


func clear() -> void:
	mark(null)
	_goal.visible = false
	_chain_node.visible = false
	_hook.visible = false


## Shimmer over an island, or none.
func mark(island: SkyIsland) -> void:
	_mark.visible = island != null
	if island != null:
		_mark.mesh = island.shell
		_mark.global_transform = island.global_transform.scaled_local(Vector3.ONE * 1.012)


func show_goal(shell: Mesh, place: Transform3D, valid: bool) -> void:
	if not _goal.visible:
		_goal.global_transform = place
	_goal.visible = true
	_goal.mesh = shell
	_goal_place = place
	_goal_valid = valid


## `sag` is how far the chain hangs down, as a part of its length; `power` makes it glow.
func show_chain(from: Vector3, to: Vector3, sag: float, power: float) -> void:
	_goal.visible = _goal.visible and power > 0.0 # stays until the island gets there
	var length := from.distance_to(to)
	var count := clampi(ceili(length / LINK), 1, MAX_LINKS)
	var drop := length * sag
	_chain_node.visible = true
	_chain.visible_instance_count = count
	var way := (to - from).normalized() if length > 0.01 else Vector3.FORWARD
	var side := way.cross(Vector3.UP).normalized() if absf(way.y) < 0.99 else Vector3.RIGHT
	for i in count:
		var t := (i + 0.5) / count
		var along := (way + Vector3.DOWN * (drop * 4.0 * (1.0 - 2.0 * t) / maxf(length, 0.01))).normalized()
		var up := side.cross(along)
		# Every other link is turned by a quarter, and all are a bit longer than wide.
		var turned := Basis(side, up, along) if i % 2 == 0 else Basis(up, -side, along)
		_chain.set_instance_transform(i, Transform3D(Basis(turned.x, turned.y, turned.z * 1.35), from.lerp(to, t) + Vector3.DOWN * drop * 4.0 * t * (1.0 - t)))
	_iron.emission_energy_multiplier = 0.12 + power * (0.35 + 0.2 * sin(Time.get_ticks_msec() * 0.009))
	_hook.visible = true
	_hook.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.99 else Vector3.RIGHT), to - way * 0.9)


func _process(delta: float) -> void:
	if not _goal.visible:
		return
	_goal.global_transform = _goal.global_transform.interpolate_with(_goal_place, 1.0 - exp(-14.0 * delta))
	var material: ShaderMaterial = _goal.material_override.next_pass
	material.set_shader_parameter("valid", move_toward(float(material.get_shader_parameter("valid")), float(_goal_valid), delta * 8.0))


func _hologram(strength: float) -> MeshInstance3D:
	var front := ShaderMaterial.new()
	front.shader = load("res://shaders/building/ghost_part.gdshader")
	front.render_priority = 2
	front.set_shader_parameter("fade", strength)
	front.set_shader_parameter("valid", 1.0)
	var depth := ShaderMaterial.new()
	depth.shader = load("res://shaders/building/ghost_depth.gdshader")
	depth.render_priority = 1
	depth.next_pass = front
	var node := MeshInstance3D.new()
	node.material_override = depth
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	return node
