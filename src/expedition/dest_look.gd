class_name DestLook
extends RefCounted
## Each destination's light and air: sky, sun, ambient light, fog, colour
## grading and bloom, applied to the shared Atmosphere while the expedition
## lasts and restored exactly on the way home.

const KEYS := [
	"background_mode", "background_color", "ambient_light_energy", "ambient_light_color", "ambient_light_sky_contribution",
	"fog_light_color", "fog_density", "adjustment_saturation", "glow_intensity", "tonemap_exposure",
]


static func snapshot(atmo: Atmosphere) -> Dictionary:
	var env := atmo.environment
	var d := {}
	for k: String in KEYS:
		d[k] = env.get(k)
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	d["sky_top"] = sky.sky_top_color
	d["sky_horizon"] = sky.sky_horizon_color
	d["ground_bottom"] = sky.ground_bottom_color
	d["ground_horizon"] = sky.ground_horizon_color
	d["sun_energy"] = atmo.sun.light_energy
	d["sun_color"] = atmo.sun.light_color
	d["sun_rot"] = atmo.sun.rotation
	return d


static func restore(atmo: Atmosphere, d: Dictionary) -> void:
	if d.is_empty():
		return
	var env := atmo.environment
	for k: String in KEYS:
		if d.has(k):
			env.set(k, d[k])
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	sky.sky_top_color = d["sky_top"]
	sky.sky_horizon_color = d["sky_horizon"]
	sky.ground_bottom_color = d["ground_bottom"]
	sky.ground_horizon_color = d["ground_horizon"]
	atmo.sun.light_energy = d["sun_energy"]
	atmo.sun.light_color = d["sun_color"]
	atmo.sun.rotation = d["sun_rot"]


static func apply(atmo: Atmosphere, dest: String) -> void:
	var info := Destinations.info(dest)
	var env := atmo.environment
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	var sk: Array = info["sky"]
	var bg: Color = info.get("background", Color.BLACK)
	if bg != Color.BLACK:
		# underground: no sky, a deep coloured void
		env.background_mode = Environment.BG_COLOR
		env.background_color = bg
		env.ambient_light_sky_contribution = 0.0
	else:
		env.background_mode = Environment.BG_SKY
		env.ambient_light_sky_contribution = 0.85
	sky.sky_top_color = sk[0]
	sky.sky_horizon_color = sk[1]
	sky.ground_horizon_color = (sk[1] as Color).lerp(Color(0.6, 0.6, 0.65), 0.3)
	sky.ground_bottom_color = (sk[0] as Color).darkened(0.2)
	var sun: Array = info["sun"]
	atmo.sun.light_energy = sun[0]
	atmo.sun.light_color = sun[1]
	atmo.sun.rotation = Vector3(deg_to_rad(sun[2]), deg_to_rad(sun[3]), 0.0)
	var amb: Array = info["ambient"]
	env.ambient_light_energy = amb[0]
	env.ambient_light_color = amb[1]
	var fog: Array = info["fog"]
	env.fog_light_color = fog[0]
	env.fog_density = fog[1]
	env.adjustment_saturation = float(info.get("saturation", 1.1))
	env.glow_intensity = float(info.get("glow", 0.55))
