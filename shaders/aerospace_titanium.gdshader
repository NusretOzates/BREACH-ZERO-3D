shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// AAA RTX 4080 Hard-Surface Aerospace Hull PBR Shader:
// Samples 2048x2048 tileable triplanar Normal + ORM (Panel Tone/AO, Weathering Roughness, Edge Wear)
// + optional Capital-Ship Micro-Deck Window Emissive maps for authentic photorealistic spacecraft!

uniform vec3 color_dark : source_color = vec3(0.06, 0.09, 0.14);
uniform vec3 color_light : source_color = vec3(0.16, 0.22, 0.30);
uniform float metallic_val : hint_range(0.0, 1.0) = 0.84;
uniform float rough_min : hint_range(0.05, 1.0) = 0.16;
uniform float rough_max : hint_range(0.05, 1.0) = 0.38;
uniform float specular_val : hint_range(0.0, 1.0) = 0.56;
uniform float clearcoat_val : hint_range(0.0, 1.0) = 0.52;
uniform float clearcoat_rough : hint_range(0.02, 1.0) = 0.10;

uniform sampler2D detail_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_orm_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_window_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

uniform float panel_scale : hint_range(0.02, 10.0) = 0.36;
uniform float panel_strength : hint_range(0.0, 1.0) = 0.85;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.72;
uniform float edge_wear_strength : hint_range(0.0, 1.0) = 0.42;
uniform float window_glow_strength : hint_range(0.0, 5.0) = 0.0;
uniform float isotropic_grain : hint_range(0.0, 1.0) = 0.0;

uniform vec3 rim_color : source_color = vec3(0.24, 0.78, 1.00);
uniform float rim_strength : hint_range(0.0, 1.5) = 0.14;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_obj_pos;
varying vec3 v_obj_nrm;

void vertex() {
	v_obj_pos = VERTEX;
	v_obj_nrm = normalize(NORMAL);
}

// Smooth isotropic 3D value noise for forged hammered metal micro-grain & organic wear (ZERO horizontal scanlines!)
float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3d(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	return mix(
		mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
		f.z
	);
}

// Whiteout triplanar normal blending in object space -> transformed cleanly to view space!
vec3 sample_triplanar_normal(vec3 pos, vec3 nrm, float sc, vec3 w) {
	vec3 tx = texture(detail_normal_tex, pos.zy * sc).rgb * 2.0 - 1.0;
	vec3 ty = texture(detail_normal_tex, pos.xz * sc).rgb * 2.0 - 1.0;
	vec3 tz = texture(detail_normal_tex, pos.xy * sc).rgb * 2.0 - 1.0;

	vec3 nx = vec3(0.0, tx.y, tx.x * sign(nrm.x));
	vec3 ny = vec3(ty.x, 0.0, ty.y * sign(nrm.y));
	vec3 nz = vec3(tz.x * sign(nrm.z), tz.y, 0.0);

	return normalize(nrm + (nx * w.x + ny * w.y + nz * w.z) * normal_strength);
}

void fragment() {
	vec3 obj_n = normalize(v_obj_nrm);
	vec3 w = abs(obj_n);
	w = pow(max(w, vec3(0.0001)), vec3(6.0));
	w /= (w.x + w.y + w.z);

	vec3 orm = vec3(0.82, 0.35, 0.0);
	vec3 win_col = vec3(0.0);

	if (panel_strength > 0.01) {
		vec3 ox = texture(detail_orm_tex, v_obj_pos.zy * panel_scale).rgb;
		vec3 oy = texture(detail_orm_tex, v_obj_pos.xz * panel_scale).rgb;
		vec3 oz = texture(detail_orm_tex, v_obj_pos.xy * panel_scale).rgb;
		orm = mix(orm, ox * w.x + oy * w.y + oz * w.z, panel_strength);

		if (normal_strength > 0.01) {
			vec3 perturbed_obj_n = sample_triplanar_normal(v_obj_pos, obj_n, panel_scale, w);
			vec3 world_n = (MODEL_MATRIX * vec4(perturbed_obj_n, 0.0)).xyz;
			vec3 view_n = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);
			NORMAL = normalize(mix(NORMAL, view_n, panel_strength));
		}

		if (window_glow_strength > 0.01) {
			// Subtle micro deck lights on broad vertical/angled capital hull faces!
			vec3 wx = texture(detail_window_tex, v_obj_pos.zy * panel_scale).rgb;
			vec3 wy = texture(detail_window_tex, v_obj_pos.xz * panel_scale).rgb;
			vec3 wz = texture(detail_window_tex, v_obj_pos.xy * panel_scale).rgb;
			win_col = (wx * w.x + wy * w.y + wz * w.z) * window_glow_strength;
		}
	}

	float panel_tone_ao = orm.r;
	float grime_rough = orm.g;
	float edge_wear = orm.b * edge_wear_strength;

	// High-frequency directional brushed metal OR isotropic hammered/pitted cast-obsidian volcanic armor grain (isotropic_grain=1 kills all barcode streaks!)
	float micro_grain = noise3d(v_obj_pos * 155.0) * 0.55 + noise3d(v_obj_pos * 310.0) * 0.45;
	float iso_hammer  = noise3d(v_obj_pos * 16.0) * 0.50 + noise3d(v_obj_pos * 46.0) * 0.32 + noise3d(v_obj_pos * 128.0) * 0.18;
	float iso_pit     = smoothstep(0.58, 0.86, noise3d(v_obj_pos * 28.0) * 0.60 + noise3d(v_obj_pos * 78.0) * 0.40);
	float mill_brush = mix(noise3d(vec3(v_obj_pos.x * 195.0, v_obj_pos.y * 195.0, v_obj_pos.z * 8.5)), iso_hammer, isotropic_grain);
	float micro_scratch = mix(smoothstep(0.68, 0.90, noise3d(vec3(v_obj_pos.x * 120.0, v_obj_pos.y * 120.0, v_obj_pos.z * 4.5))), iso_pit, isotropic_grain);
	// Longitudinal airflow grime OR isotropic volcanic slag-soot & heat-blistered cast-iron mottling!
	float airflow_streak = mix(noise3d(vec3(v_obj_pos.x * 22.0, v_obj_pos.y * 22.0, v_obj_pos.z * 2.6)), iso_hammer, isotropic_grain);
	float macro_scorch = noise3d(v_obj_pos * 1.25) * 0.58 + noise3d(v_obj_pos * 3.80) * 0.42;
	float soot_streak = mix(smoothstep(0.54, 0.84, noise3d(vec3(v_obj_pos.x * 6.5, v_obj_pos.y * 6.5, v_obj_pos.z * 1.3))),
	                        smoothstep(0.46, 0.82, noise3d(v_obj_pos * 4.8) * 0.62 + noise3d(v_obj_pos * 14.5) * 0.38), isotropic_grain);
	// Razor-sharp continuous bare-titanium chipped paint wear STRICTLY locked to real 3D CAD chamfers & beveled armor corners!
	vec3 dn_dx = dFdx(v_obj_nrm);
	vec3 dn_dy = dFdy(v_obj_nrm);
	float bevel_mask = smoothstep(0.055, 0.24, length(dn_dx) + length(dn_dy));
	float chip_breakup = smoothstep(0.22, 0.78, noise3d(v_obj_pos * 42.0) * 0.65 + noise3d(v_obj_pos * 110.0) * 0.35);
	float curv_edge = bevel_mask * (0.42 + 0.58 * chip_breakup);
	float grit_mod = mix(0.84, 1.07, micro_grain * 0.35 + mill_brush * 0.30 + airflow_streak * 0.35);

	float slope_ao = mix(0.74, 1.04, smoothstep(-0.45, 0.85, obj_n.y));
	vec3 base_col = mix(color_dark, color_light, clamp(panel_tone_ao * 0.62 + macro_scorch * 0.38, 0.0, 1.0)) * slope_ao * grit_mod;
	// Organic combat soot/scorch trails & cavity grime darkening in recessed seams (kills toy plastic completely!)
	base_col *= mix(0.76, 1.04, smoothstep(0.16, 0.82, airflow_streak * 0.52 + macro_scorch * 0.48));
	base_col *= mix(1.0, 0.72, soot_streak * 0.48 * edge_wear_strength);
	// Crisp bare brushed-titanium chipped edge wear + fine grazing micro-scratches on armor chamfers!
	float total_wear = clamp(edge_wear * 0.38 + curv_edge * edge_wear_strength * 1.05 + micro_scratch * edge_wear_strength * 0.14, 0.0, 0.86);
	vec3 wear_metal = mix(color_light * 1.20, vec3(0.60, 0.64, 0.70), 0.74);
	base_col = mix(base_col, wear_metal, total_wear * 0.72);
	base_col *= mix(0.62, 1.03, smoothstep(0.22, 0.74, panel_tone_ao));

	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fres = pow(max(1.0 - ndv, 1e-5), 3.6);

	vec3 flash_tint = mix(rim_color, vec3(1.0, 0.76, 0.45), 0.60);
	ALBEDO = mix(base_col, base_col * 1.25 + flash_tint * 0.25, hit_flash * 0.55);
	METALLIC = clamp((metallic_val + total_wear * 0.56) * (1.0 - hit_flash * 0.20), 0.0, 0.96);
	ROUGHNESS = clamp(mix(rough_min, rough_max, clamp(grime_rough + (micro_grain * 0.42 + mill_brush * 0.32 + soot_streak * 0.26 - 0.5) * 0.28, 0.0, 1.0)) - total_wear * 0.28, 0.18, 0.96);
	SPECULAR = specular_val;
	CLEARCOAT = clearcoat_val * (1.0 - total_wear * 0.70);
	CLEARCOAT_ROUGHNESS = clearcoat_rough;
	EMISSION = win_col + rim_color * fres * rim_strength + flash_tint * (0.14 + fres * 1.35) * hit_flash;
}
