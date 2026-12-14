shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// AAA Volumetric Ionized Thruster Exhaust Plume (works at ANY CylinderMesh height!).
// Convention: CylinderMesh(cap_top=false, cap_bottom=false) with top_radius = nozzle (wide), bottom_radius = tip (narrow).
// Godot CylinderMesh side-wall UV.y maps 0.0 (top/nozzle) -> 0.5 (bottom/tip), so v_t = UV.y * 2.0!

uniform vec3 core_color : source_color = vec3(0.88, 0.96, 1.00);
uniform vec3 outer_color : source_color = vec3(0.14, 0.64, 1.00);
uniform float intensity : hint_range(0.5, 10.0) = 4.6;
uniform float flip_uv : hint_range(0.0, 1.0) = 0.0;

varying float v_t;

void vertex() {
	float raw_t = clamp(UV.y * 2.0, 0.0, 1.0);
	v_t = mix(raw_t, 1.0 - raw_t, flip_uv);
}

void fragment() {
	float ndotv = max(abs(dot(normalize(NORMAL), normalize(VIEW))), 1e-5);
	float fres = pow(ndotv, 1.35);
	float len_fade = pow(max(1.0 - v_t, 1e-5), 1.55);
	float nozzle_soft = smoothstep(0.0, 0.08, v_t);
	float pulse = 0.88 + 0.12 * sin(TIME * 52.0 - v_t * 16.0);
	float mach_ring = 0.86 + 0.14 * cos(v_t * 22.0 - TIME * 28.0);
	float glow = max(fres * len_fade * nozzle_soft * pulse * mach_ring, 1e-5);

	vec3 col = mix(outer_color, core_color, pow(clamp(glow * 1.15, 1e-5, 1.0), 0.72));
	ALBEDO = col * glow * intensity;
	ALPHA = clamp(glow * 1.25, 0.0, 1.0);
}
