shader_type sky;
// AAA Deep-Space Photographic Skybox faithful to BREACH ZERO's cosmic sectors:
// - Pitch-dark deep space void (#020307) with C-infinity seamless domain-warped cosmic dust clouds (ZERO grid/seam artifacts!)
// - 4 razor-crisp sparkling Hubble pinpoint starfield layers (hero blue/gold/white stars + rich galactic dust)
// - Clean cinema orbital sun with delicate horizontal anamorphic flare (capped HDR to prevent glow-mipmap rings!)

uniform vec3 sun_dir = vec3(-0.24, 0.08, -0.96);
uniform vec3 sector_nebula_tint : source_color = vec3(0.05, 0.11, 0.24);
uniform float sun_visibility : hint_range(0.0, 1.0) = 1.0;

float hash31(vec3 p) {
	p = fract(p * vec3(443.8975, 397.2973, 491.1871));
	p += dot(p, p.yxz + 19.19);
	return fract((p.x + p.y) * p.z);
}

vec3 hash33(vec3 p) {
	p = fract(p * vec3(443.8975, 397.2973, 491.1871));
	p += dot(p, p.yxz + 19.19);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// 100% C-infinity smooth trigonometric 3D wave cloud (ZERO floor/cell discontinuities anywhere on the sphere!)
float smooth_wave3(vec3 p) {
	return 0.5 + 0.5 * (
		sin(p.x * 1.13 + cos(p.y * 1.47 + p.z * 0.89)) *
		cos(p.y * 1.31 - sin(p.z * 1.23 + p.x * 0.77)) *
		cos(p.z * 0.97 + sin(p.x * 1.19 - p.y * 0.83))
	);
}

float nebula_fbm(vec3 p) {
	const mat3 ROT = mat3(
		vec3( 0.00,  0.80,  0.60),
		vec3(-0.80,  0.36, -0.48),
		vec3(-0.60, -0.48,  0.64)
	);
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * smooth_wave3(p);
		p = ROT * p * 1.92 + vec3(1.7, -2.3, 1.1);
		a *= 0.5;
	}
	return v;
}

vec3 star_layer(vec3 dir, float scale, float density, float sigma) {
	vec3 p = dir * scale;
	vec3 cell = floor(p);
	vec3 f = fract(p) - 0.5;
	vec3 rnd = hash33(cell);
	if (rnd.x < density) {
		return vec3(0.0);
	}
	vec3 offset = (rnd - 0.5) * 0.54;
	vec3 diff = f - offset;
	float d2 = dot(diff, diff);
	float core = exp(-d2 / (sigma * sigma));
	float mag = 0.38 + 0.62 * pow(max(hash31(cell + 11.3), 1e-5), 1.8);
	float temp = hash31(cell + 37.9);
	vec3 tint = mix(vec3(0.66, 0.85, 1.00), vec3(1.00, 0.86, 0.68), temp);
	tint = mix(tint, vec3(0.98, 0.99, 1.00), 0.42);
	return tint * core * mag;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 sdir = normalize(sun_dir);

	// True deep outer-space black + silky C-infinity domain-warped interstellar nebula dust!
	vec3 col = vec3(0.002, 0.004, 0.008);
	float band_v = (dir.y * 0.78 + dir.x * 0.46 + 0.04) * 2.1;
	float band = exp(-(band_v * band_v));
	float n1 = nebula_fbm(dir * 2.2 + vec3(0.8, 1.5, -0.6));
	float n2 = nebula_fbm(dir * 3.8 + vec3(n1 * 1.8, -n1 * 1.4, n1 * 0.9));
	float dust = smoothstep(0.28, 0.78, n1 * 0.5 + n2 * 0.5) * (0.22 + 0.78 * band);
	vec3 neb_core = mix(sector_nebula_tint * 0.65, sector_nebula_tint * 1.85 + vec3(0.024, 0.050, 0.095), n2);
	col += neb_core * dust * 0.34;

	// 4 crisp sparkling Hubble pinpoint starfield layers (razor-sharp stars visible clearly at 1080p-4K!)
	vec3 stars = vec3(0.0);
	stars += star_layer(dir, 72.0,  0.962, 0.068) * 1.65;
	stars += star_layer(dir, 138.0, 0.946, 0.088) * 1.25;
	stars += star_layer(dir, 235.0, 0.924, 0.112) * 0.82;
	stars += star_layer(dir, 370.0, 0.898, 0.140) * 0.46;
	col += min(stars, vec3(1.55));

	// Clean cinema orbital sun disc + delicate anamorphic flare (capped cleanly so bloom never forms rings!)
	float sdot = max(dot(dir, sdir), 1e-5);
	vec3 sun_col = vec3(1.00, 0.97, 0.90) * pow(sdot, 9500.0) * 3.4;
	sun_col += vec3(1.00, 0.84, 0.56) * pow(sdot, 1200.0) * 0.86;
	sun_col += vec3(0.88, 0.58, 0.30) * pow(sdot, 160.0) * 0.11;

	vec3 right_sun = normalize(cross(vec3(0.0, 1.0, 0.0), sdir));
	vec3 up_sun = normalize(cross(sdir, right_sun));
	float dx = dot(dir, right_sun);
	float dy = dot(dir, up_sun);
	float flare_h = exp(-abs(dy) * 220.0) * exp(-abs(dx) * 9.0) * smoothstep(0.76, 0.99, sdot);
	sun_col += vec3(0.92, 0.86, 0.78) * flare_h * 0.28;
	col += sun_col * sun_visibility;

	// High-contrast orbital IBL reflections (crisp metallic specular highlights without washing out dark titanium!)
	if (AT_CUBEMAP_PASS) {
		float below = max(-dir.y, 1e-5);
		float above = max(dir.y, 0.0);
		vec3 earth_bounce = (vec3(0.10, 0.22, 0.42) + sector_nebula_tint * 0.65) * pow(below, 1.2);
		vec3 sky_fill = vec3(0.06, 0.09, 0.16) * above;
		col = col * 0.85 + earth_bounce + sky_fill + vec3(0.035, 0.048, 0.072);
	}

	COLOR = col;
}
