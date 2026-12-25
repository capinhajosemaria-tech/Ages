class_name SunDial
extends Control
## The hour in the village: the sun or the moon goes over a small painted sky, from left to right.

const SIZE := Vector2(132, 66)

var hour := 8.0:
	set(h):
		if absf(h - hour) > 0.02:
			hour = h
			tooltip_text = "%s, about %d o'clock" % [part_of_day(h), roundi(h) % 24]
			queue_redraw()


static func part_of_day(h: float) -> String:
	if h < 5.0 or h >= 21.0:
		return "Night"
	if h < 7.0:
		return "Dawn"
	if h < 12.0:
		return "Morning"
	if h < 18.0:
		return "Afternoon"
	return "Evening"


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS


func _draw() -> void:
	var c := Vector2(SIZE.x * 0.5, SIZE.y - 4.0)
	var r := SIZE.y - 8.0
	var l := DayCycle.look(hour)
	var arch := func(radius: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in 33:
			pts.append(c - Vector2.from_angle(PI * i / 32.0) * radius)
		return pts
	draw_colored_polygon(arch.call(r + 4.0), Color(0.24, 0.13, 0.08))
	draw_colored_polygon(arch.call(r + 2.0), Color(0.80, 0.62, 0.36))
	var top: Color = l[5]
	var low: Color = l[6]
	for i in 6:
		draw_colored_polygon(arch.call(r * (1.0 - i * 0.13)), top.lerp(low, i / 5.0))
	if float(l[11]) > 0.1:
		for i in 9:
			var at := c - Vector2.from_angle(PI * fposmod(i * 0.377 + 0.08, 1.0)) * r * (0.55 + 0.4 * fposmod(i * 0.618, 1.0))
			draw_circle(at, 1.1, Color(1, 1, 1, 0.8 * float(l[11])))
	var day := DayCycle.is_day(hour)
	var way := (hour - DayCycle.DAWN) / (DayCycle.DUSK - DayCycle.DAWN) if day else fposmod(hour - DayCycle.DUSK, 24.0) / (24.0 - DayCycle.DUSK + DayCycle.DAWN)
	var spot := c - Vector2.from_angle(PI * clampf(way, 0.06, 0.94)) * r * 0.7
	if day:
		draw_circle(spot, 13.0, Color(1.0, 0.85, 0.45, 0.35))
		draw_circle(spot, 8.5, Color(1.0, 0.86, 0.42))
	else:
		draw_circle(spot, 8.0, Color(0.93, 0.93, 0.84))
		draw_circle(spot + Vector2(3.6, -1.6), 6.8, top.lerp(low, 0.25))
	draw_rect(Rect2(c.x - r - 5.0, c.y - 1.0, r * 2.0 + 10.0, 5.0), Color(0.24, 0.13, 0.08))
