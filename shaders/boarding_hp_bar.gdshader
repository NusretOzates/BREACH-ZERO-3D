shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float fill_ratio : hint_range(0.0, 1.0) = 1.0;
uniform float trail_ratio : hint_range(0.0, 1.0) = 1.0;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 fill_color : source_color = vec4(1.0, 0.24, 0.12, 1.0);
uniform vec4 low_color : source_color = vec4(1.0, 0.08, 0.06, 1.0);
uniform vec4 trail_color : source_color = vec4(1.0, 0.90, 0.45, 1.0);
uniform vec4 bg_color : source_color = vec4(0.03, 0.04, 0.07, 0.92);
uniform vec4 border_color : source_color = vec4(0.55, 0.68, 0.82, 0.72);

void vertex() {
	// Camera-facing billboard that preserves exact quad mesh scale & zero Z-fighting!
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * sx,
		INV_VIEW_MATRIX[1] * sy,
		INV_VIEW_MATRIX[2] * sz,
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 uv = UV;
	float bx = 0.022;
	float by = 0.14;
	bool in_inner = (uv.x >= bx && uv.x <= (1.0 - bx) && uv.y >= by && uv.y <= (1.0 - by));

	if (!in_inner) {
		vec3 bcol = mix(border_color.rgb, vec3(1.0, 0.95, 0.72), hit_flash);
		ALBEDO = bcol;
		ALPHA = clamp(border_color.a + hit_flash * 0.25, 0.0, 1.0);
	} else {
		float ix = clamp((uv.x - bx) / (1.0 - 2.0 * bx), 0.0, 1.0);
		float iy = clamp((uv.y - by) / (1.0 - 2.0 * by), 0.0, 1.0);

		vec3 col = bg_color.rgb;
		float a = bg_color.a;

		if (ix <= trail_ratio && ix > fill_ratio) {
			col = trail_color.rgb * 1.65;
			a = 0.98;
		} else if (ix <= fill_ratio) {
			vec3 base_c = mix(low_color.rgb, fill_color.rgb, smoothstep(0.15, 0.55, fill_ratio));
			// Crisp vertical sheen — stays unmistakably crimson-red even on frame 1 of impact!
			float sheen = 0.85 + 0.35 * smoothstep(0.65, 0.15, iy);
			col = mix(base_c * sheen * 1.65, vec3(1.0, 0.56, 0.36) * 1.9, hit_flash * 0.26);
			a = 1.0;
		}

		// Subtle 25% tactical segment ticks inside inner bar
		float seg = abs(fract(ix * 4.0) - 0.5);
		if (ix > 0.05 && ix < 0.95 && seg > 0.485) {
			col *= 0.45;
		}

		ALBEDO = col;
		ALPHA = a;
	}
}
