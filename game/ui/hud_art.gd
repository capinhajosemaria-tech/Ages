class_name HudArt
extends RefCounted
## The painted UI pieces (zé's Gemini art, 2026-12-09): carved stone tiles and frames, a parchment
## sheet framed in stone, a round stone ring for the minimap, and ink icons for the orders.
## Text rules: dark ink on parchment, cream with a dark outline on stone.

const DIR := "res://assets/ui/hud/"
const INK := Color(0.2, 0.11, 0.06)
const INK_SOFT := Color(0.36, 0.22, 0.13)
const INK_RED := Color(0.5, 0.16, 0.08)
const CREAM := Color(1.0, 0.94, 0.82)
const OUTLINE := Color(0.13, 0.06, 0.03, 0.95)
## Order and ability ids -> icon file. Ids without a picture keep their drawn icon.
const ICONS := {
	"defend": "hold", "retreat": "retreat", "line": "line", "column": "column",
	"advance": "move", "flank": "flank", "charge": "charge", "shield_wall": "shield_wall",
	"rally": "rally", "volley": "sling", "aimed_shot": "bow", "fury": "attack",
	"pause": "pause", "slow": "slow", "normal": "play", "play": "play",
}

## Loaded pieces are kept here: a texture loaded inside _draw() and dropped at once would be
## freed before the frame is drawn (it shows white).
static var _cache: Dictionary = {}


static func tex(name: String) -> Texture2D:
	if not _cache.has(name):
		_cache[name] = load(DIR + name + ".png")
	return _cache[name]


static func clear() -> void:
	## Called when the HUD leaves the tree, so nothing is left loaded at exit.
	_cache.clear()


static func icon(id: String) -> Texture2D:
	if not ICONS.has(id):
		return null
	return tex("icons/" + String(ICONS[id]))


static func font(bold := true) -> Font:
	var key := "font_b" if bold else "font_r"
	if not _cache.has(key):
		_cache[key] = load("res://assets/fonts/LiberationSerif-%s.ttf" % ("Bold" if bold else "Regular"))
	return _cache[key]


static func stone(lit := false, pad := 12.0, pad_x := -1.0) -> StyleBoxTexture:
	## A carved stone tile; 9-slice so the frame keeps its size at any width.
	var sb := StyleBoxTexture.new()
	sb.texture = tex("stone_lit" if lit else "stone")
	sb.set_texture_margin_all(20)
	sb.set_content_margin_all(pad)
	if pad_x >= 0.0:
		sb.content_margin_left = pad_x
		sb.content_margin_right = pad_x
	return sb


static func parchment(pad := 18.0) -> StyleBoxTexture:
	## Parchment in a stone frame, for menus, tooltips and the result.
	var sb := StyleBoxTexture.new()
	sb.texture = tex("parchment")
	sb.texture_margin_left = 49
	sb.texture_margin_top = 49
	sb.texture_margin_right = 62
	sb.texture_margin_bottom = 46
	sb.content_margin_left = 40 + pad
	sb.content_margin_right = 50 + pad
	sb.content_margin_top = 38 + pad * 0.5
	sb.content_margin_bottom = 36 + pad * 0.5
	return sb


static func on_stone(l: Label, size := 14) -> Label:
	## Cream text with a dark outline, readable on stone and on the battlefield.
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
