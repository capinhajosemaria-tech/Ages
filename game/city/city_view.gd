class_name CityView
extends Node3D
## What stands on the land: the buildings going up and at work, the warriors by the war camp, and the
## ghosts of what the player is about to build. Reads CitySim, never changes it.

const GOOD := Color(0.35, 0.85, 0.35, 0.55)
const BAD := Color(0.9, 0.25, 0.2, 0.55)

var sim: CitySim
var _ground: CityGround
## Building id -> {"node", "body", "poles"}.
var _shown: Dictionary = {}
var _men: Array[Node3D] = []
var _men_key := ""
var _ghost: Node3D
var _ghost_kind := ""
var _ghost_mat: StandardMaterial3D
var _way: MeshInstance3D
var _ring: MeshInstance3D
## The scout, drawn as a hunter; and a marker for each site found: site id -> Node3D.
var _scout_node: Node3D
var _site_nodes: Dictionary = {}


func setup(city: CitySim, ground: CityGround) -> void:
	sim = city
	_ground = ground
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
		if v["poles"] != null:
			# Posts first, then walls and roof, from the ground up (nature/rising.gdshader).
			var model: MeshInstance3D = (v["body"] as Node3D).get_node("Model")
			model.set_instance_shader_parameter("risen", clampf(b.built / maxf(0.1, float(b.kind["build"])), 0.02, 1.0))
			if b.done():
				model.mesh = Painted.mesh(CityModels.model(b.kind["id"], b.id))
				Hearth.light_up(v["body"], CityModels.model(b.kind["id"], b.id))
				(v["poles"] as Node3D).queue_free()
				v["poles"] = null
	for id: int in _shown.keys():
		if not here.has(id):
			(_shown[id]["node"] as Node3D).queue_free()
			_shown.erase(id)
	_refresh_men()
	_refresh_scout()
	_refresh_sites()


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
	return {"node": node, "body": body, "poles": poles}


func _refresh_men() -> void:
	## Each group of warriors stands by the war camp's yard (or the chief's hut without one).
	var camp := sim.buildings[0]
	for b in sim.buildings:
		if b.kind.has("trains") and b.done():
			camp = b
			break
	var key := "%d %s" % [camp.id, sim.groups]
	if key == _men_key:
		return
	_men_key = key
	for m in _men:
		m.queue_free()
	_men.clear()
	var units := {}
	for u: Dictionary in GameData.read_json("res://data/era1_tribal/units.json")["units"]:
		units[u["id"]] = u
	for i in sim.groups.size():
		for k in int(sim.groups[i]["size"]):
			var spot := camp.at + Vector2((i - 1) * 3.0 + (k % 2) * 1.0 - 0.5, -camp.size().y * 0.5 + 2.2 + int(k / 2.0) * 1.1).rotated(camp.angle)
			var man := Node3D.new()
			var fig := TroopModels.build(units[sim.groups[i]["unit"]], Color(0.25, 0.45, 0.8))
			(fig["weapon"] as Node3D).rotation.x = 1.35  # spears up: at ease
			man.add_child(fig["pivot"])
			man.position = pos3(spot, 0.1)
			man.position.y = CityGround.stand(sim.map, camp) + 0.03
			man.rotation.y = -camp.angle
			add_child(man)
			_men.append(man)


func _refresh_scout() -> void:
	## The scout walks where he is sent; his hunter faces the way he goes.
	if _scout_node == null:
		_scout_node = Node3D.new()
		for u: Dictionary in GameData.read_json("res://data/era1_tribal/units.json")["units"]:
			if u["id"] == "hunter":
				_scout_node.add_child(TroopModels.build(u, Color(0.85, 0.6, 0.2))["pivot"])
		add_child(_scout_node)
	_scout_node.position = pos3(sim.scout.at, 0.1)
	if sim.scout.moving:
		var d: Vector2 = sim.scout.to - sim.scout.at
		_scout_node.rotation.y = atan2(-d.x, -d.y)


func _refresh_sites() -> void:
	## A found site gets a marker: a heap of stones for ruins, a red flag for a bandit camp (grey once cleared).
	for s: Dictionary in sim.sites.list:
		if not s["found"]:
			continue
		if not _site_nodes.has(s["id"]):
			var n := Node3D.new()
			n.position = pos3(s["at"])
			if s["kind"] == "ruins":
				for k in 3:
					var stone := MeshInstance3D.new()
					var box := BoxMesh.new()
					box.size = Vector3(2.2 - k * 0.5, 1.0, 1.8 - k * 0.4)
					stone.mesh = box
					stone.material_override = _solid(Color(0.55, 0.52, 0.46))
					stone.position = Vector3((k % 2) * 0.8, 0.5 + k * 1.0, (k % 2) * -0.3)
					n.add_child(stone)
			else:
				var pole := MeshInstance3D.new()
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.22
				cyl.bottom_radius = 0.28
				cyl.height = 7.0
				pole.mesh = cyl
				pole.material_override = _solid(Color(0.36, 0.26, 0.16))
				pole.position.y = 3.5
				n.add_child(pole)
				var flag := MeshInstance3D.new()
				var cloth := BoxMesh.new()
				cloth.size = Vector3(3.0, 1.8, 0.1)
				flag.mesh = cloth
				flag.position = Vector3(1.6, 6.0, 0.0)
				n.add_child(flag)
				n.set_meta("flag", flag)
			add_child(n)
			_site_nodes[s["id"]] = n
		var node: Node3D = _site_nodes[s["id"]]
		if s["kind"] != "ruins" and s["done"] and not node.has_meta("grey"):
			node.set_meta("grey", true)
			(node.get_meta("flag") as MeshInstance3D).material_override = _solid(Color(0.55, 0.55, 0.55))
		elif s["kind"] != "ruins" and not node.has_meta("red"):
			node.set_meta("red", true)
			(node.get_meta("flag") as MeshInstance3D).material_override = _solid(Color(0.75, 0.16, 0.12))


static func _solid(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m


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
