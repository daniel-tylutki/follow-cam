shader_type spatial;
// Continuous-LOD heightmap terrain. One shared grid mesh is displaced here, so a 2 x 4 km mountain costs a few
// dozen draw calls and no per-vertex work on the CPU. Facets come from screen-space derivatives.
render_mode world_vertex_coords, ambient_light_disabled;

#include "res://shaders/inc/stylized_light.gdshaderinc"
#include "res://shaders/inc/noise.gdshaderinc"

uniform highp sampler2D height_tex : filter_nearest, repeat_disable;
uniform sampler2D splat_tex : filter_linear, repeat_disable; // groomed, rock, ice, shade
uniform sampler2D lane_tex : filter_linear, repeat_disable;  // signed metres from the run centre, light pools
uniform vec2 origin;
uniform float cell = 2.0;
uniform ivec2 grid_size = ivec2(1025, 2049);
uniform float period_drop = 0.0;  // height lost per lap; only used when wrap_z is on
uniform bool wrap_z = false;
uniform vec2 lod_center;
uniform float lod_range0 = 190.0;
uniform int max_step = 16;

uniform vec3 snow_color : source_color = vec3(0.955, 0.97, 1.0);
uniform vec3 powder_shade : source_color = vec3(0.90, 0.935, 1.0);
uniform vec3 rock_a : source_color = vec3(0.36, 0.35, 0.42);
uniform vec3 rock_b : source_color = vec3(0.50, 0.44, 0.45);
uniform vec3 ice_color : source_color = vec3(0.55, 0.79, 0.92);
uniform float sparkle = 1.0;

varying vec3 wpos;
varying float grid_step;
varying vec3 corner; // the three corners of a facet carry x, y and z, so this is where in its facet a pixel is

float h_at(ivec2 p) {
	float lap = 0.0;
	if (wrap_z) {
		int rows = grid_size.y - 1;
		int l = int(floor(float(p.y) / float(rows)));
		p.y -= l * rows;
		lap = float(l);
	}
	p = clamp(p, ivec2(0), grid_size - 1);
	return texelFetch(height_tex, p, 0).r - lap * period_drop;
}

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	ivec2 p = ivec2(round((VERTEX.xz - origin) / cell));
	int st = int(round(s / cell));
	float h = h_at(p);
	// geomorph odd vertices onto the coarser grid before the next level takes over: no cracks, no popping
	ivec2 odd = (p / st) & ivec2(1);
	if (st < max_step && odd.x + odd.y > 0) {
		float range = lod_range0 * float(st);
		float k = clamp((distance(VERTEX.xz, lod_center) - range * 0.70) / (range * 0.26), 0.0, 1.0);
		ivec2 o = odd * st;
		h = mix(h, 0.5 * (h_at(p - o) + h_at(p + o)), k);
	}
	VERTEX.y = h;
	float d = float(st) * cell * 2.0;
	NORMAL = normalize(vec3(h_at(p - ivec2(st, 0)) - h_at(p + ivec2(st, 0)), d, h_at(p - ivec2(0, st)) - h_at(p + ivec2(0, st))));
	wpos = VERTEX;
	grid_step = s;
	int c = (((p.x + p.y) / st) % 3 + 3) % 3;
	corner = vec3(ivec3(equal(ivec3(c), ivec3(0, 1, 2))));
}

vec2 to_uv(vec2 xz) {
	vec2 g = (xz - origin) / cell / 2.0;
	vec2 sz = vec2(grid_size - 1) / 2.0;
	if (wrap_z) {
		g.y = mod(g.y, sz.y);
	}
	return (g + 0.5) / (sz + 1.0);
}

void fragment() {
	vec3 fv = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	fv *= dot(fv, VIEW) < 0.0 ? -1.0 : 1.0;
	vec3 fw = normalize((INV_VIEW_MATRIX * vec4(fv, 0.0)).xyz);
	// identify the triangle so colour decisions are constant per facet. A pixel on an anti-aliased edge can have its
	// centre outside the facet it is shaded for: step back inside, or it takes the neighbour's colour
	vec2 g = (wpos.xz - origin) / grid_step;
	vec3 cx = dFdx(corner);
	vec3 cy = dFdy(corner);
	vec3 back = max(0.02 - corner, 0.0) / max(cx * cx + cy * cy, 1e-9);
	g += dFdx(g) * dot(back, cx) + dFdy(g) * dot(back, cy);
	vec2 ci = floor(g);
	vec2 f = g - ci;
	bool lower = f.x > f.y;
	vec2 centroid = (ci + (lower ? vec2(0.667, 0.333) : vec2(0.333, 0.667))) * grid_step + origin;
	float rnd = hash21(ci * 1.37 + (lower ? 17.0 : 3.0));
	vec4 flat_splat = textureLod(splat_tex, to_uv(centroid), 0.0);
	vec4 sp = textureLod(splat_tex, to_uv(wpos.xz), 0.0);
	vec2 ln = textureLod(lane_tex, to_uv(wpos.xz), 0.0).rg;
	float dist = length(VERTEX);
	float groom = smoothstep(0.35, 0.65, sp.r);

	// rock breaks through on steep facets
	float steep = 1.0 - fw.y;
	float rock = flat_splat.g * 0.62 + smoothstep(0.22, 0.47, steep) * 0.72 + (rnd - 0.5) * 0.22;
	rock = smoothstep(0.56, 0.60, rock) * (1.0 - groom) * (1.0 - smoothstep(0.3, 0.6, sp.b));

	vec3 snow = mix(powder_shade, snow_color, 0.55 + 0.45 * groom) * (1.0 + (rnd - 0.5) * 0.030);
	// corduroy: fine grooves that fade before they alias, over wide groomer passes
	float gx = ln.r * 4.2;
	float groove = abs(fract(gx) - 0.5) * 2.0;
	float fine = groom * (1.0 - smoothstep(0.16, 0.42, fwidth(gx)));
	snow *= 1.0 - 0.060 * fine * smoothstep(0.2, 0.85, groove);
	snow *= 1.0 - 0.022 * groom * step(0.5, fract(ln.r / 9.0));
	// wind-carved strokes on untracked snow: they give the ground something to rush past
	vec2 wp = vec2(wpos.x * 0.085 + wpos.z * 0.030, wpos.z * 0.46 - wpos.x * 0.13);
	float wind_fade = (1.0 - groom) * (1.0 - smoothstep(0.22, 0.60, fwidth(wp.y)));
	if (wind_fade > 0.01) {
		float wn = vnoise(wp) * 0.62 + vnoise(wp * 2.3 + 7.0) * 0.38;
		float gust = smoothstep(0.30, 0.62, vnoise(wpos.xz * 0.021 + 3.0));
		snow *= mix(vec3(1.0), vec3(0.905, 0.940, 0.992), wind_fade * gust * smoothstep(0.575, 0.605, wn));
	}
	float ice = smoothstep(0.35, 0.65, sp.b);
	float crack = smoothstep(0.035, 0.0, abs(vnoise(wpos.xz * 0.16) - 0.5)) + smoothstep(0.03, 0.0, abs(vnoise(wpos.xz * 0.41 + 9.0) - 0.5)) * 0.6;
	vec3 icec = ice_color * (0.90 + 0.12 * vnoise(wpos.xz * 0.05)) + crack * 0.16 * (1.0 - smoothstep(60.0, 260.0, dist));
	snow = mix(snow, icec, ice);

	float strata = hash21(vec2(floor(wpos.y / 3.1 + rnd * 0.6), 4.0));
	vec3 stone = mix(rock_a, rock_b, strata) * (0.84 + 0.32 * rnd);
	vec3 col = mix(snow, stone, rock);
	col *= mix(vec3(0.70, 0.80, 0.93), vec3(1.0), sp.a); // baked occlusion under trees

	ALBEDO = col;
	NORMAL = normalize(mix(NORMAL, fv, mix(0.52, 1.0, rock) * (1.0 - ice * 0.8)));
	ROUGHNESS = 1.0 - ice * 0.55;
	// sparkling snow crystals close to the camera
	vec2 sp2 = wpos.xz * 15.0;
	vec2 sc = floor(sp2);
	float tw = hash21(sc + floor(dot(VIEW, vec3(23.0, 17.0, 11.0))));
	vec2 so = fract(sp2) - vec2(0.3 + 0.4 * hash21(sc + 3.1), 0.3 + 0.4 * hash21(sc + 7.7));
	float star = sparkle * step(0.992, tw) * smoothstep(0.20, 0.05, length(so)) * (1.0 - rock) * (1.0 - ice) * (1.0 - smoothstep(4.0, 17.0, dist));
	glint = 0.0;
	base_light = mix(ambient(col, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), pool_light(ln.g, wpos.xz)), vec3(1.0), star * 0.9);
	EMISSION = base_light;
}
