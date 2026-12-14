shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Soft Turbulent Shader-Eroded Explosion Shockwave Ring (replaces raw solid TorusMesh hoops!).
uniform vec3 ring_color : source_color = vec3(1.0, 0.56, 0.18);
uniform float fade_alpha : hint_range(0.0, 1.0) = 0.45;
uniform float ring_thickness : hint_range(0.02, 0.35) = 0.12;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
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

void vertex() {
	// Camera-facing shockwave pulse!
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	mat4 cam_bb = mat4(
		vec4(INV_VIEW_MATRIX[0].xyz, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz, 0.0),
		vec4(MODEL_MATRIX[3].xyz, 1.0)
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * cam_bb * mat4(
		vec4(sx, 0.0, 0.0, 0.0),
		vec4(0.0, sy, 0.0, 0.0),
		vec4(0.0, 0.0, sz, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r >= 1.0) {
		discard;
	}
	// Seamless periodic polar direction (0 transcendentals & 100% NaN-safe at center p == 0!)
	vec2 dir_p = (r > 1e-4) ? (p / r) : vec2(1.0, 0.0);
	float turb = vnoise2(dir_p * 2.4 + vec2(TIME * 0.65, r * 3.2));
	float d = abs(r - 0.80 + (turb - 0.5) * 0.045);
	float wave = smoothstep(ring_thickness, 0.0, d);
	float inner_haze = smoothstep(0.80, 0.32, r) * 0.07;
	float alpha = (wave * (0.60 + 0.45 * turb) + inner_haze) * fade_alpha;
	vec3 col = mix(ring_color, vec3(1.0, 0.96, 0.85), wave * 0.45);
	ALBEDO = col * 1.65;
	ALPHA = clamp(alpha, 0.0, 0.52);
}
