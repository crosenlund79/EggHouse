class_name Items
extends RefCounted
## Things a gardener can carry, one at a time (no inventory). An item is a
## small Dictionary so it can be sent over the network later:
##   {"kind": "bucket", "water": 0..3}   {"kind": "veg", "veg": "carrot"}
##   {"kind": "meal", "recipe": "...", "value": 0.5, "ingredients": [...]}
##   {"kind": "brush"} {"kind": "scoop", "full": bool} {"kind": "ball"}
##   {"kind": "straw"}

const VEG_KINDS := ["carrot", "cabbage", "lettuce", "tomato", "radish"]
const VEG_COLORS := {
	"carrot": Color(0.95, 0.52, 0.18), "cabbage": Color(0.55, 0.78, 0.42), "lettuce": Color(0.66, 0.88, 0.45),
	"tomato": Color(0.92, 0.25, 0.18), "radish": Color(0.88, 0.3, 0.45),
	"sunroot": Color(0.98, 0.74, 0.25), "glowberry": Color(0.45, 0.85, 0.95), "moonbean": Color(0.82, 0.8, 0.98), "puffcap": Color(0.92, 0.5, 0.5),
}
## Milestone 004: unusual crops grown from expedition seeds.
const EXOTIC_VEG := ["sunroot", "glowberry", "moonbean", "puffcap"]
const LEAF := Color(0.36, 0.66, 0.28)


static func label(item: Dictionary) -> String:
	match item.get("kind", ""):
		"bucket":
			var w := int(item.get("water", 0))
			return "bucket of water" if w > 0 else "empty bucket"
		"veg":
			return str(item.get("veg", "vegetable"))
		"meal":
			return str(item.get("recipe", "meal"))
		"scoop":
			return "full scoop" if item.get("full", false) else "scoop"
		"straw":
			return "armful of straw"
	return str(item.get("kind", "thing"))


static func is_food(item: Dictionary) -> bool:
	return item.get("kind", "") in ["veg", "meal"]


static func food_value(item: Dictionary) -> float:
	if item.get("kind", "") == "meal":
		return float(item.get("value", Balance.MEAL_SIMPLE))
	if item.get("kind", "") == "veg":
		return Balance.RAW_VEG_VALUE
	return 0.0


static func food_contains(item: Dictionary, veg: String) -> bool:
	if item.get("kind", "") == "veg":
		return item.get("veg", "") == veg
	if item.get("kind", "") == "meal":
		return veg in item.get("ingredients", [])
	return false


## A meal from 1-2 ingredients in the pot.
## Food prep upgrade: meals are more filling.
static func _prep() -> float:
	return 1.0 + 0.15 * Economy.lvl("kitchen")


static func cook(ingredients: Array) -> Dictionary:
	if ingredients.is_empty():
		return {}
	var first: String = ingredients[0]
	if ingredients.size() == 1:
		return {"kind": "meal", "recipe": "%s mash" % first, "value": Balance.MEAL_SIMPLE * _prep(), "ingredients": ingredients.duplicate()}
	if ingredients[0] == ingredients[1]:
		return {"kind": "meal", "recipe": "hearty %s stew" % first, "value": Balance.MEAL_HEARTY * _prep(), "ingredients": ingredients.duplicate()}
	return {"kind": "meal", "recipe": "garden stew", "value": Balance.MEAL_GARDEN * _prep(), "ingredients": ingredients.duplicate()}


static func make_visual(item: Dictionary) -> Node3D:
	var k := MeshKit.new()
	k.jitter = 0.03
	match item.get("kind", ""):
		"bucket":
			bucket_mesh(k, int(item.get("water", 0)) > 0)
		"veg":
			veg_mesh(k, str(item.get("veg", "carrot")), Transform3D(), 1.0)
		"meal":
			k.add_lathe(Transform3D(), [Vector2(0.06, 0.0), Vector2(0.15, 0.03), Vector2(0.19, 0.11), Vector2(0.18, 0.12)], 14, Color(0.78, 0.55, 0.34), Callable(), true, false)
			var stew := Color(0.85, 0.55, 0.3)
			var ing: Array = item.get("ingredients", [])
			if not ing.is_empty():
				stew = VEG_COLORS.get(ing[0], stew).lerp(Color(0.8, 0.6, 0.35), 0.4)
			k.add_cylinder(MeshKit.xf_at(Vector3(0, 0.095, 0)), 0.165, 0.165, 0.02, 14, stew)
			for i in 4:
				var a := TAU * i / 4.0 + 0.4
				var c: Color = VEG_COLORS.get(ing[i % ing.size()] if not ing.is_empty() else "carrot", Color.ORANGE)
				k.add_blob(MeshKit.xf_at(Vector3(cos(a) * 0.07, 0.115, sin(a) * 0.07)), Vector3(0.035, 0.02, 0.035), c, 0, 0.0)
		"brush":
			k.add_box(MeshKit.xf_at(Vector3(0, 0.03, 0)), Vector3(0.24, 0.06, 0.11), Color(0.62, 0.42, 0.26), 0.02)
			for i in 12:
				k.add_box(MeshKit.xf_at(Vector3(-0.09 + (i % 6) * 0.036, -0.02, -0.025 + (i / 6) * 0.05)), Vector3(0.02, 0.05, 0.02), Color(0.95, 0.88, 0.7), 0.0)
			k.add_stick(Vector3(0.12, 0.05, 0), Vector3(0.3, 0.1, 0), 0.025, 0.02, Color(0.62, 0.42, 0.26), 6)
		"scoop":
			k.add_stick(Vector3(0, 0.02, -0.05), Vector3(0, 0.12, 0.45), 0.02, 0.02, Color(0.6, 0.42, 0.26), 6)
			k.add_box(MeshKit.xf_at(Vector3(0, 0.01, -0.15)), Vector3(0.24, 0.03, 0.24), Color(0.6, 0.62, 0.65), 0.02)
			if item.get("full", false):
				k.add_blob(MeshKit.xf_at(Vector3(0, 0.07, -0.15)), Vector3(0.09, 0.06, 0.09), Color(0.42, 0.3, 0.2), 1, 0.15)
		"ball":
			ball_mesh(k, 0.18)
		"straw":
			for i in 7:
				k.add_blob(MeshKit.xf_at(Vector3((i % 3 - 1) * 0.1, 0.05 + (i / 3) * 0.06, ((i * 7) % 3 - 1) * 0.06)), Vector3(0.16, 0.06, 0.1), Color(0.93, 0.8, 0.45).darkened(randf() * 0.12), 1, 0.3, i)
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(Materials.world())
	var root := Node3D.new()
	root.add_child(mi)
	return root


static func bucket_mesh(k: MeshKit, full: bool) -> void:
	k.add_lathe(Transform3D(), [Vector2(0.13, 0.0), Vector2(0.16, 0.26)], 12, Color(0.6, 0.42, 0.26), Callable(), true, false)
	for y in [0.05, 0.21]:
		k.add_torus(MeshKit.xf_at(Vector3(0, y, 0)), 0.13 + y * 0.12, 0.012, Color(0.45, 0.46, 0.5), 12, 4)
	k.add_torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.26, 0)), 0.16, 0.008, Color(0.45, 0.46, 0.5), 12, 3, PI)
	if full:
		k.add_cylinder(MeshKit.xf_at(Vector3(0, 0.22, 0)), 0.15, 0.15, 0.01, 12, Color(0.5, 0.78, 0.9))


static func ball_mesh(k: MeshKit, r: float) -> void:
	k.add_blob(Transform3D(), Vector3(r, r, r), Color(0.95, 0.35, 0.3), 2, 0.0, 0, 0.0, 0.0, func(n: Vector3, _wp: Vector3) -> Color:
		return Color(0.98, 0.92, 0.7) if absf(n.y) < 0.28 else (Color(0.95, 0.35, 0.3) if n.y > 0 else Color(0.35, 0.6, 0.85)))


static func veg_mesh(k: MeshKit, veg: String, xf: Transform3D, s: float) -> void:
	var c: Color = VEG_COLORS.get(veg, Color.ORANGE)
	match veg:
		"carrot":
			k.add_lathe(xf * Transform3D(Basis().scaled(Vector3.ONE * s), Vector3.ZERO), [Vector2(0.0, -0.22), Vector2(0.05, -0.05), Vector2(0.06, 0.06), Vector2(0.0, 0.08)], 8, c)
			for i in 3:
				k.add_stick(xf * (Vector3(0, 0.07, 0) * s), xf * (Vector3((i - 1) * 0.05, 0.2, (i % 2) * 0.03) * s), 0.012 * s, 0.006 * s, LEAF, 4)
		"tomato":
			k.add_blob(xf * MeshKit.xf_at(Vector3.ZERO, 0.0, Vector3.ONE * s), Vector3(0.09, 0.075, 0.09), c, 1, 0.05)
			k.add_blob(xf * MeshKit.xf_at(Vector3(0, 0.07 * s, 0), 0.0, Vector3.ONE * s), Vector3(0.05, 0.012, 0.05), LEAF, 0, 0.3)
		"radish":
			k.add_blob(xf * MeshKit.xf_at(Vector3.ZERO, 0.0, Vector3.ONE * s), Vector3(0.07, 0.08, 0.07), c, 1, 0.05)
			for i in 3:
				k.add_blob(xf * MeshKit.xf_at(Vector3((i - 1) * 0.04, 0.14, 0) * s, 0.0, Vector3.ONE * s), Vector3(0.03, 0.07, 0.012), LEAF, 0, 0.1)
		"sunroot":
			k.add_blob(xf * MeshKit.xf_at(Vector3.ZERO, 0.4, Vector3.ONE * s), Vector3(0.11, 0.08, 0.08), c, 1, 0.3, 5)
			k.add_blob(xf * MeshKit.xf_at(Vector3(0.07, -0.02, 0.03) * s, 0.0, Vector3.ONE * s), Vector3(0.06, 0.05, 0.05), c.darkened(0.1), 1, 0.3, 6)
			k.add_stick(xf * (Vector3(0, 0.05, 0) * s), xf * (Vector3(0, 0.18, 0) * s), 0.012 * s, 0.006 * s, LEAF, 4)
		"glowberry":
			for i in 5:
				var a := TAU * i / 5.0
				var gc := c
				gc.a = 0.6
				k.add_blob(xf * MeshKit.xf_at(Vector3(cos(a) * 0.05, (i % 2) * 0.03, sin(a) * 0.05) * s, 0.0, Vector3.ONE * s), Vector3.ONE * 0.04, gc, 1, 0.0)
		"moonbean":
			k.add_blob(xf * MeshKit.xf_at(Vector3.ZERO, 0.0, Vector3.ONE * s, Vector3(0, 0, 0.5)), Vector3(0.05, 0.13, 0.04), c, 1, 0.05)
		"puffcap":
			k.add_cylinder(xf * MeshKit.xf_at(Vector3(0, -0.06, 0) * s, 0.0, Vector3.ONE * s), 0.03, 0.025, 0.08, 8, Color(0.96, 0.93, 0.86))
			k.add_lathe(xf * MeshKit.xf_at(Vector3(0, 0.02, 0) * s, 0.0, Vector3.ONE * s), [Vector2(0.09, 0), Vector2(0.08, 0.04), Vector2(0.0, 0.08)], 10, c, Callable(), true, false)
		_:
			k.add_blob(xf * MeshKit.xf_at(Vector3.ZERO, 0.0, Vector3.ONE * s), Vector3(0.12, 0.1, 0.12), c, 1, 0.18, VEG_KINDS.find(veg))
			k.add_blob(xf * MeshKit.xf_at(Vector3(0, 0.03, 0) * s, 0.0, Vector3.ONE * s), Vector3(0.13, 0.06, 0.13), c.darkened(0.12), 1, 0.25, 3)
