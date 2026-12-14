shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded;

// Lightweight additive hit-flash overlay for native glTF 2.0 2K-PBR meshes (`pbr_*`),
// preserving 100% native Godot 4.8 Forward+ StandardMaterial3D PBR rendering at rest!
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0, 0.88, 0.62);

void fragment() {
	if (hit_flash <= 0.002) {
		discard;
	}
	float fres = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.6);
	float pulse = hit_flash * (0.42 + 0.95 * fres);
	ALBEDO = flash_color * (1.8 + 1.4 * hit_flash);
	ALPHA = clamp(pulse, 0.0, 0.92);
}
