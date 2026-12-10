class_name Species
extends RefCounted
## The three original creature species of Milestone 002. Pure data; the
## look is built by CreatureModel from `id`. Appetite multiplies how fast
## needs drain; gait drives the walk animation; voice names the sound set.

const IDS := ["fluffle", "snootle", "moomph"]

const DATA := {
	"fluffle": {
		"name": "Fluffle",
		"blurb": "A round puff of feathers with tiny wings and a big heart. Hops everywhere.",
		"gait": "hop",
		"appetite": {"hunger": 0.9, "thirst": 1.0, "rest": 1.15},
		"speed": 1.15,
		"body": Color(0.99, 0.86, 0.76),
		"accent": Color(0.78, 0.7, 0.98),
		"detail": Color(0.98, 0.62, 0.3),
		"voice_pitch": 1.0,
	},
	"snootle": {
		"name": "Snootle",
		"blurb": "A long, wiggly lizard with a trumpet for a nose. Honks when excited.",
		"gait": "waddle",
		"appetite": {"hunger": 1.0, "thirst": 1.3, "rest": 0.9},
		"speed": 1.0,
		"body": Color(0.38, 0.72, 0.7),
		"accent": Color(0.99, 0.86, 0.45),
		"detail": Color(0.98, 0.52, 0.5),
		"voice_pitch": 1.0,
	},
	"moomph": {
		"name": "Moomph",
		"blurb": "A mossy, flower-topped mound on stumpy legs. Gentle, slow and always peckish.",
		"gait": "stomp",
		"appetite": {"hunger": 1.3, "thirst": 0.85, "rest": 1.0},
		"speed": 0.8,
		"body": Color(0.52, 0.68, 0.36),
		"accent": Color(0.96, 0.72, 0.85),
		"detail": Color(0.45, 0.32, 0.22),
		"voice_pitch": 1.0,
	},
}

## Milestone 004 crossbreeds. Never sold or found as plain eggs; they come
## from families made on expeditions and from rare special eggs.
const HYBRID_IDS := ["mossfluff", "bloomsnoot", "flutternoot"]
const HYBRIDS := {
	"mossfluff": {
		"name": "Mossfluff", "parents": ["fluffle", "moomph"], "voice": "fluffle",
		"blurb": "A feathery puff grown over with soft moss, with a flower for a crest. Hops, slowly, and smells of rain.",
		"gait": "hop", "appetite": {"hunger": 1.1, "thirst": 0.9, "rest": 1.1}, "speed": 0.95,
		"body": Color(0.86, 0.9, 0.7), "accent": Color(0.66, 0.82, 0.55), "detail": Color(0.58, 0.42, 0.28), "voice_pitch": 0.9,
	},
	"bloomsnoot": {
		"name": "Bloomsnoot", "parents": ["moomph", "snootle"], "voice": "snootle",
		"blurb": "A long, wiggly gardener with flowers along its back and one in its trumpet. Honks very softly.",
		"gait": "waddle", "appetite": {"hunger": 1.15, "thirst": 1.05, "rest": 0.95}, "speed": 0.9,
		"body": Color(0.5, 0.7, 0.5), "accent": Color(0.98, 0.82, 0.6), "detail": Color(0.5, 0.36, 0.26), "voice_pitch": 0.9,
	},
	"flutternoot": {
		"name": "Flutternoot", "parents": ["fluffle", "snootle"], "voice": "fluffle",
		"blurb": "A round fluff with big fluttering wings and a little trumpet nose. Toots when it lands.",
		"gait": "hop", "appetite": {"hunger": 0.95, "thirst": 1.15, "rest": 1.0}, "speed": 1.1,
		"body": Color(0.96, 0.9, 0.78), "accent": Color(0.55, 0.8, 0.82), "detail": Color(0.96, 0.6, 0.38), "voice_pitch": 1.1,
	},
}

const NAMES := ["Pip", "Bramble", "Mochi", "Tuffet", "Bun", "Pebble", "Noodle", "Clover", "Fig", "Sprout", "Puddle",
	"Wobble", "Dumpling", "Juniper", "Pickle", "Bean", "Toffee", "Marble", "Biscuit", "Nettle", "Quince", "Moss"]


static func info(id: String) -> Dictionary:
	if HYBRIDS.has(id):
		return HYBRIDS[id]
	return DATA.get(id, DATA["fluffle"])


static func is_hybrid(id: String) -> bool:
	return HYBRIDS.has(id)


static func all_ids() -> Array:
	return IDS + HYBRID_IDS


## Which species' sound set a creature uses (hybrids borrow a parent's).
static func voice_of(id: String) -> String:
	return str(info(id).get("voice", id)) if HYBRIDS.has(id) else id


static func display_name(id: String) -> String:
	return info(id).get("name", id.capitalize())


static func random_id(rng: RandomNumberGenerator) -> String:
	return IDS[rng.randi() % IDS.size()]


static func random_name(rng: RandomNumberGenerator, used: Array = []) -> String:
	for i in 20:
		var n: String = NAMES[rng.randi() % NAMES.size()]
		if not n in used:
			return n
	return NAMES[rng.randi() % NAMES.size()]
