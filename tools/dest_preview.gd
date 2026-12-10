extends SceneTree
## Dev helper: renders one expedition destination to a PNG without the game.
## godot --path . --script res://tools/dest_preview.gd -- --dest=woods --out=/path.png [--yaw=-20 --pitch=48 --dist=40]

func _init() -> void:
	var dest := "woods"
	var out := "user://dest.png"
	var yaw := -20.0
	var pitch := 48.0
	var dist := 42.0
	var target := Vector3(0, 0, 0)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dest="): dest = a.trim_prefix("--dest=")
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		if a.begins_with("--yaw="): yaw = float(a.trim_prefix("--yaw="))
		if a.begins_with("--pitch="): pitch = float(a.trim_prefix("--pitch="))
		if a.begins_with("--dist="): dist = float(a.trim_prefix("--dist="))
		if a.begins_with("--at="):
			var v := a.trim_prefix("--at=").split(",")
			target = Vector3(float(v[0]), 0, float(v[1]))
	var root := Node3D.new()
	get_root().add_child(root)
	var atmo := Atmosphere.new()
	root.add_child(atmo)
	atmo.build()
	var w := DestinationWorld.new()
	root.add_child(w)
	var t0 := Time.get_ticks_msec()
	w.build(dest, null, AssetResolver.new())
	print("built ", dest, " in ", Time.get_ticks_msec() - t0, " ms")
	DestLook.apply(atmo, dest)
	var cam := Camera3D.new()
	cam.fov = 32.0
	cam.far = 250.0
	root.add_child(cam)
	var dir := Vector3(sin(deg_to_rad(yaw)) * cos(deg_to_rad(pitch)), sin(deg_to_rad(pitch)), cos(deg_to_rad(yaw)) * cos(deg_to_rad(pitch)))
	cam.look_at_from_position(target + dir * dist, target, Vector3.UP)
	cam.current = true
	atmo.set_focus(dist)
	for i in 12:
		await process_frame
	get_root().get_texture().get_image().save_png(out)
	print("saved ", out)
	quit()
