extends SceneTree
## Dev-only: renders the three species in several poses to a PNG.
## godot --path . --script res://tools/preview_creatures.gd -- <out.png>

func _initialize() -> void:
	await process_frame
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.75, 0.85, 0.8)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	ground.mesh = pm
	root.add_child(ground)
	var poses := ["idle", "happy", "sad", "sleep", "mischief", "disgust"]
	var models := []
	for si in Species.IDS.size():
		for pi in poses.size():
			var m := CreatureModel.new()
			root.add_child(m)
			m.build(Species.IDS[si], si * 10 + pi)
			m.position = Vector3((pi - 2.5) * 1.6, 0, (si - 1) * 1.8)
			m.rotation.y = 0.5
			m.pose = poses[pi] if poses[pi] in ["idle", "happy", "sad", "sleep"] else "idle"
			m.mood = -0.8 if poses[pi] == "sad" else 0.6
			if poses[pi] in ["mischief", "disgust"]:
				m.express(poses[pi], 99.0)
			models.append([m, poses[pi]])
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0, 3.2, 6.6), Vector3(0, 0.5, 0))
	cam.fov = 52
	for f in 90:
		for e in models:
			e[0].animate(1.0 / 30.0, 1.0 if e[1] == "walk" else 0.0)
		await process_frame
	var img := get_root().get_texture().get_image()
	var out := "user://creatures.png"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	img.save_png(out)
	quit()
