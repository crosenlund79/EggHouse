class_name SaveBot
extends Node
## Persistence check across two runs (`-- --savetest=write`, then
## `-- --savetest=verify --keep-save`): the first run changes acorns,
## upgrades, the garden, the pantry and raises a creature part-way, then
## saves and quits; the second run checks everything came back.

var main: Node
var step := "write"


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await get_tree().create_timer(1.0).timeout
	var life: LifeCycle = main.life
	var ok := true
	if step == "write":
		main.eco.set_level("garden", 1)
		main.eco.set_level("sleeping", 2)
		main.homestead.pantry.from_dict({"items": [{"kind": "veg", "veg": "carrot"}, {"kind": "meal", "recipe": "garden stew", "value": 0.85, "ingredients": ["carrot", "cabbage"]}]})
		life.dev_complete_incubation()
		var t := 0.0
		while life.phase != "creature" and t < 20.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		life.creature.set_growth(0.37)
		life.creature.needs.hunger = 0.33
		life.creature.mind.set_skill("come", 0.61)
		life.creature.creature_name = "Saveable"
		life.creature.mind.discover("tidy", "keeps itself spotless")
		main.weather.set_weather("fog", true)
		main.scrapbook.add_entry({"name": "Oldie", "species": "moomph", "trait": "lazy", "seed": 5, "score": 70})
		main.eco.acorns = 77
		main.homestead.plots[1].set_state(GardenPlot.Stage.GROWING, 0.42, 0.8)
		# Milestone 004: collection, errands, the egg shelf, and a save taken mid-trip
		var col: Collection = main.expo.collection
		col.add_home("moonstone", 2)
		col.unlock("caverns")
		col.quests["fern_berries"] = "done"
		col.learn("fluffle+moomph")
		col.eggs.append(SpecialEggs.make("twilight", RandomNumberGenerator.new(), "test"))
		col.reunions["Oldie"] = 1
		col.note("reunion", "Met Oldie again.")
		main.expo.begin_travel("woods", false)
		t = 0.0
		while main.expo.dest != "woods" and t < 15.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		col.add_bag("wild_berries", 3)
		col.bag_eggs.append(SpecialEggs.make("frostborn", RandomNumberGenerator.new(), "trip"))
		main.save_world()
		print("[savetest] wrote: ", life.creature.species_id, " growth 0.37")
	else:
		ok = _check("acorns restored", main.eco.acorns == 77) and ok
		ok = _check("upgrades restored", Economy.lvl("garden") == 1 and Economy.lvl("sleeping") == 2) and ok
		ok = _check("pantry restored", main.homestead.pantry.items.size() == 2) and ok
		ok = _check("garden restored", main.homestead.plots[1].stage == GardenPlot.Stage.GROWING and absf(main.homestead.plots[1].growth - 0.42) < 0.03) and ok
		var c: Creature = life.creature
		ok = _check("creature restored", c != null and life.phase == "creature") and ok
		if c:
			ok = _check("growth restored", absf(c.growth - 0.37) < 0.01) and ok
			ok = _check("needs restored", absf(c.needs.hunger - 0.33) < 0.02) and ok
			ok = _check("training restored", absf(c.mind.skill("come") - 0.61) < 0.01) and ok
			ok = _check("name restored", c.creature_name == "Saveable") and ok
			ok = _check("discovered quirks restored", c.mind.discovered.get("tidy", "") == "keeps itself spotless") and ok
		ok = _check("weather restored", main.weather.model.kind == "fog") and ok
		ok = _check("scrapbook restored", main.scrapbook.entries.size() == 1 and main.scrapbook.entries[0].get("name", "") == "Oldie") and ok
		ok = _check("no egg alongside the creature", life.egg == null) and ok
		var col: Collection = main.expo.collection
		ok = _check("expedition finds restored", col.count("moonstone") == 2) and ok
		ok = _check("unlocked places restored", col.is_unlocked("caverns")) and ok
		ok = _check("errands and breeding notes restored", col.quests.get("fern_berries", "") == "done" and "fluffle+moomph" in col.know) and ok
		ok = _check("reunions and journal restored", int(col.reunions.get("Oldie", 0)) == 1 and not col.journal.is_empty()) and ok
		ok = _check("a trip interrupted by quitting ends safely at home", not main.expo.is_away() and main.diorama.visible) and ok
		ok = _check("the bag was unpacked, nothing lost", col.count("wild_berries") == 3 and col.bag.is_empty()) and ok
		ok = _check("egg shelf restored, trip egg included", col.eggs.size() == 2 and col.eggs[0]["egg"] == "twilight" and col.eggs[1]["egg"] == "frostborn") and ok
	get_tree().quit(0 if ok else 1)


func _check(name: String, ok: bool) -> bool:
	print("[savetest] ", "PASS " if ok else "FAIL ", name)
	return ok
