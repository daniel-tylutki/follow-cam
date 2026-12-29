shader_type spatial;
// Speed streaks: a fixed set of long thin quads that rush past the lens. One draw call.
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform;
uniform vec3 travel = vec3(0.0, 0.0, 1.0); // unit direction of motion
uniform float phase = 0.0;                 // metres travelled
uniform float amount = 0.0;
uniform vec4 color : source_color = vec4(1.0, 1.0, 1.0, 0.5);
varying float a;

void vertex() {
	// VERTEX = (angle 0..1, radius 0..1, offset 0..1), UV = corner
	float reach = 46.0;
	float z = fract(VERTEX.z - phase / reach) * reach - 9.0;
	float ang = VERTEX.x * 6.2831;
	float rad = 2.6 + VERTEX.y * 4.6;
	vec3 t = normalize(travel);
	vec3 r = normalize(cross(t, vec3(0.0, 1.0, 0.0)));
	vec3 u = cross(r, t);
	vec3 c = CAMERA_POSITION_WORLD + t * z + (r * cos(ang) + u * sin(ang)) * rad;
	float len = 1.6 + 3.4 * amount;
	vec3 p = c + t * UV.y * len;
	vec3 view = normalize(c - CAMERA_POSITION_WORLD);
	p += normalize(cross(t, view)) * UV.x * 0.011;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	a = color.a * amount * smoothstep(-6.0, 1.0, z) * smoothstep(36.0, 14.0, z) * (1.0 - abs(UV.y));
}

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = a;
}
