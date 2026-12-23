class_name CityModels
extends RefCounted
## Block models of the village's buildings, with thin outlines, until the Blender ones (0.2.7).
## y up; the door looks to -z. After zé's Gemini pictures of the Tribal buildings.

const THATCH := Color(0.8, 0.64, 0.34)
const CLAY := Color(0.74, 0.58, 0.42)
const WOOD := Color(0.46, 0.32, 0.2)
const DARK := Color(0.28, 0.19, 0.12)
const HIDE := Color(0.62, 0.44, 0.29)
const BONE := Color(0.92, 0.88, 0.76)
const EARTH := Color(0.55, 0.43, 0.29)
const CLOTH := Color(0.2, 0.38, 0.66)
const EMBER := Color(1.0, 0.55, 0.15)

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
	match id:
		"chief_hut":
			_round_hut(n, 3.7, 2.6, 3.8)
			for x in [-1.3, 1.3]:
				_post(n, 0.2, 2.6, Vector3(x, 0, -4.0))
				_add(n, TroopModels._ball(0.35), BONE, Vector3(x, 2.8, -4.05))
			_box(n, Vector3(3.2, 0.25, 0.3), WOOD, Vector3(0, 2.45, -4.0))
			_banner(n, Vector3(4.4, 0, -3.2), 5.0)
		"hut":
			_round_hut(n, 2.3, 1.8, 2.7)
			_add(n, TroopModels._cyl(0.25, 0.32, 0.6), CLAY.darkened(0.2), Vector3(2.4, 0.3, -1.8))
			for i in 3:
				_log(n, Vector3(-2.3, 0.18 + 0.3 * int(i == 2), -1.9 + 0.36 * (i if i < 2 else 0.5)), 1.0)
		"gatherers":
			_tent(n, Vector3(-1.4, 0, 1.0), 4.0, 3.4, 2.6)
			for x in [0.0, 0.8, 1.6]:
				_add(n, TroopModels._cyl(0.38, 0.28, 0.55), WOOD.lightened(0.15), Vector3(x + 1.3, 0.28, 1.9))
				_add(n, TroopModels._ball(0.3, 0.3), [Color(0.6, 0.12, 0.14), Color(0.3, 0.24, 0.5), Color(0.75, 0.5, 0.2)][int(x / 0.8)], Vector3(x + 1.3, 0.56, 1.9))
			for x in [1.4, 3.3]:
				_post(n, 0.09, 2.0, Vector3(x, 0, -0.2))
			_box(n, Vector3(2.2, 0.1, 0.1), WOOD, Vector3(2.35, 2.0, -0.2))
			for x in [1.8, 2.35, 2.9]:
				_box(n, Vector3(0.4, 0.8, 0.06), HIDE, Vector3(x, 1.5, -0.2))
			_fire(n, Vector3(0.4, 0, -1.9))
		"woodcutter":
			for x in [-2.9, 1.3]:
				for z in [-0.6, 2.2]:
					_post(n, 0.15, 2.4 + 0.5 * int(z < 0), Vector3(x, 0, z))
			_box(n, Vector3(5.2, 0.28, 4.0), THATCH, Vector3(-0.8, 2.85, 0.8), Vector3(-0.2, 0, 0))
			for row in 3:
				for i in 5 - row:
					_log(n, Vector3(-0.8, 0.26 + row * 0.42, 0.1 + (i + row * 0.5) * 0.48), 3.2)
			_add(n, TroopModels._cyl(0.45, 0.52, 0.6, 9), WOOD.lightened(0.2), Vector3(2.5, 0.3, -1.4))
			_box(n, Vector3(0.08, 0.9, 0.08), DARK, Vector3(2.5, 0.95, -1.4), Vector3(0, 0, 0.5))
			_box(n, Vector3(0.1, 0.28, 0.4), Color(0.5, 0.5, 0.5), Vector3(2.4, 0.68, -1.4))
		"war_camp":
			_add(n, TroopModels._cyl(4.3, 4.4, 0.1, 18), EARTH, Vector3(0, 0.03, -0.3))
			_tent(n, Vector3(3.2, 0, 2.6), 3.4, 3.2, 2.5)
			for i in 9:
				_post(n, 0.16, 2.1 + 0.25 * (i % 2), Vector3(-4.8 + i * 0.75, 0, 4.4), WOOD)
			for x in [-3.0, -1.0]:
				_post(n, 0.1, 1.9, Vector3(x, 0, 1.4))
				_box(n, Vector3(1.4, 0.12, 0.12), WOOD, Vector3(x, 1.35, 1.4))
				_add(n, TroopModels._ball(0.42, 1.0), THATCH, Vector3(x, 1.1, 1.4))
				_add(n, TroopModels._ball(0.25), THATCH, Vector3(x, 1.95, 1.4))
			for i in 5:
				_post(n, 0.05, 2.4, Vector3(-4.6, 0, -2.6 + i * 0.6), WOOD.lightened(0.1), Vector3(0, 0, -0.15))
			_banner(n, Vector3(0.9, 0, 3.6), 5.4)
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


static func _round_hut(n: Node3D, r: float, wall: float, roof: float) -> void:
	_add(n, TroopModels._cyl(r, r, wall, 14), CLAY, Vector3(0, wall * 0.5, 0))
	_add(n, TroopModels._cyl(r + 0.06, r + 0.06, wall * 0.35, 14), CLAY.darkened(0.3), Vector3(0, wall * 0.175, 0))
	_add(n, TroopModels._cyl(r * 0.62, r * 1.32, roof * 0.55, 14), THATCH, Vector3(0, wall + roof * 0.27, 0))
	_add(n, TroopModels._cyl(0.16, r * 0.74, roof * 0.55, 14), THATCH.lightened(0.08), Vector3(0, wall + roof * 0.74, 0))
	_add(n, TroopModels._cyl(0.3, 0.16, 0.5, 8), THATCH.darkened(0.25), Vector3(0, wall + roof * 1.08, 0))
	_box(n, Vector3(r * 0.5, wall * 0.8, 0.3), DARK, Vector3(0, wall * 0.4, -r * 0.98))


static func _tent(n: Node3D, at: Vector3, w: float, d: float, h: float) -> void:
	var prism := PrismMesh.new()
	prism.size = Vector3(w, h, d)
	_add(n, prism, HIDE, at + Vector3(0, h * 0.5, 0))
	var mouth := PrismMesh.new()
	mouth.size = Vector3(w * 0.45, h * 0.7, 0.1)
	_add(n, mouth, DARK, at + Vector3(0, h * 0.35, -d * 0.5 - 0.02))


static func _log(n: Node3D, at: Vector3, length: float) -> void:
	_add(n, TroopModels._cyl(0.2, 0.2, length, 7), WOOD.lightened(0.08), at, Vector3(0, 0, PI * 0.5))


static func _banner(n: Node3D, at: Vector3, h: float) -> void:
	_post(n, 0.08, h, at)
	_box(n, Vector3(1.0, 1.7, 0.06), CLOTH, at + Vector3(0.55, h - 1.0, 0))
	_add(n, TroopModels._ball(0.2), BONE, at + Vector3(0, h + 0.1, 0))


static func _fire(n: Node3D, at: Vector3) -> void:
	for i in 7:
		_add(n, TroopModels._ball(0.2, 0.3, 5), Color(0.5, 0.49, 0.47), at + Vector3(cos(i * TAU / 7.0) * 0.6, 0.1, sin(i * TAU / 7.0) * 0.6))
	# Fire and smoke have no outline (art style, 2026-12-08).
	var flame := _add(n, TroopModels._cyl(0.0, 0.32, 0.9, 6), EMBER, at + Vector3(0, 0.5, 0))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = EMBER
	flame.material_override = m
