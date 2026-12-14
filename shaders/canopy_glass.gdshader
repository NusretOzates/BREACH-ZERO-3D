shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// AAA Armored Fighter-Jet Tinted Cockpit Canopy Glass Shader:
// Mirror-smooth smoked sapphire / amber aerospace glass with sharp horizon clearcoat glare
// and subtle recessed holographic instrument glow (NEVER an opaque neon lightbulb!).

uniform vec3 glass_deep : source_color = vec3(0.008, 0.032, 0.068);
uniform vec3 glass_tint : source_color = vec3(0.03, 0.16, 0.28);
uniform vec3 hud_glow : source_color = vec3(0.14, 0.88, 1.00);
uniform float hud_strength : hint_range(0.0, 3.0) = 0.72;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_obj_nrm;

void vertex() {
	v_obj_nrm = normalize(NORMAL);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fres = pow(max(1.0 - ndv, 1e-5), 2.8);

	// Deep dark reflective visor glass around beveled grazing edges + crisp recessed inner holographic HUD core!
	float center_depth = pow(ndv, 1.35);
	vec3 col = mix(glass_deep, glass_tint, center_depth * 0.75 + fres * 0.25);

	ALBEDO = col;
	METALLIC = 0.34;
	ROUGHNESS = 0.04;
	SPECULAR = 0.95;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.025;
	EMISSION = hud_glow * (center_depth * 0.68 + fres * 0.12) * hud_strength + vec3(1.0, 0.85, 0.6) * hit_flash * 0.4;
}
