shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled, depth_draw_opaque;

uniform vec3 tint : source_color = vec3(0.78, 0.95, 0.92);
uniform float base_alpha = 0.05;

void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	ALBEDO = tint;
	ROUGHNESS = 0.04;
	SPECULAR = 0.8;
	ALPHA = clamp(base_alpha + fres * 0.28, 0.0, 0.45);
	EMISSION = tint * 0.01;
}
