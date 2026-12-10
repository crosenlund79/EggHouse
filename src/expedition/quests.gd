class_name Quests
extends RefCounted
## Small, cosy, data-driven errands (Milestone 004). No timers, no failure:
## a quest is offered by a villager, stays open as long as it takes and is
## handed in by talking to them again. Objectives:
##   {"type": "bring", "item": id, "count": n}        hand over finds
##   {"type": "bring_kind", "kind": k, "count": n}    any finds of a kind
##   {"type": "befriend", "dest": id or "", "count": n} make wild friends
## Rewards (any of): acorns, items {id: n}, egg (special kind), unlock (a
## destination), know (a breeding pair), cart (a special egg kind the egg
## cart may sell from now on).
## State lives in Collection.quests: qid -> "active" | "done".

const QUESTS := {
	"fern_berries": {
		"npc": "fern", "title": "Berry Census",
		"offer": "I'm counting every berry in these woods for my book. Well, I was, until I ate the sample. Could you bring me three wild berries?",
		"remind": "Three wild berries, please! They grow along the paths. Try not to eat them. I failed.",
		"thanks": "Splendid! Fourteen thousand and three. Take these glowberry seeds: they shine at dusk.",
		"needs": [{"type": "bring", "item": "wild_berries", "count": 3}],
		"reward": {"acorns": 12, "items": {"glowberry_seeds": 2}},
	},
	"fern_honey": {
		"npc": "fern", "title": "A Sticky Situation", "after": "fern_berries",
		"offer": "The bees here make honey that tastes of moss and moonlight. I need one honeycomb for my pressed-flower glue.",
		"remind": "One honeycomb! The bees are friendly. Mostly. Just hum politely.",
		"thanks": "Lovely and sticky! Here, my old golden trowel. Plants grow faster when it's near. Science!",
		"needs": [{"type": "bring", "item": "honeycomb", "count": 1}],
		"reward": {"acorns": 10, "items": {"golden_trowel": 1}},
	},
	"pemberton_specs": {
		"npc": "pemberton", "title": "Lost Spectacles",
		"offer": "Hm? Who's there? I've lost my spectacles somewhere by the little bridge, and everything is a lovely green blur.",
		"remind": "Still blurry over here. By the bridge, I think. Or a bush. Or the bridge.",
		"thanks": "Aha! Faces! Trees! You! As thanks: my field notes mention a hollow of giant mushrooms. It's on your map now.",
		"needs": [{"type": "bring", "item": "lost_spectacles", "count": 1}],
		"reward": {"acorns": 15, "unlock": "hollow", "know": "fluffle+moomph"},
	},
	"pemberton_friend": {
		"npc": "pemberton", "title": "A Shy Friend", "after": "pemberton_specs",
		"offer": "I study wild creatures, but they all run from my notebook. Could you befriend one? Sit quietly, greet it gently, offer a snack.",
		"remind": "Patience is the trick. Shy creatures warm up if you visit them more than once.",
		"thanks": "Remarkable! You have a gift. Here is a page of my breeding notes, and a little something for your purse.",
		"needs": [{"type": "befriend", "dest": "", "count": 1}],
		"reward": {"acorns": 20, "know": "moomph+snootle"},
	},
	"morel_truffles": {
		"npc": "morel", "title": "Truffle Trouble",
		"offer": "Shh! The truffles can hear us. I need two of them for the Hollow's soup festival. Will you sniff some out?",
		"remind": "Two truffles. They hide near the roots of the biggest mushrooms. Shh!",
		"thanks": "Magnificent! Smell that! Take some puffcap spores and my spare mushroom lamp.",
		"needs": [{"type": "bring", "item": "truffle", "count": 2}],
		"reward": {"acorns": 12, "items": {"puffcap_spores": 2, "mushroom_lamp": 1}},
	},
	"morel_glowcap": {
		"npc": "morel", "title": "Something That Glows", "after": "morel_truffles",
		"offer": "Legend says a glowcap grows somewhere around here. If you find one, I'll trade you something truly special.",
		"remind": "A glowcap glows from the inside. You can't miss it. Well, you can. I have, for years.",
		"thanks": "At last! It's even glowier than the legends. This egg was found under my oldest mushroom. It's yours.",
		"needs": [{"type": "bring", "item": "glowcap", "count": 1}],
		"reward": {"acorns": 10, "egg": "wildbloom"},
	},
	"mabel_pebbles": {
		"npc": "mabel", "title": "A Fair Swap",
		"offer": "Wishing pebbles! Everyone wants them, nobody finds them. Bring me two and I'll swap you my best copper kettle.",
		"remind": "Two wishing pebbles, the ones with holes in. Riverbanks and paths are your best bet, dear.",
		"thanks": "A pleasure doing business! Your stews will be heartier than ever. And from now on I'll tell the egg seller about Sunstone eggs.",
		"needs": [{"type": "bring", "item": "river_pebble", "count": 2}],
		"reward": {"acorns": 8, "items": {"copper_kettle": 1, "spice_bundle": 1}, "cart": "sunstone"},
	},
	"turnip_roots": {
		"npc": "turnip", "title": "Roots of Wisdom",
		"offer": "In my day we grew sunroots as big as your head. Bring an old man some mint leaves and I'll share my last seeds.",
		"remind": "Mint leaves, two of them. Grows wild, likes the shade. Like me.",
		"thanks": "Ahh, that smell takes me back. Sunroot seeds for you. Plant them in good soil and talk to them kindly.",
		"needs": [{"type": "bring", "item": "mint_leaves", "count": 2}],
		"reward": {"acorns": 8, "items": {"sunroot_seeds": 2, "moonbean_seeds": 1}},
	},
	"curio_artefact": {
		"npc": "curio", "title": "Bits of the Past",
		"offer": "I collect the curious and the ancient. Bring me any artefact, and I'll give you something from my archive: an old map.",
		"remind": "Any artefact will do: a carving, a fossil, anything old and wonderful.",
		"thanks": "Exquisite! As promised: a map of the Crystal Caverns. Mind the drips.",
		"needs": [{"type": "bring_kind", "kind": "artefact", "count": 1}],
		"reward": {"acorns": 20, "unlock": "caverns"},
	},
	"curio_lost": {
		"npc": "curio", "title": "Lost and Found", "after": "curio_artefact",
		"offer": "The villagers keep losing things. Return two lost belongings to my lost-and-found box and I'll part with a rare egg.",
		"remind": "Two lost belongings. A boot, a watch, a scarf... people are so careless. Bless them.",
		"thanks": "The box is full again! Here, a Twilight egg. It hums at night.",
		"needs": [{"type": "bring_kind", "kind": "belonging", "count": 2}],
		"reward": {"acorns": 15, "egg": "twilight", "items": {"crystal_windchime": 1}},
	},
	"opaline_quartz": {
		"npc": "opaline", "title": "Glow for the Nursery",
		"offer": "My egg nursery is running out of light. Two pieces of glowquartz would keep the little ones cosy.",
		"remind": "Glowquartz grows in clusters near the pools. Two will do, dear keepers.",
		"thanks": "The nursery glows again! Take this Frostborn egg. And my notes on Fluffles and Snootles.",
		"needs": [{"type": "bring", "item": "glowquartz", "count": 2}],
		"reward": {"acorns": 15, "egg": "frostborn", "know": "fluffle+snootle"},
	},
	"opaline_lights": {
		"npc": "opaline", "title": "Lights in the Dark", "after": "opaline_quartz",
		"offer": "The lumikins here are terribly shy. Make friends with one, and I'll trust you with my most precious egg.",
		"remind": "Approach the lumikins slowly. Greet them. Visit again. They remember kindness.",
		"thanks": "It glows brighter around you. Here: a Celestial egg. It came from very far away.",
		"needs": [{"type": "befriend", "dest": "caverns", "count": 1}],
		"reward": {"acorns": 15, "egg": "celestial"},
	},
}


static func info(qid: String) -> Dictionary:
	return QUESTS.get(qid, {})


static func status(c: Collection, qid: String) -> String:
	return str(c.quests.get(qid, ""))


static func for_npc(npc: String) -> Array:
	var out := []
	for qid: String in QUESTS:
		if QUESTS[qid]["npc"] == npc:
			out.append(qid)
	out.sort_custom(func(a: String, b: String) -> bool: return QUESTS[a].has("after") == false and QUESTS[b].has("after"))
	return out


## The quest this villager is busy with, or the next one they could offer.
static func current_for(c: Collection, npc: String) -> String:
	for qid: String in for_npc(npc):
		if status(c, qid) == "active":
			return qid
	for qid: String in for_npc(npc):
		if status(c, qid) == "" and (not QUESTS[qid].has("after") or status(c, QUESTS[qid]["after"]) == "done"):
			return qid
	return ""


static func befriended_total(c: Collection, dest: String) -> int:
	if dest != "":
		return int(c.befriended.get(dest, 0))
	var n := 0
	for d: String in c.befriended:
		if not d.contains(":"):   # "place:species" keys hold trust memories, not counts
			n += int(c.befriended[d])
	return n


static func need_met(c: Collection, need: Dictionary) -> bool:
	var n := int(need.get("count", 1))
	match str(need.get("type", "")):
		"bring":
			return c.count(str(need["item"])) >= n
		"bring_kind":
			return c.count_kind(str(need["kind"])) >= n
		"befriend":
			return befriended_total(c, str(need.get("dest", ""))) >= n
	return false


static func can_complete(c: Collection, qid: String) -> bool:
	if status(c, qid) != "active":
		return false
	for need: Dictionary in info(qid).get("needs", []):
		if not need_met(c, need):
			return false
	return true


## "Wild berries 1/3" for the bag panel and the scrapbook.
static func progress_text(c: Collection, qid: String) -> String:
	var parts := []
	for need: Dictionary in info(qid).get("needs", []):
		var n := int(need.get("count", 1))
		match str(need.get("type", "")):
			"bring":
				parts.append("%s %d/%d" % [Loot.item_name(need["item"]), mini(c.count(need["item"]), n), n])
			"bring_kind":
				parts.append("%s %d/%d" % [Loot.KIND_LABELS.get(need["kind"], need["kind"]), mini(c.count_kind(need["kind"]), n), n])
			"befriend":
				var where := " in %s" % Destinations.display_name(need["dest"]) if str(need.get("dest", "")) != "" else ""
				parts.append("Wild friends%s %d/%d" % [where, mini(befriended_total(c, str(need.get("dest", ""))), n), n])
	return ", ".join(parts)


static func accept(c: Collection, qid: String) -> bool:
	if status(c, qid) != "" or not QUESTS.has(qid):
		return false
	c.quests[qid] = "active"
	return true


## Hands the quest in: takes the items and applies collection rewards.
## Returns the reward dictionary (acorns and eggs are paid out by the caller).
static func complete(c: Collection, qid: String) -> Dictionary:
	if not can_complete(c, qid):
		return {}
	var q := info(qid)
	for need: Dictionary in q.get("needs", []):
		match str(need.get("type", "")):
			"bring":
				c.take(str(need["item"]), int(need.get("count", 1)))
			"bring_kind":
				c.take_kind(str(need["kind"]), int(need.get("count", 1)))
	c.quests[qid] = "done"
	var r: Dictionary = q.get("reward", {})
	var items: Dictionary = r.get("items", {})
	for id: String in items:
		c.add_bag(id, int(items[id]))
	if r.has("unlock"):
		c.unlock(str(r["unlock"]))
	if r.has("know"):
		c.learn(str(r["know"]))
	if r.has("cart") and not str(r["cart"]) in c.cart_special:
		c.cart_special.append(str(r["cart"]))
	c.note("quest", "Helped with \"%s\"." % q.get("title", qid))
	return r


static func active(c: Collection) -> Array:
	var out := []
	for qid: String in c.quests:
		if c.quests[qid] == "active":
			out.append(qid)
	out.sort()
	return out
