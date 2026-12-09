class_name Atmosphere
extends Node3D
## Sky, sun, ambient light and post-processing for the miniature look:
## warm low sun, soft shadows, ambient occlusion, gentle bloom and a
## tilt-shift style depth of field driven by the camera.

var environment: Environment
var camera_attributes: CameraAttributesPractical
var sun: DirectionalLight3D


func build() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.42, 0.62, 0.86)
	sky_mat.sky_horizon_color = Color(0.93, 0.86, 0.78)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color(0.62, 0.70, 0.78)
	sky_mat.ground_horizon_color = Color(0.97, 0.88, 0.80)
	sky_mat.ground_curve = 0.06
	sky_mat.sun_angle_max = 20.0
	sky_mat.sun_curve = 0.1
	var sky := Sky.new()
	sky.sky_material = sky_mat

	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.85
	environment.ambient_light_sky_contribution = 0.85
	environment.ambient_light_color = Color(0.95, 0.88, 0.80)
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.0
	environment.tonemap_white = 6.0
	environment.ssao_enabled = true
	environment.ssao_radius = 1.4
	environment.ssao_intensity = 2.2
	environment.ssao_power = 1.6
	environment.ssao_detail = 0.6
	environment.ssao_light_affect = 0.15
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_strength = 0.9
	environment.glow_bloom = 0.04
	environment.glow_hdr_threshold = 0.9
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.86, 0.85, 0.88)
	environment.fog_density = 0.0012
	environment.fog_sky_affect = 0.0
	environment.fog_aerial_perspective = 0.1
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.02
	environment.adjustment_contrast = 1.06
	environment.adjustment_saturation = 1.12

	camera_attributes = CameraAttributesPractical.new()
	camera_attributes.dof_blur_far_enabled = true
	camera_attributes.dof_blur_near_enabled = true
	camera_attributes.dof_blur_amount = 0.09

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = environment
	we.camera_attributes = camera_attributes
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.91, 0.78)
	sun.light_energy = 1.35
	sun.light_angular_distance = 1.6
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_split_1 = 0.35
	sun.rotation = Vector3(deg_to_rad(-42.0), deg_to_rad(-38.0), 0.0)
	add_child(sun)

	# cool fill from the opposite side keeps shadows soft and colourful
	var fill := DirectionalLight3D.new()
	fill.name = "Fill"
	fill.light_color = Color(0.70, 0.80, 1.0)
	fill.light_energy = 0.22
	fill.shadow_enabled = false
	fill.rotation = Vector3(deg_to_rad(-30.0), deg_to_rad(150.0), 0.0)
	add_child(fill)


## Tilt-shift focus: keep the focus plane on what the camera looks at.
func set_focus(distance: float) -> void:
	if not camera_attributes:
		return
	camera_attributes.dof_blur_far_distance = distance + maxf(3.0, distance * 0.45)
	camera_attributes.dof_blur_far_transition = maxf(4.0, distance * 0.7)
	camera_attributes.dof_blur_near_distance = maxf(1.0, distance * 0.55)
	camera_attributes.dof_blur_near_transition = maxf(1.0, distance * 0.3)
