class_name Announcer
extends VBoxContainer
## Large words across the upper field for a moment: the name of the battle, "The battle begins".

var _title: Label
var _sub: Label
var _line: TextureRect
var _run: Tween


func _init() -> void:
	set_anchors_preset(Control.PRESET_TOP_WIDE)
	offset_top = 210
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)
	_title = HudArt.title(HudArt.on_stone(Label.new()), 74, HudArt.CREAM)
	_title.add_theme_constant_override("outline_size", 12)
	_line = HudTheme.rule(640, HudArt.GOLD)
	_line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_sub = HudArt.on_stone(Label.new(), 28)
	for c: Control in [_title, _line, _sub]:
		if c is Label:
			(c as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	modulate.a = 0.0


func say(title: String, sub := "", delay := 0.0, hold := 1.6) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_title.text = title
	_sub.text = sub
	_sub.visible = sub != ""
	if _run != null and _run.is_valid():
		_run.kill()
	modulate.a = 0.0
	_run = create_tween().set_ignore_time_scale(true)
	_run.tween_interval(delay + 0.001)
	if Motion.still():
		_run.tween_callback(func() -> void: modulate.a = 1.0)
		_run.tween_interval(hold + 0.6)
		_run.tween_callback(func() -> void: modulate.a = 0.0)
		return
	Motion.rise(_title, delay, Vector2(0, 24), 0.55)
	Motion.rise(_sub, delay + 0.25, Vector2(0, 12), 0.45)
	_line.offset_transform_enabled = true
	_line.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	_line.offset_transform_scale = Vector2(0.05, 1)
	_run.tween_property(self, "modulate:a", 1.0, 0.35)
	_run.parallel().tween_property(_line, "offset_transform_scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_run.tween_interval(hold)
	_run.tween_property(self, "modulate:a", 0.0, 0.6)


func hush() -> void:
	## Something more important takes the middle of the screen.
	if _run != null and _run.is_valid():
		_run.kill()
	Motion.fade(self, 0.0, 0.15)
