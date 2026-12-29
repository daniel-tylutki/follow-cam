// Shared lighting for everything that stands on the mountain.
//
// The look is authored as two snow colours per weather preset, "lit" and "shade" (see world/environment/conditions.gd).
// The sun adds (lit - shade); the hemisphere ambient below is the shade colour plus light bounced up from the snow.
//
// How the Compatibility renderer treats colour (measured on 4.8):
//  * ALBEDO and EMISSION are sRGB values, `source_color` uniforms arrive as sRGB, light is added in linear space;
//  * glTF vertex colours are linear, so vertex() must do COLOR.rgb = to_srgb(COLOR.rgb);
//  * a light WITH shadows is drawn in an extra pass that is added after sRGB encoding, which would blow out snow.
//    light() outputs the value that, once encoded and added to base_light, lands on the correct sum.
//
// Usage: render_mode ambient_light_disabled; finish fragment() with
//   base_light = ambient(ALBEDO, world_normal, extra); EMISSION = base_light;
uniform vec3 amb_sky = vec3(0.30, 0.42, 0.80);    // linear light from above
uniform vec3 amb_bounce = vec3(0.42, 0.44, 0.50); // linear light reflected by the snow
uniform float additive_sun = 1.0;                 // 1 while the sun casts shadows (extra pass), 0 otherwise
uniform sampler2D pool_tex : filter_linear, repeat_disable, hint_default_black; // green: lamp light on the snow
uniform vec4 pool_map = vec4(0.0);                // map corner (xz) and 1 / size of that texture
uniform vec3 pool_color : source_color = vec3(1.0, 0.82, 0.6);
uniform float pool_energy = 0.0;                  // 0 by day
varying float glint;     // set in fragment(): 0..1 sparkle that only shows in direct sun
varying vec3 base_light; // what the base pass puts on screen (sRGB)

vec3 to_lin(vec3 c) {
	return pow(c, vec3(2.2));
}

vec3 to_srgb(vec3 c) {
	return pow(c, vec3(1.0 / 2.2));
}

vec3 ambient(vec3 albedo, vec3 world_normal, vec3 extra) {
	vec3 hemi = mix(amb_bounce, amb_sky, clamp(world_normal.y * 0.62 + 0.38, 0.0, 1.0));
	return to_srgb(to_lin(albedo) * (hemi + extra));
}

// Baked lamp light: positive values are warm lamps, negative ones neon that drifts between cyan and pink.
vec3 pool_light(float g, vec2 xz) {
	vec3 neon = mix(vec3(0.05, 0.62, 1.0), vec3(1.0, 0.10, 0.50), smoothstep(-0.45, 0.45, sin(xz.x * 0.034 + 1.9 * sin(xz.y * 0.0125))));
	return (g > 0.0 ? pool_color * g : neon * -g * 1.25) * pool_energy;
}

// The same light for things standing in it; call from vertex() with the world position.
vec3 pool_at(vec3 world) {
	return pool_light(textureLod(pool_tex, (world.xz - pool_map.xy) * pool_map.zw, 0.0).g, world.xz);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// a quick ramp keeps low-sun snow bright and shadow edges crisp; the linear part keeps facets readable
	float l = 0.72 * smoothstep(-0.06, 0.46, ndl) + 0.28 * clamp(ndl * 1.15, 0.0, 1.0);
	vec3 sun = LIGHT_COLOR * ATTENUATION / PI;
	float gloss = 1.0 - ROUGHNESS;
	float spec = gloss * pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 16.0 + 220.0 * gloss) * 1.6 + glint * step(0.0, ndl);
	vec3 add = sun * (ALBEDO * l + spec);
	if (additive_sun > 0.5) {
		add = to_lin(max(to_srgb(to_lin(base_light) + add) - base_light, vec3(0.0)));
	}
	SPECULAR_LIGHT += add;
}
