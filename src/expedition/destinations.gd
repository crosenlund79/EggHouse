class_name Destinations
extends RefCounted
## The four expedition destinations (Milestone 004). Pure data: names, map
## hints, how each one is unlocked, its look (sky, light, fog), its terrain
## shape, who lives there and what can be found. DestinationWorld builds the
## place from this; the world map and the scrapbook read the texts.

const IDS := ["woods", "hollow", "caverns", "village"]

const DATA := {
	"woods": {
		"name": "Whispering Woods",
		"blurb": "A dense, mossy woodland of winding paths, little bridges and hidden clearings. Wild creatures roam here.",
		"hint": "Rustling treetops beyond the north hills.",
		"unlock": "",
		"map": Vector2(0.27, 0.3),
		"icon": Color(0.36, 0.6, 0.32),
		"sky": [Color(0.42, 0.6, 0.62), Color(0.82, 0.86, 0.72)],
		"background": Color(0.0, 0.0, 0.0),
		"sun": [0.95, Color(1.0, 0.92, 0.72), -48.0, -30.0],
		"ambient": [0.8, Color(0.78, 0.9, 0.78)],
		"fog": [Color(0.7, 0.8, 0.7), 0.0035],
		"saturation": 1.08,
		"glow": 0.55,
		"terrain": {"a": 17.0, "b": 13.5, "n": 3.2, "seed": 101, "hill": 0.55, "edge": 0.7,
			"grass": [Color(0.24, 0.42, 0.18), Color(0.36, 0.54, 0.22)], "path": Color(0.5, 0.42, 0.3), "earth": Color(0.36, 0.25, 0.16)},
		"wild": ["fluffle", "snootle"],
		"critter": "bristlepuff",
		"npcs": ["fern", "pemberton"],
		"eggs": ["wildbloom", "sunstone"],
		"egg_chance": 0.3,
		"ambience": "amb_woods",
	},
	"hollow": {
		"name": "Mushroom Hollow",
		"blurb": "Oversized, colourful mushrooms, curious little inhabitants and a softly magical light.",
		"hint": "Researchers whisper of a hollow where mushrooms grow taller than cottages.",
		"unlock": "Unlocked by helping someone in the Whispering Woods.",
		"map": Vector2(0.7, 0.24),
		"icon": Color(0.86, 0.42, 0.5),
		"sky": [Color(0.55, 0.45, 0.72), Color(0.98, 0.78, 0.7)],
		"background": Color(0.0, 0.0, 0.0),
		"sun": [0.85, Color(1.0, 0.82, 0.78), -36.0, 40.0],
		"ambient": [0.95, Color(0.95, 0.82, 0.95)],
		"fog": [Color(0.88, 0.76, 0.9), 0.004],
		"saturation": 1.22,
		"glow": 0.8,
		"terrain": {"a": 16.0, "b": 13.0, "n": 2.6, "seed": 202, "hill": 0.75, "edge": 0.9,
			"grass": [Color(0.34, 0.46, 0.3), Color(0.5, 0.58, 0.34)], "path": Color(0.62, 0.5, 0.42), "earth": Color(0.42, 0.28, 0.24)},
		"wild": ["moomph", "fluffle"],
		"critter": "bristlepuff",
		"npcs": ["morel"],
		"eggs": ["twilight", "wildbloom"],
		"egg_chance": 0.35,
		"ambience": "amb_hollow",
	},
	"caverns": {
		"name": "Crystal Caverns",
		"blurb": "Glowing crystals, still underground pools and bioluminescent plants. The strangest eggs rest here.",
		"hint": "An old map shows tunnels full of light deep under the hills.",
		"unlock": "Unlocked by a collector's old map in the Wandering Village.",
		"map": Vector2(0.78, 0.72),
		"icon": Color(0.45, 0.7, 0.95),
		"sky": [Color(0.04, 0.05, 0.12), Color(0.1, 0.12, 0.22)],
		"background": Color(0.035, 0.04, 0.09),
		"sun": [0.22, Color(0.6, 0.7, 1.0), -70.0, -20.0],
		"ambient": [0.35, Color(0.45, 0.55, 0.9)],
		"fog": [Color(0.1, 0.13, 0.26), 0.006],
		"saturation": 1.15,
		"glow": 1.1,
		"terrain": {"a": 15.5, "b": 12.5, "n": 2.4, "seed": 303, "hill": 0.5, "edge": 1.1,
			"grass": [Color(0.22, 0.24, 0.3), Color(0.3, 0.33, 0.4)], "path": Color(0.38, 0.38, 0.44), "earth": Color(0.24, 0.24, 0.3)},
		"wild": ["snootle"],
		"critter": "lumikin",
		"npcs": ["opaline"],
		"eggs": ["frostborn", "celestial", "prismatic"],
		"egg_chance": 0.55,
		"ambience": "amb_caverns",
	},
	"village": {
		"name": "Wandering Village",
		"blurb": "A miniature village of crooked cottages, market stalls and eccentric folk with errands to share.",
		"hint": "Smoke from cosy chimneys over the southern meadow.",
		"unlock": "",
		"map": Vector2(0.32, 0.74),
		"icon": Color(0.9, 0.62, 0.35),
		"sky": [Color(0.4, 0.62, 0.9), Color(0.96, 0.88, 0.76)],
		"background": Color(0.0, 0.0, 0.0),
		"sun": [1.4, Color(1.0, 0.9, 0.74), -40.0, -40.0],
		"ambient": [0.9, Color(0.95, 0.88, 0.8)],
		"fog": [Color(0.86, 0.85, 0.88), 0.002],
		"saturation": 1.1,
		"glow": 0.55,
		"terrain": {"a": 17.0, "b": 13.0, "n": 4.0, "seed": 404, "hill": 0.35, "edge": 0.6,
			"grass": [Color(0.38, 0.56, 0.24), Color(0.52, 0.66, 0.28)], "path": Color(0.66, 0.58, 0.44), "earth": Color(0.47, 0.31, 0.19)},
		"wild": ["moomph"],
		"critter": "bristlepuff",
		"npcs": ["mabel", "turnip", "curio"],
		"eggs": ["sunstone"],
		"egg_chance": 0.1,
		"ambience": "amb_village",
	},
}


static func info(id: String) -> Dictionary:
	return DATA.get(id, DATA["woods"])


static func display_name(id: String) -> String:
	return str(info(id).get("name", id.capitalize()))


## Destinations known from the start (the others are unlocked by quests).
static func starting_unlocked() -> Array:
	var out := []
	for id in IDS:
		if str(DATA[id]["unlock"]) == "":
			out.append(id)
	return out
