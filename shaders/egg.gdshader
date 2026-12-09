shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/common.gdshaderinc"

uniform sampler2D shell_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float frost : hint_range(0.0, 1.0) = 0.0;
uniform float warmth : hint_range(0.0, 1.0) = 0.0;
uniform float wet : hint_range(0.0, 1.0) = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform vec3 inner_color : source_color = vec3(0.75, 0.45, 0.95);
uniform float hue_shift = 0.0;      // shell colouring (keeper rank unlock)
uniform float crack : hint_range(0.0, 1.0) = 0.0;       // hatching nears: cracks spread
uniform float crack_glow : hint_range(0.0, 1.0) = 0.0;  // hatching: light leaks out
varying vec3 lpos;
varying vec3 wnormal;

vec3 hue_rotate(vec3 c, float h) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	vec3 hsv = vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-5)), d / (q.x + 1e-5), q.x);
	hsv.x = fract(hsv.x + h);
	vec3 rgb = clamp(abs(mod(hsv.x * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	return hsv.z * mix(vec3(1.0), rgb, hsv.y);
}

// distance to the nearest cell edge of a seamless (wrapping in x) voronoi
vec3 crack_cells(vec2 uv) {
	vec2 p = uv * vec2(9.0, 6.0);
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 cell = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 id = vec2(mod(i.x + g.x, 9.0), i.y + g.y);
			vec2 o = vec2(eh_hash(id), eh_hash(id + vec2(7.3, 1.9)));
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) { d2 = d1; d1 = d; cell = id; }
			else if (d < d2) { d2 = d; }
		}
	}
	return vec3(sqrt(d2) - sqrt(d1), eh_hash(cell + vec2(3.1, 5.7)), 0.0);
}

void vertex() {
	lpos = VERTEX;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base = texture(shell_tex, UV).rgb;
	if (abs(hue_shift) > 0.001) {
		base = hue_rotate(base, hue_shift);
	}
	float crack_line = 0.0;
	if (crack > 0.001) {
		// jitter the cell edges so the cracks look jagged, not like a net
		vec2 wob = vec2(eh_noise(UV * vec2(38.0, 26.0)), eh_noise(UV * vec2(38.0, 26.0) + vec2(7.1, 3.3))) - 0.5;
		vec3 cc = crack_cells(UV + wob * 0.035);
		float band = abs(UV.y - 0.5) * 2.0;
		float reveal = step(cc.y, crack * 1.3) * step(band, crack * 1.25 + 0.1);
		crack_line = (1.0 - smoothstep(0.0, 0.03 + crack * 0.025, cc.x)) * reveal;
	}
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	// frost: crystalline patches favouring upward-facing surfaces
	float crystals = eh_noise(UV * vec2(60.0, 40.0)) * 0.6 + eh_noise(UV * vec2(150.0, 100.0)) * 0.4;
	float frost_mask = smoothstep(1.0 - frost, 1.0 - frost + 0.25, crystals * 0.7 + (wnormal.y * 0.5 + 0.5) * 0.45);
	frost_mask *= step(0.01, frost);
	vec3 frost_col = vec3(0.86, 0.94, 1.0);
	vec3 col = mix(base, frost_col, frost_mask * 0.85);
	// gentle warm tint when hot
	col = mix(col, col * vec3(1.12, 0.9, 0.78), warmth * 0.7);
	col = mix(col, vec3(0.28, 0.2, 0.17), crack_line * 0.85);
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.42, 0.12, wet), 0.7, frost_mask);
	SPECULAR = mix(0.45, 0.75, wet);
	CLEARCOAT = wet * 0.8 + 0.15;
	CLEARCOAT_ROUGHNESS = 0.2;
	float sparkle = step(0.985, eh_hash(floor(UV * vec2(420.0, 260.0)))) * frost_mask;
	vec3 warm_glow = vec3(1.0, 0.42, 0.12) * warmth * (0.3 + fres * 1.6);
	vec3 life = inner_color * pulse * (0.12 + fres * 0.6);
	EMISSION = warm_glow + life + vec3(0.8, 0.9, 1.0) * sparkle * 1.5 + vec3(1.0, 0.82, 0.45) * crack_line * (0.15 + crack_glow * 4.0);
	SSS_STRENGTH = 0.25;
	RIM = 0.25;
	RIM_TINT = 0.6;
}
