extends TestCase
## Every shader of the game is read by Godot's own compiler. A mistake in one prints SHADER ERROR, which
## tools/check_godot.sh looks for; the game itself would only draw the thing wrong or not at all.


func test_every_shader_compiles() -> void:
	var paths := _find("res://")
	check(paths.size() >= 20, "shaders found: %d" % paths.size())
	for path in paths:
		var shader := load(path) as Shader
		check(shader != null, "%s loads" % path)
		if shader != null:
			shader.get_shader_uniform_list()  # load() alone does not compile it


static func _find(dir: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == "gdshader":
			found.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with("."):
			found.append_array(_find(dir.path_join(sub)))
	return found
