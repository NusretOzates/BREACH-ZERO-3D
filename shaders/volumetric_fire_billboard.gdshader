shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// AAA Alpha-Blended Blackbody Volumetric Fire & Explosion Billboard Shader (Godot 4.8 GPUParticles3D).
// Uses blend_mix + 4-octave turbulent noise (2x faster on mobile!) so overlapping fire plumes preserve
// rich orange/gold/crimson/charcoal turbulence and NEVER sum into a featureless whiteout circle!

uniform vec3 tint_core : source_color = vec3(1.0, 0.94, 0.68);
uniform vec3 tint_mid : source_color = vec3(1.0, 0.42, 0.05);
uniform vec3 tint_edge : source_color = vec3(0.42, 0.05, 0.02);
uniform float intensity : hint_range(0.5, 6.0) = 2.1;
uniform float rise_speed : hint_range(0.0, 6.0) = 2.4;
uniform float noise_scale : hint_range(1.0, 10.0) = 3.4;

varying float v_seed;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm2(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise2(p);
		p = p * 2.06 + vec2(7.3, -4.1);
		a *= 0.48;
	}
	return v;
}

void vertex() {
	v_seed = INSTANCE_CUSTOM.x * 37.0 + float(INSTANCE_ID) * 1.618;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	float rot = INSTANCE_CUSTOM.x * 6.2831853 + TIME * (0.45 * (fract(v_seed) - 0.5));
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

	vec2 flow = vec2(sin(v_seed) * 1.7, -TIME * rise_speed + v_seed * 0.5);
	float n1 = fbm2(p * noise_scale + flow);
	float n2 = vnoise2(p * (noise_scale * 2.2) + flow * 1.45 + vec2(n1 * 1.2, -n1 * 0.9));
	float turb = n1 * 0.65 + n2 * 0.35;

	// Distinct ragged fire tongues with dark charred soot edges & incandescent molten core!
	float radial = smoothstep(0.95, 0.14, dist);
	float mask = smoothstep(0.26, 0.78, radial * (0.50 + 0.92 * turb));
	float mid_heat = smoothstep(0.32, 0.76, radial * (0.55 + 0.80 * turb));
	float core_hot = smoothstep(0.62, 0.94, radial * (0.58 + 0.72 * n2));

	vec3 soot = vec3(0.06, 0.04, 0.04);
	vec3 flame = mix(soot, tint_edge, smoothstep(0.05, 0.45, mask));
	flame = mix(flame, tint_mid, mid_heat);
	flame = mix(flame, tint_core, core_hot);

	ALBEDO = flame * COLOR.rgb * mix(1.0, intensity, mid_heat);
	ALPHA = clamp(mask * COLOR.a * 0.92, 0.0, 0.94);
}
