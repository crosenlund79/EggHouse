class_name EggCart
extends Node3D
## The egg cart by the gate: three eggs on straw cushions. The cheapest is a
## full mystery; the dearer ones come with the egg seller's word on what is
## inside (the species, then also its temperament), so acorns buy a choice.
## Once the nest is empty, a gardener buys one and rolls it home.
## If the purse can't cover even the cheapest egg, that one is on credit, so
## the homestead can never get stuck.

signal buy_requested(slot: int, by: Node)

const SLOTS := 3

var resolver: AssetResolver
## [{price, hue, scale, species, trait, sold}] per slot ("" = unknown).
var offers: Array = []
var open_for_sale := false
## Milestone 004: special egg kinds the seller can now order (from errands).
var special_kinds: Array = []
var _eggs: Array[MeshInstance3D] = []
var _tags: Array[Label3D] = []
var _rng := RandomNumberGenerator.new()


func build(res: AssetResolver) -> void:
	name = "EggCart"
	resolver = res
	var k := MeshKit.new()
	k.jitter = 0.03
	var wood := Color(0.62, 0.42, 0.28)
	var wood_dark := wood.darkened(0.25)
	# cart bed, wheels, handles and a striped awning on posts
	k.add_box(MeshKit.xf_at(Vector3(0, 0.62, 0)), Vector3(2.6, 0.16, 1.1), wood, 0.04)
	k.add_box(MeshKit.xf_at(Vector3(0, 0.78, 0.52)), Vector3(2.6, 0.22, 0.07), wood_dark, 0.02)
	k.add_box(MeshKit.xf_at(Vector3(0, 0.78, -0.52)), Vector3(2.6, 0.22, 0.07), wood_dark, 0.02)
	for sx in [-1.0, 1.0]:
		k.add_torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(sx * 0.85, 0.36, 0.62)), 0.3, 0.05, wood_dark, 14, 5)
		k.add_cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(sx * 0.85, 0.36, 0.62)), 0.07, 0.07, 0.1, 8, wood)
		k.add_torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(sx * 0.85, 0.36, -0.62)), 0.3, 0.05, wood_dark, 14, 5)
		k.add_stick(Vector3(sx * 1.25, 0.6, 0.45), Vector3(sx * 1.25, 2.05, 0.45), 0.04, 0.035, wood_dark)
		k.add_stick(Vector3(sx * 1.25, 0.6, -0.45), Vector3(sx * 1.25, 2.05, -0.45), 0.04, 0.035, wood_dark)
	k.add_stick(Vector3(-1.3, 0.62, 0.3), Vector3(-2.0, 0.35, 0.3), 0.035, 0.03, wood)
	k.add_stick(Vector3(-1.3, 0.62, -0.3), Vector3(-2.0, 0.35, -0.3), 0.035, 0.03, wood)
	for i in 8:
		var col := Color(0.95, 0.88, 0.78) if i % 2 == 0 else Color(0.88, 0.45, 0.42)
		var x0 := -1.35 + i * (2.7 / 8.0)
		k.add_quad(Transform3D(), Vector3(x0, 2.05, -0.62), Vector3(x0 + 2.7 / 8.0, 2.05, -0.62), Vector3(x0 + 2.7 / 8.0, 2.2, 0.0), Vector3(x0, 2.2, 0.0), col)
		k.add_quad(Transform3D(), Vector3(x0, 2.2, 0.0), Vector3(x0 + 2.7 / 8.0, 2.2, 0.0), Vector3(x0 + 2.7 / 8.0, 2.05, 0.62), Vector3(x0, 2.05, 0.62), col)
		k.add_quad(Transform3D(), Vector3(x0 + 2.7 / 8.0, 2.05, 0.62), Vector3(x0, 2.05, 0.62), Vector3(x0, 1.9, 0.66), Vector3(x0 + 2.7 / 8.0, 1.9, 0.66), col.darkened(0.08))
	# straw cushions
	for i in SLOTS:
		var x := -0.8 + i * 0.8
		k.add_blob(MeshKit.xf_at(Vector3(x, 0.74, 0.0)), Vector3(0.33, 0.08, 0.33), Color(0.93, 0.8, 0.45), 1, 0.25, i)
	BuildUtil.mesh_node(self, k, Materials.world(), "CartMesh")
	var body := BuildUtil.static_body(self, "CartBody")
	BuildUtil.box_collider(body, MeshKit.xf_at(Vector3(0, 0.55, 0)), Vector3(2.7, 0.5, 1.2))
	# sign
	var sign_label := Label3D.new()
	sign_label.text = "Eggs for sale"
	sign_label.font_size = 52
	sign_label.outline_size = 10
	sign_label.modulate = Color(0.45, 0.25, 0.18)
	sign_label.outline_modulate = Color(0.98, 0.93, 0.82)
	sign_label.pixel_size = 0.006
	sign_label.position = Vector3(0, 2.38, 0.0)
	sign_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(sign_label)
	var shell_tex := res.get_texture("egg_shell") if res else null
	for i in SLOTS:
		var x := -0.8 + i * 0.8
		var mi := MeshInstance3D.new()
		var ek := MeshKit.new()
		ek.jitter = 0.0
		ek.add_lathe(Transform3D(), Egg.profile(18), 24, Color.WHITE)
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/egg.gdshader")
		if shell_tex:
			mat.set_shader_parameter("shell_tex", shell_tex)
		mi.mesh = ek.commit(mat)
		mi.position = Vector3(x, 0.78 + Egg.LENGTH * 0.27, 0.0)
		mi.rotation = Vector3(0.0, 0.3 * i, 0.12 * (i - 1))
		mi.scale = Vector3.ONE * 0.55
		add_child(mi)
		_eggs.append(mi)
		var tag := Label3D.new()
		tag.font_size = 30
		tag.outline_size = 8
		tag.modulate = Color(0.4, 0.26, 0.2)
		tag.outline_modulate = Color(1, 0.97, 0.9)
		tag.pixel_size = 0.0042
		tag.no_depth_test = true
		tag.render_priority = 2
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position = Vector3(x, 1.36 + (0.24 if i == 1 else 0.0), 0.3)
		add_child(tag)
		_tags.append(tag)
		var slot := i
		var it := Interactable.attach(self, Vector3(x, 0.8, 0.55), 1.1, func(p: Node) -> String: return _action(slot, p), func(p: Node) -> void: buy_requested.emit(slot, p), 1.0)
		it.priority = 0.5
	restock(1)


## A new set of mystery eggs (deterministic per cycle).
func restock(cycle: int) -> void:
	_rng.seed = 7919 * cycle + 13
	offers.clear()
	for i in SLOTS:
		offers.append({
			"price": int(Balance.EGG_PRICES[mini(i, Balance.EGG_PRICES.size() - 1)]),
			"hue": snappedf(_rng.randf(), 0.01),
			"scale": snappedf(_rng.randf_range(0.93, 1.07), 0.01),
			"species": Species.random_id(_rng) if i >= 1 else "",
			"trait": CreatureMind.TRAITS[_rng.randi() % CreatureMind.TRAITS.size()] if i >= 2 else "",
			"sold": false,
		})
	# once unlocked, the dearest slot is sometimes a special egg
	if not special_kinds.is_empty() and _rng.randf() < 0.6:
		var kind: String = special_kinds[_rng.randi() % special_kinds.size()]
		var rec := SpecialEggs.make(kind, _rng, "cart")
		offers[SLOTS - 1] = {"price": int(Balance.EGG_PRICES[Balance.EGG_PRICES.size() - 1]) + 25, "hue": rec["hue"], "scale": rec["scale"],
			"species": rec["species"], "trait": "", "sold": false, "special": kind, "genes": rec["genes"]}
	_refresh()


func cheapest_slot() -> int:
	var best := -1
	for i in offers.size():
		if not offers[i]["sold"] and (best < 0 or int(offers[i]["price"]) < int(offers[best]["price"])):
			best = i
	return best


## The price actually charged: the cheapest egg is free when nothing is affordable.
func price_for(slot: int, purse: int) -> int:
	var price := int(offers[slot]["price"])
	var cheapest := cheapest_slot()
	if cheapest >= 0 and purse < int(offers[cheapest]["price"]) and slot == cheapest:
		return 0
	return price


func mark_sold(slot: int) -> void:
	offers[slot]["sold"] = true
	_refresh()


func egg_position(slot: int) -> Vector3:
	return global_transform * Vector3(-0.8 + slot * 0.8, 0.0, 1.3)


func _action(slot: int, player: Node) -> String:
	if slot >= offers.size() or offers[slot]["sold"]:
		return ""
	if not open_for_sale:
		return "(a mystery egg — the cart sells one once your nest is empty)"
	if not player.held.is_empty():
		return "(put down what you're holding to buy an egg)"
	var purse := Economy.instance.acorns if Economy.instance else 0
	var p := price_for(slot, purse)
	var what := describe(slot)
	if p == 0:
		return "Take this %s on credit (pay nothing now)" % what
	if purse < p:
		return "(the %s costs %d acorns — you have %d)" % [what, p, purse]
	return "Buy the %s · %d acorns" % [what, p]


## "mystery egg", "Moomph egg" or "playful Moomph egg".
func describe(slot: int) -> String:
	var o: Dictionary = offers[slot]
	if str(o.get("special", "")) != "":
		return SpecialEggs.display_name(str(o["special"]))
	var sp := str(o.get("species", ""))
	if sp == "":
		return "mystery egg"
	var tr := str(o.get("trait", ""))
	return ("%s %s egg" % [tr, Species.display_name(sp)]) if tr != "" else "%s egg" % Species.display_name(sp)


func _refresh() -> void:
	if _eggs.size() < SLOTS:
		return  # not built (tests)
	for i in SLOTS:
		var o: Dictionary = offers[i] if i < offers.size() else {}
		var sold: bool = o.get("sold", true)
		_eggs[i].visible = not sold
		_tags[i].visible = not sold
		if sold:
			continue
		var mat := _eggs[i].mesh.surface_get_material(0) as ShaderMaterial
		mat.set_shader_parameter("hue_shift", float(o["hue"]))
		_eggs[i].scale = Vector3.ONE * 0.55 * float(o["scale"])
		var sp := str(o.get("species", ""))
		var head := "mystery" if sp == "" else Species.display_name(sp)
		if str(o.get("trait", "")) != "":
			head = "%s %s" % [str(o["trait"]), head]
		if str(o.get("special", "")) != "":
			head = SpecialEggs.display_name(str(o["special"]))
		_tags[i].text = "%s\n%d acorns" % [head, int(o["price"])]


func _process(_delta: float) -> void:
	# a gentle bob so the eggs look alive
	var t := Time.get_ticks_msec() / 1000.0
	for i in _eggs.size():
		_eggs[i].rotation.z = 0.12 * (i - 1) + sin(t * 0.9 + i * 2.0) * 0.04


# --- save / mirror ----------------------------------------------------------------
func net_state() -> Dictionary:
	return {"o": offers.duplicate(true), "open": open_for_sale}


func net_apply(d: Dictionary) -> void:
	offers = (d.get("o", offers) as Array).duplicate(true)
	open_for_sale = bool(d.get("open", open_for_sale))
	_refresh()
