// Shared helpers for EggHouse shaders.
float eh_bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int idx = q.x + q.y * 4;
	float m[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

vec3 eh_srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

float eh_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float eh_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(eh_hash(i), eh_hash(i + vec2(1, 0)), u.x), mix(eh_hash(i + vec2(0, 1)), eh_hash(i + vec2(1, 1)), u.x), u.y);
}

vec3 eh_wind(vec3 wpos, float t, float strength) {
	float gust = 0.6 + 0.4 * sin(t * 0.35 + wpos.x * 0.05) * sin(t * 0.23 + wpos.z * 0.07);
	float sx = sin(t * 1.7 + wpos.x * 0.55 + wpos.z * 0.35) + 0.4 * sin(t * 3.1 + wpos.z * 1.3);
	float sz = sin(t * 1.3 + wpos.z * 0.5 - wpos.x * 0.2) * 0.6;
	return vec3(sx, 0.0, sz) * strength * gust;
}
