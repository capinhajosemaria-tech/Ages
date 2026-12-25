class_name BattleOverlay
extends Node3D
## What the player sees drawn on the ground over the battle: where each group is going (arrows along
## its real way), rings on its goal, the reach of an ability being aimed, the deploy lines, the line or
## column being drawn, and a warning ring on a group just struck in the flank.

const ARROW_STEP := 2.3
## Order arrows (zé 0.1.28: bigger, more visible): long see-through chevrons that pulse gently.
const ARROW_MOVE := Color(0.12, 0.45, 1.0, 0.7)
const ARROW_ATTACK := Color(1.0, 0.12, 0.06, 0.74)
const ARROW_WIDTH := 0.95
const ARROW_LENGTH := 1.45
const WARN_TIME := 2.5
## The painted ring where a group is headed -> its width (m).
const RINGS := {"ring_move": 2.4, "ring_attack": 3.2, "ring_flank": 3.2}
## A mark whose corners differ more in height (m) than this lies across a wall.
const MAX_TILT := 1.6

## The battle scene (its selection, what is being aimed or drawn) and what draws its men.
var battle: BattleScene
var _marks: ArrayMesh
## The corners and colours of this frame's marks, handed over in one go.
var _corners := PackedVector3Array()
var _colours := PackedColorArray()
var _ball: MeshInstance3D
var _rings: Array[MeshInstance3D] = []
var _ring_looks: Dictionary = {}
## Group -> [time to look again, way round obstacles] for groups with no waypoints of their own.
var _routes: Dictionary = {}
## Group -> real time (s) until which its flank warning shows.
var _warn: Dictionary = {}


func setup(scene: BattleScene, scenery: BattleScenery) -> void:
	battle = scene
	var lines := MeshInstance3D.new()
	_marks = ArrayMesh.new()
	lines.mesh = _marks
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# On the ground, under the men; what stands in the way lets them through faintly.
	var through: StandardMaterial3D = m.duplicate()
	through.no_depth_test = true
	through.albedo_color = Color(1, 1, 1, 0.3)
	m.next_pass = through
	lines.material_override = m
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lines)
	_ball = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.35
	ball.height = 0.7
	_ball.mesh = ball
	_ball.material_override = scenery.mat_of("ring", Color(1.0, 0.9, 0.3), true)
	add_child(_ball)


func warn_flanked(g: BattleGroup) -> void:
	_warn[g] = _now() + WARN_TIME


func _sim() -> BattleSim:
	return battle.sim


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _pos3(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x, _sim().terrain.height(p) + lift, p.y)


func way_of(g: BattleGroup) -> Array[Vector2]:
	## The way a group will really walk, from where its men are to its goal; empty when it stands.
	var out: Array[Vector2] = []
	var target := g.target_group
	var hunting := target != null and target.on_field()
	match g.order:
		"move", "retreat", "flank":
			out.append_array(g.waypoints)
		"form":
			out.append(g.anchor)
		"advance":
			out.append(g.centroid() + g.advance_dir * 9.0)
		"attack", "encircle":
			if not hunting:
				return out
			out.append_array(g.waypoints)
			var goal := target.centroid()
			if out.is_empty():
				# Worked out a few times a second, not every frame.
				if not _routes.has(g) or _now() > float(_routes[g][0]):
					_routes[g] = [_now() + 0.4, _sim().terrain.route(g.centroid(), goal, 1.0)]
				out.append_array(_routes[g][1])
			if out[-1].distance_to(goal) > 1.0:
				out.append(goal)
	if not out.is_empty():
		out.push_front(g.centroid())
	return out


func refresh() -> void:
	_corners.clear()
	_colours.clear()
	var sim := _sim()
	var flow := fmod(_now() * 1.6, ARROW_STEP)
	var pulse := 0.8 + 0.2 * sin(_now() * 4.0)
	for g in sim.groups:
		if not g.on_field():
			continue
		var way := way_of(g)
		if way.size() < 2:
			continue
		var hostile: bool = g.order in ["attack", "encircle", "flank"]
		var col := ARROW_ATTACK if hostile else ARROW_MOVE
		col.a *= pulse
		if not (g.team == BattleSim.PLAYER or battle.control == "both"):
			col.a *= 0.45
		var short := 0.0
		if g.order == "encircle":
			short = maxf(g.ring_radius, 3.5) + 0.6
		elif g.order == "attack":
			short = 2.6
		_arrow_trail(way, col, flow, short)
		if g.order == "encircle" and g.target_group != null:
			_ring_arrows(way[0], g.target_group.centroid(), maxf(g.ring_radius, 3.5) + 0.6, col, flow)
	_draw_targets()
	_draw_warnings()
	if sim.phase == "deploy":
		var h := sim.terrain.half()
		var x := -h
		while x < h:
			_ground_strip(Vector2(x, sim.deploy_line), Vector2(minf(x + 2.0, h), sim.deploy_line), 0.18, Color(0.4, 0.65, 1.0, 0.8))
			var ez := sim.enemy_deploy_line()
			_ground_strip(Vector2(x, ez), Vector2(minf(x + 2.0, h), ez), 0.18, Color(1.0, 0.4, 0.3, 0.7))
			x += 3.5
	_ball.visible = battle.draw_from != null
	if battle.draw_from != null:
		_ball.position = _pos3(battle.draw_from, 0.4)
		if battle.mouse_ground != null:
			_ground_strip(battle.draw_from, battle.mouse_ground, 0.12, Color(1, 0.9, 0.3, 0.95))
			for p in _draw_preview():
				_ground_strip(p + Vector2(-0.3, -0.3), p + Vector2(0.3, 0.3), 0.1, Color(1, 0.9, 0.3, 0.9))
				_ground_strip(p + Vector2(-0.3, 0.3), p + Vector2(0.3, -0.3), 0.1, Color(1, 0.9, 0.3, 0.9))
	_marks.clear_surfaces()
	if not _corners.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _corners
		arrays[Mesh.ARRAY_COLOR] = _colours
		_marks.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_draw_rings()


func _draw_warnings() -> void:
	## A flank just opened: a red ring closes in on the group for a moment.
	for g: BattleGroup in _warn.keys():
		var left: float = float(_warn[g]) - _now()
		if left <= 0.0 or not g.on_field():
			_warn.erase(g)
			continue
		var beat := fmod((WARN_TIME - left) * 1.6, 1.0)
		var r := _group_radius(g) + 1.0 + 2.5 * (1.0 - beat)
		_ground_circle(g.centroid(), r, 0.35, Color(1.0, 0.16, 0.08, 0.85 * minf(1.0, left)))


func _ring_arrows(from: Vector2, centre: Vector2, r: float, col: Color, flow: float) -> void:
	## Encircle: two arms of arrows round the enemy, from our side to its back.
	var a0 := (from - centre).angle()
	for side: float in [-1.0, 1.0]:
		var arm: Array[Vector2] = []
		for i in 15:
			arm.append(centre + Vector2.from_angle(a0 + side * PI * 0.95 * i / 14.0) * r)
		_arrow_trail(arm, col, flow, 0.0)


func _draw_preview() -> Array[Vector2]:
	## Where the selected soldiers would stand if the second click were at the mouse.
	var out: Array[Vector2] = []
	if battle.draw_from == null or battle.mouse_ground == null:
		return out
	var a: Vector2 = battle.draw_from
	var b: Vector2 = battle.mouse_ground
	var n := battle.selected_soldiers.size()
	if n == 0 or a.distance_to(b) < 0.5:
		return out
	var dir := (b - a).normalized()
	if battle.draw_mode == "line":
		var face := Vector2(-dir.y, dir.x)
		if face.dot(battle.foe_centre() - (a + b) * 0.5) < 0.0:
			face = -face
		var files := clampi(int(round(a.distance_to(b) / 1.4)) + 1, 1, n)
		for i in n:
			var rank := i / files
			var f := i % files
			var along := a.distance_to(b) * (f / float(maxi(files - 1, 1))) if files > 1 else a.distance_to(b) * 0.5
			out.append(a + dir * along - face * rank * 1.4)
	else:
		var right := Vector2(-dir.y, dir.x)
		for i in n:
			out.append(b - dir * (i / 2) * 1.4 + right * ((i % 2) - 0.5) * 1.4)
	return out


func _draw_rings() -> void:
	## A ring where each group is headed: blue for a move (faint for those not chosen), red on the enemy a
	## chosen group attacks, the spiked red ring on a flank target. It lies on the ground, under the men, and
	## breathes slowly.
	var marks: Array = []
	var chosen := battle.selected_groups()
	for g in _sim().groups:
		if not g.on_field() or not (g.team == BattleSim.PLAYER or battle.control == "both"):
			continue
		var mine := g in chosen
		var hunting := g.target_group != null and g.target_group.on_field()
		if g.order == "attack" and hunting and mine:
			marks.append([g.target_group.centroid(), "ring_attack", 0.0])
		elif g.order in ["flank", "encircle"] and hunting and mine:
			marks.append([g.target_group.centroid(), "ring_flank", 0.0])
		elif g.order == "form":
			marks.append([g.anchor, "ring_move", 0.0 if mine else 0.45])
		elif g.order in ["move", "retreat"] and not g.waypoints.is_empty():
			marks.append([g.waypoints[-1], "ring_move", 0.0 if mine else 0.45])
	while _rings.size() < marks.size():
		var ring := MeshInstance3D.new()
		var flat := PlaneMesh.new()
		flat.size = Vector2.ONE
		ring.mesh = flat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		_rings.append(ring)
	var pulse := 1.0 + 0.06 * sin(Time.get_ticks_msec() / 1000.0 * 3.0)
	for i in _rings.size():
		_rings[i].visible = i < marks.size()
		if i < marks.size():
			var kind := String(marks[i][1])
			_rings[i].material_override = _ring_look(kind)
			_rings[i].transform = _lie(marks[i][0], float(RINGS[kind]) * pulse)
			_rings[i].transparency = float(marks[i][2])


func _ring_look(kind: String) -> StandardMaterial3D:
	## As the arrows: under the men, and what stands in the way lets it through faintly.
	if not _ring_looks.has(kind):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = HudArt.tex("hud2/" + kind)
		m.albedo_color = Color(1, 1, 1, 0.95)
		m.texture_repeat = false
		m.render_priority = 1
		var through: StandardMaterial3D = m.duplicate()
		through.no_depth_test = true
		through.albedo_color = Color(1, 1, 1, 0.3)
		m.next_pass = through
		_ring_looks[kind] = m
	return _ring_looks[kind]


func _lie(at: Vector2, wide: float) -> Transform3D:
	## A square of so many metres laid on the ground there, leaning as the ground leans.
	var land := _sim().terrain
	var r := wide * 0.5
	var east := (land.height(at + Vector2(r, 0)) - land.height(at - Vector2(r, 0))) / wide
	var south := (land.height(at + Vector2(0, r)) - land.height(at - Vector2(0, r))) / wide
	# Over the edge of a wall or a cliff it lies level.
	var x := Vector3(1, east if absf(east) < 0.9 else 0.0, 0)
	var z := Vector3(0, south if absf(south) < 0.9 else 0.0, 1)
	return Transform3D(Basis(x * wide, z.cross(x), z * wide), _pos3(at, 0.12))


func _draw_targets() -> void:
	## Aiming an ability (0.1.26, zé): the enemy groups it can reach are ringed in gold, the others
	## faintly; a dashed circle shows its reach round the group, and Volley shows where it lands
	## under the cursor.
	if battle.armed_key == "" or battle.selected_soldiers.is_empty():
		return
	var mine := battle.selected_groups()
	var reach := 0.0
	var volley := false
	for g in mine:
		var a := battle.ability_for_key(g, battle.armed_key) if battle.armed_key != "FLANK" else {}
		if a.is_empty() and battle.armed_key != "FLANK":
			continue
		var r := float(a.get("range", g.unit.get("range", 20))) if not a.is_empty() else 1000.0
		reach = maxf(reach, r)
		if String(a.get("id", "")) == "volley":
			volley = true
		if not a.is_empty():
			_ground_circle(g.centroid(), r, 0.16, Color(1.0, 0.85, 0.25, 0.55), true)
	var team := battle.selected_soldiers[0].team
	var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() / 1000.0 * 5.0)
	for e in _sim().groups:
		if e.team == team or not e.on_field():
			continue
		var c := e.centroid()
		var in_reach := false
		for g in mine:
			if g.centroid().distance_to(c) <= reach:
				in_reach = true
		var rad := maxf(2.5, _group_radius(e) + 1.0)
		if in_reach:
			_ground_circle(c, rad, 0.3, Color(1.0, 0.82, 0.15, 0.8 * pulse))
		else:
			_ground_circle(c, rad, 0.14, Color(0.6, 0.6, 0.6, 0.35))
	if volley and battle.mouse_ground != null:
		var target := battle.group_at(battle.mouse_ground)
		var at: Vector2 = target.centroid() if target != null and target.team != team else battle.mouse_ground
		# Where the volley lands: a thin, quiet circle (zé, 0.1.28: it shouted over the battle).
		_ground_circle(at, 4.0, 0.12, Color(1.0, 0.8, 0.5, 0.4))


func _group_radius(g: BattleGroup) -> float:
	var c := g.centroid()
	var r := 0.0
	for s in g.soldiers:
		if s.on_field():
			r = maxf(r, s.pos.distance_to(c))
	return r


func _ground_circle(c: Vector2, r: float, width: float, col: Color, dashed := false) -> void:
	var n := clampi(int(r * 2.0), 24, 96)
	for i in n:
		if dashed and i % 2 == 1:
			continue
		var a := Vector2.from_angle(TAU * i / n) * r + c
		var b := Vector2.from_angle(TAU * (i + 1) / n) * r + c
		_ground_strip(a, b, width, col)


func _arrow_trail(pts: Array[Vector2], col: Color, flow: float, stop_short: float) -> void:
	## Chevrons every ARROW_STEP metres along the path, sliding forward with time.
	var total := 0.0
	for i in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	var d := 1.2 + flow
	var seg := 0
	var seg_start := 0.0
	while d < total - stop_short and seg < pts.size() - 1:
		var seg_len := pts[seg].distance_to(pts[seg + 1])
		if d > seg_start + seg_len:
			seg_start += seg_len
			seg += 1
			continue
		var dir := (pts[seg + 1] - pts[seg]) / maxf(seg_len, 0.001)
		var p := pts[seg] + dir * (d - seg_start)
		# Fade in at the start and out at the end of the trail.
		var c := col
		c.a *= clampf((d - 1.2) / 2.0, 0.0, 1.0) * clampf((total - stop_short - d) / 2.0, 0.15, 1.0)
		_chevron(p, dir, c)
		d += ARROW_STEP


func _chevron(p: Vector2, dir: Vector2, col: Color) -> void:
	## A fat arrowhead with a notched back.
	var n := dir.orthogonal() * ARROW_WIDTH
	var tip := p + dir * ARROW_LENGTH * 0.5
	var notch := p - dir * ARROW_LENGTH * 0.08
	var back := p - dir * ARROW_LENGTH * 0.5
	var a := _pos3(tip, 0.3)
	var b := _pos3(notch, 0.3)
	var l := _pos3(back + n, 0.3)
	var r := _pos3(back - n, 0.3)
	# Over a wall or a step it lies flat, or a corner left below would draw it out into a spike.
	if maxf(maxf(a.y, b.y), maxf(l.y, r.y)) - minf(minf(a.y, b.y), minf(l.y, r.y)) > MAX_TILT:
		var level := _pos3(p, 0.3).y
		a.y = level
		b.y = level
		l.y = level
		r.y = level
	for v: Vector3 in [a, l, b, a, b, r]:
		_corners.append(v)
		_colours.append(col)


func _ground_strip(a: Vector2, b: Vector2, width: float, col: Color) -> void:
	## A thin flat band that follows the ground, in steps of about a metre.
	var dir := (b - a).normalized()
	if dir == Vector2.ZERO:
		return
	var n := Vector2(-dir.y, dir.x) * width * 0.5
	var steps := maxi(1, int(a.distance_to(b)))
	var left := _pos3(a - n, 0.25)
	var right := _pos3(a + n, 0.25)
	for i in steps:
		var q := a.lerp(b, float(i + 1) / steps)
		var next_left := _pos3(q - n, 0.25)
		var next_right := _pos3(q + n, 0.25)
		if absf(next_left.y - left.y) < MAX_TILT:
			for v: Vector3 in [left, right, next_right, left, next_right, next_left]:
				_corners.append(v)
				_colours.append(col)
		left = next_left
		right = next_right
