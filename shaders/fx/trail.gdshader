shader_type spatial;
// Carve marks: a ribbon lying on the snow, darker in the groove with a light lip.
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform;
uniform vec3 groove : source_color = vec3(0.62, 0.72, 0.95);
varying float side;
varying float depth;

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 0.993; // pull toward the lens so the ribbon never sinks into the facets
	VERTEX = v.xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
	side = COLOR.g * 2.0 - 1.0;
	depth = COLOR.r * smoothstep(120.0, 60.0, -v.z);
}

void fragment() {
	float g = 1.0 - side * side;
	ALBEDO = groove;
	ALPHA = clamp(depth * smoothstep(0.0, 0.45, g), 0.0, 0.85);
}
