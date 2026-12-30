extends "res://scripts/creatures/creature.gd"
## What bosses and the things of their fights (target.gd) have in common: they stand among the creatures, so that every
## weapon, friend and mount can hit them, but nothing else of a wild creature is true for them. They cannot be tamed,
## dazed, fed, thrown or poisoned, are not saved, counted or written into the creature book, and never fall off.
##
## Where they can be hit are `zones`: balls that move with the body. The weapons ask met(), near_part() and hit_place(),
## and write into `struck_at` where the blow landed, before they call hurt().

const BLANK := {
	"hostile": true, "active": "both", "lives": [], "food": {}, "drops": {}, "prey": [], "work": [], "rarity": "Legendary", "glows": "",
	"tame": { "way": "none" }, "ride": { "mode": "none" }, "health": 1000.0, "damage": 1.0, "stamina": 100.0, "carry": 0.0, "speed": [3.0, 6.0],
	"size": [1.0, 2.0, 1.0], "gait": "none", "food_name": "",
	"primary": { "name": "", "move": "bite", "shape": "none", "reach": 0.0, "pause": 1.0 },
	"secondary": { "name": "", "move": "bite", "shape": "none", "reach": 0.0, "pause": 1.0 },
	"special": { "name": "", "move": "bite", "ability": "", "reach": 0.0, "pause": 1.0 },
}

var zones: Array[Dictionary] = [] ## { at: Vector3 in the world, r, part: String, weak: bool }


## The numbers of a creature, without genes, skills or growth.
class Numbers extends "res://scripts/creatures/record.gd":
	var full := 100.0

	func most(skill: String) -> float:
		return full if skill == "health" else 1.0 if skill == "speed" else 100.0

	func scale() -> float:
		return size

	func live(_seconds: float) -> bool:
		return false


## Nothing wins it over.
class Untamable extends "res://scripts/creatures/taming.gd":
	func progress_now() -> float: return 0.0
	func worth(_food: String) -> float: return 0.0
	func ready() -> bool: return false
	func hint() -> String: return ""
	func gift() -> Dictionary: return {}
	func give() -> void: pass
	func step(_delta: float, _near: float) -> void: pass
	func open(_seconds: float) -> void: pass
	func notices() -> bool: return true
	func drawn_to_light() -> bool: return false
	func missed() -> void: pass
	func crashed() -> void: pass
	func discharged() -> void: pass
	func hurt() -> void: pass
	func recovered() -> void: pass
	func scared() -> void: pass
	func picked(_at: Vector3) -> void: pass
	func felled(_at: Vector3) -> void: pass
	func eaten(_food: String) -> bool: return false
	func leads() -> bool: return false


func make(manager: Node3D, player: CharacterBody3D, id: String, data: Dictionary, health: float, level: int) -> void:
	var numbers := Numbers.new()
	numbers.uid = "foe"
	numbers.species = id
	numbers.info = data.merged(BLANK)
	numbers.full = health
	numbers.health = health
	numbers.level = level
	numbers.island = "" # belongs to no island, so it is never counted
	setup(manager, player, numbers)
	taming = Untamable.new(self, manager, player)
	apart = true
	name = id


# --- Where it can be hit ----------------------------------------------------

## Where on the way from `a` to `b` it is touched first (0..1), or 2.
func met(a: Vector3, b: Vector3, extra := 0.0) -> float:
	var best := 2.0
	var way := b - a
	var p := way.length_squared()
	for zone in zones:
		var from: Vector3 = a - zone["at"]
		var r: float = zone["r"] + extra
		var c := from.length_squared() - r * r
		if c <= 0.0:
			return 0.0
		if p < 0.000001:
			continue
		var q := from.dot(way)
		var under := q * q - p * c
		if under < 0.0:
			continue
		var t := (-q - sqrt(under)) / p
		if t >= 0.0 and t <= 1.0:
			best = minf(best, t)
	return best


## The place on its body nearest to somebody.
func near_part(to: Vector3) -> Vector3:
	var best := global_position
	var least := INF
	for zone in zones:
		var gap: float = to.distance_to(zone["at"]) - zone["r"]
		if gap < least:
			least = gap
			best = zone["at"] + (to - zone["at"]).normalized() * minf(zone["r"], to.distance_to(zone["at"]))
	return best


## Where a blow lands that somebody with a blade strikes from here. An open weak point is preferred.
func hit_place(from: Vector3, _reach: float) -> Vector3:
	return near_part(from)


## The zone that a place belongs to, or {}.
func zone_at(at: Vector3) -> Dictionary:
	var best := {}
	var least := INF
	for zone in zones:
		var gap: float = at.distance_to(zone["at"]) - zone["r"] - (0.35 if zone["weak"] else 0.0) # a little easier to hit than it looks
		if gap < least:
			least = gap
			best = zone
	return best


func radius() -> float:
	return float(info["size"][0])


func middle() -> Vector3:
	return zones[0]["at"] if not zones.is_empty() else super()


# --- What is not true for it --------------------------------------------------

func tamed() -> bool: return false
func dazed() -> bool: return false
func hovers() -> bool: return false
func can_fly() -> bool: return false
func daze(_seconds: float) -> void: pass
func offer(_food: Node3D, _at: Vector3, _done: Callable) -> void: pass
func throw(_push: Vector3) -> void: pass
func afflict(_what: String, _seconds: float) -> void: pass
func calm_down() -> void: pass
func leave() -> void: pass
func appear(_at: Vector3) -> void: pass
func fly_to(_at: Vector3) -> void: pass
func _suffer(_delta: float) -> void: pass
func _show_bar() -> void: pass
func _light_up() -> void: pass
func dress() -> void: pass
func show_rank() -> void: pass


func by_player(by: Node3D) -> bool:
	return by == _player


## Once per physics step.
func think(delta: float, _night: float) -> void:
	_clock += delta
	born += delta


## Every frame.
func move(_delta: float, _eye: Vector3, _night: float) -> void:
	pass
