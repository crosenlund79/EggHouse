extends "res://tests/test_case.gd"
## Milestone 004: expedition data and pure models: loot, the shared bag,
## cosy errands, special eggs, crossbreeding, destinations and terrain.


func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


func test_loot_tables_are_consistent() -> void:
	for id: String in Loot.ITEMS:
		var it := Loot.info(id)
		check(str(it.get("kind", "")) in Loot.KINDS, "%s has a known kind" % id)
		check(int(it.get("rarity", -1)) in [0, 1, 2], "%s has a rarity" % id)
		for d: String in it.get("where", []):
			check(d in Destinations.IDS, "%s turns up in a real place (%s)" % [id, d])
		if Loot.kind_of(id) == "seed":
			check(str(it.get("crop", "")) in Items.EXOTIC_VEG, "%s grows a known crop" % id)
	for d: String in Destinations.IDS:
		check(not Loot.pool(d).is_empty(), "%s has random finds" % d)
	check(Loot.describe("wild_berries", 3) == "3 wild berries", "plural description")
	check(Loot.describe("honeycomb") == "a honeycomb", "singular description")


func test_loot_roll_is_deterministic_and_from_the_pool() -> void:
	for d: String in Destinations.IDS:
		var a := _rng(5)
		var b := _rng(5)
		for i in 30:
			var x := Loot.roll(d, a, 0.3)
			check(x == Loot.roll(d, b, 0.3), "same seed, same find")
			if not x in Loot.pool(d):
				check(false, "%s not in %s pool" % [x, d])
	# luck favours rarer things over many rolls
	var plain := 0
	var lucky := 0
	var r1 := _rng(9)
	var r2 := _rng(9)
	for i in 600:
		plain += Loot.rarity(Loot.roll("caverns", r1, 0.0))
		lucky += Loot.rarity(Loot.roll("caverns", r2, 1.0))
	check(lucky > plain, "luck shifts the odds (%d > %d)" % [lucky, plain])


func test_bag_unpacks_without_loss_or_duplication() -> void:
	var c := Collection.new()
	c.add_bag("wild_berries", 2)
	c.add_bag("geode")
	c.bag_eggs.append(SpecialEggs.make("sunstone", _rng(1)))
	check(c.bag_size() == 4, "bag counts items and eggs")
	var u := c.unpack()
	check(c.bag.is_empty() and c.bag_eggs.is_empty(), "the bag is empty after unpacking")
	check(c.count("wild_berries") == 2 and c.count("geode") == 1, "items arrive at home")
	check(c.eggs.size() == 1 and int(u["eggs"]) == 1, "the egg rests on the shelf")
	check(c.take("wild_berries", 5) == 2 and c.count("wild_berries") == 0, "can't take more than there is")
	check(int(c.finds.get("wild_berries", 0)) == 2, "scrapbook remembers every find")


func test_collection_round_trip() -> void:
	var c := Collection.new()
	c.add_home("moonstone", 1)
	c.unlock("hollow")
	c.quests["fern_berries"] = "done"
	c.learn("fluffle+moomph")
	c.eggs.append(SpecialEggs.make("frostborn", _rng(3)))
	c.reunions["Pip"] = 2
	c.note("place", "First visit.")
	var d := Collection.new()
	d.from_dict(c.to_dict())
	check(d.count("moonstone") == 1 and d.is_unlocked("hollow") and d.is_unlocked("woods"), "items and places survive")
	check(d.quests.get("fern_berries", "") == "done" and "fluffle+moomph" in d.know, "errands and knowledge survive")
	check(d.eggs.size() == 1 and d.eggs[0]["egg"] == "frostborn", "shelf eggs survive")
	check(int(d.reunions.get("Pip", 0)) == 2 and d.journal.size() == 1, "reunions and journal survive")


func test_every_errand_is_completable_and_rewards_are_valid() -> void:
	var handcrafted := ["lost_spectacles", "carved_totem", "fairy_lantern", "honeycomb", "bouncy_puffball", "truffle",
		"ancient_egg_cup", "fossil_shell", "crystal_windchime", "moonstone", "star_chart", "spinning_top"]
	for qid: String in Quests.QUESTS:
		var q := Quests.info(qid)
		check(str(q["npc"]) in Npc.PEOPLE, "%s belongs to a villager" % qid)
		for need: Dictionary in q.get("needs", []):
			if need["type"] == "bring":
				var id := str(need["item"])
				check(Loot.ITEMS.has(id), "%s needs a real item (%s)" % [qid, id])
				check(not Loot.info(id).get("where", []).is_empty() or id in handcrafted or _rewarded(id), "%s: %s can be found somewhere" % [qid, id])
			elif need["type"] == "bring_kind":
				check(str(need["kind"]) in Loot.KINDS, "%s needs a real kind" % qid)
		var r: Dictionary = q.get("reward", {})
		for id: String in r.get("items", {}):
			check(Loot.ITEMS.has(id), "%s rewards a real item (%s)" % [qid, id])
		if r.has("unlock"):
			check(str(r["unlock"]) in Destinations.IDS, "%s unlocks a real place" % qid)
		if r.has("know"):
			var p := str(r["know"]).split("+")
			check(Breeding.child_species(p[0], p[1]) != "", "%s teaches a real pairing" % qid)
		for key in ["egg", "cart"]:
			if r.has(key):
				check(SpecialEggs.is_special(str(r[key])), "%s gives a real egg kind" % qid)
		if q.has("after"):
			check(Quests.QUESTS.has(str(q["after"])), "%s follows a real errand" % qid)
	# every place beyond the woods can be unlocked by an errand
	for d: String in Destinations.IDS:
		if d in Destinations.starting_unlocked():
			continue
		var found := false
		for qid: String in Quests.QUESTS:
			found = found or str(Quests.info(qid).get("reward", {}).get("unlock", "")) == d
		check(found, "an errand unlocks %s" % d)


func _rewarded(id: String) -> bool:
	for qid: String in Quests.QUESTS:
		if Quests.info(qid).get("reward", {}).get("items", {}).has(id):
			return true
	return false


func test_errand_flow_accept_progress_complete() -> void:
	var c := Collection.new()
	var qid := Quests.current_for(c, "fern")
	check(qid == "fern_berries", "Fern starts with her first errand")
	check(Quests.accept(c, qid) and not Quests.accept(c, qid), "accepted once")
	check(not Quests.can_complete(c, qid), "not done without berries")
	c.add_bag("wild_berries", 2)
	check(Quests.progress_text(c, qid).contains("2/3"), "progress shows 2/3")
	c.add_bag("wild_berries", 1)
	check(Quests.can_complete(c, qid), "ready with three berries")
	var r := Quests.complete(c, qid)
	check(Quests.status(c, qid) == "done" and c.count("wild_berries") == 0, "berries handed over")
	check(int(r.get("acorns", 0)) > 0 and c.count("glowberry_seeds") == 2, "reward paid into the bag")
	check(Quests.current_for(c, "fern") == "fern_honey", "the follow-up errand is next")
	check(Quests.complete(c, qid).is_empty(), "can't hand in twice")


func test_special_eggs_hide_the_creature_and_differ() -> void:
	var seen_patterns := {}
	for k: String in SpecialEggs.IDS:
		var rec := SpecialEggs.make(k, _rng(7), "test")
		check(str(rec["species"]) in Species.all_ids(), "%s holds a real species" % k)
		check(not SpecialEggs.display_name(k).to_lower().contains(str(rec["species"])), "%s's name doesn't give the creature away" % k)
		check(not SpecialEggs.care_hint(rec).to_lower().contains(str(rec["species"])), "%s's care hint doesn't either" % k)
		check(SpecialEggs.glow_of(rec).a > 0.0, "%s glows" % k)
		seen_patterns[int(SpecialEggs.info(k)["pattern"])] = true
	check(seen_patterns.size() == SpecialEggs.IDS.size(), "each kind has its own shell pattern")
	check(SpecialEggs.info("frostborn")["shift"] < 0.0 and SpecialEggs.info("sunstone")["shift"] > 0.0, "some eggs prefer cool, some warm")


func test_special_egg_incubation_needs_shift() -> void:
	var warm := (Balance.EGG_IDEAL_MIN + Balance.EGG_IDEAL_MAX) * 0.5
	var plain := Incubation.new()
	var frost := Incubation.new()
	frost.shift = float(SpecialEggs.info("frostborn")["shift"])
	plain.step(1.0, warm)
	frost.step(1.0, warm)
	check(frost.temp_factor < plain.temp_factor, "a frostborn egg is less happy at ordinary warmth")
	frost.step(1.0, warm + frost.shift)
	check(is_equal_approx(frost.temp_factor, plain.temp_factor), "and thrives a few degrees cooler")


func test_crossbreeding_rules() -> void:
	check(Breeding.child_species("fluffle", "moomph") == "mossfluff", "fluffle + moomph = mossfluff")
	check(Breeding.child_species("moomph", "snootle") == "bloomsnoot", "moomph + snootle = bloomsnoot (order free)")
	check(Breeding.child_species("snootle", "fluffle") == "flutternoot", "fluffle + snootle = flutternoot")
	check(Breeding.child_species("fluffle", "fluffle") == "fluffle", "same species stays itself")
	var a := {"name": "Pip", "species": "fluffle", "stage": 2, "trait": "playful", "happy": 0.9, "trust": 0.9, "warmth": 0.5, "genes": {"pattern": "spots", "pcol": Color(1, 1, 1)}}
	var b := {"species": "moomph", "stage": 2, "trait": "playful", "trust": 0.9, "warmth": 0.5, "genes": {}}
	var good := Breeding.evaluate(a, b, Breeding.favoured_places("fluffle", "moomph")[0])
	check(bool(good["ok"]), "happy, trusting adults in a favoured place get along")
	var young := a.duplicate()
	young["stage"] = 1
	check(not bool(Breeding.evaluate(young, b, "woods")["ok"]), "youngsters are too young")
	var shy := b.duplicate()
	shy["trust"] = 0.3
	var r := Breeding.evaluate(a, shy, "woods")
	check(not bool(r["ok"]) and not (r["reasons"] as Array).is_empty(), "a shy wild creature needs time, and says why")
	var sad := a.duplicate()
	sad["happy"] = 0.2
	check(not bool(Breeding.evaluate(sad, b, "woods")["ok"]), "an unhappy creature isn't in the mood")


func test_offspring_inheritance_is_controlled_and_varied() -> void:
	var a := {"name": "Pip", "species": "fluffle", "trait": "playful", "warmth": 0.9, "favourite": "carrot", "genes": {"pattern": "stripes", "pcol": Color(1, 0.8, 0.6), "tint": 0.04}}
	var b := {"species": "moomph", "trait": "lazy", "warmth": 0.1, "genes": {"tint": -0.04, "glow": Color(0.6, 0.9, 1.0)}}
	var species := {}
	var variants := 0
	for s in 200:
		var rec := Breeding.offspring(a, b, _rng(s), "woods")
		species[rec["species"]] = true
		var g: Dictionary = rec["genes"]
		check(absf(float(g.get("tint", 0.0))) <= 0.09, "tint stays between the parents (plus a little)")
		check(str(g.get("trait", "")) in ["playful", "lazy", ""], "personality comes from a parent (or is its own)")
		if g.has("variant"):
			variants += 1
		if rec["egg"] != "bred":
			check(false, "family eggs are 'bred' eggs")
	check(species.has("mossfluff"), "mostly the hybrid")
	check(species.size() <= 3, "only the hybrid or a parent's species")
	check(variants > 0 and variants < 60, "unusual variations are occasional (%d/200)" % variants)


func test_destinations_data() -> void:
	check(Destinations.IDS.size() == 4, "four destinations")
	for d: String in Destinations.IDS:
		var info := Destinations.info(d)
		for k in ["name", "blurb", "hint", "terrain", "npcs", "eggs", "ambience"]:
			check(info.has(k), "%s has %s" % [d, k])
		for e: String in info["eggs"]:
			check(SpecialEggs.is_special(e), "%s hides real special eggs" % d)
		for n: String in info["npcs"]:
			check(Npc.PEOPLE.has(n), "%s's villager %s exists" % [d, n])
	var npcs := {}
	for d: String in Destinations.IDS:
		for n: String in Destinations.info(d)["npcs"]:
			npcs[n] = true
	check(npcs.size() >= 7, "at least seven villagers and travellers (%d)" % npcs.size())


func test_destination_terrain_is_walkable_and_bounded() -> void:
	for d: String in Destinations.IDS:
		var t := DestTerrain.new()
		t.setup(Destinations.info(d)["terrain"])
		t.finalize()
		check(t.inside_margin(0.0, 0.0) > 2.0, "%s: the centre is well inside" % d)
		check(t.inside_margin(t.a * 1.6, 0.0) < 0.0, "%s: far away is outside the island" % d)
		var h := t.height_at(0.0, 0.0)
		check(is_finite(h) and absf(h) < 4.0, "%s: sensible ground height" % d)
