class_name TroopModels
extends RefCounted
## Simple low-poly troop models built in code, one look per unit type, so troops can be told apart
## by sight alone. Every material gets a thin black outline (inverted hull) like the art style.
## Placeholders until the Blender models: y up, the soldier faces -z.

const SKIN := Color(0.8, 0.62, 0.48)
const WOOD := Color(0.45, 0.32, 0.2)
const HIDE := Color(0.52, 0.38, 0.24)
const FUR := Color(0.3, 0.22, 0.15)
const BRONZE := Color(0.78, 0.56, 0.26)
const STONE := Color(0.35, 0.34, 0.33)
const LINEN := Color(0.86, 0.82, 0.7)
const LEAF := Color(0.3, 0.38, 0.2)
const IRON := Color(0.55, 0.56, 0.58)
const HORSE := Color(0.42, 0.28, 0.17)

static var _mats: Dictionary = {}
static var _outline: StandardMaterial3D


static func mat(color: Color, outline := true) -> StandardMaterial3D:
	var key := "%s%s" % [color, outline]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if outline:
		if _outline == null:
			_outline = StandardMaterial3D.new()
			_outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_outline.albedo_color = Color(0.05, 0.04, 0.03)
			_outline.cull_mode = BaseMaterial3D.CULL_FRONT
			_outline.grow = true
			_outline.grow_amount = 0.022
		m.next_pass = _outline
	_mats[key] = m
	return m


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _cyl(top: float, bottom: float, h: float, seg := 7) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _ball(r: float, h := -1.0, seg := 7) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h if h > 0.0 else r * 2.0
	s.radial_segments = seg
	s.rings = 4
	return s


static func _part(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3, rot := Vector3.ZERO, list: Array = []) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	list.append(mi)
	return mi


static func build(unit: Dictionary, team_col: Color) -> Dictionary:
	## Returns {"pivot", "body", "body_mat", "parts", "weapon", "shield", "shield_rest", "shield_wall"}.
	var id := String(unit.get("id", ""))
	var pivot := Node3D.new()
	var parts: Array = []
	var lift := 0.0
	# Test figures (0.1.26, zé): the whole man in his army's colour, a different shade per troop, and
	# each troop's own weapon. Final art and animations come once the combat is settled.
	var shade := shade_of(id, team_col)
	var tunic := shade
	var dark := shade.darkened(0.3)
	var light := shade.lightened(0.35)
	if String(unit.get("role", "")) == "cavalry":
		lift = 0.55
		_chariot(pivot, parts, team_col)
	# Legs, body, head.
	for side in [-1.0, 1.0]:
		_part(pivot, _box(Vector3(0.13, 0.5, 0.15)), dark, Vector3(0.11 * side, 0.25 + lift, 0), Vector3.ZERO, parts)
		# Arms: from the shoulder, reaching forward to the weapon and the shield.
		_part(pivot, _cyl(0.055, 0.05, 0.5, 6), shade.darkened(0.12), Vector3(0.25 * side, 1.0 + lift, -0.14),
			Vector3(-0.75, 0, -0.18 * side), parts)
	var body := _part(pivot, _cyl(0.2, 0.27, 0.72), tunic, Vector3(0, 0.82 + lift, 0), Vector3.ZERO, parts)
	_part(pivot, _cyl(0.235, 0.235, 0.09), dark, Vector3(0, 0.67 + lift, 0), Vector3.ZERO, parts)  # belt
	var head := _part(pivot, _ball(0.16), light, Vector3(0, 1.36 + lift, 0), Vector3.ZERO, parts)
	var arm_y := 1.0 + lift
	var weapon := Node3D.new()
	pivot.add_child(weapon)
	var shield: Node3D = null
	var shield_rest := Vector3(-0.32, 0.82 + lift, -0.18)
	var shield_wall := Vector3(-0.05, 0.86 + lift, -0.38)
	match id:
		"spear_warrior":
			_part(pivot, _ball(0.18, 0.2), dark, Vector3(0, 1.45 + lift, 0), Vector3.ZERO, parts)  # cap
			_spear(weapon, parts, STONE, 2.3)
			shield = _round_shield(pivot, parts, 0.36, shade, WOOD)
		"bronze_spearman":
			_part(pivot, _ball(0.18, 0.24), BRONZE, Vector3(0, 1.43 + lift, 0), Vector3.ZERO, parts)  # helmet
			_part(pivot, _box(Vector3(0.05, 0.16, 0.34)), dark, Vector3(0, 1.6 + lift, 0), Vector3.ZERO, parts)  # crest
			_spear(weapon, parts, BRONZE, 2.4)
			shield = _round_shield(pivot, parts, 0.42, shade, BRONZE)
		"slinger":
			_part(pivot, _cyl(0.165, 0.165, 0.06), dark, Vector3(0, 1.42 + lift, 0), Vector3.ZERO, parts)  # headband
			_part(weapon, _box(Vector3(0.025, 0.6, 0.025)), HIDE, Vector3(0, -0.25, 0), Vector3.ZERO, parts)  # sling cord
			_part(weapon, _ball(0.07), HIDE, Vector3(0, -0.56, 0), Vector3.ZERO, parts)  # pouch
			_part(pivot, _box(Vector3(0.18, 0.16, 0.1)), HIDE, Vector3(-0.24, 0.62 + lift, 0.05), Vector3.ZERO, parts)  # stone bag
		"hunter":
			_part(pivot, _cyl(0.0, 0.19, 0.34), dark, Vector3(0, 1.62 + lift, 0.03), Vector3.ZERO, parts)  # pointed hood
			_part(pivot, _ball(0.17), dark, Vector3(0, 1.38 + lift, 0.05), Vector3.ZERO, parts)  # hood back
			_part(pivot, _box(Vector3(0.56, 0.95, 0.1)), dark, Vector3(0, 0.82 + lift, 0.26), Vector3(0.08, 0, 0), parts)  # cloak
			_bow(weapon, parts, 0.55)
			_part(pivot, _cyl(0.07, 0.07, 0.5), HIDE, Vector3(0.12, 1.05 + lift, 0.24), Vector3(0.35, 0, 0), parts)  # quiver
		"archer":
			_part(pivot, _cyl(0.15, 0.18, 0.1), dark, Vector3(0, 1.48 + lift, 0), Vector3.ZERO, parts)  # cap
			_bow(weapon, parts, 0.8)
			_part(pivot, _cyl(0.07, 0.07, 0.55), WOOD, Vector3(0.12, 1.05 + lift, 0.24), Vector3(0.35, 0, 0), parts)
		"axeman":
			_part(pivot, _ball(0.21, 0.3), dark, Vector3(0, 1.47 + lift, 0.02), Vector3.ZERO, parts)  # bearskin
			_part(weapon, _box(Vector3(0.06, 0.06, 1.15)), WOOD, Vector3(0, 0, 0), Vector3.ZERO, parts)
			_part(weapon, _box(Vector3(0.06, 0.42, 0.26)), BRONZE, Vector3(0, 0.12, -0.5), Vector3.ZERO, parts)
		"chariot":
			_part(pivot, _ball(0.18, 0.24), BRONZE, Vector3(0, 1.43 + lift, 0), Vector3.ZERO, parts)
			_spear(weapon, parts, BRONZE, 1.8)
		_:
			_spear(weapon, parts, STONE, 2.0)
	weapon.position = Vector3(0.3, arm_y - 0.05, -0.4 if not (id in ["slinger", "hunter", "archer"]) else -0.12)
	if id in ["hunter", "archer"]:
		weapon.position = Vector3(0.28, arm_y, -0.25)
	if shield != null:
		shield.position = shield_rest
	return {"pivot": pivot, "body": body, "body_mat": body.material_override, "parts": parts, "weapon": weapon,
		"head": head, "shield": shield, "shield_rest": shield_rest, "shield_wall": shield_wall}


static func shade_of(unit_id: String, team_col: Color) -> Color:
	## One shade of the army's colour per troop, so troops tell apart at a glance (0.1.26 test figures).
	match unit_id:
		"spear_warrior":
			return team_col.darkened(0.2)
		"bronze_spearman":
			return team_col.darkened(0.05)
		"axeman":
			return team_col.darkened(0.45)
		"slinger":
			return team_col.lightened(0.35)
		"hunter":
			return team_col.lerp(Color(0.25, 0.5, 0.2), 0.3)
		"archer":
			return team_col.lightened(0.2).lerp(Color(0.95, 0.85, 0.4), 0.2)
	return team_col


static func _spear(weapon: Node3D, parts: Array, tip: Color, length: float) -> void:
	_part(weapon, _box(Vector3(0.045, 0.045, length)), WOOD, Vector3.ZERO, Vector3.ZERO, parts)
	_part(weapon, _cyl(0.0, 0.06, 0.22, 4), tip, Vector3(0, 0, -length * 0.5 - 0.1), Vector3(-PI * 0.5, 0, 0), parts)


static func _bow(weapon: Node3D, parts: Array, size: float) -> void:
	var t := TorusMesh.new()
	t.inner_radius = size * 0.5 - 0.03
	t.outer_radius = size * 0.5
	t.rings = 10
	t.ring_segments = 4
	var bow := _part(weapon, t, WOOD.darkened(0.2), Vector3(0, 0, 0), Vector3(0, 0, PI * 0.5), parts)
	bow.scale = Vector3(1.0, 1.0, 0.45)


static func _round_shield(pivot: Node3D, parts: Array, r: float, face: Color, rim: Color) -> Node3D:
	var sh := Node3D.new()
	pivot.add_child(sh)
	_part(sh, _cyl(r, r, 0.06, 10), face, Vector3.ZERO, Vector3(PI * 0.5, 0, 0), parts)
	_part(sh, _cyl(r * 0.45, r * 0.45, 0.07, 8), rim, Vector3(0, 0, -0.01), Vector3(PI * 0.5, 0, 0), parts)
	return sh


static func _chariot(pivot: Node3D, parts: Array, team_col: Color) -> void:
	_part(pivot, _box(Vector3(1.0, 0.45, 1.1)), WOOD, Vector3(0, 0.55, 0.15), Vector3.ZERO, parts)
	_part(pivot, _box(Vector3(1.02, 0.12, 1.12)), team_col, Vector3(0, 0.82, 0.15), Vector3.ZERO, parts)
	for side in [-1.0, 1.0]:
		var w := _part(pivot, _cyl(0.4, 0.4, 0.08, 10), WOOD.darkened(0.35), Vector3(0.56 * side, 0.4, 0.3), Vector3(0, 0, PI * 0.5), parts)
		w.name = "Wheel"
	# Pole and horse in front.
	_part(pivot, _box(Vector3(0.06, 0.06, 1.2)), WOOD, Vector3(0, 0.6, -0.9), Vector3.ZERO, parts)
	_part(pivot, _box(Vector3(0.42, 0.5, 1.2)), HORSE, Vector3(0, 1.05, -1.8), Vector3.ZERO, parts)
	_part(pivot, _box(Vector3(0.22, 0.55, 0.25)), HORSE, Vector3(0, 1.4, -2.35), Vector3(-0.5, 0, 0), parts)
	_part(pivot, _box(Vector3(0.2, 0.22, 0.45)), HORSE.darkened(0.15), Vector3(0, 1.62, -2.6), Vector3.ZERO, parts)
	for x in [-0.15, 0.15]:
		for z in [-2.25, -1.35]:
			_part(pivot, _box(Vector3(0.1, 0.8, 0.1)), HORSE.darkened(0.2), Vector3(x, 0.4, z), Vector3.ZERO, parts)
