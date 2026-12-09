extends "res://tests/test_case.gd"
## Milestone 003 economy: purse, fees, upgrades, the egg cart's credit rule,
## save round-trips of the pure models.


func test_purse_spend_and_fees_never_go_negative() -> void:
	var e := Economy.new()
	e.acorns = 10
	check(not e.spend(11), "can't spend more than the purse holds")
	check(e.acorns == 10, "a refused purchase changes nothing")
	check(e.spend(4) and e.acorns == 6, "spending deducts")
	check(e.fee(50) == 6 and e.acorns == 0, "a fee takes at most what's there")
	e.earn(7, "test")
	check(e.acorns == 7 and e.lifetime == 7, "earning adds to purse and lifetime")
	e.free()


func test_upgrades_cost_and_cap() -> void:
	var e := Economy.new()
	e.acorns = 1000
	var costs: Array = Balance.UPGRADE_COSTS["garden"]
	check(e.next_price("garden") == int(costs[0]), "first level price from Balance")
	for i in costs.size():
		check(e.buy_upgrade("garden") == "", "level %d bought" % (i + 1))
	check(e.levels["garden"] == costs.size(), "reached max level")
	check(e.buy_upgrade("garden") != "", "can't exceed the max level")
	e.acorns = 0
	check(e.buy_upgrade("tools") != "" and e.levels["tools"] == 0, "no purchase without acorns")
	e.free()


func test_economy_round_trip() -> void:
	var a := Economy.new()
	a.acorns = 42
	a.levels["kitchen"] = 2
	var b := Economy.new()
	b.from_dict(a.to_dict())
	check(b.acorns == 42 and b.levels["kitchen"] == 2, "purse and levels survive a save")
	a.free()
	b.free()


func test_egg_cart_cheapest_egg_on_credit_when_broke() -> void:
	var cart := EggCart.new()
	cart.offers = []
	for p in [18, 32, 50]:
		cart.offers.append({"price": p, "hue": 0.1, "scale": 1.0, "sold": false})
	check(cart.price_for(0, 5) == 0, "cheapest egg is free when nothing is affordable")
	check(cart.price_for(1, 5) == 32, "the others keep their price")
	check(cart.price_for(0, 20) == 18, "no credit when you can pay")
	cart.free()


func test_egg_cart_dearer_eggs_tell_more() -> void:
	var cart := EggCart.new()
	cart.restock(3)
	check(str(cart.offers[0]["species"]) == "" and str(cart.offers[0]["trait"]) == "", "the cheapest egg is a full mystery")
	check(str(cart.offers[1]["species"]) in Species.IDS and str(cart.offers[1]["trait"]) == "", "the middle egg names its species")
	check(str(cart.offers[2]["species"]) in Species.IDS and str(cart.offers[2]["trait"]) in CreatureMind.TRAITS, "the dearest names species and temperament")
	check(cart.describe(0) == "mystery egg", "mystery label")
	check(cart.describe(2).contains(str(cart.offers[2]["trait"])), "temperament in the label")
	var again := EggCart.new()
	again.restock(3)
	check(again.offers[1]["species"] == cart.offers[1]["species"], "restock is deterministic per cycle")
	cart.free()
	again.free()


func test_upbringing_and_incubation_round_trip() -> void:
	var u := Upbringing.new()
	u.set_factor("trust", 0.7)
	u.record_fall("egg")
	var u2 := Upbringing.new()
	u2.from_dict(u.to_dict())
	check(u2.total() == u.total() and u2.falls.size() == 1, "upbringing survives a save")
	var inc := Incubation.new()
	inc.step(30.0, 31.0, {"in_nest": true})
	var inc2 := Incubation.new()
	inc2.from_dict(inc.to_dict())
	check_near(inc2.progress, inc.progress, 0.0001, "incubation progress survives a save")
