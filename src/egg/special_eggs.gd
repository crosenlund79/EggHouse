class_name SpecialEggs
extends RefCounted
## The six glowing special eggs (Milestone 004) and the "egg record" used
## for stored, found and bred eggs. Pure data and rolls; Egg draws the look.
##
## Egg record (a plain Dictionary, saved and sent over the network):
##   {"egg": kind or "" (plain/wild nest egg), "species": id, "genes": {...},
##    "hue": float, "scale": float, "trait": "", "from": "where it came from",
##    "inc": {...} incubation progress if it was rested mid-way}
## The species inside is never shown before hatching.
##
## Incubation differences: `shift` moves the ideal temperature band (°C);
## `comfort` scales how much the nest and company matter.

const IDS := ["sunstone", "twilight", "frostborn", "celestial", "wildbloom", "prismatic"]

const KINDS := {
	"sunstone": {
		"name": "Sunstone egg", "glow": Color(1.0, 0.72, 0.25), "base": Color(1.0, 0.86, 0.55), "pattern": 1, "hue": 0.08,
		"shift": 4.0, "comfort": 1.0, "particles": "sparks",
		"hint": "Loves real warmth: keep it toasty in the greenhouse.",
		"clue": "Warm as a hearthstone, with golden rays across the shell.",
		"pool": ["fluffle", "mossfluff", "fluffle"], "variant": "Sunlit",
	},
	"twilight": {
		"name": "Twilight egg", "glow": Color(0.62, 0.45, 1.0), "base": Color(0.42, 0.36, 0.62), "pattern": 2, "hue": 0.7,
		"shift": -2.0, "comfort": 1.6, "particles": "motes",
		"hint": "Shy and dreamy: it grows best snug in the nest with company close by.",
		"clue": "Deep violet, freckled with tiny stars.",
		"pool": ["snootle", "flutternoot", "snootle"], "variant": "Dusky",
	},
	"frostborn": {
		"name": "Frostborn egg", "glow": Color(0.6, 0.9, 1.0), "base": Color(0.82, 0.93, 1.0), "pattern": 3, "hue": 0.55,
		"shift": -9.0, "comfort": 1.0, "particles": "flakes",
		"hint": "Prefers it cool: keep it out of the greenhouse; a dip now and then is welcome.",
		"clue": "Icy blue facets that never seem to melt.",
		"pool": ["snootle", "flutternoot"], "variant": "Frosted",
	},
	"celestial": {
		"name": "Celestial egg", "glow": Color(1.0, 0.92, 0.6), "base": Color(0.96, 0.95, 1.0), "pattern": 4, "hue": 0.15,
		"shift": 0.0, "comfort": 1.3, "particles": "stars",
		"hint": "Calm and patient: ordinary warmth, plenty of attention.",
		"clue": "Pearly white, traced with golden constellations.",
		"pool": ["mossfluff", "bloomsnoot", "flutternoot"], "variant": "Starry",
	},
	"wildbloom": {
		"name": "Wildbloom egg", "glow": Color(0.95, 0.55, 0.75), "base": Color(0.72, 0.9, 0.6), "pattern": 5, "hue": 0.3,
		"shift": 1.0, "comfort": 1.2, "particles": "petals",
		"hint": "A garden egg: warm, well fed and resting in the nest.",
		"clue": "Leafy green, with little flowers blooming on the shell.",
		"pool": ["moomph", "bloomsnoot", "mossfluff"], "variant": "Blossoming",
	},
	"prismatic": {
		"name": "Prismatic egg", "glow": Color(0.85, 0.7, 1.0), "base": Color(0.95, 0.95, 0.98), "pattern": 6, "hue": 0.0,
		"shift": 0.0, "comfort": 1.0, "particles": "rainbow",
		"hint": "Rarest of all. Treat it like any egg, and expect anything.",
		"clue": "Shimmers every colour at once as you walk around it.",
		"pool": ["fluffle", "snootle", "moomph", "mossfluff", "bloomsnoot", "flutternoot"], "variant": "Prismatic",
	},
}

## Shell glow colour per kind for the egg shader's `special_pattern`.
static func info(kind: String) -> Dictionary:
	return KINDS.get(kind, {})


static func is_special(kind: String) -> bool:
	return KINDS.has(kind)


static func display_name(kind: String) -> String:
	if KINDS.has(kind):
		return str(KINDS[kind]["name"])
	return "Speckled egg"


## A freshly found special egg: what hatches is decided now, kept secret.
static func make(kind: String, rng: RandomNumberGenerator, from := "") -> Dictionary:
	var k := info(kind)
	var pool: Array = k.get("pool", Species.IDS)
	var sp: String = pool[rng.randi() % pool.size()]
	var genes := {"glow": k.get("glow", Color.WHITE), "variant": str(k.get("variant", "")), "tint": rng.randf_range(-0.05, 0.05)}
	match kind:
		"twilight", "celestial":
			genes["pattern"] = "stars"
			genes["pcol"] = (k["glow"] as Color).lightened(0.3)
		"wildbloom":
			genes["pattern"] = "spots"
			genes["pcol"] = Color(0.98, 0.7, 0.82)
		"frostborn":
			genes["temp"] = "cool"
			genes["pattern"] = "stripes"
			genes["pcol"] = Color(0.85, 0.95, 1.0)
		"sunstone":
			genes["temp"] = "warm"
			genes["pattern"] = "stripes"
			genes["pcol"] = Color(1.0, 0.82, 0.4)
		"prismatic":
			genes["prism"] = true
			genes["pattern"] = "swirl"
			genes["pcol"] = Color(0.7, 0.9, 1.0)
	return {"egg": kind, "species": sp, "genes": genes, "hue": float(k.get("hue", 0.0)), "scale": rng.randf_range(0.98, 1.06), "trait": "", "from": from}


static func record_label(rec: Dictionary) -> String:
	var kind := str(rec.get("egg", ""))
	if kind == "bred":
		return "Family egg"
	return display_name(kind)


## How this egg likes to be incubated (shown on the storage shelf).
static func care_hint(rec: Dictionary) -> String:
	var kind := str(rec.get("egg", ""))
	if KINDS.has(kind):
		return str(KINDS[kind]["hint"])
	return "An ordinary, cosy egg: warm, fed and loved."


static func glow_of(rec: Dictionary) -> Color:
	var kind := str(rec.get("egg", ""))
	if KINDS.has(kind):
		return KINDS[kind]["glow"]
	var g: Variant = rec.get("genes", {}).get("glow", null)
	return g if g is Color else Color(0, 0, 0, 0)
