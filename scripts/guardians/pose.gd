extends RefCounted
## How the bones of a guardian are turned, moved and scaled right now. A form (form_*.gd) adds to it
## with turn(), move() and size(); body.gd copies it into the skeleton. What the guardian does is in
## the variables; all of them blend.

var sleep := 1.0
var walk := 0.0 ## 0 = stands, 1 = its usual pace
var phase := 0.0 ## of its steps
var time := 0.0
var wind := 0.0 ## 0..1 it gets ready to strike
var strike := 0.0 ## 1 at the blow, then down to 0
var stagger := 0.0
var calm := 0.0 ## 1 = at peace
var kind := "" ## which blow
var look := 0.0 ## yaw of the head
var extra := {} ## what only one of them has

var turns: Array[Quaternion] = []
var moves := PackedVector3Array()
var sizes := PackedVector3Array()

var _names := {}
var _parents := PackedInt32Array()
var _places := PackedVector3Array()


func setup(names: Dictionary, parents: PackedInt32Array, places: PackedVector3Array) -> void:
	_names = names
	_parents = parents
	_places = places
	clear()


func clear() -> void:
	turns.resize(_places.size())
	turns.fill(Quaternion.IDENTITY)
	moves.resize(_places.size())
	moves.fill(Vector3.ZERO)
	sizes.resize(_places.size())
	sizes.fill(Vector3.ONE)


func turn(bone: String, x: float, y := 0.0, z := 0.0) -> void:
	var i: int = _names[bone]
	turns[i] = turns[i] * Quaternion.from_euler(Vector3(x, y, z))


func spin(bone: String, turned: Quaternion) -> void:
	var i: int = _names[bone]
	turns[i] = turns[i] * turned


func move(bone: String, by: Vector3) -> void:
	moves[_names[bone]] += by


func size(bone: String, to: float) -> void:
	sizes[_names[bone]] = Vector3.ONE * maxf(to, 0.001)


func more(key: String, usual := 0.0) -> float:
	return float(extra.get(key, usual))


## Where the bones are, measured from the model.
func everywhere() -> Array[Transform3D]:
	var list: Array[Transform3D] = []
	for i in _places.size():
		var parent := _parents[i]
		var own := Transform3D(Basis(turns[i]).scaled_local(sizes[i]), _places[i] - (_places[parent] if parent >= 0 else Vector3.ZERO) + moves[i])
		list.append(list[parent] * own if parent >= 0 else own)
	return list
