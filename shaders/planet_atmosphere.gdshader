shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Procedural lit alien gas-giant planet with swirling banded cloud layers & glowing cyan atmospheric rim!

uniform vec3 band_a : source_color = vec3(0.04, 0.10, 0.22);
uniform vec3 band_b : source_color = vec3(0.11, 0.24, 0.42);
uniform vec3 band_c : source_color = vec3(0.24, 0.44, 0.62);
uniform vec3 atmo_color : source_color = vec3(0.14, 0.72, 1.00);
uniform vec3 sun_dir = vec3(0.58, 0.42, -0.69);

varying vec3 v_local;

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
	v_local = normalize(VERTEX);
}

void fragment() {
	float turb = vnoise(v_local * 5.0 + vec3(TIME * 0.012, 0.0, 0.0)) * 0.45
		+ vnoise(v_local * 11.0 - vec3(TIME * 0.02, 0.0, 0.0)) * 0.22;
	float lat = sin((v_local.y + turb * 0.28) * 14.0) * 0.5 + 0.5;
	vec3 surf = mix(band_a, band_b, smoothstep(0.15, 0.65, lat));
	surf = mix(surf, band_c, smoothstep(0.65, 0.95, lat + turb * 0.3));

	vec3 w_nrm = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float day = smoothstep(-0.18, 0.55, dot(w_nrm, normalize(sun_dir)));
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.6);

	ALBEDO = surf * (0.08 + 0.92 * day);
	ROUGHNESS = 0.78;
	METALLIC = 0.05;
	EMISSION = atmo_color * fres * (0.35 + 1.85 * day);
}
