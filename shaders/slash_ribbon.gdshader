shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// AAA Dual-UV Scrolling FBM Fire-Erosion Weapon Trail Shader!
// Erodes outer edges organically into licking volcanic flame tongues (ZERO hard polygonal straight edges!).
// UV.x = 0 (trailing dissipating tail) -> 1 (leading razor weapon edge)
// UV.y = 0 (hilt / inner trail) -> 1 (blazing blade tip / outer cutting edge)

uniform vec3 blade_color : source_color = vec3(1.00, 0.24, 0.02);
uniform vec3 core_color  : source_color = vec3(1.00, 0.88, 0.42);
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float intensity  : hint_range(0.5, 6.0) = 2.8;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.32);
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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise2(p);
		p *= 2.05;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	// Dual scrolling turbulent fire wisps along blade sweep direction
	float f1 = fbm(vec2(UV.x * 5.5 - TIME * 7.5, UV.y * 4.5));
	float f2 = fbm(vec2(UV.x * 11.0 - TIME * 13.0, UV.y * 9.0 + f1 * 1.4));
	float fire_n = f1 * 0.58 + f2 * 0.42;

	// Soft feather at ALL 4 borders so ZERO straight quad/triangle seam can EVER appear!
	float tail_fade = smoothstep(0.04, 0.86, UV.x);
	float head_cap  = smoothstep(1.0, 0.90, UV.x);
	float inner_fade = smoothstep(0.05, 0.58, UV.y);
	float outer_fade = smoothstep(1.0, 0.78, UV.y);
	float base_shape = tail_fade * head_cap * inner_fade * outer_fade;

	// Noise-eroded flame tongues: ragged dissolving tail & licking outer fire edge!
	float erosion_thresh = mix(0.68, 0.14, base_shape);
	float flame_body = smoothstep(erosion_thresh, erosion_thresh + 0.24, fire_n * (0.55 + 0.75 * base_shape));

	// Tight scorching white-gold spine strictly along the leading cutting edge!
	float hot_core = smoothstep(0.62, 0.94, UV.x) * smoothstep(0.45, 0.88, UV.y) * smoothstep(0.98, 0.86, UV.y);
	hot_core *= (0.55 + 0.65 * f2);

	// Blackbody flame ramp: deep crimson ember edge -> roaring fiery orange -> white-hot core
	vec3 deep_red = blade_color * vec3(0.55, 0.18, 0.12);
	vec3 col = mix(deep_red, blade_color, clamp(flame_body * 1.25, 0.0, 1.0));
	col = mix(col, core_color, clamp(hot_core * 1.15, 0.0, 1.0));

	float mask = flame_body * fade_alpha;
	if (mask < 0.015) {
		discard;
	}
	ALBEDO = col * intensity * (0.55 + 1.15 * hot_core);
	ALPHA = clamp(mask * 0.88, 0.0, 0.92);
}
