class_name GraphicsProfile
extends RefCounted
## Applies the running graphics profile to the built world.
##   High: Forward+, full look (soft shadows, SSAO, glow, tilt-shift DOF).
##   Low:  Compatibility/OpenGL: hard single-split shadows, no DOF/SSAO,
##         thinner grass and flowers, simple water, fewer particles and no
##         decorative light shafts.
## Works by scanning the scene, so world modules need no profile logic.

const LOW_GRASS_FRACTION := 0.45
const LOW_SCATTER_FRACTION := 0.6
const LOW_PARTICLE_FRACTION := 0.4


static func apply(root: Node, atmosphere: Atmosphere, viewport: Viewport) -> void:
	var low := GameSettings.is_low()
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if low else Viewport.SCREEN_SPACE_AA_FXAA
	if low:
		_low_atmosphere(atmosphere)
	apply_subtree(root)


## Also used for nodes spawned later (creatures, balloon, items).
static func apply_subtree(root: Node) -> void:
	if not GameSettings.is_low():
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n.is_in_group("high_only") and n is Node3D:
			(n as Node3D).visible = false
		if n is MultiMeshInstance3D:
			var mm := (n as MultiMeshInstance3D).multimesh
			if mm and mm.instance_count > 0 and not n.has_meta("profiled"):
				n.set_meta("profiled", true)
				var frac := LOW_GRASS_FRACTION if mm.instance_count > 1500 else LOW_SCATTER_FRACTION
				mm.visible_instance_count = int(mm.instance_count * frac)
				(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif n is GPUParticles3D and not n.has_meta("profiled"):
			n.set_meta("profiled", true)
			var p := n as GPUParticles3D
			p.amount = maxi(2, int(p.amount * LOW_PARTICLE_FRACTION))
		elif n is OmniLight3D or n is SpotLight3D:
			(n as Light3D).shadow_enabled = false
		elif n is MeshInstance3D:
			var m := (n as MeshInstance3D).material_override
			if m is ShaderMaterial and (m as ShaderMaterial).shader and (m as ShaderMaterial).shader.resource_path.ends_with("water.gdshader"):
				(m as ShaderMaterial).set_shader_parameter("simple", true)


static func _low_atmosphere(a: Atmosphere) -> void:
	if a == null:
		return
	a.environment.ssao_enabled = false
	a.environment.glow_intensity = 0.35
	a.camera_attributes.dof_blur_far_enabled = false
	a.camera_attributes.dof_blur_near_enabled = false
	a.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	a.sun.directional_shadow_max_distance = 48.0
	a.sun.shadow_blur = 0.0
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
