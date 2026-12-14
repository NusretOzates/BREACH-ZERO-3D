shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// AAA Pure Reflective Bolted Warship Deck Shader tuned for Godot 4.8 Forward+ SSR & Mobile speed!
// - Zero Cartesian Tron neon grid lines: 100% authentic industrial bolted dark warship armor plates!
// - Fast single-tap horizontal floor sampling (3x less texture bandwidth on mobile!) w/ crisp bevel normals!
// - Organic weathered oil/scuff roughness modulation so reflections gleam naturally across every ship interior!

uniform sampler2D deck_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float uv_scale = 0.24;
uniform vec3 theme_tint : source_color = vec3(0.76, 0.84, 0.96);
uniform float metallic_val : hint_range(0.0, 1.0) = 0.76;
uniform float rough_polish : hint_range(0.08, 0.6) = 0.18;
uniform float bump_strength : hint_range(0.0, 0.8) = 0.36;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 tex;
	// Fast path: 99% of deck fragments are flat horizontal floors -> single texture tap instead of 3-tap triplanar!
	if (abs(v_world_nrm.y) > 0.92) {
		tex = texture(deck_tex, v_world_pos.xz * uv_scale).rgb;
	} else {
		vec3 a = abs(v_world_nrm);
		vec3 blend = a * a;
		blend /= max(blend.x + blend.y + blend.z, 0.0001);
		vec3 cx = texture(deck_tex, v_world_pos.zy * uv_scale).rgb;
		vec3 cy = texture(deck_tex, v_world_pos.xz * uv_scale).rgb;
		vec3 cz = texture(deck_tex, v_world_pos.xy * uv_scale).rgb;
		tex = cx * blend.x + cy * blend.y + cz * blend.z;
	}

	float lum = dot(tex, vec3(0.299, 0.587, 0.114));
	float plate_mask = smoothstep(0.06, 0.26, lum);
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhdx = dFdx(lum);
	float dhdy = dFdy(lum);
	vec3 surf_grad = cross(dpdy, NORMAL) * dhdx + cross(NORMAL, dpdx) * dhdy;
	float sg_len = length(surf_grad);
	if (sg_len > 0.0001) {
		float dist_atten = clamp(22.0 / max(length(VERTEX), 1.0), 0.22, 1.0);
		NORMAL = normalize(NORMAL - (surf_grad / sg_len) * bump_strength * dist_atten);
	}

	// Organic subtle industrial deck scuff & oil-sheen variation (breaks up floor tile repetition!)
	float wear = 0.5 + 0.28 * sin(v_world_pos.x * 0.37 + cos(v_world_pos.z * 0.29))
		+ 0.22 * cos(v_world_pos.z * 0.53 - sin(v_world_pos.x * 0.41));
	float center_aisle = smoothstep(4.6, 3.2, abs(v_world_pos.x));

	vec3 base_col = pow(max(tex, vec3(1e-5)), vec3(1.10)) * theme_tint * mix(0.68, 0.84, center_aisle * 0.55 + wear * 0.35);
	ALBEDO = base_col;
	METALLIC = mix(0.24, metallic_val, plate_mask);
	ROUGHNESS = mix(0.84, clamp(rough_polish + (1.0 - wear) * 0.14, 0.10, 0.48), plate_mask);
	SPECULAR = 0.62;
}
