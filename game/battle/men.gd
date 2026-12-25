class_name Men
extends Node3D
## Draws many soldiers in a few strokes: one MultiMesh for each kind of troop, army and distance. The men's
## limbs are moved on the graphics card (nature/man.gdshaderinc), so 200 men cost no more nodes than two.
## Use: begin(), place() for every man, show_all().

const DIR := "troops/"
## Troops with a model of their own: [weapon hand, other hand, trade in the shader].
const KINDS := {
	"spear_warrior": [Vector3(0.34, 0.99, -0.22), Vector3(-0.29, 0.97, -0.27), 0],
	"slinger": [Vector3(0.40, 0.93, -0.12), Vector3(-0.30, 0.92, -0.2), 1],
	"villager_man": [Vector3(0.33, 0.86, -0.07), Vector3(-0.33, 0.86, -0.07), 3],
	"villager_woman": [Vector3(0.33, 0.86, -0.07), Vector3(-0.33, 0.86, -0.07), 3],
	"villager_load": [Vector3(0.20, 1.30, -0.16), Vector3(-0.20, 1.30, -0.16), 3],
	"hunter": [Vector3(0.27, 0.97, -0.2), Vector3(-0.31, 0.98, -0.3), 2],
}
## Numbers for one man: 12 of his place, 4 of what he is doing.
const EACH := 16

static var _meshes: Dictionary = {}
## "kind army far" -> {"mm": MultiMesh, "buffer": numbers, "n": men so far}
var _sets: Dictionary = {}
var _eye := Vector3.INF
## Beyond this distance (m) from the camera a man is drawn with the plainer model.
var _reach := 30.0


static func has(kind: String) -> bool:
	return KINDS.has(kind)


static func mesh(kind: String, army: Color, far: bool) -> Mesh:
	var key := "%s %s %s" % [kind, army.to_html(), far]
	if not _meshes.has(key):
		var m: Mesh = Painted.raw_mesh(DIR + kind + ("_far" if far else ""))
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://nature/man.gdshader")
		var line := ShaderMaterial.new()
		line.shader = preload("res://nature/man_line.gdshader")
		for s: ShaderMaterial in [paint, line]:
			s.set_shader_parameter("hand", KINDS[kind][0])
			s.set_shader_parameter("off_hand", KINDS[kind][1])
			s.set_shader_parameter("trade", KINDS[kind][2])
		var c := army.srgb_to_linear()
		paint.set_shader_parameter("army", Vector3(c.r, c.g, c.b))
		paint.next_pass = line
		m.surface_set_material(0, paint)
		_meshes[key] = m
	return _meshes[key]


func begin() -> void:
	for key: Array in _sets:
		_sets[key]["n"] = 0
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	_eye = cam.global_position if cam != null else Vector3.INF
	_reach = float(Graphics.of("men_near"))


func place(kind: String, army: Color, at: Vector3, turn: float, big: float, how: Color) -> void:
	## how: what he is doing (see doing()).
	var key := [kind, army, _eye == Vector3.INF or _eye.distance_squared_to(at) > _reach * _reach]
	if not _sets.has(key):
		_sets[key] = _new_set(kind, army, key[2])
	var s: Dictionary = _sets[key]
	var i: int = s["n"] * EACH
	var b: PackedFloat32Array = s["buffer"]
	if i >= b.size():
		b.resize(maxi(b.size() * 2, EACH * 32))
	var c := cos(turn) * big
	var d := sin(turn) * big
	b[i] = c
	b[i + 1] = 0.0
	b[i + 2] = d
	b[i + 3] = at.x
	b[i + 4] = 0.0
	b[i + 5] = big
	b[i + 6] = 0.0
	b[i + 7] = at.y
	b[i + 8] = -d
	b[i + 9] = 0.0
	b[i + 10] = c
	b[i + 11] = at.z
	b[i + 12] = how.r
	b[i + 13] = how.g
	b[i + 14] = how.b
	b[i + 15] = how.a
	s["buffer"] = b
	s["n"] += 1


static func doing(step: float, walk: float, wall: float, blow: float, fallen: float, ready: float, struck: bool) -> Color:
	## Everything 0..1. The shader takes the four numbers apart again.
	return Color(fposmod(step, 1.0), clampf(walk, 0.0, 0.99) + 2.0 * roundf(wall * 8.0), -fallen if fallen > 0.0 else blow, clampf(ready, 0.0, 0.99) + (2.0 if struck else 0.0))


func show_all() -> void:
	for key: Array in _sets:
		var s: Dictionary = _sets[key]
		var mm: MultiMesh = s["mm"]
		var b: PackedFloat32Array = s["buffer"]
		var room := int(b.size() / float(EACH))
		if mm.instance_count != room:
			mm.instance_count = room
		mm.visible_instance_count = s["n"]
		if s["n"] > 0:
			mm.buffer = b


func _new_set(kind: String, army: Color, far: bool) -> Dictionary:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh(kind, army, far)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	# The men wander over the whole map: never left out because of where they once stood.
	mi.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 80, 400))
	add_child(mi)
	return {"mm": mm, "buffer": PackedFloat32Array(), "n": 0}
