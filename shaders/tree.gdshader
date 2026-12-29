shader_type spatial;
// Instanced trees: gentle wind sway, and trees right at the lens shrink away so they never block the shot.
render_mode ambient_light_disabled;
#include "res://shaders/inc/stylized_light.gdshaderinc"
uniform float wind = 1.0;
uniform float fill = 0.0;
uniform vec2 focus = vec2(1e6);  // rider position (xz): trees between lens and rider thin out

varying vec3 pool;

void vertex() {
	COLOR.rgb = to_srgb(COLOR.rgb);
	vec3 root = MODEL_MATRIX[3].xyz;
	pool = pool_at(root) * 0.7;
	vec2 cam = CAMERA_POSITION_WORLD.xz;
	float near = smoothstep(1.3, 3.4, distance(root.xz, cam));
	VERTEX *= mix(0.02, 1.0, near);
	vec2 seg = focus - cam;
	float along = clamp(dot(root.xz - cam, seg) / max(dot(seg, seg), 0.01), 0.0, 0.92);
	VERTEX.xz *= mix(0.22, 1.0, smoothstep(0.5, 2.3, distance(root.xz, cam + seg * along)));
	float sway = VERTEX.y * VERTEX.y * 0.0011 * wind;
	VERTEX.x += sin(TIME * 1.7 + root.x * 0.31 + root.z * 0.17) * sway;
	VERTEX.z += cos(TIME * 1.3 + root.z * 0.23) * sway * 0.6;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	glint = 0.0;
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	base_light = ambient(COLOR.rgb, wn, vec3(fill) + pool);
	EMISSION = base_light;
}
