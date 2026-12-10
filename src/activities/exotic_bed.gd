class_name ExoticBed
extends GardenPlot
## A curiosity bed for seeds brought home from expeditions (sunroot,
## glowberry, moonbean, puffcap). Sow with whatever seeds are at home; it
## then grows, needs water and is harvested like any other bed. Unusual
## food: creatures adore it (see Creature.eat_bonus).

var collection: Collection


func _action(player: Node) -> String:
	if stage == Stage.EMPTY:
		if not player.held.is_empty():
			return ""
		var seed_id := _next_seed()
		if seed_id == "":
			return "(Curiosity bed: bring seeds home from an expedition)"
		return "Sow %s (%d at home)" % [Loot.item_name(seed_id).to_lower(), int(collection.items.get(seed_id, 0))]
	return super._action(player)


func _use(player: Node) -> void:
	if stage == Stage.EMPTY:
		var seed_id := _next_seed()
		if seed_id == "" or not player.held.is_empty():
			return
		collection.items[seed_id] = int(collection.items[seed_id]) - 1
		if int(collection.items[seed_id]) <= 0:
			collection.items.erase(seed_id)
		kind = str(Loot.info(seed_id).get("crop", "sunroot"))
		_rng.seed = hash(kind)
	super._use(player)


func _next_seed() -> String:
	if collection == null:
		return ""
	var ids := collection.items.keys()
	ids.sort()
	for id: String in ids:
		if Loot.kind_of(id) == "seed" and int(collection.items[id]) > 0:
			return id
	return ""
