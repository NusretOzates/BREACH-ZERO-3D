class_name Explosion3D
extends Node3D
## AAA Multi-Layer Volumetric 3D Explosion VFX (Godot 4.8 GPUParticles3D + Blackbody Billboards):
## 1. Soft turbulent camera-facing shockwave pulse (shockwave_ring.gdshader — ZERO raw solid TorusMesh hoops!)
## 2. Alpha-blended blackbody fireball billows (volumetric_fire_billboard.gdshader — ZERO whiteout disc!)
## 3. Billowing dark soot smoke clouds + high-velocity molten sparks + transient OmniLight3D
## Enforces active explosion cap & reuses static meshes/curves for locked 60 FPS on Mobile & Desktop!

var _color: Color = Color(1.0, 0.52, 0.10)
var _radius: float = 1.8
var _duration: float = 0.85
var _ring_only: bool = false
var _elapsed: float = 0.0
var _counted: bool = false

var _flash_mesh: MeshInstance3D = null
var _ring_mesh: MeshInstance3D = null
var _light: OmniLight3D = null

static var _active_count: int = 0
static var _quad_mesh: QuadMesh = null
static var _spark_mesh: BoxMesh = null
static var _fire_shader: Shader = null
static var _smoke_shader: Shader = null
static var _ring_shader: Shader = null
static var _fire_scale_tex: CurveTexture = null
static var _smoke_scale_tex: CurveTexture = null


static func clear_static_cache() -> void:
	_active_count = 0
	_quad_mesh = null
	_spark_mesh = null
	_fire_shader = null
	_smoke_shader = null
	_ring_shader = null
	_fire_scale_tex = null
	_smoke_scale_tex = null


static func _ensure_shared_resources() -> void:
	if _quad_mesh == null:
		_quad_mesh = QuadMesh.new()
		_quad_mesh.size = Vector2(1.8, 1.8)
	if _spark_mesh == null:
		_spark_mesh = BoxMesh.new()
		_spark_mesh.size = Vector3(0.055, 0.54, 0.055)
	if _fire_shader == null:
		_fire_shader = load("res://shaders/volumetric_fire_billboard.gdshader")
	if _smoke_shader == null:
		_smoke_shader = load("res://shaders/volumetric_smoke_billboard.gdshader")
	if _ring_shader == null:
		_ring_shader = load("res://shaders/shockwave_ring.gdshader")
	if _fire_scale_tex == null:
		var fc := Curve.new()
		fc.add_point(Vector2(0.0, 0.38))
		fc.add_point(Vector2(0.26, 1.20))
		fc.add_point(Vector2(1.0, 0.42))
		_fire_scale_tex = CurveTexture.new()
		_fire_scale_tex.curve = fc
	if _smoke_scale_tex == null:
		var sc := Curve.new()
		sc.add_point(Vector2(0.0, 0.45))
		sc.add_point(Vector2(0.45, 1.30))
		sc.add_point(Vector2(1.0, 1.85))
		_smoke_scale_tex = CurveTexture.new()
		_smoke_scale_tex.curve = sc


func setup(tint: Color, radius: float = 1.6, duration: float = 0.42, ring_only: bool = false) -> void:
	_color = tint
	_radius = maxf(0.45, radius)
	_duration = maxf(duration, 0.22 if ring_only else 0.78)
	_ring_only = ring_only


func _exit_tree() -> void:
	if _counted:
		_active_count = maxi(0, _active_count - 1)
		_counted = false


func _ready() -> void:
	_ensure_shared_resources()
	var gfx: Node = get_node_or_null("/root/GraphicsSettings")
	var is_mobile := (gfx != null and int(gfx.get("current_preset")) == 2)
	var is_headless := (DisplayServer.get_name() == "headless")
	var max_active := 6 if is_mobile else 14

	if _active_count >= max_active:
		queue_free()
		return
	_active_count += 1
	_counted = true

	# Soft shader-eroded shockwave pulse (ZERO flat solid Saturn TorusMesh rings!)
	var rmat := ShaderMaterial.new()
	rmat.shader = _ring_shader
	rmat.set_shader_parameter("ring_color", _color)
	rmat.set_shader_parameter("fade_alpha", 0.46 if _ring_only else 0.28)
	rmat.set_shader_parameter("ring_thickness", 0.10 if _ring_only else 0.05)

	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.mesh = _quad_mesh
	_ring_mesh.material_override = rmat
	add_child(_ring_mesh)

	if _ring_only:
		return

	# 1. Brief incandescent core spark flash + transient dynamic OmniLight3D
	var fmat := ShaderMaterial.new()
	fmat.shader = _fire_shader
	fmat.set_shader_parameter("tint_core", Color(1.0, 0.96, 0.80))
	fmat.set_shader_parameter("tint_mid", _color.lerp(Color(1.0, 0.54, 0.12), 0.5))
	fmat.set_shader_parameter("tint_edge", Color(_color.r * 0.52, _color.g * 0.10, _color.b * 0.04))
	fmat.set_shader_parameter("intensity", 2.4)
	fmat.set_shader_parameter("rise_speed", 1.8)
	fmat.set_shader_parameter("noise_scale", 3.2)

	_flash_mesh = MeshInstance3D.new()
	_flash_mesh.mesh = _quad_mesh
	_flash_mesh.material_override = fmat
	add_child(_flash_mesh)

	if not is_mobile:
		_light = OmniLight3D.new()
		_light.light_color = _color.lerp(Color(1.0, 0.85, 0.55), 0.45)
		_light.light_energy = clampf(_radius * 4.2, 4.0, 24.0)
		_light.omni_range = clampf(_radius * 7.5, 9.0, 48.0)
		add_child(_light)

	if is_headless:
		return

	# 2. Alpha-Blended Blackbody Fireball Plume (vivid orange/gold/crimson turbulence, NEVER flat white!)
	var fire_p := GPUParticles3D.new()
	fire_p.amount = 10 if is_mobile else (22 if _radius >= 2.0 else 14)
	fire_p.lifetime = _duration * 0.72
	fire_p.one_shot = true
	fire_p.explosiveness = 0.86
	fire_p.visibility_aabb = AABB(Vector3(-_radius * 5.0, -_radius * 5.0, -_radius * 5.0), Vector3.ONE * _radius * 10.0)

	var fire_pm := ParticleProcessMaterial.new()
	fire_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	fire_pm.emission_sphere_radius = _radius * 0.24
	fire_pm.direction = Vector3(0.0, 1.0, 0.0)
	fire_pm.spread = 180.0
	fire_pm.initial_velocity_min = _radius * 0.40
	fire_pm.initial_velocity_max = _radius * 1.45
	fire_pm.gravity = Vector3(0.0, 0.5, 0.0)
	fire_pm.damping_min = 4.2
	fire_pm.damping_max = 6.8
	fire_pm.scale_min = _radius * 0.78
	fire_pm.scale_max = _radius * 1.55
	fire_pm.scale_curve = _fire_scale_tex

	var fire_grad := Gradient.new()
	fire_grad.colors = PackedColorArray([
		Color(1.0, 0.96, 0.82, 0.96),
		_color.lerp(Color(1.0, 0.48, 0.08), 0.55),
		Color(_color.r * 0.72, _color.g * 0.18, _color.b * 0.06, 0.68),
		Color(0.14, 0.03, 0.02, 0.0),
	])
	fire_grad.offsets = PackedFloat32Array([0.0, 0.28, 0.66, 1.0])
	var fire_grad_tex := GradientTexture1D.new()
	fire_grad_tex.gradient = fire_grad
	fire_pm.color_ramp = fire_grad_tex
	fire_p.process_material = fire_pm

	var fire_mat := ShaderMaterial.new()
	fire_mat.shader = _fire_shader
	fire_mat.set_shader_parameter("tint_core", Color(1.0, 0.95, 0.70))
	fire_mat.set_shader_parameter("tint_mid", _color.lerp(Color(1.0, 0.40, 0.04), 0.5))
	fire_mat.set_shader_parameter("tint_edge", Color(_color.r * 0.55, _color.g * 0.10, _color.b * 0.03))
	fire_mat.set_shader_parameter("intensity", 2.05)
	fire_mat.set_shader_parameter("rise_speed", 2.2)
	fire_mat.set_shader_parameter("noise_scale", 3.5)

	var fire_quad := _quad_mesh.duplicate() as QuadMesh
	fire_quad.material = fire_mat
	fire_p.draw_pass_1 = fire_quad
	fire_p.emitting = true
	add_child(fire_p)

	# 3. Billowing Dark Volumetric Smoke Plume
	if not is_mobile:
		var smoke_p := GPUParticles3D.new()
		smoke_p.amount = 18 if _radius >= 2.0 else 10
		smoke_p.lifetime = _duration * 0.98
		smoke_p.one_shot = true
		smoke_p.explosiveness = 0.82
		smoke_p.visibility_aabb = fire_p.visibility_aabb

		var sm_pm := ParticleProcessMaterial.new()
		sm_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		sm_pm.emission_sphere_radius = _radius * 0.36
		sm_pm.spread = 180.0
		sm_pm.initial_velocity_min = _radius * 0.55
		sm_pm.initial_velocity_max = _radius * 1.65
		sm_pm.gravity = Vector3(0.0, 0.85, 0.0)
		sm_pm.damping_min = 2.8
		sm_pm.damping_max = 4.6
		sm_pm.scale_min = _radius * 1.05
		sm_pm.scale_max = _radius * 1.90
		sm_pm.scale_curve = _smoke_scale_tex
		var sm_grad := Gradient.new()
		sm_grad.colors = PackedColorArray([
			Color(1.0, 0.82, 0.68, 0.48),
			Color(0.58, 0.56, 0.62, 0.64),
			Color(0.28, 0.30, 0.36, 0.0),
		])
		sm_grad.offsets = PackedFloat32Array([0.0, 0.38, 1.0])
		var sm_gt := GradientTexture1D.new()
		sm_gt.gradient = sm_grad
		sm_pm.color_ramp = sm_gt
		smoke_p.process_material = sm_pm

		var sm_mat := ShaderMaterial.new()
		sm_mat.shader = _smoke_shader
		sm_mat.set_shader_parameter("smoke_dark", Color(0.035, 0.038, 0.048))
		sm_mat.set_shader_parameter("smoke_lit", _color.lerp(Color(0.24, 0.14, 0.08), 0.65) * 0.45)
		sm_mat.set_shader_parameter("opacity_scale", 0.72)
		sm_mat.set_shader_parameter("noise_scale", 3.1)

		var sm_quad := _quad_mesh.duplicate() as QuadMesh
		sm_quad.material = sm_mat
		smoke_p.draw_pass_1 = sm_quad
		smoke_p.emitting = true
		add_child(smoke_p)

	# 4. High-Velocity Glowing Sparks & Hull Shards (reuses shared _spark_mesh!)
	var spark_p := GPUParticles3D.new()
	spark_p.amount = 14 if is_mobile else (36 if _radius >= 2.0 else 18)
	spark_p.lifetime = _duration * 0.86
	spark_p.one_shot = true
	spark_p.explosiveness = 0.96
	spark_p.visibility_aabb = fire_p.visibility_aabb

	var sp_pm := ParticleProcessMaterial.new()
	sp_pm.particle_flag_align_y = true
	sp_pm.spread = 180.0
	sp_pm.initial_velocity_min = _radius * 5.2
	sp_pm.initial_velocity_max = _radius * 12.8
	sp_pm.gravity = Vector3(0.0, -4.5, 0.0)
	sp_pm.damping_min = 1.2
	sp_pm.damping_max = 2.6
	sp_pm.scale_min = clampf(_radius * 0.24, 0.28, 1.0)
	sp_pm.scale_max = clampf(_radius * 0.54, 0.55, 1.75)
	var sp_grad := Gradient.new()
	sp_grad.colors = PackedColorArray([
		Color(1.0, 0.98, 0.86, 1.0),
		_color.lerp(Color(1.0, 0.72, 0.22), 0.4),
		Color(_color.r, _color.g * 0.3, _color.b * 0.1, 0.0),
	])
	sp_grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var sp_gt := GradientTexture1D.new()
	sp_gt.gradient = sp_grad
	sp_pm.color_ramp = sp_gt
	spark_p.process_material = sp_pm

	var sp_mat := StandardMaterial3D.new()
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sp_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sp_mat.vertex_color_use_as_albedo = true
	sp_mat.emission_enabled = true
	sp_mat.emission = _color.lerp(Color.WHITE, 0.45)
	sp_mat.emission_energy_multiplier = 4.0
	var sp_mesh := _spark_mesh.duplicate() as BoxMesh
	sp_mesh.material = sp_mat
	spark_p.draw_pass_1 = sp_mesh
	spark_p.emitting = true
	add_child(spark_p)


func _process(delta: float) -> void:
	_elapsed += delta
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	if t >= 1.0:
		queue_free()
		return

	var fade := 1.0 - t

	if _flash_mesh != null:
		var ft := clampf(_elapsed / (_duration * 0.26), 0.0, 1.0)
		var s := lerpf(0.45, _radius * 1.45, 1.0 - pow(1.0 - ft, 3.0))
		_flash_mesh.scale = Vector3.ONE * s
		var fm := _flash_mesh.material_override as ShaderMaterial
		if fm != null:
			fm.set_shader_parameter("intensity", maxf(0.0, (1.0 - ft) * 2.6))
		if ft >= 0.99:
			_flash_mesh.visible = false

	if _ring_mesh != null:
		var ring_dur := _duration if _ring_only else minf(_duration * 0.32, 0.26)
		var rt := clampf(_elapsed / maxf(ring_dur, 0.08), 0.0, 1.0)
		var rs := lerpf(0.32, _radius * (1.65 if _ring_only else 1.78), 1.0 - pow(1.0 - rt, 3.0))
		_ring_mesh.scale = Vector3.ONE * rs
		var rm := _ring_mesh.material_override as ShaderMaterial
		if rm != null:
			rm.set_shader_parameter("fade_alpha", maxf(0.0, (1.0 - rt) * (0.44 if _ring_only else 0.26)))
		if rt >= 0.99:
			_ring_mesh.visible = false

	if _light != null:
		_light.light_energy = clampf(_radius * 4.2, 4.0, 24.0) * pow(fade, 2.2)
