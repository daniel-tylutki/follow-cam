shader_type spatial;
// Vertex-coloured low-poly props (buildings, rocks, park features, lifts).
// Vertex alpha tags the surface: 1 matte, 0.5 shiny paint/metal, 0.25 shiny and recoloured by `tint`.
render_mode ambient_light_disabled;
#include "res://shaders/inc/stylized_light.gdshaderinc"
uniform float fill = 0.0; // night-time artificial fill light
uniform float neon = 0.0; // how much recoloured parts (rails, boxes, banners) light themselves
instance uniform vec3 tint : source_color = vec3(1.0, 0.35, 0.31);

varying vec3 pool;

void vertex() {
	pool = pool_at((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	COLOR.rgb = to_srgb(COLOR.rgb);
}

void fragment() {
	vec3 c = COLOR.a < 0.35 ? tint * (0.85 + 0.3 * COLOR.g) : COLOR.rgb;
	ALBEDO = c;
	ROUGHNESS = COLOR.a < 0.75 ? 0.45 : 1.0;
	glint = 0.0;
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	base_light = ambient(c, wn, pool_color * fill + pool);
	base_light = mix(base_light, tint * 1.08, COLOR.a < 0.35 ? neon : 0.0);
	EMISSION = base_light;
}
