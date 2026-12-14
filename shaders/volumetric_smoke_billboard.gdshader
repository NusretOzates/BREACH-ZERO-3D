shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// AAA Billowing Volumetric Smoke Plume Billboard Shader (Godot 4.8 GPUParticles3D).
// Renders soft turbulent dark smoke puffs with subtle internal firelight rim (zero round ball artifacts!).

uniform vec3 smoke_dark : source_color = vec3(0.045, 0.048, 0.060);
uniform vec3 smoke_lit : source_color = vec3(0.22, 0.14, 0.10);
uniform float opacity_scale : hint_range(0.1, 1.5) = 0.78;
uniform float noise_scale : hint_range(1.0, 8.0) = 2.8;

varying float v_seed;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm2(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise2(p);
		p = p * 2.04 + vec2(-5.2, 6.7);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_seed = INSTANCE_CUSTOM.x * 41.0 + float(INSTANCE_ID) * 2.31;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	float rot = INSTANCE_CUSTOM.x * 6.2831853 + TIME * (0.22 * (fract(v_seed) - 0.5));
	float cs = cos(rot);
	float sn = sin(rot);
	mat4 cam_billboard = mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * cs + INV_VIEW_MATRIX[1].xyz * sn, 0.0),
		vec4(-INV_VIEW_MATRIX[0].xyz * sn + INV_VIEW_MATRIX[1].xyz * cs, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz, 0.0),
		vec4(MODEL_MATRIX[3].xyz, 1.0)
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * cam_billboard * mat4(
		vec4(sx, 0.0, 0.0, 0.0),
		vec4(0.0, sy, 0.0, 0.0),
		vec4(0.0, 0.0, sz, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float dist = length(p);
	if (dist >= 1.0) {
		discard;
	}
	float n = fbm2(p * noise_scale + vec2(v_seed * 0.4, -TIME * 0.45));
	float radial = smoothstep(0.95, 0.16, dist);
	float puff = smoothstep(0.22, 0.80, radial * (0.55 + 0.72 * n));

	// Directional fire-rim shading: warmer near bottom/core, dark billowing soot at top/edge
	float lit_grad = clamp(0.55 - p.y * 0.35 + (n - 0.5) * 0.5, 0.0, 1.0);
	vec3 col = mix(smoke_dark, smoke_lit, lit_grad) * COLOR.rgb;
	ALBEDO = col;
	ALPHA = clamp(puff * COLOR.a * opacity_scale, 0.0, 0.90);
}
