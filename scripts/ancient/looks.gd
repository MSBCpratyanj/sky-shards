extends RefCounted
## The materials of the ancient builders, see shaders/ancient.gdshader. There is one for each place (the five ruins and
## home), all with the same shader and textures: they differ in the colour of the stone, the moss, and in how much energy flows.

const STONE := 0
const PALE := 1
const DARK := 2
const BRONZE := 3
const ENERGY := 4
const LEAF := 5
const CYAN := 6
const VIOLET := 7
const WOOD := 8
const IRON := 9
const BARK := 10
const SOIL := 11
const EMBER := 12

const TIMBER_LAYER := 0
const ASHLAR_LAYER := 1
const SLATE_LAYER := 2
const FORGED_LAYER := 3

## In the order of the numbers above: [layer, tiles per metre, tint, spread between pieces, metallic, worn edges]
const LOOKS := [
	[ASHLAR_LAYER, 0.46, Color(0.72, 0.655, 0.665), 0.13, 0.0, 0.85],
	[ASHLAR_LAYER, 0.46, Color(0.86, 0.79, 0.785), 0.09, 0.0, 0.95],
	[ASHLAR_LAYER, 0.46, Color(0.52, 0.465, 0.49), 0.12, 0.0, 0.75],
	[FORGED_LAYER, 0.9, Color(0.66, 0.485, 0.335), 0.12, 0.32, 1.0],
	[-1, 1.0, Color.WHITE, 0.0, 0.0, 0.0],
	[-2, 1.0, Color.WHITE, 0.0, 0.0, 0.0],
	[-3, 1.0, Color(0.42, 0.96, 0.95), 0.0, 0.0, 0.0],
	[-3, 1.0, Color(0.78, 0.55, 1.0), 0.0, 0.0, 0.0],
	[TIMBER_LAYER, 0.75, Color(0.66, 0.51, 0.39), 0.14, 0.0, 0.6],
	[FORGED_LAYER, 1.5, Color(0.30, 0.29, 0.34), 0.06, 0.35, 0.8],
	[TIMBER_LAYER, 0.55, Color(0.62, 0.42, 0.46), 0.12, 0.0, 0.0],
	[SLATE_LAYER, 1.3, Color(0.36, 0.24, 0.20), 0.05, 0.0, 0.0],
	[-3, 1.0, Color(1.0, 0.66, 0.32), 0.0, 0.0, 0.0],
]

## place -> [tint of the stone, energy, moss colour, how much moss]
const PLACES := {
	"home": [Color(1.14, 1.12, 1.08), Color(0.22, 0.95, 1.0), Color(0.42, 0.47, 0.13), 0.60],
	"grove": [Color(1.0, 1.0, 0.98), Color(0.25, 1.0, 0.82), Color(0.36, 0.48, 0.13), 0.74],
	"quarry": [Color(1.10, 1.0, 0.88), Color(0.28, 0.95, 0.95), Color(0.50, 0.46, 0.18), 0.42],
	"marsh": [Color(0.88, 1.0, 1.02), Color(0.22, 0.88, 1.0), Color(0.24, 0.43, 0.20), 0.70],
	"hollow": [Color(0.90, 0.86, 0.98), Color(0.32, 0.86, 1.0), Color(0.20, 0.40, 0.40), 0.40],
	"storm": [Color(0.80, 0.84, 0.94), Color(0.38, 0.90, 1.0), Color(0.36, 0.42, 0.26), 0.36],
}

static var _made := {}


## `colours`: a line like those in PLACES for a place that is not among them.
static func of(where: String, colours: Array = []) -> ShaderMaterial:
	if _made.has(where):
		return _made[where]
	var here: Array = colours if not colours.is_empty() else PLACES.get(where, PLACES["home"])
	var tints := PackedColorArray()
	var nature := PackedVector4Array()
	for i in LOOKS.size():
		var look: Array = LOOKS[i]
		var tint: Color = look[2]
		if look[0] == ASHLAR_LAYER:
			tint *= here[0] as Color
		tints.append(Color(tint, look[5]))
		nature.append(Vector4(look[0], look[1], look[3], look[4]))
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/ancient.gdshader")
	material.set_shader_parameter("albedo_tex", load("res://assets/textures/build_albedo.png"))
	material.set_shader_parameter("detail_tex", load("res://assets/textures/build_detail.png"))
	material.set_shader_parameter("moss_tex", load("res://assets/textures/moss_albedo.png"))
	material.set_shader_parameter("tints", tints)
	material.set_shader_parameter("nature", nature)
	material.set_shader_parameter("energy", here[1])
	material.set_shader_parameter("moss_tint", here[2])
	material.set_shader_parameter("moss", here[3])
	material.set_shader_parameter("power", 0.5)
	_made[where] = material
	return material
