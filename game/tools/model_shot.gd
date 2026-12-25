extends SceneTree
## Photographs models one by one on nothing, for the icons of the build bar or to look at them
## (run like ui_shot.gd): -- <folder> <tribal/well> ...   Each picture is 800 x 800, its background clear.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Graphics.for_photo(root)
	(root.get_node("Screens") as CanvasLayer).visible = false
	var args := OS.get_cmdline_user_args()
	var day := DayCycle.new("village")
	root.add_child(day)
	day.set_hour(14.5)
	for i in 3:
		await process_frame
	var view := SubViewport.new()
	view.size = Vector2i(800, 800)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.88, 1.0)
	env.ambient_light_energy = 0.75
	var air := WorldEnvironment.new()
	air.environment = env
	view.add_child(air)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	sun.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(155.0), 0.0)
	view.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 24.0
	view.add_child(camera)
	for path: String in args.slice(1):
		var m := MeshInstance3D.new()
		m.mesh = Painted.mesh(path)
		view.add_child(m)
		var box := m.mesh.get_aabb()
		var middle := box.get_center()
		var far := box.size.length() * 0.5 / tan(deg_to_rad(12.0)) * 0.98
		camera.position = middle + Vector3(-0.55, 0.62, -1.0).normalized() * far
		camera.look_at(middle)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png(args[0].path_join(path.get_file() + ".png"))
		m.queue_free()
	quit()
