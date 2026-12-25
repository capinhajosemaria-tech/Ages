class_name AdvisorCard
extends PanelContainer
## The Shaman's word: a small card in the corner of the game with her portrait, what she says, and what
## to do, ticked off as it is done. It shows what a Guide has to say and hides when it is silent; the
## game goes on beside it. Whoever teaches places it and calls refresh() every frame.

## He has read it and wants it gone.
signal waved

const WIDTH := 484.0
const TEXT := 21
const SPEAKER := "The Shaman"

var _id := ""
var _say: RichTextLabel
var _tasks: VBoxContainer
var _boxes: Array[TickBox] = []
var _hint: Label
var _dots: LessonDots
var _pass: Button
var _going := false


func _init() -> void:
	visible = false
	theme = HudTheme.make()
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size.x = WIDTH
	var paper := HudArt.tooltip()
	# Clear of the painted line and its corners.
	paper.content_margin_left = 28
	paper.content_margin_right = 26
	paper.content_margin_top = 26
	paper.content_margin_bottom = 27
	add_theme_stylebox_override("panel", paper)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 8)
	all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(all)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	all.add_child(top)
	top.add_child(portrait(88))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 2)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(words)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(head)
	var name := HudArt.title(Label.new(), 19)
	name.text = SPEAKER
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name)
	_dots = LessonDots.new()
	_dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_dots)
	_say = rich(TEXT)
	# As wide as it will be: measured at no width, the first frames showed a card as tall as the window.
	_say.custom_minimum_size.x = WIDTH - 54.0 - 88.0 - 14.0
	words.add_child(_say)
	_tasks = VBoxContainer.new()
	_tasks.add_theme_constant_override("separation", 5)
	_tasks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	all.add_child(_tasks)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	all.add_child(foot)
	_hint = HudArt.ink(Label.new(), 18, HudArt.INK_SOFT)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(_hint)
	_pass = Button.new()
	_pass.text = "Skip"
	_pass.flat = true
	_pass.focus_mode = Control.FOCUS_NONE
	_pass.tooltip_text = "On to the next. The advisor can be turned off in Settings."
	_pass.size_flags_vertical = Control.SIZE_SHRINK_END
	_pass.add_theme_font_size_override("font_size", 17)
	_pass.add_theme_color_override("font_color", HudArt.INK_SOFT)
	for st: String in ["normal", "hover", "pressed"]:
		_pass.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_pass.pressed.connect(func() -> void: waved.emit())
	foot.add_child(_pass)


static func portrait(width: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load("res://assets/ui/story/shaman.png")
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(width, width * 400.0 / 330.0)
	r.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func rich(size: int) -> RichTextLabel:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_override("normal_font", HudArt.font(false))
	l.add_theme_font_override("bold_font", HudArt.font())
	l.add_theme_font_size_override("normal_font_size", size)
	l.add_theme_font_size_override("bold_font_size", size)
	l.add_theme_color_override("default_color", HudArt.INK)
	return l


static func lit(text: String, col := HudArt.INK_RED) -> String:
	## **words** between stars, in bold and red ink.
	var parts := text.split("**")
	var out := ""
	for i in parts.size():
		out += parts[i] if i % 2 == 0 else "[b][color=#%s]%s[/color][/b]" % [col.to_html(false), parts[i]]
	return out


func refresh(guide: Guide, quiet := false) -> void:
	## quiet: something else needs the corner; she waits.
	var s := {} if quiet else guide.now()
	var id := String(s.get("id", ""))
	if id != _id:
		_id = id
		if id == "":
			_going = true
			Motion.leave(self, func() -> void:
				if _going:
					visible = false)
		else:
			_write(s)
			_going = false
			visible = true
			Motion.rise(self, 0.0, Vector2(60, 0), 0.35)
	if id == "":
		return
	var done := guide.ticked()
	for i in _boxes.size():
		_boxes[i].tick(i < done.size() and done[i])
	var hint := guide.hint()
	if hint != _hint.text:
		_hint.text = hint
		Motion.rise(_hint, 0.0, Vector2.ZERO, 0.4)
	_dots.show_at(guide.lessons())
	_pass.visible = not guide.praising()
	reset_size()


func shows() -> String:
	## Id of the step or tip on the card, "" for none.
	return _id


func _write(s: Dictionary) -> void:
	_say.text = lit(String(s["say"]))
	_hint.text = ""
	for c in _tasks.get_children():
		_tasks.remove_child(c)
		c.queue_free()
	_boxes.clear()
	var tasks: Array = s.get("tasks", [])
	_tasks.visible = not tasks.is_empty()
	# There is something to skip only where something is asked.
	_pass.text = "Close" if tasks.is_empty() else "Skip"
	for t: Dictionary in tasks:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 9)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var box := TickBox.new()
		box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(box)
		_boxes.append(box)
		var l := rich(TEXT)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.text = lit(String(t["text"]))
		l.custom_minimum_size.x = 200.0
		row.add_child(l)
		row.add_child(KeyCap.row(t.get("keys", [])))
		_tasks.add_child(row)


class TickBox extends Control:
	## A small square, and the tick that is drawn into it.
	var ticked := false
	var _drawn := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(24, 24)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)

	func tick(on: bool) -> void:
		if on == ticked:
			return
		ticked = on
		_drawn = 1.0 if Motion.still() or not on else 0.0
		set_process(on)
		if on:
			Motion.beat(self, 1.3)
		queue_redraw()

	func _process(delta: float) -> void:
		_drawn = minf(1.0, _drawn + delta * 4.0)
		if _drawn >= 1.0:
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(2, 2, 20, 20)
		draw_rect(r, Color(1, 0.98, 0.9, 0.55))
		draw_rect(r, HudArt.INK_SOFT, false, 2.0)
		if not ticked:
			return
		var a := Vector2(6, 12)
		var b := Vector2(10.5, 17)
		var c := Vector2(20, 3)
		var green := Color(0.16, 0.42, 0.12)
		draw_line(a, a.lerp(b, minf(1.0, _drawn * 3.0)), green, 4.0, true)
		if _drawn > 0.33:
			draw_line(b, b.lerp(c, (_drawn - 0.33) / 0.67), green, 4.0, true)


class LessonDots extends Control:
	## How far along the lessons are: one small mark each.
	var _at := Vector2i(-1, 0)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_at(at: Vector2i) -> void:
		if at == _at:
			return
		_at = at
		custom_minimum_size = Vector2(at.y * 10, 10)
		queue_redraw()

	func _draw() -> void:
		for i in _at.y:
			var c := Vector2(5 + i * 10, 5)
			if i < _at.x:
				draw_circle(c, 3.4, HudArt.INK_RED, true, -1.0, true)
			elif i == _at.x:
				draw_circle(c, 4.2, Color(0.85, 0.5, 0.12), true, -1.0, true)
			else:
				draw_circle(c, 3.0, Color(HudArt.INK_SOFT, 0.55), false, 1.3, true)
