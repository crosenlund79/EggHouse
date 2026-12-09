class_name Economy
extends Node
## The homestead's shared purse (acorns) and its upgrade levels. One per
## world; the host owns it and mirrors it to a guest. Prices, rewards and
## fees live in Balance. Nothing here can ever leave the gardeners stuck:
## fees never take more than you have and the cheapest egg is always
## available on credit.

signal changed
signal earned(amount: int, reason: String)

const NAMES := {
	"greenhouse": "Greenhouse heating",
	"bedding": "Insulated nest",
	"garden": "Vegetable garden",
	"watering": "Watering gear",
	"kitchen": "Food prep station",
	"playground": "Creature playground",
	"sleeping": "Sleeping nook",
	"tools": "Tool rack",
}
## What each level adds (index = level - 1).
const EFFECTS := {
	"greenhouse": ["A thermostat stove: the greenhouse settles at a perfect, egg-friendly warmth.", "Double glazing: warms up much faster, even in frost."],
	"bedding": ["A wool lining: the nest holds warmth better and stays clean longer.", "A quilted canopy: very cosy, and the bedding barely gets dirty."],
	"garden": ["A compost frame: every bed gives one more vegetable and grows faster.", "Cold frames and a scarecrow: even bigger harvests, even faster."],
	"watering": ["A bigger bucket: two more pours per trip to the well.", "A rain barrel with sprinklers: the beds water themselves slowly."],
	"kitchen": ["A spice rack: meals are more filling and the pantry holds more.", "A bigger stove: cooking is quick and the pantry is roomy."],
	"playground": ["A scratching post the creature uses on its own.", "A tunnel to scamper through.", "A swing: endless fun, even when you're busy."],
	"sleeping": ["A night lantern: sleep in bed is more restful.", "A snug roof: deep, restoring sleep, and fewer naps in odd places."],
	"tools": ["Tool hooks: the tinker's recovery service is cheaper and lost tools come back sooner.", "A tool bell: lost or stolen tools come home almost at once."],
}

static var instance: Economy

var acorns := Balance.START_ACORNS
var lifetime := 0
var levels := {}


func _init() -> void:
	name = "Economy"
	instance = self
	for k in Balance.UPGRADE_COSTS:
		levels[k] = 0


func _exit_tree() -> void:
	if instance == self:
		instance = null


## Upgrade level of `id` in the running world (0 when there is none).
static func lvl(id: String) -> int:
	return int(instance.levels.get(id, 0)) if instance else 0


func max_level(id: String) -> int:
	return (Balance.UPGRADE_COSTS.get(id, []) as Array).size()


func next_price(id: String) -> int:
	var costs: Array = Balance.UPGRADE_COSTS.get(id, [])
	var l := int(levels.get(id, 0))
	return int(costs[l]) if l < costs.size() else -1


func can_afford(amount: int) -> bool:
	return acorns >= amount


func earn(amount: int, reason := "") -> void:
	if amount <= 0:
		return
	acorns += amount
	lifetime += amount
	earned.emit(amount, reason)
	changed.emit()


## Pays if possible; returns false (and changes nothing) otherwise.
func spend(amount: int) -> bool:
	if amount < 0 or acorns < amount:
		return false
	acorns -= amount
	changed.emit()
	return true


## A fee that never takes more than you have. Returns what was taken.
func fee(amount: int) -> int:
	var took := mini(amount, acorns)
	acorns -= took
	if took > 0:
		changed.emit()
	return took


## Buys the next level of an upgrade. Returns "" on success or a reason.
func buy_upgrade(id: String) -> String:
	if not levels.has(id):
		return "unknown"
	var price := next_price(id)
	if price < 0:
		return "That's already as good as it gets."
	if not spend(price):
		return "Not enough acorns yet (%d needed, %d in the purse)." % [price, acorns]
	levels[id] = int(levels[id]) + 1
	changed.emit()
	return ""


func set_level(id: String, l: int) -> void:
	levels[id] = clampi(l, 0, max_level(id))
	changed.emit()


# --- save / mirror ----------------------------------------------------------------
func to_dict() -> Dictionary:
	return {"acorns": acorns, "lifetime": lifetime, "levels": levels.duplicate()}


func from_dict(d: Dictionary) -> void:
	acorns = int(d.get("acorns", acorns))
	lifetime = int(d.get("lifetime", lifetime))
	var lv: Dictionary = d.get("levels", {})
	for k: String in lv:
		if levels.has(k):
			levels[k] = clampi(int(lv[k]), 0, max_level(k))
	changed.emit()


func net_state() -> Dictionary:
	return to_dict()


func net_apply(d: Dictionary) -> void:
	var before := to_dict()
	var had := acorns
	from_dict(d)
	if before != to_dict():
		if acorns > had:
			earned.emit(acorns - had, "")
		changed.emit()
