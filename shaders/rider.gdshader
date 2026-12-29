shader_type spatial;
// Rider, skis and poles. Vertex colours hold a palette slot (R) and brightness (G), so outfits are just uniforms.
render_mode ambient_light_disabled, cull_disabled;
#include "res://shaders/inc/stylized_light.gdshaderinc"
uniform vec3 palette[16];
uniform float fill = 0.0;
uniform float flex = 0.0;    // bends skis and board: height added per square metre from the bindings
uniform float flash = 0.0;   // short white pop on big tricks
varying vec3 tone;
varying float shine;
varying vec3 pool;

void vertex() {
	int slot = int(COLOR.r * 16.0);
	tone = palette[slot] * min(COLOR.g * 2.0, 1.2);
	shine = step(COLOR.a, 0.75);
	VERTEX.y += flex * VERTEX.z * VERTEX.z;
	pool = pool_at(MODEL_MATRIX[3].xyz) * 0.8;
}

void fragment() {
	vec3 c = mix(tone, vec3(1.0), flash);
	ALBEDO = c;
	ROUGHNESS = shine > 0.5 ? 0.35 : 1.0;
	glint = 0.0;
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	// a thin rim keeps the rider readable against bright snow and dark trees alike
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 0.18;
	base_light = ambient(c, wn, vec3(0.10 + fill + rim) + pool);
	EMISSION = base_light;
}
