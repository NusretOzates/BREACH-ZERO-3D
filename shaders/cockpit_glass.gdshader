shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

// AAA RTX 4080 Dark Smoked Supersonic Polycarbonate Cockpit Canopy Glass:
// Razor-crisp dark smoked sapphire glazing with clean Fresnel rim reflection and ZERO milky cloudiness,
// revealing the sculpted dark armored cockpit seat & crisp cyan MFD HUD cleanly inside!

uniform vec3 glass_deep : source_color = vec3(0.004, 0.018, 0.036);
uniform vec3 glass_tint : source_color = vec3(0.022, 0.16, 0.30);
uniform vec3 hud_glow : source_color = vec3(0.06, 0.80, 1.00);
uniform float hud_strength : hint_range(0.0, 3.0) = 0.42;
uniform float min_alpha : hint_range(0.1, 0.95) = 0.26;
uniform float max_alpha : hint_range(0.2, 1.0) = 0.86;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fres = pow(max(1.0 - ndv, 1e-5), 2.9);

	vec3 col = mix(glass_deep, glass_tint, fres * 0.78 + (1.0 - ndv) * 0.22);

	ALBEDO = col;
	ALPHA = clamp(mix(min_alpha, max_alpha, fres) + hit_flash * 0.25, 0.18, 0.94);
	METALLIC = 0.18;
	ROUGHNESS = 0.035;
	SPECULAR = 0.95;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.02;
	EMISSION = hud_glow * (0.08 + fres * 0.65) * hud_strength + vec3(1.0, 0.85, 0.6) * hit_flash * 0.45;
}
