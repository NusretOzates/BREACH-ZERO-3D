shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// AAA RTX 4080 Cut-Gemstone & Precious Crystal Shader for Boss 4 (Prism Core) & Deck 4 Sanctum:
// - Deep, dark, ultra-glossy cut-gem body albedo (ZERO opaque milky pastel chalk or wax!)
// - Razor-crisp planar facet differentiation + mirror CLEARCOAT=1.0 + white diamond specular glints
// - Disciplined localized emission strictly along sharp cut facet ridges, Fresnel grazing dispersion,
//   and deep internal mineral heart/root glow — keeping broad outer facets dark & gem-reflective!

uniform vec3 body_deep : source_color = vec3(0.006, 0.032, 0.115);
uniform vec3 body_mid : source_color = vec3(0.025, 0.24, 0.56);
uniform vec3 rim_glow : source_color = vec3(0.45, 0.95, 1.00);
uniform vec3 secondary_tint : source_color = vec3(0.58, 0.12, 0.92);
uniform float secondary_mix : hint_range(0.0, 1.0) = 0.25;
uniform float emission_strength : hint_range(0.0, 4.0) = 1.05;
uniform float caustic_strength : hint_range(0.0, 1.5) = 0.18;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.16;
uniform float rough_val : hint_range(0.02, 0.40) = 0.055;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_obj_pos;
varying vec3 v_obj_nrm;

void vertex() {
	v_obj_pos = VERTEX;
	v_obj_nrm = normalize(NORMAL);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndotv = clamp(dot(n, v), 0.0, 1.0);
	float fres = pow(max(1.0 - ndotv, 1e-5), 3.6);

	// Razor-sharp diamond cut facet ridge detector (lights ONLY crisp bevels/edges, never smears flat faces!)
	float dn = length(dFdx(v_obj_nrm)) + length(dFdy(v_obj_nrm));
	float edge_ridge = smoothstep(0.08, 0.52, dn);

	// Distinct directional planar facet lighting contrast so adjacent crystal facets step sharply dark vs light!
	vec3 key_dir = normalize(vec3(0.52, 0.68, 0.52));
	float facet_step = clamp(0.18 + 0.82 * abs(dot(v_obj_nrm, key_dir)), 0.0, 1.0);
	float facet_alt = clamp(0.5 + 0.5 * dot(v_obj_nrm, normalize(vec3(-0.62, 0.35, 0.70))), 0.0, 1.0);

	// Deep saturated mineral gradient: darkest near shadowed outer facets, subtly shifting toward secondary chromatic tint near root!
	float dist_core = length(v_obj_pos);
	float heart_mask = exp(-dist_core * 1.65);
	vec3 gem_tint = mix(body_mid, secondary_tint, secondary_mix * clamp(1.0 - facet_alt * 0.85, 0.0, 1.0));
	vec3 gem_albedo = mix(body_deep, gem_tint, facet_step * 0.78);

	// Ultra-crisp localized internal cleavage plane shimmer (clean geometric interference, ZERO muddy blotches!)
	float pulse = 0.92 + 0.08 * sin(TIME * 2.5 + dist_core * 2.0);
	float cleavage = pow(clamp(abs(sin(v_obj_pos.x * 6.0 + v_obj_pos.y * 6.0) * cos(v_obj_pos.z * 7.0 - v_obj_pos.y * 4.0)), 0.0, 1.0), 6.0) * caustic_strength;

	// Disciplined gem emission: ZERO uniform flat milky wash! Only internal heart core + sharp ridge gleam + grazing Fresnel dispersion!
	vec3 ridge_col = mix(rim_glow, secondary_tint, 0.28 * (1.0 - ndotv));
	float emit_mask = clamp(heart_mask * 0.56 + edge_ridge * 0.72 + fres * 0.62 + cleavage, 0.0, 1.0);
	vec3 core_emit = mix(gem_tint * 0.45, ridge_col, clamp(edge_ridge * 0.65 + fres * 0.55 + heart_mask * 0.35, 0.0, 1.0)) * emit_mask * emission_strength * pulse;

	ALBEDO = mix(gem_albedo, vec3(1.0), hit_flash * 0.65);
	METALLIC = metallic_val;
	ROUGHNESS = mix(rough_val, rough_val + 0.045, 1.0 - facet_step);
	SPECULAR = 1.0;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.025;
	EMISSION = mix(core_emit, vec3(2.2, 2.2, 2.2), hit_flash * 0.85);
}
