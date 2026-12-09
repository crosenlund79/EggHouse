shader_type spatial;
render_mode diffuse_lambert_wrap, cull_disabled;
#include "res://shaders/common.gdshaderinc"

// Foliage / cloth: vertex colour alpha is the wind-sway weight.
instance uniform float fade = 0.0;
uniform float sway = 0.06;
uniform float sway_speed = 1.0;
uniform vec3 backlight_tint : source_color = vec3(0.35, 0.45, 0.12);

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 off = eh_wind(wpos, TIME * sway_speed, sway) * COLOR.a;
	off.y -= length(off) * 0.25;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * off);
}

void fragment() {
	if (fade > 0.001 && eh_bayer4(FRAGCOORD.xy) < fade * 0.85) {
		discard;
	}
	vec3 col = eh_srgb_to_linear(clamp(COLOR.rgb, vec3(0.0), vec3(1.0)));
	ALBEDO = col;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	BACKLIGHT = backlight_tint * 0.6;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	EMISSION = col * rim * 0.15;
}
