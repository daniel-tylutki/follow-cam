shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float energy = 1.0; // raised at dusk and night

void vertex() {
	COLOR.rgb = pow(COLOR.rgb, vec3(1.0 / 2.2)); // glTF colours are linear, output is sRGB
}

void fragment() {
	ALBEDO = COLOR.rgb * energy;
}
