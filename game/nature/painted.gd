class_name Painted
extends RefCounted
## Loads the models made in blender/ and dresses each part (by the name of its material) with the
## game's own shaders and José's painted pictures.

const DIR := "res://assets/models/"
const PICTURES := "res://assets/textures/ground/"
## name: [picture, tint, flatness, ink line]
const PARTS := {
	"wood": ["planks.jpg", Color(0.92, 0.9, 0.92), 0.55, true],
	"planks": ["planks.jpg", Color(1.0, 1.0, 1.0), 0.9, true],
	"bark": ["planks.jpg", Color(0.62, 0.62, 0.66), 0.7, true],
	"plain": ["", Color.WHITE, 0.8, true],
	"rock": ["", Color.WHITE, 0.95, true],
	"dry_stone": ["dry_stone.jpg", Color(1.05, 1.05, 1.1), 0.7, true],
	"daub": ["daub.jpg", Color(1.0, 1.12, 1.2), 0.5, true],
	"wicker": ["wicker.jpg", Color(1.35, 1.3, 1.2), 0.6, true],
	"thatch": ["thatch.jpg", Color(1.12, 1.12, 1.05), 0.45, false],
	"hide": ["hide.jpg", Color.WHITE, 0.6, false],
	"cloth": ["", Color.WHITE, 0.6, false],
	"banner": ["", Color.WHITE, 0.0, false],
	"leaf": ["", Color.WHITE, 0.55, false],
	"pane": ["", Color.WHITE, 0.0, false],
}
## How deep the strokes of each picture are carved.
const RELIEF := {"wood": 0.6, "planks": 0.6, "bark": 1.0, "dry_stone": 1.0, "daub": 0.5, "wicker": 0.9, "thatch": 0.9, "hide": 0.3}

static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}


static func picture(file: String) -> Texture2D:
	return load(PICTURES + file)


static func mesh(path: String, plant := false) -> Mesh:
	## The mesh of a model under assets/models/, dressed. plant: sways, varies and makes way for roads.
	var key := "%s %s" % [path, plant]
	if _meshes.has(key):
		return _meshes[key]
	# Its own copy: the same rock can be a plant here and a wall of stone there.
	var m := raw_mesh(path)
	for i in m.get_surface_count():
		m.surface_set_material(i, _dress(m.surface_get_material(i).resource_name, path, plant))
	_meshes[key] = m
	return m


static func rising(path: String) -> Mesh:
	## The same model for a building going up: its instance parameter "risen" (0..1) says how far.
	var key := "rising " + path
	if not _meshes.has(key):
		var m := raw_mesh(path)
		for i in m.get_surface_count():
			var part := m.surface_get_material(i).resource_name
			var was := _dress(part, path, false)
			if part != "flame":
				var up: ShaderMaterial = was.duplicate()
				up.next_pass = null
				up.shader = preload("res://nature/rising.gdshader")
				up.set_shader_parameter("early", 2.4 if part in ["wood", "bark"] else 1.0)
				m.surface_set_material(i, up)
			else:
				m.surface_set_material(i, was)
		_meshes[key] = m
	return _meshes[key]


static func raw_mesh(path: String) -> Mesh:
	## A copy of a model's mesh, not dressed.
	var scene: Node = (load(DIR + path + ".glb") as PackedScene).instantiate()
	var found := scene.find_children("*", "MeshInstance3D", true, false)
	var m: Mesh = (found[0] as MeshInstance3D).mesh.duplicate()
	scene.free()
	return m


static func many(path: String, spots: Array, plant := false) -> MultiMeshInstance3D:
	## The same model at many places (Transform3D), drawn in one go.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh(path, plant)
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	return mi


static func land(worn: Texture2D, worn_size: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://nature/land.gdshader")
	for t in ["grass", "forest_floor", "earth", "rock"]:
		m.set_shader_parameter(t, picture(t + ".jpg"))
	m.set_shader_parameter("noise", picture("noise.png"))
	m.set_shader_parameter("worn", worn)
	m.set_shader_parameter("worn_size", worn_size)
	return m


static func water(bed: Texture2D, bed_size: float) -> ShaderMaterial:
	## bed: a picture of the height of the ground, bed_size metres across.
	var m := ShaderMaterial.new()
	m.shader = preload("res://nature/water.gdshader")
	m.set_shader_parameter("bed", bed)
	m.set_shader_parameter("bed_size", bed_size)
	m.set_shader_parameter("noise", picture("noise.png"))
	return m


static func material(part: String) -> Material:
	## For pieces the game makes itself.
	return _dress(part, "", false)


static func _dress(part: String, path: String, plant: bool) -> Material:
	var tree := plant and (path.contains("oak") or path.contains("pine") or path.contains("birch"))
	var key := "%s %s %s %s" % [part, plant, tree, path.contains("pine")]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	if part == "grass":
		m.shader = preload("res://nature/grass.gdshader")
		_mats[key] = m
		return m
	if part == "flame":
		m.shader = preload("res://nature/flame.gdshader")
		_mats[key] = m
		return m
	if part == "foliage":
		m.shader = preload("res://nature/foliage.gdshader")
		m.set_shader_parameter("picture", picture("foliage.png"))
		m.set_shader_parameter("vary", 0.8 if tree else 0.35)
		m.set_shader_parameter("sway", 0.16 if tree else 1.0)
		m.set_shader_parameter("clears", plant and not tree)
		_mats[key] = m
		return m
	if part == "banner":
		key += " tower" if path.contains("tower") else ""
		if not _mats.has(key):
			m.shader = preload("res://nature/banner.gdshader")
			m.set_shader_parameter("swing", 0.42 if path.contains("tower") else 0.15)
			_mats[key] = m
		return _mats[key]
	var p: Array = PARTS[part]
	m.shader = preload("res://nature/painted.gdshader")
	if p[0] != "":
		m.set_shader_parameter("picture", picture(p[0]))
		m.set_shader_parameter("has_picture", true)
	m.set_shader_parameter("tint", Vector3(p[1].r, p[1].g, p[1].b))
	m.set_shader_parameter("flatness", (0.3 if path.contains("pine") else 0.12) if plant and part == "leaf" else p[2])
	m.set_shader_parameter("moss", 0.55 if part == "rock" else 0.0)
	m.set_shader_parameter("pane", 1.0 if part == "pane" else 0.0)
	m.set_shader_parameter("relief", 0.0 if plant else float(RELIEF.get(part, 0.0)))
	m.set_shader_parameter("thin", 0.3 if part == "leaf" else 0.0)
	if plant:
		m.set_shader_parameter("vary", 0.8 if part == "leaf" and tree else 0.35)
		m.set_shader_parameter("sway", (0.16 if tree else 1.6) if part in ["leaf", "bark"] else 0.0)
		m.set_shader_parameter("clears", not tree)
	if p[3] and (not plant or part == "rock"):
		m.next_pass = _ink_line(plant)
	_mats[key] = m
	return m


static func _ink_line(plant: bool) -> ShaderMaterial:
	var key := "ink %s" % plant
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://nature/outline.gdshader")
		m.set_shader_parameter("clears", plant)
		_mats[key] = m
	return _mats[key]


static func set_for_all(parameter: String, value: Variant) -> void:
	## Hands the map of worn ground (and the like) to every plant.
	for k: String in _mats:
		(_mats[k] as ShaderMaterial).set_shader_parameter(parameter, value)
