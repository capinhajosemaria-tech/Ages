class_name Flow
extends CanvasLayer
## Moving between the game's screens (autoload Screens). Layers of earth close over one screen, the next
## is made ready behind them, and they part again: the player never sees a cut or a half-built scene.
## Scenes that change without asking are covered too, by a quick fade in.
## It also wires every new button, so all of them answer the mouse the same way (Motion).

const NODE := "/root/Screens"
const CLOSE := 0.55
const OPEN := 0.6

var _wipe: ColorRect
var _plain: ColorRect
var _name: Label
var _icon: TextureRect
var _busy := false
var _next := ""


static func go(from: Node, path: String, title := "") -> void:
	## Changes the scene, with the transition when there is one to be had.
	var flow := from.get_node_or_null(NODE) as Flow
	if flow == null or Motion.still():
		from.get_tree().change_scene_to_file(path)
	else:
		flow._travel(path, title)


static func escape(node: Node, event: InputEvent) -> bool:
	## True for an Esc the screen should answer at once. The engine spends the first Esc on putting away the
	## tooltip under the mouse, so a sheet seemed deaf to it; a field being typed in still gets its own.
	if not event.is_action_pressed("ui_cancel") or node.get_viewport().gui_get_focus_owner() is LineEdit:
		return false
	node.get_viewport().set_input_as_handled()
	return true


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_plain = _cover(Color(0.06, 0.035, 0.03))
	_wipe = _cover(Color.WHITE)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://ui/strata_wipe.gdshader")
	_wipe.material = mat
	var middle := VBoxContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", 14)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	_icon = TextureRect.new()
	_icon.texture = load("res://assets/ui/strata_icon.png")
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.custom_minimum_size = Vector2(150, 150)
	_icon.modulate.a = 0.0
	# Unseen it still lies over the middle of every screen: it must not take the clicks of what is there.
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(_icon)
	_name = HudArt.title(Label.new(), 40, HudArt.CREAM)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.modulate.a = 0.0
	middle.add_child(_name)
	get_tree().node_added.connect(_on_node)
	get_tree().scene_changed.connect(_on_scene)
	# The game's very first screen comes up out of the dark.
	_fade_in(0.9)


func _cover(col: Color) -> ColorRect:
	var c := ColorRect.new()
	c.color = col
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.visible = false
	add_child(c)
	return c


func _on_node(n: Node) -> void:
	if n is BaseButton:
		Motion.lively(n as BaseButton)


func _on_scene() -> void:
	if not _busy:
		_fade_in(0.5)


func _fade_in(time: float) -> void:
	if Motion.still():
		return
	_plain.visible = true
	_plain.modulate.a = 1.0
	_plain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Two frames first: the new scene's slow first frames stay out of sight.
	await get_tree().process_frame
	await get_tree().process_frame
	var t := create_tween()
	t.tween_property(_plain, "modulate:a", 0.0, time).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void: _plain.visible = false)


func _travel(path: String, title: String) -> void:
	# Asked while the last screen is still opening: after it, never forgotten (the village would wait for
	# a battle that does not come).
	if _next != "":
		return
	_next = path
	while _busy:
		await get_tree().process_frame
	_next = ""
	_busy = true
	var mat := _wipe.material as ShaderMaterial
	var view := get_viewport().get_visible_rect().size
	mat.set_shader_parameter("aspect", view.x / maxf(1.0, view.y))
	mat.set_shader_parameter("t", 0.0)
	_wipe.visible = true
	_name.text = title
	ResourceLoader.load_threaded_request(path)
	var shut := create_tween()
	shut.tween_method(func(v: float) -> void: mat.set_shader_parameter("t", v), 0.0, 1.0, CLOSE)
	await shut.finished
	mat.set_shader_parameter("t", 1.0)
	var show := create_tween().set_parallel()
	show.tween_property(_icon, "modulate:a", 1.0, 0.15)
	show.tween_property(_name, "modulate:a", 1.0, 0.15)
	await show.finished
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var scene := ResourceLoader.load_threaded_get(path) as PackedScene
	if scene == null or get_tree().change_scene_to_packed(scene) != OK:
		push_error("Could not open %s" % path)
	else:
		await get_tree().scene_changed
	for i in 3:
		await get_tree().process_frame
	var part := create_tween().set_parallel()
	part.tween_property(_icon, "modulate:a", 0.0, 0.15)
	part.tween_property(_name, "modulate:a", 0.0, 0.15)
	part.tween_method(func(v: float) -> void: mat.set_shader_parameter("t", v), 1.001, 2.0, OPEN)
	await part.finished
	_wipe.visible = false
	_busy = false
