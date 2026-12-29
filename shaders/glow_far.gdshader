shader_type spatial;
// Lights of the town in the valley: a constant few pixels, barely touched by fog, gently twinkling.
render_mode unshaded, shadows_disabled, fog_disabled, blend_add, depth_draw_never, cull_disabled;
uniform float energy = 1.0; // as in glow.gdshader; by day (1.0) the lights are off

void vertex() {
	float seed = fract(VERTEX.x * 0.37 + VERTEX.z * 0.11);
	float on = clamp((energy - 1.15) * 2.0, 0.0, 1.0);
	COLOR.rgb = pow(COLOR.rgb, vec3(1.0 / 2.2)) * on * (0.72 + 0.28 * sin(TIME * (1.0 + seed * 2.5) + seed * 40.0));
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
