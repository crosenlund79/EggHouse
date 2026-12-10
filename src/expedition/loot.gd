class_name Loot
extends RefCounted
## Everything that can be found on an expedition (Milestone 004). Pure data
## plus the random roll for discovery spots, so it is easy to test and to
## rebalance. An item id maps to a small record:
##   kind:   seed | ingredient | toy | decor | tool | mineral | belonging | artefact
##   rarity: 0 common, 1 uncommon, 2 rare (rare finds get a big sparkle and a fanfare)
##   where:  destinations where it can turn up at random ([] = quests/spots only)
## Special eggs are not items: see SpecialEggs.

const KINDS := ["seed", "ingredient", "toy", "decor", "tool", "mineral", "belonging", "artefact"]
const KIND_LABELS := {
	"seed": "Seeds", "ingredient": "Ingredients", "toy": "Toys", "decor": "Decorations", "tool": "Tools",
	"mineral": "Minerals", "belonging": "Lost belongings", "artefact": "Artefacts",
}
## What finds do back home, for the scrapbook and the unpacking message.
const KIND_USES := {
	"seed": "Plant them in the curiosity bed beside the garden.",
	"ingredient": "Unpacked into the pantry: tasty treats and stews.",
	"toy": "Set out on the curiosity shelf; creatures love to play with them.",
	"decor": "Displayed around the homestead.",
	"tool": "Fitted at the curiosity shelf to improve a care station.",
	"mineral": "Materials for station improvements at the curiosity shelf.",
	"belonging": "Someone in the village may be missing this...",
	"artefact": "A collector would love to see this.",
}

const ITEMS := {
	# seeds: grow unusual food in the curiosity bed
	"sunroot_seeds": {"name": "Sunroot seeds", "kind": "seed", "rarity": 1, "color": Color(0.98, 0.72, 0.22), "crop": "sunroot", "where": ["woods", "village"],
		"blurb": "Grows a stubby golden root that is warm to the touch."},
	"glowberry_seeds": {"name": "Glowberry seeds", "kind": "seed", "rarity": 1, "color": Color(0.45, 0.85, 0.95), "crop": "glowberry", "where": ["hollow", "caverns"],
		"blurb": "The berries glow faintly at dusk. Creatures adore them."},
	"moonbean_seeds": {"name": "Moonbean seeds", "kind": "seed", "rarity": 1, "color": Color(0.82, 0.8, 0.98), "crop": "moonbean", "where": ["hollow", "village"],
		"blurb": "Pale beans said to bring the sweetest dreams."},
	"puffcap_spores": {"name": "Puffcap spores", "kind": "seed", "rarity": 0, "color": Color(0.92, 0.5, 0.5), "crop": "puffcap", "where": ["hollow"],
		"blurb": "Plant them and wait for something round and spotty."},
	# ingredients: treats for the pantry
	"wild_berries": {"name": "Wild berries", "kind": "ingredient", "rarity": 0, "color": Color(0.62, 0.2, 0.45), "where": ["woods", "hollow", "village"],
		"blurb": "A sticky handful. One for the basket, one for you."},
	"honeycomb": {"name": "Honeycomb", "kind": "ingredient", "rarity": 1, "color": Color(0.98, 0.76, 0.25), "where": ["woods"],
		"blurb": "The bees left a note: 'take a little, leave a little'."},
	"truffle": {"name": "Truffle", "kind": "ingredient", "rarity": 1, "color": Color(0.36, 0.26, 0.2), "where": ["hollow", "woods"],
		"blurb": "Smells like a damp forest and a fancy restaurant."},
	"glowcap": {"name": "Glowcap", "kind": "ingredient", "rarity": 2, "color": Color(0.4, 0.95, 0.75), "where": ["hollow", "caverns"],
		"blurb": "A mushroom that glows from the inside. Delicious, apparently."},
	"mint_leaves": {"name": "Mint leaves", "kind": "ingredient", "rarity": 0, "color": Color(0.5, 0.85, 0.55), "where": ["woods", "village"],
		"blurb": "Fresh and cool. Makes any stew taste like a sunny morning."},
	"spice_bundle": {"name": "Spice bundle", "kind": "ingredient", "rarity": 0, "color": Color(0.85, 0.4, 0.2), "where": ["village"],
		"blurb": "Tied with string by somebody very particular."},
	# toys
	"spinning_top": {"name": "Spinning top", "kind": "toy", "rarity": 0, "color": Color(0.9, 0.35, 0.35), "where": ["village"],
		"blurb": "Spins for ages. Creatures watch it, utterly hypnotised."},
	"feather_wand": {"name": "Feather wand", "kind": "toy", "rarity": 1, "color": Color(0.7, 0.55, 0.95), "where": ["woods", "village"],
		"blurb": "Swish it and see who pounces first."},
	"bouncy_puffball": {"name": "Bouncy puffball", "kind": "toy", "rarity": 1, "color": Color(0.95, 0.75, 0.85), "where": ["hollow"],
		"blurb": "A dried puffball that bounces like a dream."},
	# decorations
	"fairy_lantern": {"name": "Fairy lantern", "kind": "decor", "rarity": 1, "color": Color(1.0, 0.86, 0.5), "where": ["woods", "hollow"],
		"blurb": "Lights itself at dusk. Nobody knows how."},
	"mossy_gnome": {"name": "Mossy gnome", "kind": "decor", "rarity": 1, "color": Color(0.85, 0.3, 0.25), "where": ["woods"],
		"blurb": "He has clearly been standing in that wood for a long time."},
	"crystal_windchime": {"name": "Crystal windchime", "kind": "decor", "rarity": 2, "color": Color(0.7, 0.9, 1.0), "where": ["caverns"],
		"blurb": "Plays a different tune every breeze."},
	"bunting": {"name": "Patchwork bunting", "kind": "decor", "rarity": 0, "color": Color(0.95, 0.6, 0.4), "where": ["village"],
		"blurb": "Instant celebration. Just add string."},
	"mushroom_lamp": {"name": "Mushroom lamp", "kind": "decor", "rarity": 1, "color": Color(0.95, 0.45, 0.6), "where": ["hollow"],
		"blurb": "A small mushroom that glows warm pink. Very cosy."},
	"wicker_bird": {"name": "Wicker bird", "kind": "decor", "rarity": 0, "color": Color(0.78, 0.6, 0.38), "where": ["village", "woods"],
		"blurb": "Hand-woven, a little lopsided, perfectly charming."},
	# tools: improve a station
	"golden_trowel": {"name": "Golden trowel", "kind": "tool", "rarity": 2, "color": Color(0.98, 0.82, 0.3), "where": ["woods"],
		"blurb": "Plants seem to grow faster just from being near it."},
	"copper_kettle": {"name": "Copper kettle", "kind": "tool", "rarity": 1, "color": Color(0.85, 0.5, 0.3), "where": ["village"],
		"blurb": "Makes stews heartier. Whistles in tune."},
	# minerals: station improvement materials
	"amber": {"name": "Amber", "kind": "mineral", "rarity": 1, "color": Color(0.98, 0.65, 0.2), "where": ["woods", "caverns"],
		"blurb": "Warm sunlight, frozen in a pebble."},
	"geode": {"name": "Geode", "kind": "mineral", "rarity": 1, "color": Color(0.6, 0.45, 0.85), "where": ["caverns", "hollow"],
		"blurb": "Plain on the outside, a tiny purple cave inside."},
	"moonstone": {"name": "Moonstone", "kind": "mineral", "rarity": 2, "color": Color(0.85, 0.9, 1.0), "where": ["caverns"],
		"blurb": "Cool and calm, with a pale shimmer."},
	"glowquartz": {"name": "Glowquartz", "kind": "mineral", "rarity": 0, "color": Color(0.45, 0.95, 0.9), "where": ["caverns"],
		"blurb": "A sliver of crystal that never quite stops glowing."},
	"river_pebble": {"name": "Wishing pebble", "kind": "mineral", "rarity": 0, "color": Color(0.7, 0.72, 0.75), "where": ["woods", "village", "caverns"],
		"blurb": "Smooth as soap, with a hole right through it."},
	# lost belongings: villagers want them back
	"lost_spectacles": {"name": "Round spectacles", "kind": "belonging", "rarity": 1, "color": Color(0.75, 0.6, 0.3), "where": [],
		"blurb": "Somebody is squinting very hard somewhere."},
	"tiny_boot": {"name": "Tiny boot", "kind": "belonging", "rarity": 0, "color": Color(0.5, 0.32, 0.22), "where": ["woods", "hollow", "village"],
		"blurb": "Just one. The other one is still out there."},
	"pocket_watch": {"name": "Pocket watch", "kind": "belonging", "rarity": 1, "color": Color(0.9, 0.78, 0.4), "where": ["hollow", "caverns", "village"],
		"blurb": "Stopped at a quarter past teatime."},
	"knitted_scarf": {"name": "Knitted scarf", "kind": "belonging", "rarity": 0, "color": Color(0.85, 0.35, 0.45), "where": ["woods", "village"],
		"blurb": "Long enough for three necks."},
	"toy_sailboat": {"name": "Toy sailboat", "kind": "belonging", "rarity": 1, "color": Color(0.35, 0.6, 0.85), "where": ["caverns", "woods"],
		"blurb": "Ran aground a long way from any pond."},
	# artefacts: for the collector
	"ancient_egg_cup": {"name": "Ancient egg cup", "kind": "artefact", "rarity": 2, "color": Color(0.85, 0.75, 0.55), "where": ["caverns", "hollow"],
		"blurb": "Far too big for any egg you have seen. So far."},
	"carved_totem": {"name": "Carved totem", "kind": "artefact", "rarity": 1, "color": Color(0.6, 0.42, 0.3), "where": ["woods", "hollow"],
		"blurb": "Three creatures stacked on top of each other, grinning."},
	"fossil_shell": {"name": "Fossil shell", "kind": "artefact", "rarity": 1, "color": Color(0.82, 0.78, 0.7), "where": ["caverns"],
		"blurb": "Once part of something very old and very small."},
	"star_chart": {"name": "Star chart", "kind": "artefact", "rarity": 2, "color": Color(0.3, 0.35, 0.65), "where": ["village", "caverns"],
		"blurb": "Some of these constellations look like eggs."},
}

## Relative weight of each rarity in a random roll.
const RARITY_WEIGHT := [10.0, 4.0, 1.2]
const RARITY_NAMES := ["", "Uncommon find", "Rare find"]


static func info(id: String) -> Dictionary:
	return ITEMS.get(id, {"name": id.capitalize(), "kind": "decor", "rarity": 0, "color": Color.WHITE, "where": [], "blurb": ""})


static func item_name(id: String) -> String:
	return str(info(id)["name"])


static func kind_of(id: String) -> String:
	return str(info(id)["kind"])


static func rarity(id: String) -> int:
	return int(info(id)["rarity"])


static func is_rare(id: String) -> bool:
	return rarity(id) >= 2


## Items that can turn up at random in a destination.
static func pool(dest: String) -> Array:
	var out := []
	for id: String in ITEMS:
		if dest in ITEMS[id]["where"]:
			out.append(id)
	out.sort()
	return out


## A random find for a discovery spot. `luck` (0..1) shifts the odds a
## little towards uncommon and rare things.
static func roll(dest: String, rng: RandomNumberGenerator, luck := 0.0) -> String:
	var ids := pool(dest)
	if ids.is_empty():
		return "river_pebble"
	var total := 0.0
	var weights := []
	for id: String in ids:
		var r := rarity(id)
		var w: float = RARITY_WEIGHT[r] * (1.0 + luck * float(r))
		weights.append(w)
		total += w
	var x := rng.randf() * total
	for i in ids.size():
		x -= float(weights[i])
		if x <= 0.0:
			return ids[i]
	return ids[ids.size() - 1]


## "3 wild berries" / "a geode".
static func describe(id: String, count := 1) -> String:
	var nm := item_name(id).to_lower()
	if count == 1:
		var first := nm.substr(0, 1)
		return ("an " if first in ["a", "e", "i", "o", "u"] else "a ") + nm
	return "%d %s" % [count, nm]
