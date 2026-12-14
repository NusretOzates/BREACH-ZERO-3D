shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

// AAA Photographic Banded Gas Giant Moon Shader (faithful to BREACH ZERO 2D space_bg.png!).
// Smooth swirling zonal atmospheric bands, deep night crescent terminator & crisp Rayleigh limb glow.

uniform vec3 band_deep : source_color = vec3(0.07, 0.12, 0.24);
uniform vec3 band_mid : source_color = vec3(0.18, 0.28, 0.46);
uniform vec3 band_bright : source_color = vec3(0.46, 0.58, 0.76);
uniform vec3 rim_color : source_color = vec3(0.32, 0.66, 1.00);
uniform vec3 sun_dir = vec3(-0.72, 0.24, -0.65);

varying vec3 v_local_pos;
varying vec3 v_world_nrm;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise3(vec3 p) {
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
	v_local_pos = normalize(VERTEX);
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_world_nrm);
	vec3 sdir = normalize(sun_dir);
	vec3 vdir = normalize(VIEW);
	vec3 view_nrm = normalize(NORMAL);

	// Zonal gas-giant bands with subtle atmospheric turbulence
	float turb = vnoise3(v_local_pos * 5.2 + vec3(TIME * 0.005, 0.0, 0.0)) * 0.24
		+ vnoise3(v_local_pos * 12.0) * 0.10;
	float lat = v_local_pos.y * 6.5 + turb * 2.4;
	float b1 = 0.5 + 0.5 * sin(lat * 2.2);
	float b2 = 0.5 + 0.5 * cos(lat * 5.1 + turb * 3.0);
	vec3 albedo = mix(band_deep, band_mid, b1);
	albedo = mix(albedo, band_bright, b2 * 0.42);

	// Dramatic sunlit crescent terminator + deep cosmic night hemisphere w/ crisp Rayleigh limb!
	float ndotl = dot(n, sdir);
	float day = smoothstep(-0.14, 0.56, ndotl);
	float fres = pow(max(1.0 - clamp(dot(view_nrm, vdir), 0.0, 1.0), 1e-5), 3.4);
	float sun_rim = smoothstep(-0.30, 0.40, ndotl);

	vec3 col = albedo * (0.045 + 0.94 * day);
	col += rim_color * fres * (0.22 + 1.15 * sun_rim);
	ALBEDO = col;
}
