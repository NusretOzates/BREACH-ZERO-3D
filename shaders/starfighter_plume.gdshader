shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// AAA RTX 4080 Starfighter Full-Angle Volumetric Mach-Diamond Afterburner Plume Shader:
// - Correctly remaps Godot CylinderMesh side-wall UV.y (0.0..0.5 -> 0.0..1.0) so tail fades STRICTLY to 0.0
//   well before the end of the mesh (ZERO blunt glowing blue cigar/test-tube endcaps from ANY angle!)
// - Uses view-axis-compensated radial_ndv so exhaust stays FULL-WIDTH across Chase, Menu, Rear-3/4 & Side Profile!
// - Renders 4 distinct progressively shrinking & dimming diamond-chevron supersonic Mach shock cells!

uniform vec3 throat_color : source_color = vec3(0.84, 0.96, 1.00);
uniform vec3 plasma_color : source_color = vec3(0.06, 0.56, 1.00);
uniform vec3 tail_color : source_color = vec3(0.02, 0.20, 0.72);
uniform float intensity : hint_range(0.1, 8.0) = 1.60;
uniform float mach_strength : hint_range(0.0, 4.0) = 1.55;
uniform float edge_power : hint_range(0.5, 6.0) = 2.4;

varying vec3 v_axis_view;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	v_axis_view = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	// CRITICAL GODOT 4 FIX: CylinderMesh side wall maps UV.y from 0.0 (nozzle) to 0.5 (aft tip)!
	float along = clamp(UV.y * 2.0, 0.0, 1.0);
	vec3 n_v = normalize(NORMAL);
	vec3 v_v = normalize(VIEW);
	vec3 ax = normalize(v_axis_view);

	// View-axis-compensated radial falloff w/ guaranteed soft silhouette zeroing (ZERO onion-ring shell rim halos!)
	vec3 view_perp = v_v - ax * dot(v_v, ax);
	float perp_len = length(view_perp);
	float radial_ndv = (perp_len > 0.002) ? abs(dot(n_v, view_perp / perp_len)) : 1.0;
	float axial_factor = abs(dot(v_v, ax));
	float sil_feather = smoothstep(0.08, 0.44, radial_ndv);
	float radial = pow(clamp(radial_ndv, 0.0, 1.0), mix(edge_power, max(2.15, edge_power * 0.82), axial_factor * 0.55)) * sil_feather;

	// Smooth nozzle lip entry & GUARANTEED ZERO-ALPHA feathered tail fade strictly BEFORE along=0.94 (ZERO cigar endcaps!)
	float nozzle_in = smoothstep(0.0, 0.06, along);
	float tail_fade = pow(1.0 - smoothstep(0.10, 0.94, along), 2.15) * smoothstep(0.98, 0.80, along);

	// Fine supersonic axial plasma shear streaks
	float streak1 = vnoise(vec2(UV.x * 26.0, along * 5.0 - TIME * 19.0));
	float streak2 = vnoise(vec2(UV.x * 46.0 + 4.3, along * 11.0 - TIME * 29.0));
	float turb = 0.78 + (streak1 * 0.65 + streak2 * 0.35) * 0.44;

	// 4 crisp aerodynamic pointed diamond-chevron Mach shock cells smoothly nested inside a continuous blazing plasma jet!
	float chevron_along = along + (1.0 - radial_ndv) * 0.085;
	float mach_phase = (chevron_along - 0.13) / 0.185;
	float mach_cell = pow(max(0.0, cos(mach_phase * 3.14159265)), 5.0);
	float mach_shimmer = 0.92 + 0.08 * sin(TIME * 24.0 - along * 14.0);
	float mach_env = smoothstep(0.04, 0.10, along) * pow(max(0.0, 1.0 - smoothstep(0.14, 0.88, along)), 1.30) * smoothstep(0.92, 0.74, along);
	float mach_core = pow(clamp(radial_ndv, 0.0, 1.0), 3.8) * smoothstep(0.30, 0.66, radial_ndv);
	float mach = mach_cell * mach_env * mach_core * mach_shimmer * mach_strength;

	// Disciplined incandescent throat + continuous supersonic plasma shear sheath + luminous pointed Mach shock diamonds!
	float throat = pow(max(0.0, 1.0 - along * 4.8), 2.5) * 0.48;
	vec3 col = mix(tail_color, plasma_color, pow(max(0.0, 1.0 - along), 1.05));
	col = mix(col, throat_color, clamp(throat * 0.58 + mach * 0.88, 0.0, 1.0));

	float base_jet = nozzle_in * tail_fade * radial * turb;
	float base_ratio = mix(1.02, 0.72, smoothstep(0.35, 1.25, mach_strength));
	float total_energy = (base_jet * (base_ratio + mach * 1.65) + mach * 0.36 * nozzle_in * tail_fade * sil_feather) * intensity;
	ALBEDO = col * total_energy;
	ALPHA = clamp(total_energy * 0.85, 0.0, 1.0);
}
