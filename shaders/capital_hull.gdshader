shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Photorealistic triplanar sci-fi capital dreadnought armor plating shader!
// Samples our 2K Nano Banana 3 warship greeble texture and automatically extracts the warm
// amber-gold micro-windows into crisp glowing HDR emission!

uniform sampler2D hull_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float uv_scale = 0.24;
uniform float window_emission = 4.2;
uniform vec3 hull_tint : source_color = vec3(0.55, 0.62, 0.72);

varying vec3 v_obj_pos;
varying vec3 v_obj_nrm;

void vertex() {
	v_obj_pos = VERTEX;
	v_obj_nrm = normalize(NORMAL);
}

void fragment() {
	// Mobile-Vulkan NaN-safe triplanar blend (avoids pow(0.0, 4.0)!)
	vec3 a = abs(v_obj_nrm);
	vec3 a2 = a * a;
	vec3 blend = a2 * a2;
	blend /= max(blend.x + blend.y + blend.z, 0.0001);

	vec3 cx = texture(hull_tex, v_obj_pos.zy * uv_scale).rgb;
	vec3 cy = texture(hull_tex, v_obj_pos.xz * uv_scale).rgb;
	vec3 cz = texture(hull_tex, v_obj_pos.xy * uv_scale).rgb;
	vec3 tex = cx * blend.x + cy * blend.y + cz * blend.z;

	// Auto-extract warm amber/gold lit viewport windows from the greeble texture!
	float warm = clamp((tex.r - tex.b) * 3.8, 0.0, 1.0);
	float bright = smoothstep(0.32, 0.62, tex.r);
	float win_mask = warm * bright;

	ALBEDO = tex * hull_tint * (1.0 - win_mask * 0.4);
	METALLIC = 0.78 * (1.0 - win_mask);
	ROUGHNESS = mix(0.30, 0.52, 1.0 - clamp(tex.g * 1.4, 0.0, 1.0));
	EMISSION = vec3(1.0, 0.74, 0.32) * win_mask * window_emission;
}
