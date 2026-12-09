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

const NAMES := ["Pip", "Bramble", "Mochi", "Tuffet", "Bun", "Pebble", "Noodle", "Clover", "Fig", "Sprout", "Puddle",
	"Wobble", "Dumpling", "Juniper", "Pickle", "Bean", "Toffee", "Marble", "Biscuit", "Nettle", "Quince", "Moss"]


static func info(id: String) -> Dictionary:
	return DATA.get(id, DATA["fluffle"])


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
