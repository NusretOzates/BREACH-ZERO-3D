shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// AAA Multi-Band Translucent Planetary Ring Shader w/ Cassini Division & Planet Eclipse Shadow!

uniform vec3 ring_inner_col : source_color = vec3(0.42, 0.52, 0.72);
uniform vec3 ring_outer_col : source_color = vec3(0.68, 0.78, 0.94);
uniform float inner_ratio : hint_range(0.1, 0.9) = 0.58;
uniform float opacity : hint_range(0.05, 1.0) = 0.62;
uniform vec3 sun_dir = vec3(-0.72, 0.24, -0.65);

varying vec3 v_local_pos;

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	float r = length(v_local_pos.xz);
	float t = clamp((r - inner_ratio) / max(1.0 - inner_ratio, 0.01), 0.0, 1.0);
	if (t <= 0.005 || t >= 0.995) {
		discard;
	}

	// Crisp concentric icy ring ringlets + dramatic dark Cassini gap!
	float edge_fade = smoothstep(0.0, 0.14, t) * smoothstep(1.0, 0.82, t);
	float bands = 0.62 + 0.24 * sin(t * 48.0) + 0.14 * cos(t * 112.0);
	float cg = (t - 0.62) * 18.0;
	float cassini_gap = 1.0 - 0.82 * exp(-(cg * cg));
	float ig = (t - 0.28) * 24.0;
	float inner_gap = 1.0 - 0.45 * exp(-(ig * ig));

	// Realistic planet-cast eclipse shadow across the night side of the rings!
	vec3 sdir = normalize(sun_dir);
	vec3 flat_p = vec3(v_local_pos.x, 0.0, v_local_pos.z);
	float plen = max(length(flat_p), 0.0001);
	vec3 pdir = flat_p / plen;
	float along_sun = dot(pdir, sdir);
	float perp_dist = length(flat_p - sdir * dot(flat_p, sdir));
	float planet_shadow = (along_sun < 0.0) ? smoothstep(inner_ratio * 0.68, inner_ratio * 0.98, perp_dist) : 1.0;
	float eclipse = min(smoothstep(-0.62, -0.15, along_sun) * 0.55 + 0.45, 0.14 + 0.86 * planet_shadow);

	vec3 col = mix(ring_inner_col, ring_outer_col, t) * bands * (0.18 + 0.82 * eclipse);
	ALBEDO = col;
	ALPHA = clamp(edge_fade * cassini_gap * inner_gap * opacity * (0.55 + 0.45 * bands), 0.0, 0.88);
}
