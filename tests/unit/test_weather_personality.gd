extends "res://tests/test_case.gd"
## Milestone 003: the weather model and its effects, creature individuality
## (facets independent of species, discovered quirks), playground/sleep
## modifiers in the needs model.


func test_weather_changes_after_its_spell_and_never_repeats() -> void:
	var w := WeatherModel.new(7)
	var first := w.kind
	check(not w.step(1.0), "no change mid-spell")
	var changed := w.step(Balance.WEATHER_MAX_SECONDS + 1.0)
	check(changed and w.kind != first, "a new kind after the spell ends")
	var seen := {}
	for i in 200:
		var before := w.kind
		w.step(Balance.WEATHER_MAX_SECONDS + 1.0)
		check(w.kind != before, "never the same weather twice in a row")
		seen[w.kind] = true
	check(seen.size() == WeatherModel.KINDS.size(), "every kind turns up (%d)" % seen.size())


func test_weather_lock_and_round_trip() -> void:
	var w := WeatherModel.new(3)
	w.set_kind("frost")
	w.locked = true
	check(not w.step(10000.0) and w.kind == "frost", "a locked weather stays")
	var w2 := WeatherModel.new(4)
	w2.from_dict(w.to_dict())
	check(w2.kind == "frost", "weather survives a save")
	w2.from_dict({"kind": "hail"})
	check(w2.kind in WeatherModel.KINDS, "unknown kinds fall back safely")


func test_weather_effects_on_the_egg_model() -> void:
	var calm := EggTemperature.new()
	var windy := EggTemperature.new()
	for t in [calm, windy]:
		t.temperature = 30.0
	var w := WeatherModel.new(1)
	w.set_kind("wind")
	windy.ambient = w.effect("ambient")
	windy.exchange = w.effect("exchange")
	w.set_kind("overcast")
	calm.ambient = w.effect("ambient")
	calm.exchange = w.effect("exchange")
	calm.step(20.0, [])
	windy.step(20.0, [])
	check(windy.temperature < calm.temperature, "wind cools an exposed egg faster (%.1f < %.1f)" % [windy.temperature, calm.temperature])
	w.set_kind("frost")
	check(w.effect("ambient") < 10.0 and w.effect("exchange") > 1.0, "frost: cold air, more heat loss")
	w.set_kind("sun")
	check(w.effect("gh_bonus") > 0.0, "sun warms the greenhouse")
	w.set_kind("rain")
	check(w.effect("water") > 0.0, "rain waters the garden")
	w.set_kind("fog")
	check(w.effect("water") == 0.0 and w.effect("exchange") == 1.0, "fog is atmosphere only")


func test_facets_are_seeded_and_in_range() -> void:
	var a := CreatureMind.new("playful", 1234)
	var b := CreatureMind.new("playful", 1234)
	check(a.facets == b.facets, "the same seed gives the same personality")
	check(a.facets.size() == CreatureMind.FACETS.size(), "all ten facets present")
	for f: String in CreatureMind.FACETS:
		check(a.facet(f) >= 0.0 and a.facet(f) <= 1.0, "%s in range" % f)
	var c := CreatureMind.new("playful", 99)
	check(a.facets != c.facets, "different seeds differ")


func test_personality_independent_of_species() -> void:
	# CreatureMind takes no species at all: every species can get every quirk
	var warm := 0
	var cool := 0
	for i in 60:
		var m := CreatureMind.new("", 500 + i)
		if m.likes_warm():
			warm += 1
		if m.likes_cool():
			cool += 1
	check(warm > 5 and cool > 5, "both warmth lovers and cool lovers occur (%d / %d)" % [warm, cool])


func test_clever_creatures_learn_faster() -> void:
	var quick := CreatureMind.new("timid", 1)
	var slow := CreatureMind.new("timid", 1)
	quick.facets["clever"] = 0.95
	slow.facets["clever"] = 0.05
	quick.reinforce("come", 0.1)
	slow.reinforce("come", 0.1)
	check(quick.skill("come") > slow.skill("come"), "clever learns faster")


func test_discoveries_are_recorded_once() -> void:
	var m := CreatureMind.new("lazy", 5)
	check(m.discover("picky", "turns its nose up at turnips"), "first discovery is news")
	check(not m.discover("picky", "again"), "the same quirk isn't announced twice")
	check(m.discovered["picky"] == "turns its nose up at turnips", "the first wording is kept")
	check(m.personality_words().size() <= 3, "at most three headline words")


func test_new_pranks_need_their_situation() -> void:
	var m := CreatureMind.new("mischievous", 11)
	var none := {"hungry": false, "ripe_veg": false, "knockables": false, "tool": false, "dig": false, "bowl_food": false, "growth": 0.0}
	for i in 200:
		var p := m.choose_prank(none)
		check(not p in ["steal_veg", "knock_over", "steal_tool", "dig", "hide_food"], "no %s without a target" % p)
	var all := {"hungry": true, "ripe_veg": true, "knockables": true, "tool": true, "dig": true, "bowl_food": true, "growth": 1.0}
	var seen := {}
	for i in 600:
		seen[m.choose_prank(all)] = true
	for p in ["steal_tool", "dig", "hide_food", "block_path"]:
		check(seen.has(p), "%s can happen" % p)


func test_sleeping_area_speeds_rest_in_bed() -> void:
	var a := CreatureNeeds.new()
	var b := CreatureNeeds.new()
	for n in [a, b]:
		n.rest = 0.2
		n.asleep = true
	a.step(10.0, 0.5, {})
	b.step(10.0, 0.5, {"rest_mul": 1.7})
	check(b.rest > a.rest, "a better sleeping area restores more")
