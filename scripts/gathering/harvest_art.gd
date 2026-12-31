extends RefCounted
## Icons of the harvest tools and the fruits, 64 x 64, in the style of RESOURCE_ART in hud_style.gd.
## To replace one, put a square picture with a transparent background into assets/icons, named like the thing:
## assets/icons/sunplum.png. It is used instead of the drawing here.

const Style = preload("res://scripts/ui/hud_style.gd")

const PICTURES := "res://assets/icons/%s.png"

const TOOL := '''
<g transform="rotate(-28 32 32)">
<path d="M12 25 Q12 15 22 15 H33 Q38 15 37 22" stroke="#4a2413" stroke-width="7.5" stroke-linecap="round" fill="none"/><path d="M12 25 Q12 15 22 15 H33 Q38 15 37 22" stroke="GRIP" stroke-width="3.8" stroke-linecap="round" fill="none"/>
<path d="M6 25 Q5 23 8 23 H39 L45 28 V42 L39 47 H8 Q5 47 6 45 Q3 35 6 25Z" fill="BODY" stroke="LINE" stroke-width="2.8" stroke-linejoin="round"/>
<path d="M8 41 H44 L39 47 H8 Q5 47 6 45Z" fill="SHADE"/><path d="M10 28 H34" stroke="SHINE" stroke-width="3" stroke-linecap="round" opacity="0.85"/>
<path d="M13 23 V47 M34 23 V47" stroke="LINE" stroke-width="7.5"/><path d="M13 24.500 V45.500 M34 24.500 V45.500" stroke="RING" stroke-width="4"/>
<path d="M44 29 L56 24 M44 41 L56 46" stroke="LINE" stroke-width="6" stroke-linecap="round"/><path d="M44 29 L56 24 M44 41 L56 46" stroke="RING" stroke-width="2.800" stroke-linecap="round"/>
<path d="M44 35 L50 28 L63 35 L50 42Z" fill="GEM" stroke="DEEP" stroke-width="2.400" stroke-linejoin="round"/><path d="M44 35 L50 28 L63 35Z" fill="GLINT"/>
MORE</g>'''

const ART := {
	"sunplum": '''
<defs><radialGradient id="sp" cx="0.36" cy="0.30" r="0.85"><stop offset="0" stop-color="#fff0a8"/><stop offset="0.38" stop-color="#ffc02e"/><stop offset="1" stop-color="#e8590f"/></radialGradient></defs>
<path d="M32 20 Q31 11 36 5" stroke="#5a3115" stroke-width="4.500" stroke-linecap="round" fill="none"/>
<path d="M34 14 Q42 2 57 8 Q50 21 34 14Z" fill="#6fcf7a" stroke="#24603f" stroke-width="2.500" stroke-linejoin="round"/>
<path d="M32 19 Q40 13 49 19 Q60 27 56 42 Q50 59 32 60 Q14 59 8 42 Q4 27 15 19 Q24 13 32 19Z" fill="url(#sp)" stroke="#7a2c08" stroke-width="2.800" stroke-linejoin="round"/>
<path d="M32 19 Q26 36 33 56" stroke="#c4480c" stroke-width="2.600" fill="none" stroke-linecap="round" opacity="0.700"/>
<ellipse cx="18" cy="30" rx="5.500" ry="3.600" transform="rotate(-42 18 30)" fill="#fffbe6" opacity="0.900"/>''',
	"emberfig": '''
<defs><linearGradient id="ef" x1="0.2" y1="0" x2="0.7" y2="1"><stop offset="0" stop-color="#ff8a5c"/><stop offset="0.45" stop-color="#f23f3d"/><stop offset="1" stop-color="#8e0f3c"/></linearGradient></defs>
<path d="M34 12 Q34 7 38 3" stroke="#5a3115" stroke-width="5" stroke-linecap="round" fill="none"/>
<path d="M36 10 Q48 3 58 12 Q47 21 36 10Z" fill="#6fcf7a" stroke="#24603f" stroke-width="2.500" stroke-linejoin="round"/>
<path d="M29 12 Q34 8 38 13 Q40 23 49 31 Q58 41 51 52 Q44 61 32 61 Q19 61 12 52 Q6 41 15 31 Q26 23 29 12Z" fill="url(#ef)" stroke="#4c0823" stroke-width="2.800" stroke-linejoin="round"/>
<path d="M31 18 Q22 36 24 57 M35 19 Q40 36 38 58 M40 28 Q50 41 47 53" stroke="#ffb08a" stroke-width="2.200" fill="none" stroke-linecap="round" opacity="0.650"/>
<ellipse cx="18" cy="40" rx="3.400" ry="6" transform="rotate(28 18 40)" fill="#ffe3d2" opacity="0.850"/>''',
	"mistpear": '''
<defs><linearGradient id="mp" x1="0.2" y1="0" x2="0.75" y2="1"><stop offset="0" stop-color="#f0fff0"/><stop offset="0.45" stop-color="#a9f0d2"/><stop offset="1" stop-color="#2fb0b4"/></linearGradient></defs>
<path d="M33 12 Q32 7 35 3" stroke="#5a3115" stroke-width="4.500" stroke-linecap="round" fill="none"/>
<path d="M34 11 Q24 1 11 7 Q18 19 34 11Z" fill="#6fcf7a" stroke="#24603f" stroke-width="2.500" stroke-linejoin="round"/>
<path d="M33 10 Q42 10 43 21 Q44 29 51 36 Q58 47 49 56 Q42 61 32 61 Q21 61 14 55 Q6 46 14 36 Q22 29 23 20 Q25 10 33 10Z" fill="url(#mp)" stroke="#155563" stroke-width="2.800" stroke-linejoin="round"/>
<path d="M12 48 Q22 42 32 47 T53 45" stroke="#ffffff" stroke-width="3" fill="none" stroke-linecap="round" opacity="0.600"/><path d="M18 54 Q28 50 36 53 T48 53" stroke="#ffffff" stroke-width="2.200" fill="none" stroke-linecap="round" opacity="0.450"/>
<ellipse cx="29" cy="21" rx="2.800" ry="5.500" transform="rotate(12 29 21)" fill="#ffffff" opacity="0.900"/>''',
	"duskmelon": '''
<defs><radialGradient id="dm" cx="0.36" cy="0.30" r="0.9"><stop offset="0" stop-color="#c9b4ff"/><stop offset="0.45" stop-color="#8560f2"/><stop offset="1" stop-color="#38208f"/></radialGradient></defs>
<path d="M32 20 Q30 12 37 8" stroke="#5a3115" stroke-width="5" stroke-linecap="round" fill="none"/>
<path d="M35 14 Q44 3 57 9 Q50 21 35 14Z" fill="#6fcf7a" stroke="#24603f" stroke-width="2.500" stroke-linejoin="round"/>
<path d="M32 18 Q61 14 61 39 Q60 60 32 60 Q4 60 3 39 Q3 14 32 18Z" fill="url(#dm)" stroke="#1f1158" stroke-width="2.800" stroke-linejoin="round"/>
<path d="M29 19 Q12 25 16 57 M31 19 Q25 37 28 59 M34 19 Q42 37 38 59 M36 19 Q54 26 49 56" stroke="#ddb9ff" stroke-width="2.800" fill="none" stroke-linecap="round" opacity="0.750"/>
<ellipse cx="12.500" cy="31" rx="3.400" ry="6" transform="rotate(28 12.500 31)" fill="#f7f0ff" opacity="0.850"/>''',
}

const TOOLS := {
	"harvester_1": { "GRIP": "#a7683c", "BODY": "#b9794a", "SHADE": "#8a4f33", "SHINE": "#e9b684", "LINE": "#4a2413", "RING": "#e3b45e", "GEM": "#35c3d3", "GLINT": "#b9fbf6", "DEEP": "#125a6b", "MORE": "" },
	"harvester_2": { "GRIP": "#8a4a2a", "BODY": "#e3b045", "SHADE": "#b67a25", "SHINE": "#fff0b4", "LINE": "#5a3408", "RING": "#3fb7bd", "GEM": "#ff9f2e", "GLINT": "#ffe7a6", "DEEP": "#86400a",
		"MORE": '<path d="M20 31 L24 27.500 L28 31 V39 L24 42.500 L20 39Z" fill="#ff9f2e" stroke="#86400a" stroke-width="2"/><path d="M20 31 L24 27.500 L24 42.500 L20 39Z" fill="#ffe08e"/>' },
	"harvester_3": { "GRIP": "#d9a441", "BODY": "#5a4fa6", "SHADE": "#352c70", "SHINE": "#b9b0ff", "LINE": "#1c1547", "RING": "#ffd479", "GEM": "#d465ff", "GLINT": "#ffd9ff", "DEEP": "#5b1787",
		"MORE": '<path d="M20 31 L24 27.500 L28 31 V39 L24 42.500 L20 39Z" fill="#59e6ee" stroke="#125a6b" stroke-width="2"/><path d="M54 11 L57.500 15 L54 19 L50.500 15Z M54 51 L57.500 55 L54 59 L50.500 55Z" fill="#ff9be8" stroke="#5b1787" stroke-width="1.800"/>' },
}


## Gives all of them to the interface.
static func add_icons() -> void:
	for id: String in ART:
		_add(id, ART[id])
	for id: String in TOOLS:
		var art := TOOL
		for part: String in TOOLS[id]:
			art = art.replace(part, TOOLS[id][part])
		_add(id, art)


static func _add(id: String, art: String) -> void:
	Style.more_art[id] = art
	if ResourceLoader.exists(PICTURES % id):
		Style._icons[id] = load(PICTURES % id)
