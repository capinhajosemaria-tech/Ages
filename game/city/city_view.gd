class_name CityView
extends Node3D
## What stands on the land: the buildings going up and at work, the people (CityPeople), and the
## ghosts of what the player is about to build. Reads CitySim, never changes it.

const GOOD := Color(0.35, 0.85, 0.35, 0.55)
const BAD := Color(0.9, 0.25, 0.2, 0.55)

var sim: CitySim
var _ground: CityGround
## Building id -> {"node", "body", "poles"}.
var _shown: Dictionary = {}
var people: CityPeople
var _ghost: Node3D
var _ghost_kind := ""
var _ghost_mat: StandardMaterial3D
var _way: MeshInstance3D
var _ring: MeshInstance3D
var _sites: CitySitesView


func setup(city: CitySim, ground: CityGround) -> void:
	sim = city
	_ground = ground
	people = CityPeople.new()
	people.setup(sim, ground)
	add_child(people)
	_sites = CitySitesView.new()
	_sites.setup(sim, ground)
	add_child(_sites)
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_way = MeshInstance3D.new()
	_ring = MeshInstance3D.new()
	for mi: MeshInstance3D in [_way, _ring]:
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func pos3(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x, _ground.height(p) + lift, p.y)


func refresh() -> void:
	var here := {}
	for b in sim.buildings:
		here[b.id] = true
		if not _shown.has(b.id):
			_shown[b.id] = _raise(b)
		var v: Dictionary = _shown[b.id]
		if v["angle"] != b.angle:
			v["angle"] = b.angle
			(v["node"] as Node3D).rotation.y = -b.angle
			(v["node"] as Node3D).position.y = CityGround.stand(sim.map, b)
		if v["poles"] != null:
			# Posts first, then walls and roof, from the ground up (nature/rising.gdshader).
			var model: MeshInstance3D = (v["body"] as Node3D).get_node("Model")
			model.set_instance_shader_parameter("risen", clampf(b.built / maxf(0.1, float(b.kind["build"])), 0.02, 1.0))
			if b.done():
				model.mesh = Painted.mesh(CityModels.model(b.kind["id"], b.id))
				Hearth.light_up(v["body"], CityModels.model(b.kind["id"], b.id))
				(v["poles"] as Node3D).queue_free()
				v["poles"] = null
		var blaze: Blaze = v.get("blaze")
		if b.fire > 0.0 and blaze == null:
			blaze = Blaze.new()
			blaze.spread(b.size(), (v["body"].get_node("Model") as MeshInstance3D).mesh.get_aabb().end.y)
			(v["node"] as Node3D).add_child(blaze)
			v["blaze"] = blaze
		if blaze != null:
			blaze.set_share(b.fire)
			if b.fire <= 0.0:
				blaze.die()
				v["blaze"] = null
	for id: int in _shown.keys():
		if not here.has(id):
			(_shown[id]["node"] as Node3D).queue_free()
			_shown.erase(id)
	people.refresh()
	_sites.refresh()


func _raise(b: CityBuilding) -> Dictionary:
	var node := Node3D.new()
	node.position = Vector3(b.at.x, CityGround.stand(sim.map, b), b.at.y)
	node.rotation.y = -b.angle
	add_child(node)
	var body := CityModels.build(b.kind["id"], b.id)
	node.add_child(body)
	var poles: Node3D = null
	if not b.done():
		poles = CityModels.scaffold(b.size())
		node.add_child(poles)
		var model: MeshInstance3D = body.get_node("Model")
		model.mesh = Painted.rising(CityModels.model(b.kind["id"], b.id))
		model.set_instance_shader_parameter("top", model.mesh.get_aabb().end.y)
	else:
		Hearth.light_up(body, CityModels.model(b.kind["id"], b.id))
	return {"node": node, "body": body, "poles": poles, "angle": b.angle}


# --- Ghosts -------------------------------------------------------------------

func ghost(kind: String, lot := {}) -> void:
	## The building in hand, green where it may stand and red where not. "" puts it away.
	if kind != _ghost_kind:
		_ghost_kind = kind
		if _ghost != null:
			_ghost.queue_free()
			_ghost = null
		if kind != "":
			_ghost = CityModels.build(kind)
			for c in _ghost.find_children("*", "MeshInstance3D", true, false):
				(c as MeshInstance3D).material_override = _ghost_mat
				(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_ghost)
	if _ghost != null:
		_ghost.visible = not lot.is_empty()
		if not lot.is_empty():
			_ghost.position = pos3(lot["at"], 0.1)
			_ghost.rotation.y = -float(lot["angle"])
			_ghost_mat.albedo_color = GOOD if lot["why"] == "" else BAD


func way(a: Variant, b: Variant = null, good := true) -> void:
	## The road being drawn from a to b; only a: a mark where it would start. null: none.
	if a == null:
		_way.mesh = null
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := float(sim.rules["road_width"])
	var col := GOOD if good else BAD
	if b != null and (a as Vector2).distance_to(b) > 0.2:
		CityGround.strip(st, sim.map, a, b, w, col, 0.2)
		CityGround.disc(st, sim.map, b, w * 0.6, col, 0.24)
	CityGround.disc(st, sim.map, a, w * 0.6, col, 0.24)
	_way.mesh = st.commit()


func path(points: PackedVector2Array, good := true) -> void:
	## A road drawn by hand, before it is laid.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := float(sim.rules["road_width"])
	var col := GOOD if good else BAD
	for i in points.size():
		if i > 0 and points[i].distance_to(points[i - 1]) > 0.2:
			CityGround.strip(st, sim.map, points[i - 1], points[i], w, col, 0.2)
		CityGround.disc(st, sim.map, points[i], w * 0.5, col, 0.24)
	_way.mesh = st.commit()


func ring(b: CityBuilding, reach := 0.0, at := Vector2.INF) -> void:
	## A gold outline round the picked building and, for one that works among trees, how far it reaches.
	if b == null and reach == 0.0:
		_ring.mesh = null
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if b != null:
		var c := b.corners(0.5)
		var level := CityGround.stand(sim.map, b)
		for i in 4:
			CityGround.strip(st, sim.map, c[i], c[(i + 1) % 4], 0.35, Color(1.0, 0.8, 0.3, 0.95), 0.12, level)
	if reach > 0.0:
		var o := b.at if b != null else at
		for i in 64:
			if i % 2 == 0:
				CityGround.strip(st, sim.map, o + Vector2.from_angle(i * TAU / 64.0) * reach, o + Vector2.from_angle((i + 1) * TAU / 64.0) * reach, 0.5, Color(1.0, 0.95, 0.75, 0.75), 0.4)
	_ring.mesh = st.commit()
