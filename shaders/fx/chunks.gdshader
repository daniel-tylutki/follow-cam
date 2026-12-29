shader_type spatial;
// Flying snow. The CPU only writes a birth record per chunk; the whole flight is computed here.
// Instance transform columns: x = velocity, y = (birth, life, size), z = (seed, drag, gravity); custom = tint.
render_mode unshaded, shadows_disabled, world_vertex_coords;
uniform float now = 0.0;
uniform vec3 snow_lit : source_color = vec3(1.0);
uniform vec3 snow_shade : source_color = vec3(0.6, 0.7, 0.95);
uniform vec3 sun_dir = vec3(0.4, 0.6, 0.5);
varying vec3 col;

mat3 spin(vec3 a) {
	vec3 s = sin(a), c = cos(a);
	return mat3(vec3(c.y * c.z, c.y * s.z, -s.y), vec3(s.x * s.y * c.z - c.x * s.z, s.x * s.y * s.z + c.x * c.z, s.x * c.y),
			vec3(c.x * s.y * c.z + s.x * s.z, c.x * s.y * s.z - s.x * c.z, c.x * c.y));
}

void vertex() {
	mat4 m = MODEL_MATRIX;
	// world_vertex_coords already multiplied VERTEX; undo that by working from the instance id free inputs
	vec3 local = CUSTOM0.xyz;
	float age = now - m[1].x;
	float life = m[1].y;
	float k = age / max(life, 0.001);
	vec3 v0 = m[0].xyz;
	float drag = max(m[2].y, 0.01);
	float e = (1.0 - exp(-drag * age)) / drag;
	vec3 p = m[3].xyz + v0 * e;
	p.y -= 0.5 * m[2].z * age * age;
	float s = m[1].z * smoothstep(1.0, 0.55, k) * step(0.0, age) * step(k, 1.0);
	s *= smoothstep(0.7, 3.6, distance(p, CAMERA_POSITION_WORLD));   // never a boulder in the lens
	mat3 r = spin(vec3(m[2].x * 40.0, m[2].x * 90.0, 0.0) + age * vec3(7.0, 5.0, 3.0) * (0.5 + m[2].x));
	VERTEX = p + r * local * s;
	vec3 n = r * normalize(local);
	NORMAL = n;
	float lit = clamp(dot(n, normalize(sun_dir)) * 0.7 + 0.5, 0.0, 1.0);
	vec3 tint = INSTANCE_CUSTOM.rgb;
	float top = max(tint.r, max(tint.g, tint.b));
	float glow = smoothstep(0.35, 0.55, top - min(tint.r, min(tint.g, tint.b))) * step(0.9, top);   // sparks and gold flakes light themselves
	col = mix(mix(snow_shade, snow_lit, lit) * tint, tint * (0.86 + 0.22 * lit), glow);
}

void fragment() {
	ALBEDO = col;
}
