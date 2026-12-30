extends "res://scripts/bosses/target.gd"
## A second body of a boss that looks nearly like it: the double of the Mycel Matron, the mirror images of Facet.
## It can be hit where the boss can be hit. Its script moves it with `stand`, `high`, `yaw` and body.pose().

const BossRig = preload("res://scripts/bosses/boss_rig.gd")

var body: BossRig
var boss: Node3D
var stands := Vector2.ZERO
var high := 0.0
var yaw := 0.0
var before_draw := Callable() ## called with (this, delta) before its bones are set


static func add(place: Node3D, of: Node3D, health: float, shadow := true) -> Node3D:
	var one: Node3D = load("res://scripts/bosses/double.gd").new()
	one.court = place
	one.boss = of
	one.make(place.main.creatures, place.main.player, "target", { "name": of.info["name"], "size": of.info["size"] }, health, 1)
	var script: Script = load(of.info["rig"]) if of.info.has("rig") else BossRig
	one.body = script.new()
	one.body.setup(of.info)
	one.add_child(one.body)
	if not shadow:
		for mesh: MeshInstance3D in one.body._body_meshes:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	place.add_child(one)
	one._take_zones()
	place.targets.append(one)
	place.main.creatures.all.append(one)
	return one


func _take_zones() -> void:
	zones = []
	for zone: Dictionary in boss.zones:
		zones.append(zone.duplicate())
		zones[-1]["weak"] = false


func middle() -> Vector3:
	return zones[0]["at"]


func think(delta: float, _night: float) -> void:
	_clock += delta
	born += delta


func move(delta: float, _eye: Vector3, _night: float) -> void:
	if body == null or delta <= 0.0:
		return
	position = Vector3(stands.x, high, stands.y)
	spot = position
	rotation.y = yaw
	if before_draw.is_valid():
		before_draw.call(self, delta)
	body.animate(delta, 2)
	for zone in zones:
		zone["at"] = body.point(zone["bone"], zone["off"])
