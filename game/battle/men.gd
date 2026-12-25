class_name Men
extends Node3D
## Draws many soldiers in a few strokes: one MultiMesh for each kind of troop, army and distance. The men's
## limbs are moved on the graphics card (nature/man.gdshaderinc), so 200 men cost no more nodes than two.
## Use: begin(), place() for every man, show_all().

const DIR := "troops/"
## Troops with a model of their own: [weapon hand, other hand, trade in the shader].
const KINDS := {
	"spear_warrior": [Vector3(0.34, 0.99, -0.22), Vector3(-0.29, 0.97, -0.27), 0],
	"chieftain": [Vector3(0.34, 0.99, -0.22), Vector3(-0.29, 0.97, -0.27), 0],
	"slinger": [Vector3(0.40, 0.93, -0.12), Vector3(-0.30, 0.92, -0.2), 1],
	"villager_man": [Vector3(0.33, 0.86, -0.07), Vector3(-0.33, 0.86, -0.07), 3],
	"villager_woman": [Vector3(0.33, 0.86, -0.07), Vector3(-0.33, 0.86, -0.07), 3],
	"villager_load": [Vector3(0.20, 1.30, -0.16), Vector3(-0.20, 1.30, -0.16), 3],
	"hunter": [Vector3(0.27, 0.97, -0.2), Vector3(-0.31, 0.98, -0.3), 2],
}
## Numbers for one man: 12 of his place, 4 of what he is doing.
const EACH := 16
const NONE: PackedFloat32Array = []

static var _meshes: Dictionary = {}
## kind -> army -> [near, far]
var _sets: Dictionary = {}
var _all: Array[Crowd] = []
var _eye := Vector3.INF
## Beyond this distance (m) from the camera a man is drawn with the plainer model.
var _reach := 30.0


## The men of one kind, army and distance.
class Crowd:
	var mm: MultiMesh
	var buffer := PackedFloat32Array()
	var n := 0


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
	for c in _all:
		c.n = 0
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	_eye = cam.global_position if cam != null else Vector3.INF
	_reach = float(Graphics.of("men_near"))


func place(kind: String, army: Color, at: Vector3, turn: float, big: float, how: Color) -> void:
	## how: what he is doing (see doing()).
	var of_kind: Dictionary = _sets.get_or_add(kind, {})
	if not of_kind.has(army):
		of_kind[army] = [_new_crowd(kind, army, false), _new_crowd(kind, army, true)]
	var far := _eye == Vector3.INF or _eye.distance_squared_to(at) > _reach * _reach
	var crowd: Crowd = of_kind[army][1 if far else 0]
	var i := crowd.n * EACH
	crowd.n += 1
	# Taken out while it is written: an array held in two places is copied whole at the first change.
	var b := crowd.buffer
	crowd.buffer = NONE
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
	crowd.buffer = b


static func doing(step: float, walk: float, wall: float, arm: float, fallen: float, ready: float, kind := 0, run := 0.0, struck := 0.0) -> Color:
	## Everything 0..1, but for arm (0..1 since his blow landed, 1..2 drawing back for the next, 2..3 cheering),
	## kind (which blow, or which fall: 0, 1, 2) and struck (below 0: from behind). The shader takes the
	## four numbers apart again.
	return Color(minf(fposmod(step, 1.0), 0.999) + kind,
		clampf(walk, 0.0, 0.99) + 2.0 * roundf(clampf(wall, 0.0, 1.0) * 8.0) + 32.0 * roundf(clampf(run, 0.0, 1.0) * 8.0),
		-fallen if fallen > 0.0 else arm, clampf(ready, 0.0, 0.99) + 2.0 * roundf(8.0 + 8.0 * clampf(struck, -1.0, 1.0)))


func show_all() -> void:
	for c in _all:
		var room := int(c.buffer.size() / float(EACH))
		if c.mm.instance_count != room:
			c.mm.instance_count = room
		c.mm.visible_instance_count = c.n
		if c.n > 0:
			c.mm.buffer = c.buffer


func _new_crowd(kind: String, army: Color, far: bool) -> Crowd:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh(kind, army, far)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	# The men wander over the whole map: never left out because of where they once stood.
	mi.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 80, 400))
	add_child(mi)
	var c := Crowd.new()
	c.mm = mm
	_all.append(c)
	return c
