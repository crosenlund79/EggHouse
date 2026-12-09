shader_type spatial;
render_mode diffuse_lambert_wrap, cull_back, depth_draw_never, shadows_disabled;

// Soft smoke / mist puffs for GPU particles. Particle COLOR.a fades the puff.
uniform vec3 tint : source_color = vec3(0.92, 0.92, 0.95);

void fragment() {
	float fres = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = tint * COLOR.rgb;
	ROUGHNESS = 1.0;
	ALPHA = COLOR.a * smoothstep(0.0, 0.8, fres);
}
