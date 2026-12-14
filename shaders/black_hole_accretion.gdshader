shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Clean, Zero-Artifact Relativistic Black Hole + Lensed Star Streaks + Curved Accretion Disk
// Strictly HDR-clamped (zero TAA/Bloom NaN blowup, zero horizontal step chop!).
uniform vec3 inner_plasma_col : source_color = vec3(0.86, 0.94, 1.00);
uniform vec3 mid_blue_col     : source_color = vec3(0.28, 0.58, 1.00);
uniform vec3 outer_violet_col : source_color = vec3(0.42, 0.22, 0.78);
uniform vec3 warm_dust_col    : source_color = vec3(0.95, 0.44, 0.16);
uniform float spin_speed = 0.18;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Subtle -10 deg cosmic tilt matching cathedral arch horizon
	float ca = cos(0.175);
	float sa = sin(0.175);
	vec2 pr = vec2(p.x * ca - p.y * sa, p.x * sa + p.y * ca);

	float r = length(pr);
	float ang = atan(pr.y, pr.x);

	// 1. Pitch-Black Event Horizon Singularity Sphere
	float bh_rad = 0.245;
	float hole_mask = 1.0 - smoothstep(bh_rad - 0.008, bh_rad + 0.014, r);

	// 2. Curved Relativistic Gravitationally-Lensed Star Streaks around the Black Hole!
	float lens_zone = smoothstep(bh_rad + 0.04, bh_rad + 0.16, r) * smoothstep(0.94, 0.40, r);
	float polar_r = r * 26.0;
	float ring_idx = floor(polar_r);
	float ring_f = fract(polar_r);
	float star_seed = hash21(vec2(ring_idx, floor((ang + 3.14159) * 5.5)));
	float arc_pos = fract((ang + 3.14159) * 5.5 + star_seed * 6.28);
	float star_streak = smoothstep(0.92, 0.99, star_seed)
		* exp(-pow((ring_f - 0.5) / 0.16, 2.0))
		* smoothstep(0.12, 0.48, arc_pos) * smoothstep(0.88, 0.52, arc_pos);
	vec3 lensed_stars = mix(inner_plasma_col, warm_dust_col, fract(star_seed * 17.3)) * star_streak * lens_zone * 1.15;

	// 3. Smooth 360-deg Einstein Photon Ring + Upper & Lower Lensed Accretion Arches (strictly outside bh_rad!)
	float outside_bh = smoothstep(bh_rad - 0.006, bh_rad + 0.018, r);
	float photon_ring = exp(-pow((r - (bh_rad + 0.012)) / 0.014, 2.0)) * 2.35 * outside_bh;
	float arch_turb = fbm(vec2(ang * 4.5 + TIME * spin_speed, r * 14.0));
	float lensing_arch = exp(-pow((r - (bh_rad + 0.055)) / 0.052, 2.0))
		* (0.42 + 0.58 * abs(pr.y / max(r, 0.001))) * (0.58 + 0.72 * arch_turb) * outside_bh;
	float outer_corona = exp(-pow((r - (bh_rad + 0.155)) / 0.150, 2.0))
		* (0.35 + 0.72 * fbm(vec2(ang * 3.0 - TIME * spin_speed * 0.4, r * 6.5))) * outside_bh;

	// 4. Smooth Gently-Curved Equatorial Relativistic Plasma Disk (ZERO horizontal step cutoff!)
	// Slight downward foreshortening arc across the lower front face of the event horizon
	float y_curve = pr.y + 0.032 * cos(clamp(pr.x * 2.2, -1.57, 1.57));
	float disk_h = 0.018 + 0.022 * smoothstep(0.12, 0.90, abs(pr.x));
	float core_beam = exp(-pow(y_curve / disk_h, 2.0)) * smoothstep(0.95, 0.28, abs(pr.x));
	float swirl_band = exp(-pow(y_curve / (disk_h * 3.2), 2.0)) * smoothstep(0.95, 0.22, abs(pr.x));
	float disk_fbm = fbm(vec2(pr.x * 8.5 - TIME * 0.72, y_curve * 30.0));
	float disk_fine = vnoise(vec2(pr.x * 22.0 - TIME * 1.4, y_curve * 58.0));
	float doppler = clamp(0.94 - pr.x * 0.34, 0.58, 1.32);
	float disk_val = (core_beam * 1.45 + swirl_band * (0.35 + 0.75 * disk_fbm)) * (0.70 + 0.42 * disk_fine) * doppler;

	// Clean color synthesis — strictly clamped below 3.8 HDR so AgX + TAA stay razor-clean!
	vec3 ring_col = inner_plasma_col * photon_ring
		+ mix(mid_blue_col, inner_plasma_col, smoothstep(0.36, 0.26, r)) * lensing_arch * 1.25
		+ mix(outer_violet_col, warm_dust_col, clamp(-pr.y * 0.6 + 0.35, 0.0, 1.0)) * outer_corona * 0.55;
	vec3 disk_col = mix(mid_blue_col, inner_plasma_col, clamp(core_beam * 0.85 + 0.22, 0.0, 1.0)) * disk_val * 1.35;

	float edge_fade = smoothstep(0.96, 0.66, r);
	vec3 glow = clamp((ring_col + disk_col + lensed_stars) * edge_fade, vec3(0.0), vec3(3.6));

	// Pure, division-free alpha composite: pitch-black event horizon cleanly pierced ONLY by smooth foreground plasma beam!
	float beam_over_hole = clamp(core_beam * 1.35 + swirl_band * disk_fbm * 0.55, 0.0, 1.0);
	float visible_hole = hole_mask * (1.0 - beam_over_hole);
	float glow_a = clamp(max(max(glow.r, glow.g), glow.b) * 0.72, 0.0, 1.0);

	ALBEDO = glow * (1.0 - visible_hole);
	ALPHA = clamp(max(visible_hole, glow_a), 0.0, 1.0);
}
