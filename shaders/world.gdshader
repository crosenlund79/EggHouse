shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
#include "res://shaders/common.gdshaderinc"

// Vertex-coloured stylised surface used by most of the diorama.
instance uniform float fade = 0.0;
uniform float roughness_v = 0.82;
uniform float rim_strength = 0.12;
uniform float emission_from_alpha = 0.0;

void fragment() {
	if (fade > 0.001 && eh_bayer4(FRAGCOORD.xy) < fade * 0.85) {
		discard;
	}
	vec3 col = eh_srgb_to_linear(clamp(COLOR.rgb, vec3(0.0), vec3(1.0)));
	ALBEDO = col;
	ROUGHNESS = roughness_v;
	SPECULAR = 0.35;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = col * rim * rim_strength + col * clamp(COLOR.a, 0.0, 1.0) * emission_from_alpha;
}
