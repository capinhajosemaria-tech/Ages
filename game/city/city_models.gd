class_name CityModels
extends RefCounted
## The village's buildings (made by blender/tribal_buildings.py after José's Gemini pictures) and the
## scaffold round one going up. y up; the door looks to -z.

const WOOD := Color(0.46, 0.32, 0.2)

static var _mats: Dictionary = {}
static var _outline: StandardMaterial3D


static func mat(color: Color) -> StandardMaterial3D:
	if _mats.has(color):
		return _mats[color]
	if _outline == null:
		_outline = StandardMaterial3D.new()
		_outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_outline.albedo_color = Color(0.06, 0.045, 0.035)
		_outline.cull_mode = BaseMaterial3D.CULL_FRONT
		_outline.grow = true
		_outline.grow_amount = 0.05
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	m.next_pass = _outline
	_mats[color] = m
	return m


static func _add(parent: Node3D, mesh: Mesh, color: Color, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color)
	mi.position = at
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _box(parent: Node3D, size: Vector3, color: Color, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	return _add(parent, TroopModels._box(size), color, at, rot)


static func _post(parent: Node3D, r: float, h: float, at: Vector3, color := WOOD, rot := Vector3.ZERO) -> MeshInstance3D:
	return _add(parent, TroopModels._cyl(r * 0.85, r, h, 6), color, at + Vector3(0, h * 0.5, 0), rot)


static func build(id: String) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = Painted.mesh("tribal/" + id)
	n.add_child(mi)
	return n


static func scaffold(size: Vector2) -> Node3D:
	## Poles and planks round a building while it goes up.
	var n := Node3D.new()
	var h := size * 0.5 - Vector2(0.3, 0.3)
	for x in [-h.x, h.x]:
		for z in [-h.y, h.y]:
			_post(n, 0.09, 3.0, Vector3(x, 0, z), WOOD.lightened(0.2))
		_box(n, Vector3(0.1, 0.1, h.y * 2.0), WOOD.lightened(0.2), Vector3(x, 1.8, 0))
	for z in [-h.y, h.y]:
		_box(n, Vector3(h.x * 2.0, 0.1, 0.1), WOOD.lightened(0.2), Vector3(0, 1.8, z))
	return n
