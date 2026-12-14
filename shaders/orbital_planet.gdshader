shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

// Photographic Low-Orbit Brooding Planetary Surface Shader (unshaded to prevent double-lighting whiteout!):
// - Deep midnight-sapphire oceans & dark brooding continents with sharp 3D storm-cloud relief shadows
// - Grazing golden orbital sunrise terminator + shimmering specular ocean reflection ribbon
// - Razor-thin luminous Rayleigh atmospheric horizon edge (NEVER washed-out flat white!)

uniform sampler2D planet_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sun_dir = vec3(-0.24, 0.08, -0.96);
uniform vec3 sector_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 atmo_blue : source_color = vec3(0.18, 0.58, 1.00);
uniform vec3 sun_gold : source_color = vec3(1.00, 0.82, 0.52);
uniform float cloud_drift = 0.0012;

varying vec3 v_world_nrm;
varying vec3 v_world_pos;

void vertex() {
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 sd = normalize(sun_dir);
	vec3 wn = normalize(v_world_nrm);
	vec3 view_world = normalize(CAMERA_POSITION_WORLD - v_world_pos);

	vec2 uv_p = vec2(fract(UV.x * 2.2 + TIME * cloud_drift), UV.y * 1.5);
	vec3 sat_raw = texture(planet_tex, uv_p).rgb;
	// Sample shifted slightly toward sun to compute crisp 3D storm-cloud self-shadowing!
	vec3 sat_sh = texture(planet_tex, uv_p + vec2(-0.0022, -0.0016)).rgb;

	float lum = dot(sat_raw, vec3(0.299, 0.587, 0.114));
	float lum_sh = dot(sat_sh, vec3(0.299, 0.587, 0.114));
	float cloud_mask = smoothstep(0.42, 0.72, lum);
	float cloud_ridge = clamp((lum - lum_sh) * 6.5, -0.35, 0.45);
	float blue_dom = clamp((sat_raw.b - max(sat_raw.r, sat_raw.g)) * 4.2, 0.0, 1.0);
	float ocean_mask = clamp(blue_dom * (1.0 - cloud_mask * 0.92), 0.0, 1.0);

	// Rich deep cinematic color grading (deep sapphire oceans, crisp silver-white storm ridges!)
	vec3 deep_ocean = vec3(0.018, 0.055, 0.145);
	vec3 land_base = pow(max(sat_raw, vec3(1e-5)), vec3(1.65)) * 0.55;
	vec3 surface = mix(land_base, deep_ocean, ocean_mask * 0.78);
	vec3 cloud_col = vec3(0.76, 0.80, 0.86) * (0.72 + cloud_ridge * 0.75);
	surface = mix(surface, cloud_col, cloud_mask * 0.86);
	surface *= mix(vec3(1.0), sector_tint, 0.52);

	// Grazing sunlight + brooding deep twilight shadow + warm golden sunset terminator
	float ndotl = dot(wn, sd);
	float day = smoothstep(-0.18, 0.52, ndotl);
	float term_v = (ndotl + 0.02) * 5.2;
	float terminator = exp(-(term_v * term_v));
	vec3 sun_tint = mix(vec3(0.92, 0.96, 1.00), sun_gold, terminator * 0.85);

	// Shimmering golden solar glint across dark open ocean water (guarded against zero half-vector)!
	vec3 hv_sum = sd + view_world;
	float hv_len = length(hv_sum);
	vec3 half_v = (hv_len > 0.0001) ? (hv_sum / hv_len) : wn;
	float glint_core = pow(max(dot(wn, half_v), 1e-5), 96.0);
	float glint_broad = pow(max(dot(wn, half_v), 1e-5), 22.0);
	vec3 ocean_glint = sun_gold * (glint_core * 2.4 + glint_broad * 0.45) * (0.28 + 0.72 * ocean_mask) * (1.0 - cloud_mask * 0.85) * smoothstep(-0.08, 0.28, ndotl);

	// Razor-thin luminous electric atmospheric horizon curve!
	float ndotv = clamp(dot(wn, view_world), 0.0, 1.0);
	float fres_razor = pow(max(1.0 - ndotv, 1e-5), 5.6);
	float fres_soft = pow(max(1.0 - ndotv, 1e-5), 2.8);
	vec3 horizon_col = mix(atmo_blue, sun_gold, pow(max(dot(-view_world, sd), 1e-5), 5.0) * 0.45);
	vec3 atmo_scatter = horizon_col * (fres_razor * 1.85 + fres_soft * 0.16) * (0.22 + 0.95 * day);

	vec3 final_col = surface * (0.045 + 0.86 * day) * sun_tint + ocean_glint + atmo_scatter;
	ALBEDO = final_col;
}
