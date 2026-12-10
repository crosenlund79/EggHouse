class_name Breeding
extends RefCounted
## Friendly crossbreeding (Milestone 004). No genetics: a short table of
## compatible pairs, a few readable compatibility factors and a controlled,
## slightly random inheritance of looks and temperament.
##
## A parent is described by a plain Dictionary:
##   {"name", "species", "stage" (0..3), "trait", "happy" (0..1),
##    "trust" (0..1, how much the wild one trusts the keepers),
##    "warmth" (0..1 facet), "genes" {...}, "favourite"}
## Encounters are always voluntary and gentle; nobody is harmed or removed.

const HYBRIDS := {
	"fluffle+moomph": {"child": "mossfluff", "envs": ["hollow", "woods"]},
	"moomph+snootle": {"child": "bloomsnoot", "envs": ["woods", "hollow"]},
	"fluffle+snootle": {"child": "flutternoot", "envs": ["village", "caverns", "woods"]},
}
const MIN_SCORE := 0.5
const SURPRISE_CHANCE := 0.12     # a hybrid pair sometimes gives a parent's species
const RARE_VARIATION_CHANCE := 0.1


static func pair_key(a: String, b: String) -> String:
	var l := [a, b]
	l.sort()
	return "%s+%s" % [l[0], l[1]]


## The species two parents would have together ("" = they never pair).
static func child_species(a: String, b: String) -> String:
	if a == b:
		return a
	var k := pair_key(a, b)
	if HYBRIDS.has(k):
		return HYBRIDS[k]["child"]
	# a hybrid with one of its own parent species keeps the hybrid line
	for key: String in HYBRIDS:
		var h: Dictionary = HYBRIDS[key]
		var parents := key.split("+")
		if (a == h["child"] and b in parents) or (b == h["child"] and a in parents):
			return h["child"]
	return ""


## Where a pairing feels most at home (same-species pairs are happy anywhere).
static func favoured_places(a: String, b: String) -> Array:
	if a == b:
		return Destinations.IDS.duplicate()
	var child := child_species(a, b)
	for key: String in HYBRIDS:
		if HYBRIDS[key]["child"] == child:
			return HYBRIDS[key]["envs"]
	return []


## Can these two become a family here? {ok, score, child, reasons}
static func evaluate(a: Dictionary, b: Dictionary, dest: String) -> Dictionary:
	var sa := str(a.get("species", ""))
	var sb := str(b.get("species", ""))
	var na := str(a.get("name", "Your creature"))
	var child := child_species(sa, sb)
	var reasons: Array[String] = []
	var out := {"ok": false, "score": 0.0, "child": child, "reasons": reasons}
	if child == "":
		reasons.append("They sniff each other politely, but a %s and a %s are just not each other's sort." % [Species.display_name(sa), Species.display_name(sb)])
		return out
	if int(a.get("stage", 0)) < 2 or int(b.get("stage", 0)) < 2:
		reasons.append("%s is still a little young for that kind of friendship." % (na if int(a.get("stage", 0)) < 2 else "The wild one"))
		return out
	var happy := float(a.get("happy", 0.0))
	if happy < 0.45:
		reasons.append("%s isn't feeling their best today. A happy, well-fed creature makes friends more easily." % na)
		return out
	var trust := float(b.get("trust", 0.0))
	if trust < 0.6:
		reasons.append("The wild one is still too shy. Spend some time with it, and maybe offer a snack.")
		return out
	var score := 0.5
	var ta := str(a.get("trait", ""))
	var tb := str(b.get("trait", ""))
	if ta != "" and ta == tb:
		score += 0.15
		reasons.append("Two %s souls: they get along famously." % ta)
	elif [ta, tb].has("timid") and [ta, tb].has("mischievous"):
		score -= 0.15
		reasons.append("The timid one finds the other a bit much.")
	elif [ta, tb].has("playful") and [ta, tb].has("lazy"):
		score -= 0.05
	score += (happy - 0.5) * 0.4
	score += (trust - 0.6) * 0.5
	var places := favoured_places(sa, sb)
	if dest in places:
		score += 0.12
	else:
		score -= 0.15
		reasons.append("They seem a little unsettled here. %s might suit them better." % Destinations.display_name(places[0]) if not places.is_empty() else "They seem a little unsettled here.")
	var wa := float(a.get("warmth", 0.5))
	var wb := float(b.get("warmth", 0.5))
	if absf(wa - wb) > 0.55:
		score -= 0.08
		reasons.append("One loves the warmth, the other the cold. They'll need to compromise.")
	out["score"] = score
	out["ok"] = score >= MIN_SCORE
	if not out["ok"] and reasons.is_empty():
		reasons.append("They play together for a while, but nothing more comes of it today.")
	return out


## The egg the new family leaves behind (an egg record, see SpecialEggs).
static func offspring(a: Dictionary, b: Dictionary, rng: RandomNumberGenerator, dest := "") -> Dictionary:
	var sa := str(a.get("species", "fluffle"))
	var sb := str(b.get("species", "fluffle"))
	var child := child_species(sa, sb)
	if child == "":
		child = sa
	if child != sa and child != sb and rng.randf() < SURPRISE_CHANCE:
		child = sa if rng.randf() < 0.5 else sb
	var ga: Dictionary = a.get("genes", {})
	var gb: Dictionary = b.get("genes", {})
	var genes := {}
	genes["tint"] = lerpf(float(ga.get("tint", 0.0)), float(gb.get("tint", 0.0)), rng.randf()) + rng.randf_range(-0.04, 0.04)
	var from_a := rng.randf() < 0.5
	var pg: Dictionary = ga if from_a else gb
	if str(pg.get("pattern", "")) != "":
		genes["pattern"] = pg["pattern"]
		genes["pcol"] = pg.get("pcol", Color(1, 1, 1))
	elif rng.randf() < 0.35:
		genes["pattern"] = ["spots", "stripes"][rng.randi() % 2]
		genes["pcol"] = Color.from_hsv(rng.randf(), 0.35, 0.98)
	for g in [ga, gb]:
		if g.get("glow", null) is Color and rng.randf() < 0.6:
			genes["glow"] = g["glow"]
		if bool(g.get("horns", false)) and rng.randf() < 0.5:
			genes["horns"] = true
	# a rare, unexpected variation: identical parents never guarantee identical young
	if rng.randf() < RARE_VARIATION_CHANCE:
		match rng.randi() % 3:
			0:
				genes["glow"] = Color.from_hsv(rng.randf(), 0.5, 1.0)
				genes["variant"] = "Glimmering"
			1:
				genes["horns"] = true
				genes["variant"] = "Little-horned"
			2:
				genes["tuft"] = true
				genes["variant"] = "Tufted"
	var roll := rng.randf()
	genes["trait"] = str(a.get("trait", "")) if roll < 0.4 else (str(b.get("trait", "")) if roll < 0.8 else "")
	var warm := float(a.get("warmth", 0.5)) if rng.randf() < 0.5 else float(b.get("warmth", 0.5))
	if warm > 0.62:
		genes["temp"] = "warm"
	elif warm < 0.38:
		genes["temp"] = "cool"
	var fav := str(a.get("favourite", "")) if rng.randf() < 0.5 else str(b.get("favourite", ""))
	if fav != "":
		genes["fav"] = fav
	var na := str(a.get("name", ""))
	var nb := str(b.get("name", "a wild %s" % Species.display_name(sb).to_lower()))
	return {
		"egg": "bred", "species": child, "genes": genes, "hue": rng.randf_range(0.0, 1.0), "scale": rng.randf_range(0.92, 1.04),
		"trait": str(genes.get("trait", "")), "from": "%s and %s, %s" % [na, nb, Destinations.display_name(dest)] if dest != "" else "%s and %s" % [na, nb],
		"parents": [sa, sb],
	}
