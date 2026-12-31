extends Node3D
## A simple fight in the court for as long as the game has no scripts/bosses/bosses.gd: one very strong creature of the biome.
## It speaks the same language: awaken(), busy(), title(), beaten and withdrew.

signal beaten(boss: String, tier: int)
signal withdrew(boss: String)

const Foe = preload("res://scripts/dungeons/foe.gd")
const Species = preload("res://scripts/creatures/species.gd")

var main: Node
var foe: Node3D
var _boss := ""
var _tier := 0
var _court: Transform3D
var _radius := 20.0


func setup(game: Node) -> void:
	main = game


func title(boss: String) -> String:
	return "Warden of the court" if boss != "" else ""


func busy() -> bool:
	return foe != null


func awaken(boss: String, court: Transform3D, radius: float, level: int, tier: int) -> void:
	if busy():
		return
	_boss = boss
	_tier = tier
	_court = court
	_radius = radius
	var run: Node3D = main.dungeons.run
	var kind: String = run.theme["boss"] if run else "obsidian_warden"
	if Species.get_info(kind).is_empty():
		kind = "obsidian_warden"
	foe = Foe.add(main, run.court(), kind, court * Vector3(0, 0.4, 5), level + 3 + tier * 2)
	foe.r.size = 1.12
	foe._scale = foe.r.scale()
	foe.foe = main.player
	foe.show_shield(0.45)
	foe.r.health = foe.r.most("health")


func _physics_process(_delta: float) -> void:
	if foe == null:
		return
	if not is_instance_valid(foe) or not foe.alive() or foe.tamed():
		foe = null
		main.hud.show_challenge("") if main.get("hud") else null
		beaten.emit(_boss, _tier)
		return
	if main.get("hud"):
		main.hud.show_challenge(title(_boss), clampf(foe.r.health / foe.r.most("health"), 0.0, 1.0))
	if foe.foe == null and not foe.dazed():
		foe.foe = main.player
	var gap: Vector3 = main.player.global_position - _court.origin
	if Vector2(gap.x, gap.z).length() > _radius + 8.5 or absf(gap.y) > 20.0:
		send_away()


func send_away() -> void:
	if foe == null:
		return
	foe.vanish()
	foe = null
	main.hud.show_challenge("") if main.get("hud") else null
	withdrew.emit(_boss)
