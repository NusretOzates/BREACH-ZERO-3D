extends Node
## Global Graphics Quality Preset manager (Autoload: GraphicsSettings).
## Godot 4.8 Forward+ RTX Cinema Pipeline:
## - ULTRA (RTX): AgX Cinema Tonemap, 4x MSAA + TAA, Full-Res SSAO, Full-Res SSIL (Space & Indoors),
##                96-Step SSR (Space & Indoors), Real-Time SDFGI Multi-Bounce GI (Indoors),
##                Cinematic Volumetric Fog God-Rays, Multi-Level HDR Bloom & Filmic Color Grade!
## - HIGH:        AgX Tonemap, 2x MSAA + TAA, SSAO, SSR (Indoors), VolumetricFog, Shadows
## - MOBILE:      Lightweight fallback preset

signal quality_changed(preset: int)

enum Preset { ULTRA, HIGH, MOBILE }

const SETTINGS_PATH := "user://settings.cfg"

var current_preset: int = Preset.ULTRA


func _ready() -> void:
	var is_mobile := OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	current_preset = Preset.MOBILE if is_mobile else Preset.ULTRA
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		current_preset = clampi(int(cfg.get_value("graphics", "preset", current_preset)), Preset.ULTRA, Preset.MOBILE)


func cycle_preset() -> void:
	set_preset((current_preset + 1) % 3)


func set_preset(preset: int) -> void:
	current_preset = clampi(preset, Preset.ULTRA, Preset.MOBILE)
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("graphics", "preset", current_preset)
	cfg.save(SETTINGS_PATH)
	quality_changed.emit(current_preset)


func get_preset_locale_key() -> String:
	match current_preset:
		Preset.ULTRA: return "quality_ultra"
		Preset.HIGH: return "quality_high"
		_: return "quality_mobile"


func apply_to_scene(env: Environment, key_light: DirectionalLight3D, vp: Viewport, indoors: bool = false, fog_color: Color = Color(0.08, 0.14, 0.24)) -> void:
	if vp != null:
		match current_preset:
			Preset.ULTRA:
				vp.msaa_3d = Viewport.MSAA_4X
				vp.use_taa = true
				vp.scaling_3d_scale = 1.0
			Preset.HIGH:
				vp.msaa_3d = Viewport.MSAA_2X
				vp.use_taa = true
				vp.scaling_3d_scale = 1.0
			Preset.MOBILE:
				vp.msaa_3d = Viewport.MSAA_DISABLED
				vp.use_taa = false
				vp.scaling_3d_scale = 0.85

	if env != null:
		# Godot 4.8 AgX Cinema Tonemapping + Filmic Contrast/Saturation Grading!
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.tonemap_agx_white = 5.2
		env.tonemap_agx_contrast = 1.26
		env.tonemap_exposure = 1.06 if not indoors else 1.12
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.0
		env.adjustment_contrast = 1.07
		env.adjustment_saturation = 1.10

		match current_preset:
			Preset.ULTRA:
				# FULL RTX 4080 VISUAL MAGIC: Full-Res SSAO + SSIL + 96-Step SSR + Indoor SDFGI + Volumetric Fog!
				env.ssao_enabled = true
				env.ssao_radius = 1.05
				env.ssao_intensity = 2.35
				env.ssao_power = 1.65
				env.ssao_detail = 0.65
				env.ssr_enabled = true
				env.ssr_max_steps = 96
				env.ssr_fade_in = 0.12
				env.ssr_fade_out = 2.2
				env.ssr_depth_tolerance = 0.22
				env.ssil_enabled = true
				env.ssil_radius = 4.6
				env.ssil_intensity = 1.10 if indoors else 0.72
				env.ssil_sharpness = 0.88
				env.sdfgi_enabled = indoors
				if indoors:
					env.sdfgi_use_occlusion = true
					env.sdfgi_bounce_feedback = 0.65
					env.sdfgi_energy = 1.15
					env.sdfgi_normal_bias = 1.1
				env.volumetric_fog_enabled = indoors
				if indoors:
					env.volumetric_fog_density = 0.016
					env.volumetric_fog_albedo = fog_color
					env.volumetric_fog_emission = fog_color * 0.26
					env.volumetric_fog_emission_energy = 0.52
					env.volumetric_fog_anisotropy = 0.68
					env.volumetric_fog_length = 48.0
				env.glow_enabled = true
				env.glow_normalized = true
				env.glow_intensity = 0.64
				env.glow_strength = 0.96
				env.glow_bloom = 0.12
				env.glow_hdr_threshold = 1.48
				env.glow_hdr_luminance_cap = 14.0
				env.set_glow_level(1, 0.35)
				env.set_glow_level(2, 0.85)
				env.set_glow_level(3, 0.72)
				env.set_glow_level(4, 0.48)
				env.set_glow_level(5, 0.24)
			Preset.HIGH:
				env.ssao_enabled = true
				env.ssao_radius = 0.80
				env.ssao_intensity = 1.6
				env.ssr_enabled = indoors
				env.ssr_max_steps = 48
				env.ssil_enabled = indoors
				env.sdfgi_enabled = false
				env.volumetric_fog_enabled = indoors
				if indoors:
					env.volumetric_fog_density = 0.012
					env.volumetric_fog_albedo = fog_color
					env.volumetric_fog_emission = fog_color * 0.18
					env.volumetric_fog_emission_energy = 0.38
					env.volumetric_fog_anisotropy = 0.55
					env.volumetric_fog_length = 44.0
				env.glow_enabled = true
				env.glow_intensity = 0.54
				env.glow_bloom = 0.08
				env.glow_hdr_threshold = 1.56
			Preset.MOBILE:
				env.ssao_enabled = false
				env.ssr_enabled = false
				env.ssil_enabled = false
				env.sdfgi_enabled = false
				env.volumetric_fog_enabled = false
				env.glow_enabled = true
				env.glow_intensity = 0.48
				env.glow_bloom = 0.06
				env.glow_hdr_threshold = 1.68

	if key_light != null:
		key_light.shadow_enabled = (current_preset != Preset.MOBILE)
