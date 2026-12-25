class_name Minimap
extends Control
## The round map in the stone ring (bottom right): the ground drawn once per battle (grass shaded
## by height, river, bridges, woods, rocks and walls), every soldier as a dot, and the camera's view.
## North is up. Click or drag on it to move the camera there.

signal clicked(world: Vector2)

const RES := 128
const TEAM := [Color(0.3, 0.55, 1.0), Color(1.0, 0.3, 0.22)]

var diameter := 270.0
var _sim: BattleSim
var _map: ImageTexture
var _cam_pos := Vector2.ZERO
var _cam_yaw := 0.0
var _drag := false


func _init() -> void:
	custom_minimum_size = Vector2(diameter, diameter)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func set_sim(sim: BattleSim) -> void:
	_sim = sim
	var t := sim.terrain
	var half := t.half()
	var img := Image.create(RES, RES, false, Image.FORMAT_RGBA8)
	var lo := INF
	var hi := -INF
	var hs := PackedFloat32Array()
	hs.resize(RES * RES)
	for j in RES:
		for i in RES:
			var p := _cell(i, j, half)
			var h := t.ground_height(p)
			hs[j * RES + i] = h
			lo = minf(lo, h)
			hi = maxf(hi, h)
	for j in RES:
		for i in RES:
			var p := _cell(i, j, half)
			var k := (hs[j * RES + i] - lo) / maxf(0.5, hi - lo)
			# Light from the north-west, so slopes read as on the battlefield.
			var e := hs[j * RES + mini(i + 1, RES - 1)] - hs[j * RES + maxi(i - 1, 0)]
			var n := hs[mini(j + 1, RES - 1) * RES + i] - hs[maxi(j - 1, 0) * RES + i]
			var shade := clampf(1.0 - (e + n) * 0.35, 0.7, 1.25)
			var col := Color(0.42, 0.55, 0.28).lerp(Color(0.72, 0.68, 0.45), k) * shade
			if t.is_cliff(p):
				col = Color(0.48, 0.42, 0.36) * shade
			if t.in_forest(p):
				col = col.lerp(Color(0.17, 0.3, 0.14), 0.75)
			if t.has_river and t.in_river(p):
				col = Color(0.28, 0.5, 0.68) if not t.is_ford(p) else Color(0.42, 0.62, 0.72)
			if t.is_bridge(p):
				col = Color(0.55, 0.38, 0.22)
			if t.is_blocked(p):
				col = Color(0.35, 0.28, 0.22)
			if t.zone(p) != BattleWalls.GROUND:
				col = Color(0.66, 0.63, 0.57) if t.on_walk(p) else Color(0.55, 0.51, 0.45)
			if not t.gates.is_empty() and t.gate_at(p, 1.2) >= 0:
				col = Color(0.45, 0.27, 0.13)
			col.a = 1.0
			img.set_pixel(i, j, col)
	_map = ImageTexture.create_from_image(img)
	queue_redraw()


func set_view(cam_pos: Vector2, yaw: float) -> void:
	_cam_pos = cam_pos
	_cam_yaw = yaw
	queue_redraw()


func _cell(i: int, j: int, half: float) -> Vector2:
	return Vector2((float(i) + 0.5) / RES * 2.0 - 1.0, (float(j) + 0.5) / RES * 2.0 - 1.0) * half


func _side() -> float:
	## The map is a square a little wider than the ring's hole: its corners are cut.
	return diameter * 0.74


func _to_screen(w: Vector2) -> Vector2:
	var half := _sim.terrain.half()
	return size * 0.5 + w / half * _side() * 0.5


func _to_world(s: Vector2) -> Vector2:
	var half := _sim.terrain.half()
	return (s - size * 0.5) / (_side() * 0.5) * half


func _inside(s: Vector2) -> bool:
	return s.distance_to(size * 0.5) < diameter * 0.36


func _draw() -> void:
	var c := size * 0.5
	var hole := diameter * 0.365
	draw_circle(c, hole + 2.0, Color(0.12, 0.09, 0.06))
	if _sim != null and _map != null:
		# The map, cut to the circle: a fan of triangles with UVs into the ground image.
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		var side := _side()
		for i in 64:
			var a := TAU * i / 64.0
			var p := c + Vector2(cos(a), sin(a)) * hole
			pts.append(p)
			uvs.append((p - c) / side + Vector2(0.5, 0.5))
		draw_colored_polygon(pts, Color.WHITE, uvs, _map)
		for g: BattleGroup in _sim.groups:
			if not g.on_field():
				continue
			var col: Color = TEAM[g.team]
			for s: BattleSoldier in g.soldiers:
				if s.alive and s.on_field():
					var q := _to_screen(s.pos)
					if _inside(q):
						draw_rect(Rect2(q - Vector2(1.5, 1.5), Vector2(3, 3)), col)
		# The camera: where it looks and which way.
		var cp := _to_screen(_cam_pos)
		if _inside(cp):
			var fwd := Vector2(-sin(_cam_yaw), -cos(_cam_yaw))
			var right := Vector2(-fwd.y, fwd.x)
			var tri := PackedVector2Array([cp + fwd * 16.0 + right * 11.0, cp, cp + fwd * 16.0 - right * 11.0])
			draw_polyline(tri, Color(1, 0.95, 0.8, 0.9), 2.0, true)
			draw_circle(cp, 3.0, Color(1, 0.95, 0.8))
	draw_texture_rect(HudArt.tex("hud/ring"), Rect2(Vector2.ZERO, Vector2(diameter, diameter)), false)
	# North mark.
	var font := HudArt.font()
	draw_string_outline(font, Vector2(c.x - 5, 22), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, HudArt.OUTLINE)
	draw_string(font, Vector2(c.x - 5, 22), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, HudArt.CREAM)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		_drag = mb.pressed and _inside(mb.position)
		if _drag and _sim != null:
			clicked.emit(_to_world(mb.position))
		accept_event()
		return
	var mm := event as InputEventMouseMotion
	if mm != null and _drag and _sim != null and _inside(mm.position):
		clicked.emit(_to_world(mm.position))
		accept_event()


func _has_point(point: Vector2) -> bool:
	return _inside(point) or point.distance_to(size * 0.5) < diameter * 0.5
