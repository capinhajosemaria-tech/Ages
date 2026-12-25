class_name HudArt
extends RefCounted
## The painted UI pieces, from zé's Gemini art (kit 1 and kit 2, 2026-12-09): thin carved-stone
## tiles and bars with plain parchment centres, parchment sheets, ink icons, unit and rank icons,
## portraits, scenario cards, cursors and ground rings.
## Text rules: dark ink on the parchment centres; cream with a dark outline on the battlefield.

const DIR := "res://assets/ui/"
const INK := Color(0.2, 0.11, 0.06)
const INK_SOFT := Color(0.36, 0.22, 0.13)
const INK_RED := Color(0.5, 0.16, 0.08)
const CREAM := Color(1.0, 0.94, 0.82)
const CREAM_SOFT := Color(0.87, 0.77, 0.65)
const GOLD := Color(1.0, 0.76, 0.4)
const OUTLINE := Color(0.13, 0.06, 0.03, 0.95)
## Order and ability ids -> icon file (under assets/ui/). Ids without one keep a drawn icon.
const ICONS := {
	"defend": "hud/icons/hold", "retreat": "hud/icons/retreat", "line": "hud/icons/line",
	"column": "hud/icons/column", "advance": "hud/icons/move", "flank": "hud/icons/flank",
	"charge": "hud/icons/charge", "shield_wall": "hud/icons/shield_wall", "rally": "hud/icons/rally",
	"pause": "hud/icons/pause", "slow": "hud/icons/slow", "normal": "hud/icons/play", "play": "hud/icons/play",
	"volley": "hud2/icons/volley", "aimed_shot": "hud2/icons/aimed_shot", "rapid_fire": "hud2/icons/rapid_fire",
	"fall_back": "hud2/icons/fall_back", "hide": "hud2/icons/hide", "fury": "hud2/icons/fury",
	"split": "hud2/icons/split", "join": "hud2/icons/join", "rank": "hud2/icons/rank", "stats": "hud2/icons/stats",
	"armies": "hud2/icons/armies", "advance_all": "hud2/icons/advance_all", "fast": "hud2/icons/fast",
	"music_on": "hud2/icons/music_on", "music_off": "hud2/icons/music_off",
	"fastest": "hud2/icons/fastest", "road": "hud2/icons/road", "pull_down": "hud2/icons/pull_down", "people": "hud2/icons/people", "scout": "hud2/icons/scout",
	"research": "hud2/icons/research", "chief": "hud2/icons/chief", "settings": "hud2/icons/settings", "menu": "hud2/icons/menu",
	"gate_open": "hud2/icons/gate_open", "gate_shut": "hud2/icons/gate_shut",
}
## Unit id keywords -> unit icon, first match wins.
const UNIT_ICONS := [
	["battering_ram", "hud2/icons/unit_ram"], ["sling", "hud/icons/sling"], ["chariot", "hud2/icons/unit_chariot"], ["cannon", "hud2/icons/unit_chariot"],
	["artillery", "hud2/icons/unit_chariot"], ["hunter", "hud2/icons/unit_knife"], ["javelin", "hud2/icons/unit_knife"],
	["light_infantry", "hud2/icons/unit_knife"], ["archer", "hud/icons/bow"], ["bow", "hud/icons/bow"],
	["arquebus", "hud/icons/bow"], ["line_infantry", "hud/icons/bow"], ["axe", "hud2/icons/unit_axe"],
	["horse", "hud2/icons/unit_horse"], ["cavalry", "hud2/icons/unit_horse"], ["knight", "hud2/icons/unit_horse"],
	["companion", "hud2/icons/unit_horse"], ["reiter", "hud2/icons/unit_horse"], ["gendarme", "hud2/icons/unit_horse"],
	["dragoon", "hud2/icons/unit_horse"], ["cuirassier", "hud2/icons/unit_horse"], ["sword", "hud2/icons/unit_sword"],
	["legion", "hud2/icons/unit_sword"], ["man_at_arms", "hud2/icons/unit_sword"], ["rodelero", "hud2/icons/unit_sword"],
	["grenadier", "hud2/icons/unit_sword"],
]

## Loaded pieces are kept here: a texture loaded inside _draw() and dropped at once would be
## freed before the frame is drawn (it shows white).
static var _cache: Dictionary = {}


static func tex(name: String) -> Texture2D:
	## name is a path under assets/ui/ without ".png", e.g. "hud2/tile".
	if not _cache.has(name):
		var path := DIR + name + ".png"
		_cache[name] = load(path) if ResourceLoader.exists(path) else null
	return _cache[name]


static func clear() -> void:
	## Called when the HUD leaves the tree, so nothing is left loaded at exit.
	_cache.clear()


static func icon(id: String) -> Texture2D:
	if id.begins_with("b_"):  # a building of the village
		return tex("city/" + id.substr(2))
	if not ICONS.has(id):
		return null
	return tex(String(ICONS[id]))


static func unit_icon(unit_id: String) -> Texture2D:
	for pair: Array in UNIT_ICONS:
		if unit_id.contains(String(pair[0])):
			return tex(String(pair[1]))
	return tex("hud2/icons/unit_spear")


static func rank_icon(rank: String) -> Texture2D:
	return tex("hud2/icons/rank_" + rank)


static func portrait(unit_id: String) -> Texture2D:
	## A painted portrait when there is one (the Tribal three, Bronze spearman, axeman, swordsman).
	return tex("hud2/portraits/" + unit_id)


static func font(bold := true) -> Font:
	## Text: Alegreya Sans, with figures all of one width so numbers don't jump about.
	return _font("font_b" if bold else "font_r", "AlegreyaSans-Bold" if bold else "AlegreyaSans-Medium", 0)


static func title_font() -> Font:
	## Titles and the big buttons: Cinzel, letters cut in stone.
	return _font("font_t", "Cinzel-Bold", 1)


static func _font(key: String, file: String, spacing: int) -> Font:
	if not _cache.has(key):
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/%s.ttf" % file)
		f.spacing_glyph = spacing
		f.spacing_space = 2
		var tags := TextServerManager.get_primary_interface()
		f.opentype_features = {tags.name_to_tag("lnum"): 1, tags.name_to_tag("tnum"): 1}
		_cache[key] = f
	return _cache[key]


static func _box(name: String, margin: Vector4, pad: Vector4) -> StyleBoxTexture:
	## margin and pad are left, top, right, bottom.
	var sb := StyleBoxTexture.new()
	sb.texture = tex(name)
	sb.texture_margin_left = margin.x
	sb.texture_margin_top = margin.y
	sb.texture_margin_right = margin.z
	sb.texture_margin_bottom = margin.w
	sb.content_margin_left = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_right = pad.z
	sb.content_margin_bottom = pad.w
	return sb


static func tile(state := "", pad := 10.0, pad_x := 16.0) -> StyleBoxTexture:
	## The thin-bordered stone button tile. state: "", hover, pressed, disabled, active (glowing;
	## painted a little larger, so its slices are wider and it spills a few pixels past the button).
	var n := "hud2/tile" + ("_" + state if state != "" else "")
	var sb := _box(n, Vector4(26, 26, 26, 26), Vector4(pad_x, pad, pad_x, pad))
	if state == "active":
		sb.set_texture_margin_all(36)
		sb.set_expand_margin_all(4)
	return sb


static func button(state := "", pad := 9.0, pad_x := 18.0) -> StyleBoxTexture:
	## Wide stone plaque for text buttons. state: "", hover (glow), pressed (pushed in), disabled.
	## The plaque is a 62% copy, so its frame is ~11 px; text keeps clear of it (frame + 4).
	var n := "hud2/btn" + ("_" + state if state != "" else "") + "_s"
	var py := maxf(pad, 12.0)
	var px := maxf(pad_x, 16.0)
	return _box(n, Vector4(14, 14, 14, 14), Vector4(px, py, px, py))


static func bar(pad := 12.0) -> StyleBoxTexture:
	## Long stone bar with a parchment centre (top and bottom HUD bars).
	## A 60% copy: frame 20 px on top, 17 below, carved ends 54 px wide. Content keeps 8 px clear.
	return _box("hud2/bar_s", Vector4(56, 22, 56, 20), Vector4(60, maxf(pad, 28.0), 60, maxf(pad, 25.0)))


static func card(selected := false, pad := 12.0) -> StyleBoxTexture:
	## Small stone card for one group; glowing edge when selected.
	## A 65% copy: frame ~18 px; content keeps 8 px clear of it.
	return _box("hud2/card_sel_s" if selected else "hud2/card_s", Vector4(20, 20, 20, 18), Vector4(maxf(pad, 27.0), maxf(pad, 25.0), maxf(pad, 27.0), maxf(pad, 23.0)))


static func sheet(pad := 18.0) -> StyleBoxTexture:
	## Parchment in a thin stone frame, for menus and the result.
	## Frame ~28 px; content at least 10 px clear of it.
	return _box("hud2/sheet", Vector4(40, 40, 40, 40), Vector4(38 + pad, 38 + pad, 38 + pad, 38 + pad))


static func tooltip() -> StyleBoxTexture:
	return _box("hud2/tooltip", Vector4(24, 24, 24, 24), Vector4(16, 12, 16, 12))


static func plate(kind: String) -> StyleBoxTexture:
	## Small tag over a group on the field: "blue", "red" or "sel".
	## Frame 14 px at the sides, 8–9 above and below; text sits inside it.
	return _box("hud2/plate_" + kind, Vector4(14, 10, 14, 10), Vector4(16, 8, 16, 9))


static func on_stone(l: Label, size := 14) -> Label:
	## Cream text with a dark outline, readable over the battlefield.
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", CREAM)
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", OUTLINE)
	return l


static func ink(l: Label, size := 14, col := INK) -> Label:
	## Dark ink on parchment.
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 0)
	return l


static func title(l: Label, size := 30, col := INK_RED) -> Label:
	## A heading: Cinzel, in red ink on parchment (or cream on the dark).
	l.add_theme_font_override("font", title_font())
	return ink(l, size, col)


static func fit(t: Texture2D) -> Texture2D:
	## The painted part of an icon, its empty margin cut away, so every icon is drawn the same size and
	## truly centred (the Gemini icons sit off-centre in their squares by different amounts).
	if t == null:
		return null
	var key := "fit:" + t.resource_path
	if _cache.has(key):
		return _cache[key]
	var out: Texture2D = t
	var img := t.get_image()
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		var used := img.get_used_rect()
		if used.size.x > 4 and used.size.y > 4:
			var a := AtlasTexture.new()
			a.atlas = t
			a.region = Rect2(used)
			out = a
	_cache[key] = out
	return out


static func draw_fitted(ci: CanvasItem, t: Texture2D, box: Rect2, tint := Color.WHITE) -> void:
	## Draws an icon trimmed of its empty margin, scaled to fit the box and centred in it.
	var f := fit(t)
	if f == null:
		return
	var sz := f.get_size()
	var k := minf(box.size.x / sz.x, box.size.y / sz.y)
	var d := sz * k
	ci.draw_texture_rect(f, Rect2(box.get_center() - d * 0.5, d), false, tint)


static func icon_rect(t: Texture2D, size: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = fit(t)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
