shader_type spatial;
// Falling snow as one static mesh of tiny triangles that wraps around the camera. No particle system, one draw call.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 box = vec3(36.0, 22.0, 36.0);
uniform vec3 drift = vec3(0.0);   // accumulated wind and fall offset, set from script
uniform vec3 streak = vec3(0.0);  // camera velocity: flakes stretch into streaks at speed
uniform vec4 color : source_color = vec4(1.0, 1.0, 1.0, 0.9);
uniform float size = 0.030;
varying float fade;

void vertex() {
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 p = mod(VERTEX * box + drift - cam, box) - box * 0.5 + cam;
	float d = distance(p, cam);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	float s = size * (0.6 + 0.8 * fract(VERTEX.x * 91.7));
	vec3 off = (right * UV.x + up * UV.y) * s;
	p += off - streak * 0.012 * UV.y;
	fade = smoothstep(18.0, 11.0, d) * smoothstep(0.5, 1.6, d);
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a * fade;
}
