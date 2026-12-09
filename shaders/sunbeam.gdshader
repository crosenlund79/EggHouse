shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/common.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0, 0.85, 0.55);
uniform float intensity = 0.25;

void fragment() {
	float edge = sin(UV.x * 3.14159);
	float along = smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.55, UV.y);
	float flicker = 0.85 + 0.15 * eh_noise(vec2(UV.x * 4.0 + TIME * 0.3, TIME * 0.2));
	float fres = abs(dot(NORMAL, VIEW));
	ALBEDO = color * intensity * edge * along * flicker * fres;
}
