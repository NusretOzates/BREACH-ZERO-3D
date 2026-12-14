shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Procedural vertex-displaced craggy volcanic/mineral space asteroid shader!
// Turns a subdivided sphere into sharp realistic faceted space rock with crater ridges & mineral veins.

uniform vec3 rock_dark : source_color = vec3(0.035, 0.038, 0.048);
uniform vec3 rock_mid : source_color = vec3(0.095, 0.102, 0.122);
uniform vec3 rock_ridge : source_color = vec3(0.175, 0.190, 0.225);
uniform vec3 rim_tint : source_color = vec3(0.16, 0.52, 0.85);

varying vec3 v_pos;
varying float v_elev;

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

float rock_height(vec3 n) {
	float ridge1 = 1.0 - abs(vnoise(n * 2.1 + vec3(3.1, 1.7, 4.9)) * 2.0 - 1.0);
	float ridge2 = 1.0 - abs(vnoise(n * 4.5 + vec3(9.4, 2.3, 6.1)) * 2.0 - 1.0);
	float crater = smoothstep(0.62, 0.92, vnoise(n * 3.2 - vec3(2.2, 5.1, 1.3)));
	return ridge1 * 0.32 + ridge2 * 0.14 - crater * 0.22;
}

void vertex() {
	vec3 dir = normalize(VERTEX);
	float h = rock_height(dir);
	v_elev = h;
	VERTEX = VERTEX + dir * h;
	v_pos = VERTEX;
}

void fragment() {
	// Recompute crisp faceted/craggy rock normals in screen space!
	vec3 f_nrm = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	float micro = vnoise(v_pos * 10.5) * 0.6 + vnoise(v_pos * 24.0) * 0.4;

	vec3 col = mix(rock_dark, rock_mid, smoothstep(-0.08, 0.22, v_elev));
	col = mix(col, rock_ridge, smoothstep(0.24, 0.44, v_elev) * micro);
	col *= (0.72 + 0.48 * micro);

	NORMAL = normalize(mix(NORMAL, f_nrm, 0.65));
	float fres = pow(1.0 - clamp(dot(NORMAL, normalize(VIEW)), 0.0, 1.0), 3.6);

	ALBEDO = col;
	METALLIC = 0.24 + micro * 0.22;
	ROUGHNESS = 0.62 + (1.0 - micro) * 0.28;
	EMISSION = rim_tint * fres * 0.16;
}
