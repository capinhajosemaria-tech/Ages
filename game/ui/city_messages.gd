class_name CityMessages
extends VBoxContainer
## What has just happened in the village, down the left side: each on a dark strip with a coloured edge.
## One that happened somewhere takes the camera there when clicked. The same news again is not repeated:
## the strip already there comes to life once more.

## The player wants to see the place.
signal place_pressed(at: Vector2)

const LASTS := 7.0
const MOST := 5
const GOOD := Color(0.55, 0.75, 0.35)
const BAD := Color(0.95, 0.38, 0.2)


func _init() -> void:
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func say(text: String, bad := false, at := Vector2.INF) -> void:
	for old: Control in get_children():
		if old.get_meta("text") == text and not old.is_queued_for_deletion():
			old.set_meta("since", Time.get_ticks_msec())
			old.modulate.a = 1.0
			if at != Vector2.INF:
				old.set_meta("at", at)
			Motion.beat(old, 1.04)
			return
	var strip := PanelContainer.new()
	var look := HudTheme.dark(Color(0.09, 0.05, 0.035, 0.82), BAD if bad else GOOD, 16.0, 7.0)
	look.set_border_width_all(0)
	look.border_width_left = 5
	strip.add_theme_stylebox_override("panel", look)
	strip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	strip.set_meta("text", text)
	strip.set_meta("since", Time.get_ticks_msec())
	strip.set_meta("at", at)
	var l := HudArt.ink(Label.new(), 20, HudArt.CREAM)
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(l)
	if at == Vector2.INF:
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		strip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		strip.tooltip_text = "Click to go there"
		strip.gui_input.connect(func(e: InputEvent) -> void:
			var mb := e as InputEventMouseButton
			if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				place_pressed.emit(strip.get_meta("at"))
				strip.accept_event())
	add_child(strip)
	Motion.rise(strip, 0.0, Vector2(-60, 0), 0.25)
	while get_child_count() > MOST:
		var first := get_child(0)
		remove_child(first)
		first.queue_free()


func refresh() -> void:
	## Old news fades away.
	for m: Control in get_children():
		var age := (Time.get_ticks_msec() - int(m.get_meta("since"))) / 1000.0
		if age > LASTS:
			m.queue_free()
		elif age > LASTS - 1.0:
			m.modulate.a = LASTS - age
