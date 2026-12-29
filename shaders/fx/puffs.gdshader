shader_type spatial;
// Soft powder clouds: same birth records as chunks.gdshader, drawn as growing camera-facing discs.
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform;
uniform float now = 0.0;
uniform vec3 snow_lit : source_color = vec3(1.0);
uniform vec3 snow_shade : source_color = vec3(0.6, 0.7, 0.95);
varying float a;
varying vec2 q;

void vertex() {
	mat4 m = MODEL_MATRIX;
	float age = now - m[1].x;
	float k = age / max(m[1].y, 0.001);
	float drag = max(m[2].y, 0.01);
	vec3 p = m[3].xyz + m[0].xyz * (1.0 - exp(-drag * age)) / drag;
	p.y -= 0.5 * m[2].z * age * age;
	float on = step(0.0, age) * step(k, 1.0);
	float s = m[1].z * (0.35 + 1.25 * sqrt(clamp(k, 0.0, 1.0))) * on;
	vec4 c = VIEW_MATRIX * vec4(p, 1.0);
	c.xy += VERTEX.xy * s;
	VERTEX = c.xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	q = UV * 2.0 - 1.0;
	a = INSTANCE_CUSTOM.a * (1.0 - k) * (1.0 - k) * smoothstep(0.0, 0.08, k) * smoothstep(0.5, 2.2, -c.z);
}

void fragment() {
	float r = length(q);
	float body = smoothstep(1.0, 0.35, r);
	ALBEDO = mix(snow_shade, snow_lit, clamp(0.62 - q.y * 0.45, 0.0, 1.0));
	ALPHA = a * body;
}
