class_name Plants
extends RefCounted
## Which trees grow where, the same in village and battle: groves that have turned gold and rust stand
## among the green ones, and leaves lie under them.

const LEAFY := ["oak_0", "oak_1", "oak_0", "birch", "oak_1"]
const TURNED := ["oak_gold", "birch_gold", "oak_rust", "birch_gold"]
const PINES := ["pine_0", "pine_1", "pine_2", "pine_0"]
const BUSHES := ["bush", "bush", "bush_berries"]
const TURNED_BUSHES := ["bush_gold", "bush_rust", "bush_gold", "bush"]


static func all_trees() -> Array:
	return LEAFY + TURNED + PINES


static func is_tree(kind: String) -> bool:
	return kind in LEAFY or kind in TURNED or kind in PINES


static func tree(leafy: bool, autumn: float, roll: float) -> String:
	## autumn: 0..1, how far the season is on in that part of the land. roll: 0..1, this tree's own luck.
	if not leafy:
		return PINES[int(roll * 0.999 * PINES.size())]
	var own := fposmod(roll * 7.31, 1.0)
	var list: Array = TURNED if own < clampf((autumn - 0.3) * 2.2, 0.08, 0.92) else LEAFY
	return list[int(roll * 0.999 * list.size())]


static func bush(autumn: float, roll: float) -> String:
	var list: Array = TURNED_BUSHES if autumn > 0.45 else BUSHES
	return list[int(roll * 0.999 * list.size())]


static func sheds(kind: String) -> float:
	## How many leaves lie under it, 0..1.
	return 1.0 if kind in TURNED else (0.12 if kind in LEAFY else 0.0)


static func litter_map(trees: Array, size: float) -> ImageTexture:
	## A picture, one square a metre, of the fallen leaves the land draws. trees: [place, how many, radius].
	var n := int(size)
	var data := PackedFloat32Array()
	data.resize(n * n)
	for t: Array in trees:
		# The wind carries them a little to one side.
		var c: Vector2 = (t[0] as Vector2) + Vector2(0.9, 0.4) + Vector2.ONE * size * 0.5
		var r: float = t[2]
		for y in range(maxi(0, int(c.y - r)), mini(n, int(c.y + r) + 1)):
			for x in range(maxi(0, int(c.x - r)), mini(n, int(c.x + r) + 1)):
				var far := Vector2(x + 0.5, y + 0.5).distance_to(c) / r
				if far < 1.0:
					data[y * n + x] = minf(1.0, data[y * n + x] + float(t[1]) * (1.0 - far * far))
	var bytes := PackedByteArray()
	bytes.resize(n * n)
	for i in data.size():
		bytes[i] = int(data[i] * 255.0)
	return ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_R8, bytes))


static func falling(trees: Array, height: Callable) -> MultiMeshInstance3D:
	## Leaves in the air under those trees (the same list as litter_map); height(place) -> metres.
	var spots: Array[Transform3D] = []
	for t: Array in trees:
		if float(t[1]) > 0.5:
			for k in 3:
				spots.append(Transform3D(Basis.from_scale(Vector3(1.0, 4.0 + k, 1.0)), Vector3(t[0].x, height.call(t[0]), t[0].y)))
	var leaf := SurfaceTool.new()
	leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in [Vector3(-1, 0, 0), Vector3(0, 0, 0.6), Vector3(1.1, 0, 0), Vector3(-1, 0, 0), Vector3(1.1, 0, 0), Vector3(0, 0, -0.6)]:
		leaf.set_normal(Vector3.UP)
		leaf.add_vertex(v)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = leaf.commit()
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = "Falling"
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://nature/falling.gdshader")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 12.0
	return mi
