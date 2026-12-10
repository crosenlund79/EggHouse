class_name CreatureLook
extends RefCounted
## Inherited looks on top of a species body (Milestone 004): glowing
## markings, a coat pattern (spots, stripes, stars or a prismatic swirl),
## little horns and a head tuft. Genes come from special eggs and from
## crossbreeding; an empty dictionary leaves the body exactly as before.

## Body ellipsoid (centre is the body pivot) and the top of the head, per
## body plan. Hybrids use the plan they were built on.
const PLANS := {
	"fluffle": {"body": Vector3(0.42, 0.4, 0.4), "horn": Vector3(0.12, 0.32, 0.12), "tuft": Vector3(0, 0.4, -0.04)},
	"snootle": {"body": Vector3(0.28, 0.24, 0.5), "horn": Vector3(0.09, 0.19, -0.02), "tuft": Vector3(0, 0.21, -0.06)},
	"moomph": {"body": Vector3(0.56, 0.42, 0.5), "horn": Vector3(0.26, 0.32, 0.22), "tuft": Vector3(0, 0.44, -0.12)},
}


static func plan_of(species: String) -> String:
	match species:
		"mossfluff", "flutternoot":
			return "fluffle"
		"bloomsnoot":
			return "snootle"
	return species if PLANS.has(species) else "fluffle"


static func apply(m: CreatureModel, genes: Dictionary) -> void:
	if genes.is_empty() or m.body == null:
		return
	var plan: Dictionary = PLANS[plan_of(m.species)]
	var r: Vector3 = plan["body"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(genes.get("tint", 0.0))) + 7
	var pattern := str(genes.get("pattern", ""))
	var pcol: Color = genes.get("pcol", Color(1, 1, 1)) if genes.get("pcol", null) is Color else Color(1, 1, 1)
	var glow: Color = genes.get("glow", Color(0, 0, 0, 0)) if genes.get("glow", null) is Color else Color(0, 0, 0, 0)
	var has_glow := glow.a > 0.0 and glow != Color(0, 0, 0, 0)
	var prism := bool(genes.get("prism", false))
	var k := MeshKit.new()
	var kg := MeshKit.new()
	if pattern != "" or prism:
		_pattern(pattern if not prism else "swirl", r, pcol, glow if has_glow else Color(0, 0, 0, 0), prism, rng, k, kg)
	if has_glow and pattern == "":
		# soft glowing markings along the back and cheeks
		for i in 7:
			var a := lerpf(-0.9, 0.9, i / 6.0)
			var n := Vector3(sin(a) * 0.35, 0.85, cos(a) * 0.4 - 0.3).normalized()
			var c := glow
			c.a = 0.75
			kg.add_blob(MeshKit.xf_at(_surface(n, r)), Vector3(0.045, 0.02, 0.045) * (1.0 + r.x), c, 1, 0.0)
	if not k.is_empty():
		_attach(m.body, k, false)
	if not kg.is_empty():
		_attach(m.body, kg, true)
	if bool(genes.get("horns", false)) and m.head:
		var hk := MeshKit.new()
		var h: Vector3 = plan["horn"]
		for sx in [-1.0, 1.0]:
			var base := Vector3(h.x * sx, h.y, h.z)
			var tip := base + Vector3(sx * 0.05, 0.12, -0.05)
			hk.add_stick(base, tip, 0.035, 0.008, Color(0.96, 0.9, 0.78), 6)
		_attach(m.head, hk, false)
	if bool(genes.get("tuft", false)) and m.head:
		var tk := MeshKit.new()
		var t: Vector3 = plan["tuft"]
		var tc := pcol if pattern != "" else Color(1.0, 0.9, 0.7)
		for i in 5:
			var a := lerpf(-0.6, 0.6, i / 4.0)
			tk.add_stick(t, t + Vector3(sin(a) * 0.08, 0.14 + 0.03 * (2 - absi(i - 2)), -0.04), 0.02, 0.004, tc, 4)
		_attach(m.head, tk, false)


static func _surface(n: Vector3, r: Vector3) -> Vector3:
	return Vector3(n.x * r.x, n.y * r.y, n.z * r.z) * 0.97


static func _pattern(kind: String, r: Vector3, col: Color, glow: Color, prism: bool, rng: RandomNumberGenerator, k: MeshKit, kg: MeshKit) -> void:
	var glowing := glow.a > 0.0 and glow != Color(0, 0, 0, 0)
	match kind:
		"stripes":
			for s in 4:
				var z := lerpf(-0.6, 0.45, s / 3.0)
				for j in 6:
					var a := lerpf(-1.1, 1.1, j / 5.0)
					var n := Vector3(sin(a), cos(a), z).normalized()
					if n.y < 0.0:
						continue
					var c := col
					c.a = 0.6 if glowing else 1.0
					(kg if glowing else k).add_blob(MeshKit.xf_at(_surface(n, r)), Vector3(0.05, 0.016, 0.03) * (1.0 + r.x), c, 1, 0.0)
		"stars":
			for i in 9:
				var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.1, 1.0), rng.randf_range(-1, 0.6)).normalized()
				var c := col
				c.a = 0.9
				var p := _surface(n, r)
				for a in 4:
					var d := Vector3(cos(a * PI * 0.5), 0, sin(a * PI * 0.5)) * 0.03
					kg.add_blob(MeshKit.xf_at(p + d), Vector3(0.022, 0.012, 0.022), c, 0, 0.0)
				kg.add_blob(MeshKit.xf_at(p), Vector3(0.03, 0.015, 0.03), c, 0, 0.0)
		"swirl":
			for i in 22:
				var t := float(i) / 21.0
				var a := t * TAU * 1.6
				var n := Vector3(cos(a) * (0.3 + t * 0.6), 1.0 - t * 0.8, sin(a) * (0.3 + t * 0.6)).normalized()
				var c := Color.from_hsv(fposmod(t * 1.2 + rng.randf() * 0.05, 1.0), 0.55, 1.0) if prism else col
				c.a = 0.7
				kg.add_blob(MeshKit.xf_at(_surface(n, r)), Vector3(0.035, 0.014, 0.035) * (1.0 + r.x * 0.6), c, 0, 0.0)
		_:
			# spots
			for i in 10:
				var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.1, 1.0), rng.randf_range(-1, 0.5)).normalized()
				var c := col
				c.a = 0.55 if glowing else 1.0
				var s := rng.randf_range(0.035, 0.065) * (1.0 + r.x)
				(kg if glowing else k).add_blob(MeshKit.xf_at(_surface(n, r)), Vector3(s, s * 0.35, s), c, 1, 0.0)


static func _attach(parent: Node3D, k: MeshKit, glow: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Genes" + ("Glow" if glow else "")
	mi.mesh = k.commit(Materials.emissive() if glow else Materials.world())
	parent.add_child(mi)


## Short words for the scrapbook ("glowing, striped, little horns").
static func describe(genes: Dictionary) -> String:
	var bits := []
	if str(genes.get("variant", "")) != "":
		bits.append(str(genes["variant"]).to_lower())
	if genes.get("glow", null) is Color and not str(genes.get("variant", "")).to_lower().contains("glim"):
		bits.append("softly glowing")
	if bool(genes.get("prism", false)):
		bits.append("rainbow-shimmering")
	var p := str(genes.get("pattern", ""))
	if p != "" and not bool(genes.get("prism", false)):
		bits.append({"spots": "spotted", "stripes": "striped", "stars": "star-speckled", "swirl": "swirled"}.get(p, p))
	if bool(genes.get("horns", false)) and not bits.has("little-horned"):
		bits.append("little horns")
	if bool(genes.get("tuft", false)) and not bits.has("tufted"):
		bits.append("a head tuft")
	return ", ".join(bits)
