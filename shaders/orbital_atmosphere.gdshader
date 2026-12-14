shader_type spatial;
render_mode blend_add, depth_draw_never, cull_front, unshaded;

// Razor-thin ISS-style Rayleigh atmospheric limb hugging the curved orbital horizon!
uniform vec3 sun_dir = vec3(-0.24, 0.08, -0.96);
uniform vec3 atmo_color : source_color = vec3(0.18, 0.62, 1.00);
uniform vec3 sunrise_gold : source_color = vec3(1.00, 0.72, 0.36);

varying vec3 v_world_nrm;

void vertex() {
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndotv = clamp(dot(n, v), 0.0, 1.0);
	// Tight razor-sharp atmospheric curve (never thick foggy halo!)
	float rim = pow(max(1.0 - ndotv, 1e-5), 6.8);
	float edge_fade = smoothstep(0.0, 0.18, ndotv);
	float band = rim * edge_fade * 2.6;

	vec3 sd = normalize(sun_dir);
	float day = smoothstep(-0.26, 0.38, dot(normalize(v_world_nrm), sd));
	vec3 view_world = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	float sun_align = pow(max(dot(view_world, sd), 1e-5), 6.0);

	vec3 col = mix(atmo_color, sunrise_gold, sun_align * 0.45);
	ALBEDO = col * band * (0.24 + 1.05 * day);
	ALPHA = clamp(band * (0.18 + 0.76 * day), 0.0, 1.0);
}
