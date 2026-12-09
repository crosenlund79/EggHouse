shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/common.gdshaderinc"

uniform sampler2D shell_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float frost : hint_range(0.0, 1.0) = 0.0;
uniform float warmth : hint_range(0.0, 1.0) = 0.0;
uniform float wet : hint_range(0.0, 1.0) = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform vec3 inner_color : source_color = vec3(0.75, 0.45, 0.95);
varying vec3 lpos;
varying vec3 wnormal;

void vertex() {
	lpos = VERTEX;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base = texture(shell_tex, UV).rgb;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	// frost: crystalline patches favouring upward-facing surfaces
	float crystals = eh_noise(UV * vec2(60.0, 40.0)) * 0.6 + eh_noise(UV * vec2(150.0, 100.0)) * 0.4;
	float frost_mask = smoothstep(1.0 - frost, 1.0 - frost + 0.25, crystals * 0.7 + (wnormal.y * 0.5 + 0.5) * 0.45);
	frost_mask *= step(0.01, frost);
	vec3 frost_col = vec3(0.86, 0.94, 1.0);
	vec3 col = mix(base, frost_col, frost_mask * 0.85);
	// gentle warm tint when hot
	col = mix(col, col * vec3(1.12, 0.9, 0.78), warmth * 0.7);
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.42, 0.12, wet), 0.7, frost_mask);
	SPECULAR = mix(0.45, 0.75, wet);
	CLEARCOAT = wet * 0.8 + 0.15;
	CLEARCOAT_ROUGHNESS = 0.2;
	float sparkle = step(0.985, eh_hash(floor(UV * vec2(420.0, 260.0)))) * frost_mask;
	vec3 warm_glow = vec3(1.0, 0.42, 0.12) * warmth * (0.3 + fres * 1.6);
	vec3 life = inner_color * pulse * (0.12 + fres * 0.6);
	EMISSION = warm_glow + life + vec3(0.8, 0.9, 1.0) * sparkle * 1.5;
	SSS_STRENGTH = 0.25;
	RIM = 0.25;
	RIM_TINT = 0.6;
}
