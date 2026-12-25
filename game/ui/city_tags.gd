class_name CityTags
extends Control
## The small tags over the houses and the camps: what is going up, in training or in trouble.

## Building or site id -> its plate.
var shown: Dictionary = {}
var _bars: Array[Rect2] = []


func _init() -> void:
	name = "Marks"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func refresh(sim: CitySim, camera: Camera3D, view: CityView, bars: Array[Rect2]) -> void:
	## A small tag over each building that is going up, training or in trouble, saying what.
	_bars = bars
	var used := {}
	for b in sim.buildings:
		var text := ""
		var kind := "blue"
		if not b.done():
			text = "Building %d%%" % int(b.built / float(b.kind["build"]) * 100.0) if b.workers > 0 else sim.problem(b) + sim.hint(b)
			kind = "blue" if sim.problem(b) == "" else "red"
		elif sim.problem(b) != "":
			text = sim.problem(b)
			kind = "red"
		elif b.training > 0.0:
			text = "Training  %d s" % int(ceil(b.training))
		elif sim.hint(b) != "":
			text = sim.hint(b)
		if text != "":
			_tag(str(b.id), text, kind, view.pos3(b.at, 6.5), camera, used)
	# The bandit camps the scout has found, which a click attacks.
	for site: Dictionary in sim.sites.list:
		if site["kind"] == "camp" and site["found"] and not site["done"]:
			_tag(String(site["id"]), String(site["name"]), "red", view.pos3(site["at"], 9.0), camera, used)
	for id: Variant in shown.keys():
		if not used.has(id):
			shown[id].queue_free()
			shown.erase(id)


func _tag(id: String, text: String, kind: String, at: Vector3, camera: Camera3D, used: Dictionary) -> void:
	if camera.is_position_behind(at):
		return
	# Not half hidden behind one of the bars.
	var spot := camera.unproject_position(at)
	var room := Rect2(spot - Vector2(50, 26), Vector2(100, 26))
	if _bars.any(func(r: Rect2) -> bool: return r.intersects(room)):
		return
	used[id] = true
	if not shown.has(id):
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(HudArt.ink(Label.new(), 17))
		add_child(p)
		shown[id] = p
	var plate: PanelContainer = shown[id]
	if plate.get_meta("kind", "") != kind:
		plate.set_meta("kind", kind)
		plate.add_theme_stylebox_override("panel", HudArt.plate(kind))
		(plate.get_child(0) as Label).add_theme_color_override("font_color", HudArt.INK_RED if kind == "red" else HudArt.INK)
	(plate.get_child(0) as Label).text = text
	plate.reset_size()
	plate.position = (spot - Vector2(plate.size.x * 0.5, plate.size.y)).round()
