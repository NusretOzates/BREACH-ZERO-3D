shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Animated turbulent plasma / holographic canopy / violet railgun coil / volcanic lava shader.
// Zero textures, crisp glow on both Desktop and Mobile GL Compatibility.

uniform vec3 color_deep : source_color = vec3(0.00, 0.24, 0.52);
uniform vec3 color_mid : source_color = vec3(0.04, 0.82, 1.00);
uniform vec3 color_hot : source_color = vec3(0.60, 1.00, 1.00);
uniform float emission_strength : hint_range(0.0, 8.0) = 2.6;
uniform float turbulence_scale = 5.5;
uniform float flow_speed = 1.25;
uniform float crust_strength : hint_range(0.0, 1.0) = 0.0;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_obj_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i);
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

void vertex() {
	v_obj_pos = VERTEX;
}

void fragment() {
	vec3 p = v_obj_pos * turbulence_scale;
	float t = TIME * flow_speed;
	float n1 = vnoise(p + vec3(0.0, t * 0.45, -t));
	float n2 = vnoise(p * 2.1 + vec3(n1 * 1.4, -t * 0.7, t * 0.6));
	float n3 = vnoise(p * 4.3 - vec3(n2 * 1.1, t * 0.35, -t * 0.5));
	float energy = clamp(n1 * 0.50 + n2 * 0.36 + n3 * 0.14, 0.0, 1.0);

	// Multi-stop volcanic lava gradient + optional dark cracked floating basalt slag crust islands (crust_strength > 0)!
	float crack_vein = 1.0 - smoothstep(0.04, 0.24, abs(energy - 0.50));
	float crust_island = smoothstep(0.56, 0.76, vnoise(p * 1.35 + vec3(n1 * 0.8, 0.0, -t * 0.25))) * crust_strength;

	vec3 col = mix(color_deep, color_mid, smoothstep(0.18, 0.56, energy));
	col = mix(col, color_hot, smoothstep(0.56, 0.86, clamp(energy + crack_vein * 0.35 * crust_strength, 0.0, 1.0)));
	vec3 dark_slag = vec3(0.038, 0.018, 0.014);
	col = mix(col, dark_slag, crust_island * 0.88);
	col = mix(col, vec3(1.0), hit_flash * 0.75);

	float emit_mask = mix(1.0, clamp(1.0 - crust_island * 0.94, 0.04, 1.0), step(0.01, crust_strength));
	ALBEDO = col;
	METALLIC = mix(0.08, 0.42, crust_island);
	ROUGHNESS = mix(0.14, 0.78, crust_island);
	EMISSION = col * (emission_strength * emit_mask + hit_flash * 1.5);
}
