shader_type spatial;
// Chairlift chairs and passengers. The whole loop is animated here: the cable height comes from a 1D texture, so a
// lift with a hundred chairs costs one draw call and nothing on the CPU.
render_mode ambient_light_disabled;
#include "res://shaders/inc/stylized_light.gdshaderinc"
uniform highp sampler2D cable_tex : filter_nearest, repeat_disable; // cable height every `cable_step` metres
uniform float cable_step = 4.0;
uniform vec3 start;      // bottom of the line (x, 0, z)
uniform vec3 dir;        // horizontal direction, bottom to top
uniform float line_length = 100.0;
uniform float phase = 0.0;
uniform float gap = 28.0;    // between chairs
uniform float clock = 0.0;   // seconds; not TIME, which runs on while the game is paused
uniform float side = 3.0;
uniform float fill = 0.0;
varying vec3 tone;

float cable(float s) {
	float f = clamp(s / cable_step, 0.0, float(textureSize(cable_tex, 0).x - 1) - 0.001);
	int i = int(f);
	return mix(texelFetch(cable_tex, ivec2(i, 0), 0).r, texelFetch(cable_tex, ivec2(i + 1, 0), 0).r, fract(f));
}

void vertex() {
	// INSTANCE_CUSTOM: x = number of the chair (half floats: metres would be rounded to 1 or 2 m on a long lift), y = seat offset, rgb of COLOR = jacket tint
	float loop = line_length * 2.0;
	float place = floor(INSTANCE_CUSTOM.x + 0.5) * gap;
	float s = mod(place + phase, loop);
	float up = step(s, line_length);
	float d = mix(loop - s, s, up);
	float face = mix(-1.0, 1.0, up);
	vec3 fwd = dir * face;
	vec3 right = vec3(-fwd.z, 0.0, fwd.x);
	vec3 base = start + dir * d + right * side;
	base.y = cable(d);
	float sway = sin(clock * 0.9 + place * 0.7) * 0.05;
	vec3 v = VERTEX;
	v.x += INSTANCE_CUSTOM.y;
	v.x += (v.y + MODEL_MATRIX[3].y) * sway;   // passengers hang below the cable by their instance transform
	// models face -Z
	vec3 p = base + right * v.x + vec3(0.0, v.y, 0.0) - fwd * v.z;
	vec3 n = right * NORMAL.x + vec3(0.0, NORMAL.y, 0.0) - fwd * NORMAL.z;
	VERTEX = p;
	NORMAL = n;
	tone = COLOR.a < 0.35 ? INSTANCE_CUSTOM.zww * vec3(1.0, 1.0, 0.6) + vec3(0.12) : to_srgb(COLOR.rgb);
}

void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 1.0;
	glint = 0.0;
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	base_light = ambient(tone, wn, vec3(fill));
	EMISSION = base_light;
}
