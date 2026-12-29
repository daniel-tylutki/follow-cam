shader_type spatial;
// Blob shadow and landing ring, drawn on a quad that hugs the slope.
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform;
uniform vec4 color : source_color = vec4(0.1, 0.2, 0.5, 0.4);
uniform float ring = 0.0;       // 0 = soft blob, 1 = ring
uniform float inner = 0.8;      // radius of the closing timer ring, 0..1

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 0.985;
	VERTEX = v.xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float blob = smoothstep(1.0, 0.25, r);
	float w = fwidth(r) * 1.2;
	float outer = smoothstep(0.055 + w, 0.055, abs(r - 0.50));
	float timer = smoothstep(0.022 + w, 0.022, abs(r - mix(0.50, 0.97, inner))) * 0.65;
	ALBEDO = color.rgb;
	ALPHA = color.a * mix(blob, max(outer, timer), ring);
}
