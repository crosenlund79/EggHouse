class_name Collection
extends RefCounted
## Everything the keepers have found, learned and unlocked beyond the garden
## (Milestone 004). One shared record: the host owns it, saves it with the
## homestead and mirrors it to the guest. No complicated inventory: the
## expedition bag is a simple list of counts that is unpacked at home.

var items := {}            # id -> count at the homestead (unpacked finds)
var bag := {}              # id -> count in the shared expedition bag
var bag_eggs: Array = []   # egg records found on this trip
var eggs: Array = []       # egg records resting on the storage shelf at home
var unlocked: Array = []   # destination ids that can be visited
var visited := {}          # destination id -> number of visits
var quests := {}           # quest id -> "active" | "done"
var know: Array = []       # breeding notes learned (pair keys)
var species_seen := {}     # species id -> "wild" | "hatched"
var eggs_found := {}       # special egg kind (or "bred") -> count
var spots_found := {}      # handcrafted discovery spot id -> true
var met := {}              # npc id -> true
var journal: Array = []      # memorable moments: {"kind", "text", "date"}
var reunions := {}         # released creature name -> times met again
var improvements: Array = []   # fitted station improvement ids
var cart_special: Array = []   # special egg kinds the egg cart may now offer
var befriended := {}       # destination id -> wild creatures befriended
var finds := {}            # item id -> total ever found (scrapbook)


## Station improvements fitted at home (mirrors `improvements` for the
## simulation hooks: Incubation, GardenPlot).
static var fitted: Array = []


func _init() -> void:
	unlocked = Destinations.starting_unlocked()


# --- counting and taking ----------------------------------------------------------
func add_bag(id: String, n := 1) -> void:
	bag[id] = int(bag.get(id, 0)) + n
	finds[id] = int(finds.get(id, 0)) + n


func add_home(id: String, n := 1) -> void:
	items[id] = int(items.get(id, 0)) + n
	finds[id] = int(finds.get(id, 0)) + n


## Bag and home together: quests accept either.
func count(id: String) -> int:
	return int(bag.get(id, 0)) + int(items.get(id, 0))


func count_kind(kind: String) -> int:
	var n := 0
	for id: String in Loot.ITEMS:
		if Loot.kind_of(id) == kind:
			n += count(id)
	return n


## Takes up to n (bag first); returns how many were taken.
func take(id: String, n := 1) -> int:
	var got := 0
	for store: Dictionary in [bag, items]:
		while got < n and int(store.get(id, 0)) > 0:
			store[id] = int(store[id]) - 1
			got += 1
		if int(store.get(id, 0)) <= 0:
			store.erase(id)
	return got


func take_kind(kind: String, n := 1) -> Array:
	var taken := []
	var ids: Array = Loot.ITEMS.keys()
	ids.sort()
	for id: String in ids:
		while taken.size() < n and Loot.kind_of(id) == kind and count(id) > 0:
			take(id, 1)
			taken.append(id)
	return taken


func bag_size() -> int:
	var n := bag_eggs.size()
	for id: String in bag:
		n += int(bag[id])
	return n


func is_unlocked(dest: String) -> bool:
	return dest in unlocked


func unlock(dest: String) -> bool:
	if dest in unlocked or not dest in Destinations.IDS:
		return false
	unlocked.append(dest)
	return true


func note(kind: String, text: String) -> void:
	journal.append({"kind": kind, "text": text, "date": Time.get_date_string_from_system()})
	while journal.size() > 60:
		journal.pop_front()


func learn(pair: String) -> bool:
	if pair in know:
		return false
	know.append(pair)
	return true


func see_species(id: String, how := "wild") -> void:
	if species_seen.get(id, "") != "hatched":
		species_seen[id] = how


## Back home: finds go where they belong. Returns what was unpacked.
## {"items": {id: n}, "eggs": n}
func unpack() -> Dictionary:
	var out := {"items": bag.duplicate(), "eggs": bag_eggs.size()}
	for id: String in bag:
		items[id] = int(items.get(id, 0)) + int(bag[id])
	bag.clear()
	for e in bag_eggs:
		eggs.append(e)
	bag_eggs.clear()
	return out


# --- save / network ---------------------------------------------------------------
func to_dict() -> Dictionary:
	return {
		"items": items.duplicate(), "bag": bag.duplicate(), "bag_eggs": bag_eggs.duplicate(true), "eggs": eggs.duplicate(true),
		"unlocked": unlocked.duplicate(), "visited": visited.duplicate(), "quests": quests.duplicate(), "know": know.duplicate(),
		"species_seen": species_seen.duplicate(), "eggs_found": eggs_found.duplicate(), "spots_found": spots_found.duplicate(),
		"met": met.duplicate(), "log": journal.duplicate(true), "reunions": reunions.duplicate(), "improvements": improvements.duplicate(),
		"cart_special": cart_special.duplicate(), "befriended": befriended.duplicate(), "finds": finds.duplicate(),
	}


func from_dict(d: Dictionary) -> void:
	items = d.get("items", {}).duplicate()
	bag = d.get("bag", {}).duplicate()
	bag_eggs = d.get("bag_eggs", []).duplicate(true)
	eggs = d.get("eggs", []).duplicate(true)
	unlocked = d.get("unlocked", Destinations.starting_unlocked()).duplicate()
	for id in Destinations.starting_unlocked():
		if not id in unlocked:
			unlocked.append(id)
	visited = d.get("visited", {}).duplicate()
	quests = d.get("quests", {}).duplicate()
	know = d.get("know", []).duplicate()
	species_seen = d.get("species_seen", {}).duplicate()
	eggs_found = d.get("eggs_found", {}).duplicate()
	spots_found = d.get("spots_found", {}).duplicate()
	met = d.get("met", {}).duplicate()
	journal = d.get("log", []).duplicate(true)
	reunions = d.get("reunions", {}).duplicate()
	improvements = d.get("improvements", []).duplicate()
	cart_special = d.get("cart_special", []).duplicate()
	befriended = d.get("befriended", {}).duplicate()
	finds = d.get("finds", {}).duplicate()
