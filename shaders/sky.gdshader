shader_type spatial;
// Gradient sky dome with sun, flat-shaded clouds, stars and aurora. A plain mesh, so no radiance maps are ever built.
render_mode unshaded, cull_front, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://shaders/inc/noise.gdshaderinc"
uniform vec3 zenith : source_color = vec3(0.20, 0.45, 0.85);
uniform vec3 mid : source_color = vec3(0.56, 0.75, 0.95);
uniform vec3 horizon : source_color = vec3(0.78, 0.88, 0.98);
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.75);
uniform vec3 cloud_color : source_color = vec3(1.0);
uniform vec3 sun_dir = vec3(0.0, 0.5, 0.5);
uniform float sun_size = 0.03;
uniform float clouds = 0.5;
uniform float stars = 0.0;
uniform float aurora = 0.0;
varying vec3 dir;

void vertex() {
	dir = VERTEX;
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	POSITION.z = CLIP_SPACE_FAR * POSITION.w;       // exactly on the far plane, behind every peak
}

void fragment() {
	vec3 d = normalize(dir);
	float y = d.y;
	float up = max(y + 0.03, 0.0);
	vec3 col = mix(horizon, mid, 1.0 - exp(-up * 7.5));
	col = mix(col, zenith, smoothstep(0.08, 0.72, up));
	float s = max(dot(d, normalize(sun_dir)), 0.0);
	col += sun_color * (pow(s, 7.0) * 0.20 + pow(s, 90.0) * 0.28);
	if (stars > 0.0 && y > 0.0) {
		vec2 sp = d.xz / (y + 0.35) * 150.0;
		float st = step(0.9965, hash21(floor(sp))) * smoothstep(0.55, 0.0, length(fract(sp) - 0.5));
		col += stars * st * (0.6 + 0.4 * sin(TIME * 2.0 + hash21(floor(sp)) * 40.0)) * smoothstep(0.02, 0.3, y);
	}
	if (aurora > 0.0 && y > 0.02) {
		vec2 ap = d.xz / (y + 0.18);
		float w = vnoise(ap * 1.1 + vec2(TIME * 0.02, 0.0)) * 2.2 + ap.x * 0.6;
		float band = pow(abs(sin(w * 2.4 + vnoise(ap * 3.0 - TIME * 0.03) * 1.7)), 7.0);
		float rays = 0.65 + 0.35 * vnoise(vec2(ap.x * 14.0 + TIME * 0.12, ap.y * 1.5));
		vec3 ac = mix(vec3(0.10, 0.95, 0.60), vec3(0.45, 0.30, 0.95), smoothstep(0.15, 0.75, y));
		col += ac * band * rays * aurora * smoothstep(0.02, 0.22, y) * smoothstep(1.0, 0.45, y);
	}
	if (clouds > 0.0 && y > 0.015) {
		vec2 cp = d.xz / (y + 0.10) * 1.55 + vec2(TIME * 0.0045, 0.0);
		float n = vnoise(cp * vec2(0.62, 1.0)) * 0.52 + vnoise(cp * 2.7 + 7.0) * 0.30 + vnoise(cp * 6.3 + 3.0) * 0.18;
		float edge = 0.74 - clouds * 0.36;
		float c = smoothstep(edge, edge + 0.045, n);
		float lit = smoothstep(edge, edge + 0.22, vnoise(cp + normalize(sun_dir).xz * 0.16) * 0.55 + n * 0.45);
		vec3 cc = mix(mix(horizon, cloud_color, 0.72), cloud_color + sun_color * 0.10, 1.0 - lit * 0.55);
		col = mix(col, cc, c * smoothstep(0.015, 0.16, y) * 0.86);
	}
	col += sun_color * smoothstep(cos(sun_size), cos(sun_size * 0.82), s) * 1.4 * step(0.001, sun_size);
	ALBEDO = col;
}
