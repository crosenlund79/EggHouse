shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back, depth_draw_always;
#include "res://shaders/common.gdshaderinc"

uniform vec3 deep_color : source_color = vec3(0.10, 0.36, 0.45);
uniform vec3 shallow_color : source_color = vec3(0.55, 0.85, 0.88);
uniform float opacity = 0.82;
uniform float wave_scale = 3.0;
uniform float wave_speed = 0.5;
// up to four expanding ripple rings: xy = local position, z = start time, w = strength
uniform vec4 ripple0 = vec4(0.0, 0.0, -100.0, 0.0);
uniform vec4 ripple1 = vec4(0.0, 0.0, -100.0, 0.0);
uniform vec4 ripple2 = vec4(0.0, 0.0, -100.0, 0.0);
uniform vec4 ripple3 = vec4(0.0, 0.0, -100.0, 0.0);
uniform float time_now = 0.0;
// Low graphics profile: one noise octave, no sparkle.
uniform bool simple = false;
varying vec2 lpos;

float ring(vec4 r, vec2 p) {
	float age = time_now - r.z;
	if (age < 0.0 || age > 3.0) return 0.0;
	float d = length(p - r.xy);
	float radius = age * 0.9;
	float w = exp(-pow((d - radius) * 7.0, 2.0));
	return w * (1.0 - age / 3.0) * r.w * sin((d - radius) * 30.0);
}

float height(vec2 p) {
	float t = TIME * wave_speed;
	float h = eh_noise(p * wave_scale + vec2(t, t * 0.7));
	if (!simple) {
		h += eh_noise(p * wave_scale * 2.1 - vec2(t * 1.3, -t * 0.4)) * 0.5;
	}
	h *= 0.04;
	h += (ring(ripple0, p) + ring(ripple1, p) + ring(ripple2, p) + ring(ripple3, p)) * 0.05;
	return h;
}

void vertex() {
	lpos = VERTEX.xz;
}

void fragment() {
	float e = 0.02;
	float h0 = height(lpos);
	float hx = height(lpos + vec2(e, 0.0));
	float hz = height(lpos + vec2(0.0, e));
	vec3 n = normalize(vec3(h0 - hx, e, h0 - hz));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep_color, shallow_color, 0.25 + fres * 0.6);
	ROUGHNESS = 0.06;
	SPECULAR = 0.6;
	ALPHA = mix(opacity, 1.0, fres);
	float sparkle = simple ? 0.0 : smoothstep(0.75, 1.0, eh_noise(lpos * 18.0 + TIME * 0.8)) * 0.25;
	EMISSION = shallow_color * sparkle * 0.4;
}
