shader_type spatial;
// Birds: two triangles each that beat their wings for a while, then glide. INSTANCE_CUSTOM.x is a random number per bird.
// COLOR is no use here: in the Compatibility renderer it is mixed up with the custom data.
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 plumage : source_color = vec3(0.12, 0.13, 0.19);

void vertex() {
	float seed = INSTANCE_CUSTOM.x;
	float busy = smoothstep(-0.3, 0.4, sin(TIME * (0.7 + 0.4 * seed) + seed * 50.0));
	float beat = sin(TIME * (13.0 + 4.0 * seed) + seed * 20.0);
	VERTEX.y += abs(VERTEX.x) * mix(0.10, 0.75 * beat, busy);
}

void fragment() {
	ALBEDO = plumage;
}
