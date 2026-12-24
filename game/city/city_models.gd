class_name CityModels
extends RefCounted
## The village's buildings (made by blender/tribal_buildings.py after José's Gemini pictures) and the
## scaffold round one going up. y up; the door looks to -z.


static func _part(parent: Node3D, mesh: Mesh, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Painted.material("wood")
	mi.position = at
	parent.add_child(mi)


static func model(id: String, which := 0) -> String:
	## The model of a building; huts come in three kinds, so no street looks stamped.
	return "tribal/" + id + (["", "_1", "_2"][which % 3] if id == "hut" else "")


static func build(id: String, which := 0) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "Model"
	mi.mesh = Painted.mesh(model(id, which))
	n.add_child(mi)
	return n


static func scaffold(size: Vector2) -> Node3D:
	## Poles and planks round a building while it goes up.
	var n := Node3D.new()
	var h := size * 0.5 - Vector2(0.3, 0.3)
	for x in [-h.x, h.x]:
		for z in [-h.y, h.y]:
			_part(n, TroopModels._cyl(0.08, 0.1, 3.0, 6), Vector3(x, 1.5, z))
		_part(n, TroopModels._box(Vector3(0.1, 0.1, h.y * 2.0)), Vector3(x, 1.8, 0))
	for z in [-h.y, h.y]:
		_part(n, TroopModels._box(Vector3(h.x * 2.0, 0.1, 0.1)), Vector3(0, 1.8, z))
	return n
