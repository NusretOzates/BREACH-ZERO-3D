class_name BoardingEnemy3D
extends CharacterBody3D
## 3D Boarding Interior Enemy (exact 2D parity across all 3 enemy archetypes):
## - Kind.TROOPER (0): Cyborg melee infantry (base HP 6 + bonus, staggers on hit w/ 3-hit poise immunity)
## - Kind.ELITE   (1): Heavy armored juggernaut (base HP 12 + bonus, permanent poise, sweeping greatsword)
## - Kind.JETPACK (2): Hovering aerial trooper (base HP max(4, 5 + bonus/2), flickering red telegraph laser + 2-bolt burst)

signal defeated(enemy_node: Node3D)
signal health_changed(cur_hp: int, max_hp_val: int)

enum Kind { TROOPER, ELITE, JETPACK }

const LAYER_WORLD: int = 32
const LAYER_ENEMY: int = 128

const MODELS: Array[String] = [
	"res://assets/models/boarding/boarding_trooper.glb",
	"res://assets/models/boarding/boarding_elite.glb",
	"res://assets/models/boarding/boarding_jetpack.glb",
]
const COMMANDER_MODEL: String = "res://assets/models/boarding/boarding_commander.glb"

var kind: int = Kind.TROOPER
var max_hp: int = 6
var hp: int = 6
var move_speed: float = 5.4
var has_permanent_poise: bool = false
var is_commander: bool = false

var _target: BoardingPlayer3D = null
var _accent: Color = Color(1.0, 0.42, 0.14)
var _visual: Node3D = null
var _anim_player: AnimationPlayer = null
var _mats: Array[ShaderMaterial] = []
var _hp_bar_mesh: MeshInstance3D = null
var _hp_bar_mat: ShaderMaterial = null
var _hp_bar_root: Node3D = null
var _hp_ratio: float = 1.0
var _hp_trail_ratio: float = 1.0
var _telegraph_beam: MeshInstance3D = null
var _telegraph_light: OmniLight3D = null
var _jet_fx_root: Node3D = null
var _swing_sfx: AudioStreamPlayer3D = null
var _slam_sfx: AudioStreamPlayer3D = null
var _strike_hit_pending: bool = false
var _strike_impact_left: float = 0.0
var _sword_base_att: BoneAttachment3D = null
var _sword_tip_att: BoneAttachment3D = null
var _blade_trail_mi: MeshInstance3D = null
var _blade_trail_mesh: ImmediateMesh = null
var _blade_trail_mat: ShaderMaterial = null
var _trail_pts: Array = []

static var _hp_bar_shader: Shader = null
static var _cleave_shader: Shader = null
static var _cleave_mesh: ArrayMesh = null
static var _scorch_albedo_tex: Texture2D = null
static var _scorch_em_tex: Texture2D = null
static var _scorch_nrm_tex: Texture2D = null


static func clear_static_cache() -> void:
	_hp_bar_shader = null
	_cleave_shader = null
	_cleave_mesh = null
	_scorch_albedo_tex = null
	_scorch_em_tex = null
	_scorch_nrm_tex = null

var _hit_flash: float = 0.0
var _stagger_left: float = 0.0
var _stagger_count: int = 0
var _poise_immune_left: float = 0.0
var _attack_state: int = 0 # 0=PURSUE, 1=WINDUP/TELEGRAPH, 2=STRIKE/BURST, 3=RECOVER
var _attack_timer: float = 0.9
var _burst_left: int = 0
var _strafe_sign: float = 1.0
var _hover_phase: float = 0.0
var _aim_dir: Vector3 = Vector3.FORWARD
var _current_anim: String = ""
var _is_dying: bool = false
var _death_timer: float = 0.0
var _death_was_crit: bool = false


func setup(p_kind: int, hp_bonus: int, target_player: BoardingPlayer3D, theme_accent: Color, commander_boss: bool = false) -> void:
	kind = clampi(p_kind, 0, 2)
	_target = target_player
	_accent = theme_accent
	is_commander = commander_boss
	_strafe_sign = -1.0 if randf() < 0.5 else 1.0
	_hover_phase = randf_range(0.0, TAU)
	match kind:
		Kind.TROOPER:
			max_hp = 6 + hp_bonus
			move_speed = 5.6
			has_permanent_poise = false
		Kind.ELITE:
			max_hp = (16 + hp_bonus) if is_commander else (12 + hp_bonus)
			move_speed = 4.6 if is_commander else 4.4
			has_permanent_poise = true
		Kind.JETPACK:
			@warning_ignore("integer_division")
			max_hp = maxi(4, 5 + (hp_bonus / 2))
			move_speed = 6.2
			has_permanent_poise = false
	hp = max_hp


func _ready() -> void:
	add_to_group("boarding_enemies")
	collision_layer = LAYER_ENEMY
	collision_mask = LAYER_WORLD
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.25
	floor_stop_on_slope = true

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.56 if kind == Kind.ELITE else 0.44
	cap.height = 2.35 if kind == Kind.ELITE else 1.85
	col.shape = cap
	col.position = Vector3(0.0, cap.height * 0.5, 0.0)
	add_child(col)

	var model_path := COMMANDER_MODEL if (is_commander and ResourceLoader.exists(COMMANDER_MODEL)) else MODELS[kind]
	var packed := ResourceLoader.load(model_path) as PackedScene
	if packed != null:
		_visual = packed.instantiate() as Node3D
	if _visual == null:
		_visual = Node3D.new()
	var vis_sc := 1.58 if is_commander else (1.26 if kind == Kind.ELITE else 0.95)
	_visual.scale = Vector3.ONE * vis_sc
	add_child(_visual)
	_mats = MaterialStylizer.stylize_model(_visual, true)
	for child in _visual.find_children("*", "AnimationPlayer", true, false):
		if child is AnimationPlayer:
			_anim_player = child as AnimationPlayer
			break
	_play_clip("idle")

	# Downward blazing fiery molten-orange ion jetpack plumes LOCKED TO SPINE BONE via BoneAttachment3D (tracks EVERY lean/tilt!)
	if kind == Kind.JETPACK:
		var plume_parent: Node3D = self
		var skels := _visual.find_children("*", "Skeleton3D", true, false)
		if not skels.is_empty():
			var skel := skels[0] as Skeleton3D
			if skel.find_bone("Spine") >= 0:
				var ba := BoneAttachment3D.new()
				ba.bone_name = "Spine"
				skel.add_child(ba)
				plume_parent = ba
		_jet_fx_root = Node3D.new()
		plume_parent.add_child(_jet_fx_root)

		# Double-layered fiery crimson-orange plasma jet plumes pitched -34 deg aft (CLEARS trailing leg 100%, ZERO pale cream cone!)
		var outer_m := CylinderMesh.new()
		outer_m.top_radius = 0.118
		outer_m.bottom_radius = 0.012
		outer_m.height = 1.08
		outer_m.cap_top = false
		outer_m.cap_bottom = false
		var outer_mat := ShaderMaterial.new()
		outer_mat.shader = load("res://shaders/ion_plume.gdshader")
		outer_mat.set_shader_parameter("core_color", Color(1.0, 0.26, 0.018))
		outer_mat.set_shader_parameter("outer_color", Color(0.85, 0.02, 0.005))
		outer_mat.set_shader_parameter("intensity", 3.2)

		var inner_m := CylinderMesh.new()
		inner_m.top_radius = 0.056
		inner_m.bottom_radius = 0.006
		inner_m.height = 0.68
		inner_m.cap_top = false
		inner_m.cap_bottom = false
		var inner_mat := ShaderMaterial.new()
		inner_mat.shader = load("res://shaders/ion_plume.gdshader")
		inner_mat.set_shader_parameter("core_color", Color(1.0, 0.64, 0.08))
		inner_mat.set_shader_parameter("outer_color", Color(1.0, 0.14, 0.01))
		inner_mat.set_shader_parameter("intensity", 3.8)

		# Nozzle exit sits in Spine local space at (+-0.165, +0.02, +0.42), pitched -34 deg aft!
		var ang_rad := deg_to_rad(-34.0)
		for sx: float in [-0.165, 0.165]:
			var pl_out := MeshInstance3D.new()
			pl_out.mesh = outer_m
			pl_out.material_override = outer_mat
			pl_out.position = Vector3(sx, -0.40, 0.70)
			pl_out.rotation.x = ang_rad
			_jet_fx_root.add_child(pl_out)

			var pl_in := MeshInstance3D.new()
			pl_in.mesh = inner_m
			pl_in.material_override = inner_mat
			pl_in.position = Vector3(sx, -0.24, 0.59)
			pl_in.rotation.x = ang_rad
			_jet_fx_root.add_child(pl_in)
		if GraphicsSettings.current_preset != GraphicsSettings.Preset.MOBILE:
			var j_light := OmniLight3D.new()
			j_light.position = Vector3(0.0, -0.25, 0.58)
			j_light.light_color = Color(1.0, 0.28, 0.04)
			j_light.light_energy = 3.8
			j_light.omni_range = 6.8
			_jet_fx_root.add_child(j_light)

	if is_commander and GraphicsSettings.current_preset != GraphicsSettings.Preset.MOBILE:
		var cmd_l := OmniLight3D.new()
		cmd_l.position = Vector3(0.0, 1.8, 0.0)
		cmd_l.light_color = Color(1.0, 0.38, 0.08)
		cmd_l.light_energy = 7.5
		cmd_l.omni_range = 10.0
		add_child(cmd_l)

	if is_commander:
		_build_commander_blade_trail()

	_build_hp_bar()
	_build_telegraph_fx()
	_build_melee_sfx()
	_attack_timer = randf_range(0.55, 1.35)


func _build_commander_blade_trail() -> void:
	if _visual == null or DisplayServer.get_name() == "headless":
		return
	var skels := _visual.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	var skel := skels[0] as Skeleton3D
	if skel.find_bone("SwordBase") < 0 or skel.find_bone("SwordTip") < 0:
		return

	_sword_base_att = BoneAttachment3D.new()
	_sword_base_att.bone_name = "SwordBase"
	skel.add_child(_sword_base_att)

	_sword_tip_att = BoneAttachment3D.new()
	_sword_tip_att.bone_name = "SwordTip"
	skel.add_child(_sword_tip_att)

	if _cleave_shader == null:
		_cleave_shader = load("res://shaders/slash_ribbon.gdshader") as Shader
	_blade_trail_mesh = ImmediateMesh.new()
	_blade_trail_mat = ShaderMaterial.new()
	_blade_trail_mat.shader = _cleave_shader
	_blade_trail_mat.set_shader_parameter("blade_color", Color(1.0, 0.22, 0.015))
	_blade_trail_mat.set_shader_parameter("core_color", Color(1.0, 0.88, 0.42))
	_blade_trail_mat.set_shader_parameter("intensity", 2.8)
	_blade_trail_mat.set_shader_parameter("fade_alpha", 1.0)

	_blade_trail_mi = MeshInstance3D.new()
	_blade_trail_mi.top_level = true
	_blade_trail_mi.mesh = _blade_trail_mesh
	_blade_trail_mi.material_override = _blade_trail_mat
	_blade_trail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blade_trail_mi)

	# Continuous sizzling volcanic embers peeling off the molten greatsword tip (Desktop ULTRA/HIGH!)
	var gfx: Node = get_node_or_null("/root/GraphicsSettings")
	if gfx == null or int(gfx.get("current_preset")) != 2:
		var ep := GPUParticles3D.new()
		ep.amount = 22
		ep.lifetime = 0.65
		ep.preprocess = 0.5
		var epm := ParticleProcessMaterial.new()
		epm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		epm.emission_sphere_radius = 0.14
		epm.direction = Vector3(0.0, 1.0, 0.0)
		epm.spread = 85.0
		epm.initial_velocity_min = 0.6
		epm.initial_velocity_max = 2.2
		epm.gravity = Vector3(0.0, -3.5, 0.0)
		ep.process_material = epm
		var em := BoxMesh.new()
		em.size = Vector3(0.018, 0.09, 0.018)
		var emat := StandardMaterial3D.new()
		emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		emat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		emat.albedo_color = Color(3.6, 1.65, 0.28, 1.0)
		em.material = emat
		ep.draw_pass_1 = em
		ep.emitting = true
		_sword_tip_att.add_child(ep)


func _build_melee_sfx() -> void:
	if kind == Kind.JETPACK:
		return
	_swing_sfx = AudioStreamPlayer3D.new()
	_swing_sfx.stream = ResourceLoader.load("res://assets/sfx/heavy_axe_swing.wav" if kind == Kind.ELITE else "res://assets/sfx/sword_slash.wav")
	_swing_sfx.volume_db = -1.5 if kind == Kind.ELITE else -5.5
	_swing_sfx.max_distance = 36.0
	_swing_sfx.bus = &"SFX"
	add_child(_swing_sfx)
	if kind == Kind.ELITE:
		_slam_sfx = AudioStreamPlayer3D.new()
		_slam_sfx.stream = ResourceLoader.load("res://assets/sfx/heavy_axe_slam.wav")
		_slam_sfx.volume_db = 0.5 if is_commander else -1.0
		_slam_sfx.max_distance = 42.0
		_slam_sfx.bus = &"SFX"
		add_child(_slam_sfx)


func _build_hp_bar() -> void:
	if _hp_bar_shader == null:
		_hp_bar_shader = load("res://shaders/boarding_hp_bar.gdshader") as Shader
	_hp_bar_root = Node3D.new()
	var bar_y := 3.72 if is_commander else (2.98 if kind == Kind.ELITE else 2.38)
	_hp_bar_root.position = Vector3(0.0, bar_y, 0.0)
	_hp_bar_root.visible = false
	add_child(_hp_bar_root)

	var quad := QuadMesh.new()
	quad.size = Vector2(1.85, 0.22) if is_commander else (Vector2(1.56, 0.20) if kind == Kind.ELITE else Vector2(1.36, 0.18))
	_hp_bar_mat = ShaderMaterial.new()
	_hp_bar_mat.shader = _hp_bar_shader
	_hp_bar_mat.render_priority = 12
	_hp_bar_mat.set_shader_parameter("fill_ratio", 1.0)
	_hp_bar_mat.set_shader_parameter("trail_ratio", 1.0)
	_hp_bar_mat.set_shader_parameter("hit_flash", 0.0)
	if is_commander:
		_hp_bar_mat.set_shader_parameter("fill_color", Color(1.0, 0.42, 0.10, 1.0))
	elif kind == Kind.JETPACK:
		_hp_bar_mat.set_shader_parameter("fill_color", Color(1.0, 0.50, 0.16, 1.0))
	else:
		_hp_bar_mat.set_shader_parameter("fill_color", Color(1.0, 0.22, 0.14, 1.0))

	_hp_bar_mesh = MeshInstance3D.new()
	_hp_bar_mesh.mesh = quad
	_hp_bar_mesh.material_override = _hp_bar_mat
	_hp_bar_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_bar_root.add_child(_hp_bar_mesh)


func _build_telegraph_fx() -> void:
	if GraphicsSettings.current_preset != GraphicsSettings.Preset.MOBILE:
		_telegraph_light = OmniLight3D.new()
		_telegraph_light.position = Vector3(0.0, 1.45, -0.55)
		_telegraph_light.light_color = Color(1.0, 0.22, 0.08)
		_telegraph_light.light_energy = 6.5
		_telegraph_light.omni_range = 4.5
		_telegraph_light.visible = false
		add_child(_telegraph_light)

	if kind == Kind.JETPACK:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.04
		cyl.bottom_radius = 0.04
		cyl.height = 24.0
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.18, 0.12, 0.82)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.18, 0.12)
		mat.emission_energy_multiplier = 5.0
		_telegraph_beam = MeshInstance3D.new()
		_telegraph_beam.mesh = cyl
		_telegraph_beam.material_override = mat
		_telegraph_beam.position = Vector3(0.0, 1.35, -12.0)
		_telegraph_beam.rotation.x = deg_to_rad(90.0)
		_telegraph_beam.visible = false
		add_child(_telegraph_beam)


func _exit_tree() -> void:
	if _swing_sfx != null:
		_swing_sfx.stop()
	if _slam_sfx != null:
		_slam_sfx.stop()
	_trail_pts.clear()


func _process(delta: float) -> void:
	if _blade_trail_mesh == null or _sword_base_att == null or _sword_tip_att == null:
		return
	var trail_life := 0.21
	var i := _trail_pts.size() - 1
	while i >= 0:
		var entry: Array = _trail_pts[i]
		entry[2] = float(entry[2]) + delta
		if float(entry[2]) >= trail_life:
			_trail_pts.remove_at(i)
		i -= 1
	# Sample live world-space SwordBase & SwordTip sockets tightly during active cleave!
	if not _is_dying and _attack_state == 2:
		var bp := _sword_base_att.global_position
		var tp := _sword_tip_att.global_position
		if _trail_pts.is_empty() or (tp - (_trail_pts[_trail_pts.size() - 1][1] as Vector3)).length_squared() > 0.002:
			_trail_pts.append([bp, tp, 0.0])
			if _trail_pts.size() > 16:
				_trail_pts.remove_at(0)
	_blade_trail_mesh.clear_surfaces()
	if _trail_pts.size() < 2:
		return
	_blade_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var cnt := _trail_pts.size()
	for idx in range(cnt):
		var e: Array = _trail_pts[idx]
		var u := float(idx) / float(cnt - 1)
		var base_p: Vector3 = e[0]
		var tip_p: Vector3 = e[1]
		var age_fade := clampf(1.0 - (float(e[2]) / trail_life), 0.0, 1.0)
		var u_eff := pow(u, 1.35) * age_fade
		_blade_trail_mesh.surface_set_uv(Vector2(u_eff, 0.0))
		_blade_trail_mesh.surface_add_vertex(base_p)
		_blade_trail_mesh.surface_set_uv(Vector2(u_eff, 1.0))
		_blade_trail_mesh.surface_add_vertex(tip_p)
	_blade_trail_mesh.surface_end()


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 5.0)
		for sm in _mats:
			sm.set_shader_parameter("hit_flash", _hit_flash)
		if _hp_bar_mat != null:
			_hp_bar_mat.set_shader_parameter("hit_flash", _hit_flash)
	if _hp_trail_ratio > _hp_ratio:
		_hp_trail_ratio = move_toward(_hp_trail_ratio, _hp_ratio, delta * 0.78)
		if _hp_bar_mat != null:
			_hp_bar_mat.set_shader_parameter("trail_ratio", _hp_trail_ratio)
	if _is_dying:
		_death_timer -= delta
		if not is_on_floor():
			velocity.y -= 26.0 * delta
		velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-10.0 * delta))
		velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-10.0 * delta))
		move_and_slide()
		if _death_timer <= 0.0:
			var p := get_parent()
			if is_instance_valid(p) and not p.is_queued_for_deletion():
				var fx := Explosion3D.new()
				fx.setup(Color(1.0, 0.82, 0.22) if _death_was_crit else _accent, 2.8, 0.45)
				fx.position = position + Vector3(0.0, 0.6, 0.0)
				p.add_child(fx)
			queue_free()
		return
	_hover_phase += delta * 2.4
	_poise_immune_left = maxf(0.0, _poise_immune_left - delta)

	if kind != Kind.JETPACK and not is_on_floor():
		velocity.y -= 26.0 * delta

	if _stagger_left > 0.0:
		_stagger_left = maxf(0.0, _stagger_left - delta)
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		_play_clip("hit", false, 0.04, 1.25)
		move_and_slide()
		return

	if not is_instance_valid(_target) or _target.hp <= 0:
		return

	var to_p := _target.global_position - global_position
	var flat_to_p := Vector3(to_p.x, 0.0, to_p.z)
	var flat_dist := flat_to_p.length()
	var flat_dir := flat_to_p / maxf(flat_dist, 0.001)

	if kind == Kind.JETPACK:
		_tick_jetpack(delta, to_p, flat_dist, flat_dir)
	else:
		_tick_melee(delta, flat_dist, flat_dir)

	move_and_slide()


func _tick_melee(delta: float, dist: float, flat_dir: Vector3) -> void:
	var reach := 3.25 if kind == Kind.ELITE else 2.55
	_attack_timer -= delta

	if _attack_state == 0: # PURSUE
		_face_flat(flat_dir, delta * 8.0)
		var flank := Vector3(-flat_dir.z, 0.0, flat_dir.x) * _strafe_sign * 0.28
		# Soft ally separation so boarding troopers & elites never stack inside each other!
		var sep := Vector3.ZERO
		for other in get_tree().get_nodes_in_group("boarding_enemies"):
			if other == self or not is_instance_valid(other) or not (other is Node3D):
				continue
			var diff := global_position - (other as Node3D).global_position
			diff.y = 0.0
			var d2 := diff.length_squared()
			if d2 > 0.001 and d2 < 2.25:
				sep += diff.normalized() * (1.5 - sqrt(d2)) * 1.4
		var move_v := (flat_dir + flank + sep).normalized() * move_speed
		velocity.x = lerpf(velocity.x, move_v.x, clampf(delta * 8.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, move_v.z, clampf(delta * 8.0, 0.0, 1.0))
		# Catwalk, Dais Step, & Obstacle leap AI when player stands above or enemy hits a ledge!
		if is_on_floor() and (((_target.global_position.y - global_position.y) > 0.30) or is_on_wall()) and dist < 10.5:
			velocity.y = 10.8
		var spd := Vector2(velocity.x, velocity.z).length()
		if spd > 0.8:
			_play_clip("run", false, 0.10, clampf(spd / maxf(move_speed, 1.0), 0.7, 1.35))
		else:
			_play_clip("idle", false, 0.12, 1.0)
		if dist <= reach and _attack_timer <= 0.0:
			_attack_state = 1
			_attack_timer = 0.62 if kind == Kind.ELITE else 0.48
			_aim_dir = flat_dir
			_play_clip("windup", true, 0.06, 1.0)
			if _telegraph_light != null:
				_telegraph_light.visible = true
	elif _attack_state == 1: # WINDUP TELEGRAPH
		_face_flat(_aim_dir, delta * 12.0)
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		_play_clip("windup", false, 0.06, 1.0)
		if _attack_timer <= 0.0:
			_attack_state = 2
			_attack_timer = 0.62 if kind == Kind.ELITE else 0.34
			_strike_hit_pending = true
			_strike_impact_left = 0.14 if kind == Kind.ELITE else 0.07
			velocity.x = _aim_dir.x * (12.8 if kind == Kind.ELITE else 9.2)
			velocity.z = _aim_dir.z * (12.8 if kind == Kind.ELITE else 9.2)
			_play_clip("slash", true, 0.03, 1.18 if kind == Kind.ELITE else 1.38)
			if _telegraph_light != null:
				_telegraph_light.visible = false
			if _swing_sfx != null:
				_swing_sfx.pitch_scale = (0.86 if is_commander else randf_range(0.92, 1.06)) if kind == Kind.ELITE else randf_range(0.76, 0.92)
				_swing_sfx.play()
			_spawn_enemy_cleave_vfx()
	elif _attack_state == 2: # STRIKE FOLLOW-THROUGH (synced impact hit + blazing deck slam shockwave!)
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 7.5, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 7.5, 0.0, 1.0))
		if _strike_hit_pending:
			_strike_impact_left -= delta
			if _strike_impact_left <= 0.0:
				_strike_hit_pending = false
				if kind == Kind.ELITE:
					_trigger_heavy_slam_impact(dist)
				# Check melee hit right as blade slams through strike arc (with forward-cone check!)
				if dist <= reach + 0.90 and (dist < 1.20 or flat_dir.dot(_aim_dir) > 0.20) and absf(_target.global_position.y - global_position.y) < 2.5:
					_target.take_hit(1)
		if _attack_timer <= 0.0:
			_attack_state = 3
			_attack_timer = 0.88 if kind == Kind.ELITE else 0.72
	else: # RECOVER
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		_play_clip("idle")
		if _attack_timer <= 0.0:
			_attack_state = 0
			_attack_timer = randf_range(0.35, 0.85)


func _tick_jetpack(delta: float, _to_p: Vector3, flat_dist: float, flat_dir: Vector3) -> void:
	# Anchor aerial hover altitude to the arena floor (not player's live Y!) so jumps & catwalks reach them cleanly!
	var floor_y := (get_parent() as Node3D).global_position.y if get_parent() is Node3D else 0.0
	var base_alt := 1.35 if _attack_state == 3 else 2.05
	var desired_y := floor_y + base_alt + sin(_hover_phase) * 0.40
	velocity.y = clampf((desired_y - global_position.y) * 4.2, -5.0, 5.0)
	_attack_timer -= delta

	if _attack_state == 0: # HOVER & STRAFE
		_face_flat(flat_dir, delta * 7.0)
		var strafe := Vector3(-flat_dir.z, 0.0, flat_dir.x) * _strafe_sign
		var radial := 1.0 if flat_dist > 13.0 else (-0.35 if flat_dist < 5.5 else 0.0)
		var v := (flat_dir * radial + strafe * 0.85).normalized() * move_speed
		velocity.x = lerpf(velocity.x, v.x, clampf(delta * 6.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, v.z, clampf(delta * 6.0, 0.0, 1.0))
		var spd_j := Vector2(velocity.x, velocity.z).length()
		_play_clip("run" if spd_j > 1.5 else "idle", false, 0.12, 1.0)
		if _attack_timer <= 0.0 and flat_dist < 24.0:
			_attack_state = 1
			_attack_timer = 0.62
			_play_clip("windup", true, 0.08, 1.0)
			_aim_telegraph_beam()
			if _telegraph_beam != null:
				_telegraph_beam.visible = true
			if _telegraph_light != null:
				_telegraph_light.visible = true
	elif _attack_state == 1: # FLICKERING RED LASER TELEGRAPH AIMED DIRECTLY AT PLAYER
		_face_flat(flat_dir, delta * 10.0)
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		_play_clip("windup", false, 0.08, 1.0)
		_aim_telegraph_beam()
		if _telegraph_beam != null:
			_telegraph_beam.visible = (int(Time.get_ticks_msec() / 55) % 2 == 0)
		if _attack_timer <= 0.0:
			_attack_state = 2
			_burst_left = 2
			_attack_timer = 0.05
			if _telegraph_beam != null:
				_telegraph_beam.visible = false
			if _telegraph_light != null:
				_telegraph_light.visible = false
	elif _attack_state == 2: # 2-BOLT PLASMA BURST
		if _attack_timer <= 0.0:
			_fire_jetpack_bolt()
			_play_clip("slash", true, 0.04, 1.4)
			_burst_left -= 1
			if _burst_left > 0:
				_attack_timer = 0.22
			else:
				_attack_state = 3
				_attack_timer = 1.75
	else:
		_play_clip("idle", false, 0.14, 1.0)
		if _attack_timer <= 0.0:
			_attack_state = 0
			_attack_timer = randf_range(0.6, 1.2)
			_strafe_sign *= -1.0


func _aim_telegraph_beam() -> void:
	if not is_instance_valid(_target):
		return
	var muzzle_w := global_position + Vector3(0.0, 1.35, 0.0)
	var target_pt := _target.global_position + Vector3(0.0, 1.1, 0.0)
	var raw_b := target_pt - muzzle_w
	if raw_b.length_squared() > 0.001:
		_aim_dir = raw_b.normalized()
	if _telegraph_beam != null:
		var mid_pt := muzzle_w + _aim_dir * 12.0
		var up_b := Vector3.UP if absf(_aim_dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
		_telegraph_beam.global_position = mid_pt
		_telegraph_beam.look_at(muzzle_w + _aim_dir * 24.0, up_b)
		_telegraph_beam.rotate_object_local(Vector3.RIGHT, deg_to_rad(90.0))


func _fire_jetpack_bolt() -> void:
	if get_parent() == null or not is_instance_valid(_target):
		return
	var origin := global_position + Vector3(0.0, 1.35, 0.0) + _aim_dir * 0.9
	var bolt := Area3D.new()
	bolt.add_to_group("boarding_projectiles")
	bolt.collision_layer = 256
	bolt.collision_mask = BoardingPlayer3D.LAYER_PLAYER | BoardingPlayer3D.LAYER_WORLD
	bolt.position = origin - get_parent().global_position

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.34
	col.shape = sph
	bolt.add_child(col)

	var m := SphereMesh.new()
	m.radius = 0.22
	m.height = 0.44
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.26, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.22, 0.78)
	mat.emission_energy_multiplier = 5.5
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	bolt.add_child(mi)

	var dir := _aim_dir.normalized()
	bolt.set_meta("dir", dir)
	bolt.set_meta("life", 2.6)
	bolt.body_entered.connect(func(body: Node3D):
		if is_instance_valid(bolt) and not bolt.is_queued_for_deletion():
			if body != null and body.is_in_group("boarding_player"):
				# Let bolts pass harmlessly through dodging/invincible player (exact 2D parity!)
				if body.has_method("is_invincible") and body.is_invincible():
					return
				if body.has_method("take_hit"):
					body.take_hit(1)
			bolt.queue_free()
	)
	get_parent().add_child(bolt)
	# Drive bolt via physics-synced tween along straight ray!
	var dest := bolt.position + dir * 36.0
	var tw := bolt.create_tween()
	tw.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(bolt, "position", dest, 1.85)
	tw.tween_callback(bolt.queue_free)


func _face_flat(dir: Vector3, weight: float) -> void:
	if dir.length_squared() < 0.001:
		return
	var target_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(weight, 0.0, 1.0))


static func _get_cleave_mesh() -> ArrayMesh:
	if _cleave_mesh == null:
		var segs := 40
		var inner_r := 0.88
		var outer_r := 1.88
		var arc_span := deg_to_rad(158.0)
		var start_a := -arc_span * 0.50
		var end_a := arc_span * 0.50
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Build 3D volumetric flame crescent (main blade plane + crossed +-0.26m flared fire fins)
		# so the blazing vertical cleave NEVER disappears edge-on from ANY camera angle!
		var fin_offsets: Array[float] = [0.0, -0.26, 0.26]
		for fin_y in fin_offsets:
			var r_in_scale := 1.0 if is_zero_approx(fin_y) else 1.24
			for i in range(segs):
				var t0 := float(i) / float(segs)
				var t1 := float(i + 1) / float(segs)
				var a0 := lerpf(start_a, end_a, t0)
				var a1 := lerpf(start_a, end_a, t1)
				var w0 := pow(sin(clampf(t0, 0.0, 1.0) * PI), 0.72) * lerpf(0.28, 1.0, t0)
				var w1 := pow(sin(clampf(t1, 0.0, 1.0) * PI), 0.72) * lerpf(0.28, 1.0, t1)
				var r_in0 := lerpf(outer_r * 0.96, minf(inner_r * r_in_scale, outer_r * 0.92), w0)
				var r_in1 := lerpf(outer_r * 0.96, minf(inner_r * r_in_scale, outer_r * 0.92), w1)
				var fy0 := fin_y * w0
				var fy1 := fin_y * w1
				var v_in0 := Vector3(sin(a0) * r_in0, fy0, -cos(a0) * r_in0)
				var v_out0 := Vector3(sin(a0) * outer_r, 0.0, -cos(a0) * outer_r)
				var v_in1 := Vector3(sin(a1) * r_in1, fy1, -cos(a1) * r_in1)
				var v_out1 := Vector3(sin(a1) * outer_r, 0.0, -cos(a1) * outer_r)
				st.set_uv(Vector2(t0, 0.0)); st.add_vertex(v_in0)
				st.set_uv(Vector2(t0, 1.0)); st.add_vertex(v_out0)
				st.set_uv(Vector2(t1, 1.0)); st.add_vertex(v_out1)
				st.set_uv(Vector2(t0, 0.0)); st.add_vertex(v_in0)
				st.set_uv(Vector2(t1, 1.0)); st.add_vertex(v_out1)
				st.set_uv(Vector2(t1, 0.0)); st.add_vertex(v_in1)
		_cleave_mesh = st.commit()
	return _cleave_mesh


func _spawn_enemy_cleave_vfx() -> void:
	if _visual == null or DisplayServer.get_name() == "headless":
		return
	if _cleave_shader == null:
		_cleave_shader = load("res://shaders/slash_ribbon.gdshader") as Shader
	var holder := Node3D.new()
	var sc := (1.22 if is_commander else 0.98) if kind == Kind.ELITE else 0.72
	var mat := ShaderMaterial.new()
	mat.shader = _cleave_shader
	mat.set_shader_parameter("blade_color", Color(1.0, 0.16, 0.015) if kind == Kind.ELITE else Color(1.0, 0.14, 0.04))
	mat.set_shader_parameter("core_color", Color(1.0, 0.84, 0.18) if kind == Kind.ELITE else Color(1.0, 0.72, 0.22))
	mat.set_shader_parameter("intensity", 4.6 if is_commander else (4.2 if kind == Kind.ELITE else 3.2))
	mat.set_shader_parameter("fade_alpha", 1.0)

	var mi := MeshInstance3D.new()
	mi.mesh = _get_cleave_mesh()
	mi.material_override = mat
	mi.scale = Vector3.ONE * sc
	holder.add_child(mi)

	if kind == Kind.ELITE:
		# 3D volumetric molten fire crescent sweeping from high overhead straight down to the blazing weapon blade!
		holder.position = Vector3(-0.42, 1.62, -0.48) if is_commander else Vector3(-0.28, 1.32, -0.38)
		holder.rotation = Vector3(deg_to_rad(26.0), deg_to_rad(-12.0), deg_to_rad(-74.0))
		add_child(holder)
		var tw := holder.create_tween()
		tw.set_parallel(true)
		tw.tween_property(holder, "rotation:x", deg_to_rad(-32.0), 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(mi, "scale", Vector3.ONE * (sc * 1.12), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(mat, "shader_parameter/fade_alpha", 0.0, 0.34).set_delay(0.12).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(holder.queue_free)
	else:
		# Crisp vicious diagonal molten-machete arc on Trooper strikes!
		holder.position = Vector3(0.10, 1.18, -0.62)
		holder.rotation = Vector3(0.0, deg_to_rad(-24.0), deg_to_rad(-24.0))
		add_child(holder)
		var tw := holder.create_tween()
		tw.set_parallel(true)
		tw.tween_property(holder, "rotation:y", deg_to_rad(28.0), 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(mat, "shader_parameter/fade_alpha", 0.0, 0.20).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(holder.queue_free)


func _trigger_heavy_slam_impact(dist_to_player: float) -> void:
	if _slam_sfx != null:
		_slam_sfx.pitch_scale = 0.84 if is_commander else randf_range(0.94, 1.06)
		_slam_sfx.play()
	# Proximity seismic camera shake & controller rumble so even dodging a giant slam feels thunderous!
	if is_instance_valid(_target) and dist_to_player < 13.5:
		var prox := clampf(1.0 - (dist_to_player / 13.5), 0.15, 1.0)
		var shake_amt := prox * (0.58 if is_commander else 0.42)
		if _target.has_method("add_camera_shake"):
			_target.add_camera_shake(shake_amt)
		UITheme3D.trigger_rumble(prox * 0.45, prox * 0.65, 0.18)
	var p := get_parent()
	if not is_instance_valid(p) or p.is_queued_for_deletion() or DisplayServer.get_name() == "headless":
		return
	var left_v := Vector3(_aim_dir.z, 0.0, -_aim_dir.x)
	var slam_pos := position + _aim_dir * (1.75 if is_commander else 1.40) + left_v * (0.95 if is_commander else 0.55) + Vector3(0.0, 0.08, 0.0)
	# Persistent cooling molten floor scorch crater Decal wrapping cleanly over steps, tiles, and grates!
	_spawn_slam_scorch_decal(p, slam_pos)

	var gfx: Node = get_node_or_null("/root/GraphicsSettings")
	var is_mobile := (gfx != null and int(gfx.get("current_preset")) == 2)

	# 1. Velocity-aligned incandescent lava spark streaks erupting from impact crater!
	var sp := GPUParticles3D.new()
	sp.position = slam_pos + Vector3(0.0, 0.08, 0.0)
	sp.amount = 12 if is_mobile else (42 if is_commander else 28)
	sp.lifetime = 0.50
	sp.one_shot = true
	sp.explosiveness = 0.96
	var pm := ParticleProcessMaterial.new()
	pm.particle_flag_align_y = true
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 68.0
	pm.initial_velocity_min = 5.2
	pm.initial_velocity_max = 12.6 if is_commander else 9.6
	pm.gravity = Vector3(0.0, -20.0, 0.0)
	sp.process_material = pm
	var m := BoxMesh.new()
	m.size = Vector3(0.016, 0.28, 0.016)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.albedo_color = Color(3.6, 1.55, 0.24, 1.0)
	m.material = smat
	sp.draw_pass_1 = m
	sp.emitting = true
	sp.finished.connect(sp.queue_free)
	p.add_child(sp)

	if not is_mobile:
		# 2. Fractured 3D dark obsidian rock shards blasting upward & tumbling under gravity (real shadowed debris!)
		var rk := GPUParticles3D.new()
		rk.position = slam_pos + Vector3(0.0, 0.10, 0.0)
		rk.amount = 20 if is_commander else 12
		rk.lifetime = 0.72
		rk.one_shot = true
		rk.explosiveness = 0.98
		var rpm := ParticleProcessMaterial.new()
		rpm.direction = Vector3(0.0, 1.0, 0.0)
		rpm.spread = 54.0
		rpm.initial_velocity_min = 3.8
		rpm.initial_velocity_max = 8.4
		rpm.angular_velocity_min = -320.0
		rpm.angular_velocity_max = 320.0
		rpm.gravity = Vector3(0.0, -22.0, 0.0)
		rpm.scale_min = 0.55
		rpm.scale_max = 1.35
		rk.process_material = rpm
		var rm := PrismMesh.new()
		rm.size = Vector3(0.14, 0.11, 0.10)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.07, 0.07, 0.09)
		rmat.roughness = 0.72
		rmat.metallic = 0.28
		rm.material = rmat
		rk.draw_pass_1 = rm
		rk.emitting = true
		rk.finished.connect(rk.queue_free)
		p.add_child(rk)

		# 3. Fast-expanding dark volcanic ash & ember blast smoke ring (replaces sterile solid arcade torus!)
		var smk := GPUParticles3D.new()
		smk.position = slam_pos + Vector3(0.0, 0.16, 0.0)
		smk.amount = 18 if is_commander else 12
		smk.lifetime = 0.62
		smk.one_shot = true
		smk.explosiveness = 0.96
		var smpm := ParticleProcessMaterial.new()
		smpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		smpm.emission_ring_radius = 0.65
		smpm.emission_ring_inner_radius = 0.35
		smpm.emission_ring_height = 0.10
		smpm.emission_ring_axis = Vector3(0.0, 1.0, 0.0)
		smpm.direction = Vector3(0.0, 0.35, 0.0)
		smpm.spread = 85.0
		smpm.initial_velocity_min = 3.2
		smpm.initial_velocity_max = 6.2
		smpm.damping_min = 6.0
		smpm.damping_max = 9.0
		smpm.scale_min = 0.85
		smpm.scale_max = 1.95
		var sgr := Gradient.new()
		sgr.colors = PackedColorArray([Color(1.0, 0.45, 0.12, 0.72), Color(0.22, 0.12, 0.10, 0.52), Color(0.06, 0.06, 0.08, 0.0)])
		sgr.offsets = PackedFloat32Array([0.0, 0.32, 1.0])
		var sgt := GradientTexture1D.new()
		sgt.gradient = sgr
		smpm.color_ramp = sgt
		smk.process_material = smpm
		var smat_s := ShaderMaterial.new()
		smat_s.shader = load("res://shaders/volumetric_smoke_billboard.gdshader")
		smat_s.set_shader_parameter("smoke_dark", Color(0.04, 0.03, 0.04))
		smat_s.set_shader_parameter("smoke_lit", Color(0.95, 0.36, 0.06))
		smat_s.set_shader_parameter("opacity_scale", 0.78)
		var sq := QuadMesh.new()
		sq.size = Vector2(1.4, 1.4)
		sq.material = smat_s
		smk.draw_pass_1 = sq
		smk.emitting = true
		smk.finished.connect(smk.queue_free)
		p.add_child(smk)


func _spawn_slam_scorch_decal(parent_node: Node, slam_pos: Vector3) -> void:
	if _scorch_albedo_tex == null and ResourceLoader.exists("res://assets/textures/pbr_deck5/deck5_scorch_decal_albedo.png"):
		_scorch_albedo_tex = ResourceLoader.load("res://assets/textures/pbr_deck5/deck5_scorch_decal_albedo.png") as Texture2D
	if _scorch_em_tex == null and ResourceLoader.exists("res://assets/textures/pbr_deck5/deck5_scorch_decal_emission.png"):
		_scorch_em_tex = ResourceLoader.load("res://assets/textures/pbr_deck5/deck5_scorch_decal_emission.png") as Texture2D
	if _scorch_nrm_tex == null and ResourceLoader.exists("res://assets/textures/pbr_deck5/deck5_scorch_decal_nor_gl.png"):
		_scorch_nrm_tex = ResourceLoader.load("res://assets/textures/pbr_deck5/deck5_scorch_decal_nor_gl.png") as Texture2D
	if _scorch_albedo_tex == null:
		return
	var dec := Decal.new()
	var d_sz := 3.6 if is_commander else 2.7
	dec.size = Vector3(d_sz, 1.4, d_sz)
	dec.position = Vector3(slam_pos.x, slam_pos.y + 0.12, slam_pos.z)
	dec.rotation.y = randf_range(0.0, TAU)
	dec.texture_albedo = _scorch_albedo_tex
	if _scorch_nrm_tex != null:
		dec.texture_normal = _scorch_nrm_tex
	if _scorch_em_tex != null:
		dec.texture_emission = _scorch_em_tex
		dec.emission_energy = 4.2 if is_commander else 3.2
	dec.modulate = Color(1.0, 1.0, 1.0, 0.96)
	dec.albedo_mix = 0.92
	dec.upper_fade = 0.35
	dec.lower_fade = 0.35
	parent_node.add_child(dec)
	var dtw := dec.create_tween()
	dtw.tween_property(dec, "emission_energy", 0.35, 3.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	dtw.tween_property(dec, "modulate:a", 0.0, 3.2).set_delay(2.5).set_ease(Tween.EASE_IN)
	dtw.tween_callback(dec.queue_free)


func take_damage(amount: int, is_crit: bool = false, knock_dir: Vector3 = Vector3.ZERO) -> void:
	if is_queued_for_deletion() or _is_dying:
		return
	hp = maxi(0, hp - amount)
	health_changed.emit(hp, max_hp)
	_hit_flash = 1.0 if is_crit else 0.75
	for sm in _mats:
		sm.set_shader_parameter("hit_flash", _hit_flash)

	_hp_ratio = clampf(float(hp) / float(maxi(max_hp, 1)), 0.0, 1.0)
	if _hp_bar_root != null and _hp_bar_mat != null:
		_hp_bar_root.visible = hp > 0 and hp < max_hp
		_hp_bar_mat.set_shader_parameter("fill_ratio", _hp_ratio)
		_hp_bar_mat.set_shader_parameter("trail_ratio", maxf(_hp_trail_ratio, _hp_ratio))
		_hp_bar_mat.set_shader_parameter("hit_flash", 1.0)

	# Knockback & stagger (respecting Elite permanent poise, active windup/strike poise, and 3-stagger immunity!)
	var in_attack_poise := (_attack_state == 1 or _attack_state == 2)
	if hp > 0 and not has_permanent_poise and not in_attack_poise and _poise_immune_left <= 0.0:
		_stagger_left = 0.26
		_stagger_count += 1
		if _stagger_count >= 3:
			_stagger_count = 0
			_poise_immune_left = 1.8
		if _telegraph_beam != null:
			_telegraph_beam.visible = false
		if _telegraph_light != null:
			_telegraph_light.visible = false
		_attack_state = 0
		_attack_timer = 0.45
		_strike_hit_pending = false
		velocity.x += knock_dir.x * 5.2
		velocity.z += knock_dir.z * 5.2
		_play_clip("hit", true, 0.04, 1.25)

	if hp <= 0:
		_is_dying = true
		_death_was_crit = is_crit
		_strike_hit_pending = false
		remove_from_group("boarding_enemies")
		collision_layer = 0
		if _hp_bar_root != null:
			_hp_bar_root.visible = false
		if _telegraph_beam != null:
			_telegraph_beam.visible = false
		if _telegraph_light != null:
			_telegraph_light.visible = false
		if _jet_fx_root != null:
			_jet_fx_root.visible = false
		defeated.emit(self)
		if DisplayServer.get_name() == "headless":
			queue_free()
			return
		_death_timer = 0.62
		velocity.x = knock_dir.x * 3.2
		velocity.z = knock_dir.z * 3.2
		_play_clip("death", true, 0.05, 1.15)


func _play_clip(clip_key: String, force_restart: bool = false, blend: float = 0.10, rate: float = 1.0) -> void:
	if _anim_player == null:
		return
	if _current_anim == clip_key and not force_restart:
		_anim_player.speed_scale = rate
		return
	var target_anim := ""
	if _anim_player.has_animation(clip_key):
		target_anim = clip_key
	else:
		for a in _anim_player.get_animation_list():
			if clip_key in a.to_lower():
				target_anim = a
				break
	if target_anim.is_empty():
		return
	var res := _anim_player.get_animation(target_anim)
	if res != null:
		res.loop_mode = Animation.LOOP_LINEAR if (clip_key == "idle" or clip_key == "run") else Animation.LOOP_NONE
	_anim_player.speed_scale = rate
	_anim_player.play(target_anim, blend)
	if force_restart:
		_anim_player.seek(0.0, true)
	_current_anim = clip_key
