extends RefCounted
## Icons of the map and the compass, 64 x 64 like those in hud_style.gd, and the symbols for pins.

const Style = preload("res://scripts/ui/hud_style.gd")
const Parts = preload("res://scripts/ui/hud_creature.gd")

## Symbols of pins: [icon, name, colour].
const PINS := [["map_pin_flag", "Flag", Color("ff9e42")], ["map_pin_star", "Star", Color("ffd75a")], ["map_pin_heart", "Heart", Color("ff7a93")],
	["map_pin_leaf", "Leaf", Color("86dd8c")], ["map_pin_gem", "Gem", Color("62e3e8")], ["map_pin_danger", "Danger", Color("bb98ff")]]
const TIP := 0.95 ## how far down in its picture the point of a pin is

const DROP := '<ellipse cx="32" cy="60" rx="9" ry="3" fill="#050814" opacity="0.45"/><path d="M32 61 Q26 47 16 38 A21 21 0 1 1 48 38 Q38 47 32 61Z" fill="%s" stroke="#131a33" stroke-width="3.5" stroke-linejoin="round"/><path d="M16 17 Q21 8 31 7" stroke="#ffffff" stroke-width="3.5" stroke-linecap="round" fill="none" opacity="0.65"/>'
const GLYPHS := {
	"map_pin_flag": '<path d="M25 37 V13" stroke="#131a33" stroke-width="4" stroke-linecap="round"/><path d="M26 13 Q33 9 42 14 L39 20 L42 26 Q33 22 26 26Z" fill="#fff8ec" stroke="#131a33" stroke-width="2.5" stroke-linejoin="round"/>',
	"map_pin_star": '<path d="M32 10 L36.200 19 L46 20.200 L38.800 27 L40.700 36.700 L32 32 L23.300 36.700 L25.200 27 L18 20.200 L27.800 19Z" fill="#fff8ec" stroke="#131a33" stroke-width="2.5" stroke-linejoin="round"/>',
	"map_pin_heart": '<path d="M32 37 Q19 28 19 20 A6.700 6.700 0 0 1 32 17.500 A6.700 6.700 0 0 1 45 20 Q45 28 32 37Z" fill="#fff8ec" stroke="#131a33" stroke-width="2.5" stroke-linejoin="round"/>',
	"map_pin_leaf": '<path d="M20 34 Q17 13 44 12 Q45 35 24 33" fill="#fff8ec" stroke="#131a33" stroke-width="2.5" stroke-linejoin="round"/><path d="M19 37 Q27 25 37 19" stroke="#131a33" stroke-width="2.5" stroke-linecap="round" fill="none"/>',
	"map_pin_gem": '<path d="M23 13 H41 L47 21 L32 38 L17 21Z" fill="#fff8ec" stroke="#131a33" stroke-width="2.5" stroke-linejoin="round"/><path d="M17 21 H47 M27 21 L32 37 L37 21" stroke="#131a33" stroke-width="2" fill="none" stroke-linejoin="round"/>',
	"map_pin_danger": '<path d="M29 10 H35 L34 27 H30Z" fill="#fff8ec" stroke="#131a33" stroke-width="2.5" stroke-linejoin="round"/><circle cx="32" cy="34" r="3.600" fill="#fff8ec" stroke="#131a33" stroke-width="2.500"/>',
}
const ART := {
	"map_player": '<path d="M32 4 L54 56 Q32 42 10 56Z" fill="#131a33" stroke="#131a33" stroke-width="7" stroke-linejoin="round"/><path d="M32 7 L51 53 Q32 41 13 53Z" fill="#ff9e42"/><path d="M32 7 L13 53 Q22 47 32 46Z" fill="#ffd9a3"/>',
	"map_home": '<path d="M12 31 V55 H52 V31" fill="#f3d3a0" stroke="#3a2013" stroke-width="3.5" stroke-linejoin="round"/><path d="M5 33 L32 9 L59 33 L53 38 L32 20 L11 38Z" fill="#ff8a42" stroke="#3a2013" stroke-width="3.5" stroke-linejoin="round"/><path d="M26 55 V41 Q32 34 38 41 V55Z" fill="#8a4a2a" stroke="#3a2013" stroke-width="3"/><circle cx="47" cy="44" r="0" fill="#fff"/>',
	"map_spire": '<path d="M14 58 L18 48 H46 L50 58Z" fill="#8d86a8" stroke="#1d2140" stroke-width="3.5" stroke-linejoin="round"/><path d="M22 48 L26 38 H38 L42 48Z" fill="#c9c3dd" stroke="#1d2140" stroke-width="3.5" stroke-linejoin="round"/><path d="M32 3 L43 19 L32 37 L21 19Z" fill="#5fe3e6" stroke="#1d2140" stroke-width="3.5" stroke-linejoin="round"/><path d="M32 3 L21 19 L31 21Z" fill="#e2fffd"/>',
	"map_ruin": '<path d="M7 57 V50 H57 V57Z" fill="#8d86a8" stroke="#1d2140" stroke-width="3.5" stroke-linejoin="round"/><path d="M13 50 V18 H23 V50Z M41 50 V29 L46 25 L51 31 V50Z" fill="#c9c3dd" stroke="#1d2140" stroke-width="3.5" stroke-linejoin="round"/><path d="M8 18 V9 H40 L36 14 L38 18Z" fill="#ddd8ec" stroke="#1d2140" stroke-width="3.5" stroke-linejoin="round"/><path d="M28 50 V42 H36 V50" fill="#7deff0" stroke="#1d2140" stroke-width="3"/>',
	"map_tower": '<circle cx="32" cy="12" r="7.500" fill="none" stroke="#13304a" stroke-width="9"/><path d="M32 20 V56 M18 27 H46" stroke="#13304a" stroke-width="12" stroke-linecap="round"/><path d="M9 38 Q12 56 32 57 Q52 56 55 38" stroke="#13304a" stroke-width="12" stroke-linecap="round" fill="none"/><circle cx="32" cy="12" r="7.500" fill="none" stroke="#9df3f2" stroke-width="4.500"/><path d="M32 20 V56 M18 27 H46" stroke="#9df3f2" stroke-width="6" stroke-linecap="round"/><path d="M9 38 Q12 56 32 57 Q52 56 55 38" stroke="#9df3f2" stroke-width="6" stroke-linecap="round" fill="none"/>',
	"map_bench": '<path d="M15 55 L36 27" stroke="#3a2013" stroke-width="12" stroke-linecap="round"/><path d="M15 55 L36 27" stroke="#c98a55" stroke-width="6" stroke-linecap="round"/><path d="M22 14 L34 6 L57 26 L53 36 L43 31 L36 36 L27 27 L31 22Z" fill="#c5ccdd" stroke="#1d2140" stroke-width="3.5" stroke-linejoin="round"/>',
	"map_fire": '<path d="M12 54 L52 44 M12 44 L52 54" stroke="#3a2013" stroke-width="10" stroke-linecap="round"/><path d="M12 54 L52 44 M12 44 L52 54" stroke="#b0703f" stroke-width="5" stroke-linecap="round"/><path d="M32 4 Q50 20 47 35 Q44 47 32 47 Q20 47 17 35 Q16 26 24 19 Q25 26 29 27 Q34 16 32 4Z" fill="#ff8a3a" stroke="#5a1c10" stroke-width="3.5" stroke-linejoin="round"/><path d="M33 26 Q41 34 38 40 Q36 45 31 45 Q25 44 25 37 Q30 36 33 26Z" fill="#ffe08a"/>',
	"map_bag": '<path d="M22 16 Q32 22 42 16 L46 6 Q32 11 18 6Z" fill="#e2ac6d" stroke="#3a2013" stroke-width="3.5" stroke-linejoin="round"/><path d="M22 18 H42 Q59 34 54 50 Q50 59 32 59 Q14 59 10 50 Q5 34 22 18Z" fill="#c98a4e" stroke="#3a2013" stroke-width="3.5" stroke-linejoin="round"/><path d="M20 19 H44" stroke="#ffd479" stroke-width="5" stroke-linecap="round"/><path d="M17 34 Q14 42 17 48" stroke="#f3cf9a" stroke-width="4" stroke-linecap="round" fill="none"/>',
	"map_bed": '<path d="M6 14 V54 M58 34 V54" stroke="#3a2013" stroke-width="7" stroke-linecap="round"/><path d="M7 32 H57 V46 H7Z" fill="#8f7bd8" stroke="#241a4a" stroke-width="3.5" stroke-linejoin="round"/><path d="M26 32 Q28 23 40 23 H50 Q57 24 57 32Z" fill="#b9a7ff" stroke="#241a4a" stroke-width="3.5" stroke-linejoin="round"/><rect x="10" y="22" width="16" height="11" rx="4.500" fill="#fff8ec" stroke="#241a4a" stroke-width="3"/>',
	"map_mark": '<path d="M32 6 L58 32 L32 58 L6 32Z" fill="#f6f3ec" stroke="#131a33" stroke-width="4" stroke-linejoin="round"/><circle cx="32" cy="32" r="8" fill="#ff9e42" stroke="#131a33" stroke-width="3"/>',
	"map_quest": '<path d="M32 4 L60 32 L32 60 L4 32Z" fill="#ff9e42" stroke="#3a1c08" stroke-width="4" stroke-linejoin="round"/><path d="M32 4 L4 32 L14 32 L32 14Z" fill="#ffd9a3"/><path d="M28 16 H36 L34.500 37 H29.500Z" fill="#2b1406"/><circle cx="32" cy="45" r="4.200" fill="#2b1406"/>',
	"map_visitor": '<path d="M6 40 H58 L49 55 H16Z" fill="#a8683c" stroke="#3a2013" stroke-width="3.5" stroke-linejoin="round"/><path d="M32 40 V8" stroke="#3a2013" stroke-width="5" stroke-linecap="round"/><path d="M35 9 Q54 18 53 34 H35Z" fill="#fff0d2" stroke="#3a2013" stroke-width="3.5" stroke-linejoin="round"/><path d="M29 14 Q14 22 13 34 H29Z" fill="#7deff0" stroke="#3a2013" stroke-width="3.5" stroke-linejoin="round"/>',
	"map_gate": '<path d="M10 58 L14 50 H50 L54 58Z" fill="#8d86a8" stroke="#1d2140" stroke-width="3.5" stroke-linejoin="round"/><circle cx="32" cy="29" r="20" fill="#1d3a66" stroke="#1d2140" stroke-width="14"/><circle cx="32" cy="29" r="20" fill="#2b7fb0" stroke="#d3cce4" stroke-width="7.5"/><path d="M32 16 Q43 20 42 30 Q38 40 28 38 Q21 33 25 26 Q31 22 35 27" stroke="#d8fffd" stroke-width="4" fill="none" stroke-linecap="round"/><path d="M32 2 L37 8 L32 14 L27 8Z" fill="#7deff0" stroke="#1d2140" stroke-width="2.5" stroke-linejoin="round"/>',
	"map_unknown": '<path d="M8 40 Q6 28 18 27 Q19 13 33 13 Q46 13 48 26 Q59 28 57 40 Q54 50 42 49 H20 Q9 50 8 40Z" fill="#3a4a72" stroke="#1d2140" stroke-width="3.5" stroke-linejoin="round"/><path d="M26 27 Q26 20 33 20 Q40 21 39 28 Q38 32 33 34 V37" stroke="#f6f3ec" stroke-width="5" fill="none" stroke-linecap="round" stroke-linejoin="round"/><circle cx="33" cy="44" r="3" fill="#f6f3ec"/>',
	"map_dungeon": '<path d="M6 57 V34 Q8 9 32 7 Q56 9 58 34 V57Z" fill="#8d86a8" stroke="#1d2140" stroke-width="3.5" stroke-linejoin="round"/><path d="M17 57 V36 Q19 20 32 19 Q45 20 47 36 V57Z" fill="#141a30" stroke="#1d2140" stroke-width="3.5"/><path d="M22 57 V51 H42 V57 M26 51 V45 H38 V51" fill="#4a5478" stroke="#1d2140" stroke-width="2.5"/><path d="M32 11 V16" stroke="#7deff0" stroke-width="4" stroke-linecap="round"/>',
	"map_centre": '<circle cx="32" cy="32" r="17" fill="none" stroke="#f6f3ec" stroke-width="5"/><path d="M32 4 V18 M32 46 V60 M4 32 H18 M46 32 H60" stroke="#f6f3ec" stroke-width="5" stroke-linecap="round"/><circle cx="32" cy="32" r="6" fill="#ff9e42"/>',
	"map_all": '<path d="M7 24 Q9 13 22 13 Q36 12 36 22 Q35 31 21 31 Q8 31 7 24Z" fill="#f6f3ec"/><path d="M33 45 Q34 37 45 37 Q58 37 58 45 Q57 53 45 53 Q34 52 33 45Z" fill="#f6f3ec"/><circle cx="50" cy="19" r="5.500" fill="#ff9e42"/><circle cx="17" cy="47" r="5.500" fill="#f6f3ec"/>',
}


static func register() -> void:
	Style.more_art.merge(ART)
	for pin: Array in PINS:
		Style.more_art[pin[0]] = DROP % ("#" + pin[2].to_html(false)) + GLYPHS[pin[0]]


static var _faces := {}


## A friend as a small, clear icon: cut to what is on the portrait, with smaller copies for small sizes.
static func face(species: String) -> Texture2D:
	if not _faces.has(species):
		var image: Image = Parts.portrait(species).get_image()
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		var used := image.get_used_rect()
		var side := maxi(used.size.x, used.size.y)
		var square := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
		square.blit_rect(image, used, (Vector2i(side, side) - used.size) / 2)
		square.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		square.adjust_bcs(1.25, 1.0, 1.25)
		square.generate_mipmaps()
		_faces[species] = ImageTexture.create_from_image(square)
	return _faces[species]


## The picture of a place, see atlas.gd.
static func of(place: Dictionary) -> Texture2D:
	return face(place["icon"]) if place["face"] else Style.resource_icon(place["icon"] if place["icon"] != "" else "map_mark")
