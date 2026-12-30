extends "res://scripts/bosses/foe.gd"
## Something in a boss fight that can be hit but is not the boss: a stone in the air, a shard of a shield, a small helper.
## court.gd makes and removes it. The look is any node, which it carries.

signal broken(by_player: bool)

var court: Node3D ## court.gd, which it belongs to
var spot := Vector3.ZERO ## in the court; whoever made it moves it
var wide := 0.6
var gives := "" ## a line that is shown when it breaks


func place(at: Vector3) -> void:
	spot = at
	position = at


func set_reach(r: float) -> void:
	wide = r
	info["size"] = [r, r * 2.0, 0.0]
	zones = [{ "at": global_position if is_inside_tree() else position, "r": r, "part": "", "weak": false }]


func middle() -> Vector3:
	return global_position


func think(delta: float, night: float) -> void:
	super(delta, night)
	zones[0]["at"] = global_position


func hurt(amount: float, _from: Vector3, by: Node3D, _does := "") -> bool:
	if not alive() or amount <= 0.0 or buried:
		return false
	r.health -= amount
	if r.health <= 0.0:
		r.health = 0.0
		state = Do.OUT
		broken.emit(by_player(by) or by != null and is_instance_valid(by) and by.get("ridden") == true)
	return true
