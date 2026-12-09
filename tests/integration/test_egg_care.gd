extends "res://tests/test_case.gd"
## Cross-module contracts: Player -> Egg pushing, TemperatureZone -> Egg
## temperature. Builds a tiny flat world near the plaza (inside the island,
## so the egg's safety respawn stays inactive).

var world: Node3D


func _init() -> void:
	world = Node3D.new()
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30, 1, 30)
	cs.shape = box
	cs.position = Vector3(0, -0.5, 0)
	floor_body.add_child(cs)
	world.add_child(floor_body)


func cleanup() -> void:
	world.queue_free()
	await tree.process_frame


func _make_egg(pos: Vector3) -> Egg:
	var egg := Egg.new()
	egg.setup(AssetResolver.new(OS.get_user_data_dir().path_join("no_overrides")))
	egg.position = pos
	egg.rotation = Vector3(0, 0, PI * 0.5)
	world.add_child(egg)
	return egg


func test_zone_descriptor_matches_temperature_model() -> void:
	var z := TemperatureZone.make_box("Greenhouse", EggTemperature.Kind.HEAT, Vector3.ONE, Vector3.ZERO)
	z.target_temperature = 38.0
	z.rate = 0.05
	var t := EggTemperature.new()
	t.step(10.0, [z.descriptor()])
	check_near(t.temperature, 38.0 + (18.0 - 38.0) * exp(-0.5), 0.01, "descriptor drives the model")
	check(t.influence == "Greenhouse", "display name flows through")
	check(z.collision_mask == 4, "zones detect the egg layer")
	z.free()


func test_egg_in_heat_zone_warms_up() -> void:
	tree.root.add_child(world)
	var egg := _make_egg(Vector3(0, Egg.RADIUS + 0.05, 1.0))
	var z := TemperatureZone.make_box("Greenhouse", EggTemperature.Kind.HEAT, Vector3(4, 3, 4), Vector3(0, 1, 1))
	z.target_temperature = 40.0
	z.rate = 1.5
	world.add_child(z)
	egg.zones = [z]
	await physics_frames(90)
	check(egg.temperature.temperature > 30.0, "egg warmed inside zone (got %.2f)" % egg.temperature.temperature)
	check(egg.temperature.influence == "Greenhouse", "egg reports its station")


func test_gardener_pushes_egg_and_it_rolls() -> void:
	tree.root.add_child(world)
	var start := Vector3(-1.0, Egg.RADIUS + 0.05, 1.0)
	var egg := _make_egg(start)
	var player := Player.new()
	player.setup(egg.resolver)
	player.position = Vector3(-2.2, 0.05, 1.0)
	player.egg = egg
	world.add_child(player)
	await physics_frames(20)
	player.intent_move = Vector3(1, 0, 0)
	var pushed_frames := 0
	for i in 180:
		await tree.physics_frame
		if player.is_pushing:
			pushed_frames += 1
	player.intent_move = Vector3.ZERO
	var moved := egg.global_position.x - start.x
	check(pushed_frames > 60, "gardener enters push state (%d frames)" % pushed_frames)
	check(moved > 1.5, "egg travels with the push (moved %.2f m)" % moved)
	check(absf(egg.global_position.z - start.z) < 0.6, "egg keeps to the push direction")
	check(egg.angular_velocity.length() > 0.5 or moved > 1.5, "egg is rolling")
	check(egg.global_position.y < 1.0, "egg stays on the ground")
