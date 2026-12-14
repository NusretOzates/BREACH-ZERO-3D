shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

// Volumetric Multi-Layer Boss Thermal Plasma Laser Shader!
// Blinding white-hot center filament wrapped in scrolling fiery Fresnel plasma sheath!

uniform vec3 core_color : source_color = vec3(1.00, 0.96, 0.84);
uniform vec3 outer_color : source_color = vec3(1.00, 0.24, 0.04);
uniform float intensity : hint_range(0.5, 10.0) = 4.2;
uniform float charge_mode : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 1e-5, 1.0);
	// Intense narrow center filament + soft volumetric edge falloff (NEVER a flat solid triangle!)
	float core = pow(ndotv, 3.6);
	float sheath = pow(ndotv, 1.25);

	float pulse = 0.84 + 0.16 * sin(UV.y * 42.0 - TIME * 28.0);
	float flicker = 0.5 + 0.5 * sin(TIME * 38.0);
	float beam_mask = mix(sheath * pulse, sheath * (0.35 + 0.65 * flicker) * 0.45, charge_mode);

	vec3 col = mix(outer_color, core_color, core * (1.0 - charge_mode * 0.6));
	ALBEDO = col * intensity * (0.42 + core * 1.15);
	ALPHA = clamp(beam_mask, 0.0, 1.0);
}
