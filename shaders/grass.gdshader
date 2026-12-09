shader_type spatial;
render_mode diffuse_lambert_wrap, cull_disabled;
#include "res://shaders/common.gdshaderinc"

// Grass tufts (MultiMesh). UV.y = 0 at the root, 1 at the tip.
uniform vec3 root_color : source_color = vec3(0.24, 0.42, 0.16);
uniform vec3 tip_color : source_color = vec3(0.70, 0.82, 0.38);
uniform float sway = 0.09;
varying float tip;
varying vec3 inst_tint;

void vertex() {
	tip = UV.y;
	inst_tint = INSTANCE_CUSTOM.rgb;
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 off = eh_wind(wpos, TIME, sway) * tip * tip;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * off;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.75));
}

void fragment() {
	vec3 c = mix(root_color, tip_color, smoothstep(0.0, 1.0, tip));
	c *= mix(vec3(1.0), inst_tint * 2.0, 0.5);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	BACKLIGHT = vec3(0.25, 0.35, 0.1) * tip;
	AO = mix(0.55, 1.0, tip);
	AO_LIGHT_AFFECT = 0.5;
}
