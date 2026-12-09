extends "res://tests/test_case.gd"
## Milestone 002 pure models: incubation, creature needs, learned behaviour,
## upbringing score, keeper progress and cooking.


func _incubate(inc: Incubation, seconds: float, temp: float, ctx := {}) -> void:
	for i in int(seconds):
		inc.step(1.0, temp, ctx)


func test_incubation_good_care_is_faster_than_poor_care() -> void:
	var good := Incubation.new()
	var poor := Incubation.new()
	for i in 120:
		good.step(1.0, 31.0, {"in_nest": true, "attention": true})
		good.feed(0.01)
		poor.step(1.0, 20.0, {})
	check(good.progress > poor.progress * 1.8, "good care hatches much faster (%.3f vs %.3f)" % [good.progress, poor.progress])
	check(good.average_care() > poor.average_care(), "care average reflects quality")


func test_incubation_stalls_when_too_cold_but_never_regresses() -> void:
	var inc := Incubation.new()
	_incubate(inc, 60, 31.0)
	var p := inc.progress
	_incubate(inc, 120, 5.0)
	check_near(inc.progress, p, 0.0001, "no progress in the cold")
	check(inc.is_paused(), "reported as paused")
	check(inc.eta_seconds() < 0.0, "no ETA while paused")
	check(inc.limiting_reason(5.0) == "too cold to grow", "limiting reason names the cold")
	_incubate(inc, 30, 31.0)
	check(inc.progress > p, "resumes when warm again: no permanent punishment")


func test_incubation_eta_and_completion() -> void:
	var inc := Incubation.new()
	_incubate(inc, 30, 31.0, {"in_nest": true})
	var eta := inc.eta_seconds()
	check(eta > 0.0 and eta < Balance.INCUBATION_SECONDS * 3.0, "plausible ETA (%.0f s)" % eta)
	inc.progress = 0.9999
	_incubate(inc, 5, 31.0, {"in_nest": true})
	check(inc.is_complete(), "completes at 100%")


func test_temperature_factor_shape() -> void:
	check_near(Incubation.temperature_factor(31.0), 1.0, 0.001, "ideal band")
	check_near(Incubation.temperature_factor(Balance.EGG_STALL_COLD), 0.0, 0.001, "stall cold")
	check_near(Incubation.temperature_factor(Balance.EGG_STALL_HOT), 0.0, 0.001, "stall hot")
	check(Incubation.temperature_factor(22.0) > 0.15 and Incubation.temperature_factor(22.0) < 1.0, "chilly is slow but not stopped")


func test_needs_drain_scale_with_size_and_never_go_negative() -> void:
	var small := CreatureNeeds.new()
	var big := CreatureNeeds.new()
	for i in 200:
		small.step(1.0, 0.0)
		big.step(1.0, 1.0)
	check(big.hunger < small.hunger, "bigger creatures get hungry faster")
	for i in 5000:
		small.step(1.0, 1.0)
	for n in CreatureNeeds.NAMES:
		check(small.get_need(n) >= 0.0 and small.get_need(n) <= 1.0, "%s stays within 0..1" % n)
	check(small.most_urgent() != "", "an urgent need is reported")


func test_sleep_restores_rest_and_affection_cheers() -> void:
	var n := CreatureNeeds.new()
	n.rest = 0.2
	n.asleep = true
	for i in 60:
		n.step(1.0, 0.3)
	check(n.rest > 0.6, "sleep restores rest (%.2f)" % n.rest)
	var h := n.happy
	n.cheer(0.2)
	check(n.happy > h, "petting/playing lifts happiness")


func test_rewarded_training_beats_unrewarded() -> void:
	var a := CreatureMind.new("playful", 1)
	var b := CreatureMind.new("playful", 1)
	for i in 6:
		a.reinforce("come", Balance.TRAIN_REWARDED)
		b.reinforce("come", Balance.TRAIN_UNREWARDED)
	check(a.skill("come") > b.skill("come") + 0.2, "rewards teach faster (%.2f vs %.2f)" % [a.skill("come"), b.skill("come")])
	check(a.obey_chance("come", 0.6, 0.6) > b.obey_chance("come", 0.6, 0.6), "trained creature obeys more")
	check(a.manners() > b.manners(), "manners follow skills")


func test_personality_stays_but_training_reduces_mischief() -> void:
	var m := CreatureMind.new("mischievous", 7)
	var before := m.misbehave_chance(0.6, 0.5)
	m.set_all_skills(0.95)
	var after := m.misbehave_chance(0.6, 0.5)
	check(m.trait_name == "mischievous" and m.mischief > 0.8, "trait is inherent")
	check(after < before * 0.6, "training makes it more cooperative (%.2f -> %.2f)" % [before, after])
	check(after > 0.0, "still a little mischievous")
	var lazy := CreatureMind.new("lazy", 3)
	check(lazy.obey_chance("bed", 0.5, 0.5) > lazy.obey_chance("come", 0.5, 0.5), "lazy creatures love bed more than coming")


func test_prank_choice_respects_context() -> void:
	var m := CreatureMind.new("mischievous", 11)
	var seen := {}
	for i in 200:
		seen[m.choose_prank({"hungry": false, "ripe_veg": false, "knockables": false, "tired": false, "lonely": false})] = true
	check(not seen.has("steal_veg"), "no veg stealing without ripe veg")
	check(not seen.has("knock_over"), "no knocking over without objects")
	check(seen.has("zoomies"), "zoomies are always possible")


func test_upbringing_score_and_fall_penalty() -> void:
	var u := Upbringing.new()
	for k in Upbringing.WEIGHTS:
		u.set_factor(k, 1.0)
	check(u.total() == 100, "perfect care scores 100")
	check(u.stars() == 5, "five stars")
	u.record_fall("egg")
	u.record_fall("player")
	check(u.total() == 100 - Balance.FALL_PENALTY_EGG - Balance.FALL_PENALTY_PLAYER, "falls cost a modest penalty each")
	for k in Upbringing.WEIGHTS:
		u.set_factor(k, 0.0)
	check(u.total() == 0 and u.stars() == 1, "score floors at 0 and one star")
	var total_w := 0.0
	for k in Upbringing.WEIGHTS:
		total_w += Upbringing.WEIGHTS[k]
	check_near(total_w, 1.0, 0.0001, "weights sum to one")


func test_keeper_progress_saves_and_ranks() -> void:
	var path := OS.get_user_data_dir().path_join("test_progress.cfg")
	DirAccess.remove_absolute(path)
	var p := KeeperProgress.new(path)
	p.load_progress()
	check(p.points == 0 and p.rank_index() == 0, "fresh keeper")
	p.add_points(250)
	p.record({"name": "Pip", "species": "fluffle", "score": 80})
	p.save_progress()
	var q := KeeperProgress.new(path)
	q.load_progress()
	check(q.points == 250, "points persist")
	check(q.album.size() == 1, "album persists")
	check(q.rank_index() == 2, "250 points is the third rank (%s)" % q.rank_name())
	DirAccess.remove_absolute(path)


func test_cooking_recipes() -> void:
	var one := Items.cook(["carrot"])
	var same := Items.cook(["carrot", "carrot"])
	var mixed := Items.cook(["carrot", "lettuce"])
	check(Items.food_value(one) > Balance.RAW_VEG_VALUE, "cooking beats raw veg")
	check(Items.food_value(mixed) > Items.food_value(same) and Items.food_value(same) > Items.food_value(one), "garden stew > hearty stew > mash")
	check(Items.food_contains(mixed, "lettuce"), "meals remember their ingredients")
	check(Items.cook([]).is_empty(), "empty pot cooks nothing")


func test_fall_detection_rules() -> void:
	check(FallRecovery.is_fall_position(Vector3(0, -2.0, 13.4)), "below the rim at the edge is a fall")
	check(not FallRecovery.is_fall_position(Vector3(12.0, -0.5, 3.0)), "the sunken ice bath is not a fall")
	check(not FallRecovery.is_safe_ground(Vector3(12.0, 0.0, 3.0)), "the ice pool is no safe spot")
	var s := FallRecovery.safe_spot(Vector3(0, 0, 14))
	check(DioramaLayout.inside_margin(s.x, s.z) >= 2.5, "safe spot is well inside the island")
