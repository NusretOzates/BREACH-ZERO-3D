class_name BoardingPlayer3D
extends CharacterBody3D
## Third-Person Over-the-Shoulder 3D Boarding Marine Controller (exact 2D combat parity!):
## - 5 / 5 HP (no heal)
## - Single jump with 0.10s coyote time & 0.10s jump buffer
## - Dodge-Roll (0.20s i-frames, 0.52s CD, cancels slash, opens 0.72s Post-Dodge CRIT window!)
## - 3-Hit Energy Katana Combo (2 / 2 / 4 dmg, +2 CRIT on Backstab or Post-Dodge = max 6 dmg!)
## - Multi-clip Skeleton3D animations (idle, run, jump, fall, slash_1/2/3, dodge, hit, death) + glowing 3D crescent slash arc VFX!

signal health_changed(new_hp: int, max_hp_val: int)
signal crit_window_changed(active: bool)
signal crit_landed(world_pos: Vector3, damage_dealt: int)
signal hit_landed(world_pos: Vector3, damage_dealt: int, is_crit: bool)
signal damaged
signal died

const LAYER_WORLD: int = 32
const LAYER_PLAYER: int = 64
const LAYER_ENEMY: int = 128

const MAX_HP: int = 8
const MOVE_SPEED: float = 9.8
const JUMP_VELOCITY: float = 11.6
const GRAVITY: float = 27.0
const COYOTE_TIME: float = 0.10
const JUMP_BUFFER_TIME: float = 0.10
const DODGE_SPEED: float = 18.2
const DODGE_DURATION: float = 0.28
const DODGE_COOLDOWN: float = 0.46
const POST_DODGE_CRIT_WINDOW: float = 0.85
const COMBO_RESET_TIME: float = 0.82
const COMBO_DAMAGES: Array[int] = [2, 2, 4]
const SLASH_DURATIONS: Array[float] = [0.26, 0.26, 0.36]
const SLASH_REACH: float = 4.25

var hp: int = MAX_HP
var cam_yaw: float = 0.0
var cam_pitch: float = -0.24
var is_dodging: bool = false
var is_slashing: bool = false
var combo_step: int = 0
var post_dodge_crit_left: float = 0.0
var is_controls_enabled: bool = true

var _coyote_left: float = 0.0
var _jump_buffer_left: float = 0.0
var _dodge_left: float = 0.0
var _dodge_cd_left: float = 0.0
var _dodge_dir: Vector3 = Vector3.FORWARD
var _slash_left: float = 0.0
var _active_slash_step: int = 0
var _hit_anim_left: float = 0.0
var _combo_reset_left: float = 0.0
var _invuln_left: float = 0.0
var _hit_flash_left: float = 0.0
var _facing_yaw: float = 0.0
var _turn_bank: float = 0.0
var _shake_strength: float = 0.0
var _fov_kick: float = 0.0
var _was_on_floor: bool = true
var _last_crit_state: bool = false
var _current_anim: String = ""

var _visual: Node3D = null
var _anim_player: AnimationPlayer = null
var _mats: Array[ShaderMaterial] = []
var _cam_pivot: Node3D = null
var _spring_arm: SpringArm3D = null
var _cam_shoulder: Node3D = null
var _camera: Camera3D = null
var _shoulder_off_x: float = 0.68
var _crit_light: OmniLight3D = null
var _slash_sfx: AudioStreamPlayer = null
var _sword_hit_sfx: AudioStreamPlayer = null
var _sword_crit_sfx: AudioStreamPlayer = null
var _dash_sfx: AudioStreamPlayer = null
var _jump_sfx: AudioStreamPlayer = null
var _land_sfx: AudioStreamPlayer = null
var _hit_sfx: AudioStreamPlayer = null

static var _slash_meshes: Array[ArrayMesh] = []
static var _slash_shader: Shader = null


static func clear_static_cache() -> void:
	_slash_meshes.clear()
	_slash_shader = null


func _exit_tree() -> void:
	for sfx: AudioStreamPlayer in [_slash_sfx, _sword_hit_sfx, _sword_crit_sfx, _dash_sfx, _jump_sfx, _land_sfx, _hit_sfx]:
		if sfx != null:
			sfx.stop()


func is_invincible() -> bool:
	return is_dodging or _invuln_left > 0.0


func _ready() -> void:
	add_to_group("boarding_player")
	collision_layer = LAYER_PLAYER
	collision_mask = LAYER_WORLD
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.28
	floor_stop_on_slope = true
	hp = MAX_HP

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.44
	cap.height = 1.85
	col.shape = cap
	col.position = Vector3(0.0, 0.925, 0.0)
	add_child(col)

	var packed := ResourceLoader.load("res://assets/models/boarding/boarding_player.glb") as PackedScene
	if packed != null:
		_visual = packed.instantiate() as Node3D
	if _visual == null:
		_visual = Node3D.new()
	_visual.scale = Vector3.ONE * 0.96
	add_child(_visual)
	_mats = MaterialStylizer.stylize_model(_visual, true)
	for child in _visual.find_children("*", "AnimationPlayer", true, false):
		if child is AnimationPlayer:
			_anim_player = child as AnimationPlayer
			break
	_play_clip("idle")

	_crit_light = OmniLight3D.new()
	_crit_light.position = Vector3(0.55, 1.05, -0.75)
	_crit_light.light_color = Color(0.18, 0.96, 1.0)
	_crit_light.light_energy = 0.25
	_crit_light.omni_range = 4.8
	add_child(_crit_light)

	# Subtle neutral over-the-shoulder armor rim fill (Desktop ULTRA/HIGH; keeps matte military colors true!)
	if GraphicsSettings.current_preset != GraphicsSettings.Preset.MOBILE:
		var rim_fill := OmniLight3D.new()
		rim_fill.position = Vector3(-0.65, 2.25, 1.65)
		rim_fill.light_color = Color(0.92, 0.95, 1.0)
		rim_fill.light_energy = 0.85
		rim_fill.omni_range = 6.2
		add_child(rim_fill)

	_cam_pivot = Node3D.new()
	_cam_pivot.position = Vector3(0.0, 1.72, 0.0)
	add_child(_cam_pivot)

	# Center SpringArm3D inside the 0.44m player capsule & below 2.02m catwalk underside (1.72 + 0.12 = 1.84m)!
	_spring_arm = SpringArm3D.new()
	_spring_arm.position = Vector3(0.0, 0.12, 0.0)
	_spring_arm.collision_mask = LAYER_WORLD
	_spring_arm.spring_length = 4.65
	_spring_arm.margin = 0.24
	var arm_shape := SphereShape3D.new()
	arm_shape.radius = 0.28
	_spring_arm.shape = arm_shape
	_cam_pivot.add_child(_spring_arm)

	# Shoulder mount holds the over-the-shoulder X offset clamped cleanly by live wall raycast!
	_cam_shoulder = Node3D.new()
	_spring_arm.add_child(_cam_shoulder)

	_camera = Camera3D.new()
	_camera.fov = 66.0
	_camera.near = 0.1
	_camera.far = 420.0
	_cam_shoulder.add_child(_camera)

	_slash_sfx = AudioStreamPlayer.new()
	_slash_sfx.stream = ResourceLoader.load("res://assets/sfx/sword_slash.wav")
	_slash_sfx.volume_db = -5.0
	_slash_sfx.max_polyphony = 3
	_slash_sfx.bus = &"SFX"
	add_child(_slash_sfx)

	_sword_hit_sfx = AudioStreamPlayer.new()
	_sword_hit_sfx.stream = ResourceLoader.load("res://assets/sfx/sword_hit.wav")
	_sword_hit_sfx.volume_db = -3.0
	_sword_hit_sfx.max_polyphony = 3
	_sword_hit_sfx.bus = &"SFX"
	add_child(_sword_hit_sfx)

	_sword_crit_sfx = AudioStreamPlayer.new()
	_sword_crit_sfx.stream = ResourceLoader.load("res://assets/sfx/sword_crit.wav")
	_sword_crit_sfx.volume_db = -1.5
	_sword_crit_sfx.max_polyphony = 3
	_sword_crit_sfx.bus = &"SFX"
	add_child(_sword_crit_sfx)

	_dash_sfx = AudioStreamPlayer.new()
	_dash_sfx.stream = ResourceLoader.load("res://assets/sfx/dodge.wav")
	_dash_sfx.volume_db = -4.0
	_dash_sfx.bus = &"SFX"
	add_child(_dash_sfx)

	_jump_sfx = AudioStreamPlayer.new()
	_jump_sfx.stream = ResourceLoader.load("res://assets/sfx/jump.wav")
	_jump_sfx.volume_db = -5.0
	_jump_sfx.bus = &"SFX"
	add_child(_jump_sfx)

	_land_sfx = AudioStreamPlayer.new()
	_land_sfx.stream = ResourceLoader.load("res://assets/sfx/land.wav")
	_land_sfx.volume_db = -6.0
	_land_sfx.bus = &"SFX"
	add_child(_land_sfx)

	_hit_sfx = AudioStreamPlayer.new()
	_hit_sfx.stream = ResourceLoader.load("res://assets/sfx/hit.wav")
	_hit_sfx.volume_db = -4.0
	_hit_sfx.bus = &"SFX"
	add_child(_hit_sfx)

	health_changed.emit(hp, MAX_HP)


func get_camera() -> Camera3D:
	return _camera


func add_camera_shake(amount: float) -> void:
	_shake_strength = maxf(_shake_strength, clampf(amount, 0.0, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	if not is_controls_enabled or hp <= 0:
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			cam_yaw -= mm.relative.x * 0.0032
			cam_pitch = clampf(cam_pitch - mm.relative.y * 0.0026, deg_to_rad(-42.0), deg_to_rad(28.0))
	elif event is InputEventMouseButton:
		if TouchControls.is_touch_active() or not event.pressed:
			return
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless":
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				return # Consume initial pointer-lock click without accidental slash
			trigger_slash()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			trigger_dodge()
	elif event.is_action_pressed(&"jump"):
		_jump_buffer_left = JUMP_BUFFER_TIME
	elif event.is_action_pressed(&"dodge"):
		trigger_dodge()
	elif event.is_action_pressed(&"attack"):
		trigger_slash()
	elif event is InputEventKey and event.pressed and not event.echo:
		var kc: Key = event.keycode
		if kc == KEY_SHIFT or kc == KEY_CTRL:
			trigger_dodge()


func _physics_process(delta: float) -> void:
	if hp <= 0:
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		var df := 1.0 - exp(-10.0 * delta)
		velocity.x = lerpf(velocity.x, 0.0, df)
		velocity.z = lerpf(velocity.z, 0.0, df)
		move_and_slide()
		_update_flash(delta)
		return

	_dodge_cd_left = maxf(0.0, _dodge_cd_left - delta)
	_invuln_left = maxf(0.0, _invuln_left - delta)
	_hit_anim_left = maxf(0.0, _hit_anim_left - delta)
	_jump_buffer_left = maxf(0.0, _jump_buffer_left - delta)
	post_dodge_crit_left = maxf(0.0, post_dodge_crit_left - delta)

	var crit_now := post_dodge_crit_left > 0.0
	if crit_now != _last_crit_state:
		_last_crit_state = crit_now
		crit_window_changed.emit(crit_now)
	if _crit_light != null:
		_crit_light.light_energy = 4.6 if crit_now else 0.25
		_crit_light.light_color = Color(1.0, 0.86, 0.25) if crit_now else Color(0.18, 0.96, 1.0)

	if is_on_floor():
		_coyote_left = COYOTE_TIME
	else:
		_coyote_left = maxf(0.0, _coyote_left - delta)
		velocity.y -= GRAVITY * delta

	if _combo_reset_left > 0.0:
		_combo_reset_left = maxf(0.0, _combo_reset_left - delta)
		if _combo_reset_left <= 0.0 and not is_slashing:
			combo_step = 0

	# Keyboard Q/E + Gamepad right-stick camera orbit
	if is_controls_enabled and not TouchControls.is_touch_active():
		var yaw_in := 0.0
		if Input.is_key_pressed(KEY_Q): yaw_in = -1.0
		elif Input.is_key_pressed(KEY_E): yaw_in = 1.0
		cam_yaw -= yaw_in * 2.2 * delta
		var pads := Input.get_connected_joypads()
		if not pads.is_empty():
			var pad_id := pads[0]
			var jrx := Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_X)
			var jry := Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_Y)
			if absf(jrx) > 0.18:
				cam_yaw -= jrx * 2.6 * delta
			if absf(jry) > 0.18:
				cam_pitch = clampf(cam_pitch - jry * 1.6 * delta, deg_to_rad(-42.0), deg_to_rad(28.0))

	# Touch latches
	if is_controls_enabled:
		if TouchControls.is_touch_active():
			cam_yaw -= TouchControls.aim_vector.x * 2.4 * delta
			cam_pitch = clampf(cam_pitch - TouchControls.aim_vector.y * 1.4 * delta, deg_to_rad(-36.0), deg_to_rad(24.0))
		if TouchControls.consume_boarding_jump():
			_jump_buffer_left = JUMP_BUFFER_TIME
		if TouchControls.consume_boarding_dodge():
			trigger_dodge()
		if TouchControls.consume_boarding_slash():
			trigger_slash()

	# Read horizontal movement relative to camera yaw
	var in_vec := Vector2.ZERO
	if is_controls_enabled:
		in_vec.x = Input.get_axis("move_left", "move_right")
		in_vec.y = Input.get_axis("move_up", "move_down") # -1 forward (W), +1 back (S)
		if TouchControls.is_touch_active():
			in_vec += TouchControls.move_vector
			in_vec = in_vec.limit_length(1.0)

	var cam_fwd := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw)).normalized()
	var cam_right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw)).normalized()
	var move_dir := (cam_right * in_vec.x - cam_fwd * in_vec.y)
	if move_dir.length_squared() > 0.001:
		move_dir = move_dir.normalized()

	# Single jump with coyote + jump buffer
	if _jump_buffer_left > 0.0 and _coyote_left > 0.0 and not is_dodging:
		velocity.y = JUMP_VELOCITY
		_jump_buffer_left = 0.0
		_coyote_left = 0.0
		if _jump_sfx != null:
			_jump_sfx.play()

	if is_dodging:
		_dodge_left -= delta
		velocity.x = _dodge_dir.x * DODGE_SPEED
		velocity.z = _dodge_dir.z * DODGE_SPEED
		if _dodge_left <= 0.0:
			is_dodging = false
			_dodge_cd_left = DODGE_COOLDOWN
	elif is_slashing:
		_slash_left -= delta
		var sf := 1.0 - exp(-12.0 * delta)
		velocity.x = lerpf(velocity.x, move_dir.x * MOVE_SPEED * 0.35, sf)
		velocity.z = lerpf(velocity.z, move_dir.z * MOVE_SPEED * 0.35, sf)
		if _slash_left <= 0.0:
			is_slashing = false
	else:
		var target_vx := move_dir.x * MOVE_SPEED
		var target_vz := move_dir.z * MOVE_SPEED
		var mf := 1.0 - exp(-14.0 * delta)
		velocity.x = lerpf(velocity.x, target_vx, mf)
		velocity.z = lerpf(velocity.z, target_vz, mf)
		if move_dir.length_squared() > 0.02:
			_facing_yaw = atan2(-move_dir.x, -move_dir.z)

	var pre_slide_vy := velocity.y
	move_and_slide()
	var on_floor_after := is_on_floor()
	if on_floor_after and not _was_on_floor and pre_slide_vy <= -4.5:
		if _land_sfx != null:
			_land_sfx.pitch_scale = randf_range(0.92, 1.08)
			_land_sfx.play()
		_shake_strength = maxf(_shake_strength, 0.14)
	_was_on_floor = on_floor_after

	# Smoothly rotate character model toward facing direction & drive full 10-clip Skeleton3D state machine
	if _visual != null:
		var prev_yaw := _visual.rotation.y
		_visual.rotation.y = lerp_angle(_visual.rotation.y, _facing_yaw, 1.0 - exp(-15.0 * delta))
		var yaw_vel := angle_difference(prev_yaw, _visual.rotation.y) / maxf(delta, 0.001)
		var horiz_speed := Vector2(velocity.x, velocity.z).length()
		var target_bank := clampf(-yaw_vel * 0.014 * clampf(horiz_speed / MOVE_SPEED, 0.0, 1.0), -0.11, 0.11)
		if is_dodging or is_slashing or not is_on_floor():
			target_bank = 0.0
		_turn_bank = lerpf(_turn_bank, target_bank, 1.0 - exp(-10.0 * delta))
		_visual.rotation.z = _turn_bank

		if is_dodging:
			_play_clip("dodge", false, 0.04, 0.533 / DODGE_DURATION)
		elif is_slashing:
			var sc := "slash_%d" % (_active_slash_step + 1)
			var clip_len := 0.600 if _active_slash_step == 2 else 0.467
			_play_clip(sc, false, 0.04, clip_len / SLASH_DURATIONS[_active_slash_step])
		elif _hit_anim_left > 0.0:
			_play_clip("hit", false, 0.04, 1.25)
		elif not is_on_floor():
			if velocity.y > 1.2:
				_play_clip("jump", false, 0.06, 1.25)
			else:
				_play_clip("fall", false, 0.12, 1.0)
		elif horiz_speed > 0.9:
			var run_rate := clampf((horiz_speed / MOVE_SPEED) * 1.18, 0.60, 1.38)
			_play_clip("run", false, 0.10, run_rate)
		else:
			_play_clip("idle", false, 0.12, 1.0)

	# Update hit flash & i-frame visual
	_update_flash(delta)


func _process(delta: float) -> void:
	# Render-rate camera pivot & shake update for silky 120/144Hz mouse & gamepad look!
	if _cam_pivot != null:
		_cam_pivot.rotation = Vector3(cam_pitch, cam_yaw, 0.0)
	# Clamp right-shoulder offset against nearby walls so hugging walls NEVER clips the camera!
	if _cam_shoulder != null and _camera != null:
		var target_x := 0.68
		var world := get_world_3d()
		if world != null and world.direct_space_state != null:
			var from_p := _cam_shoulder.global_position
			var right_dir := _cam_pivot.global_basis.x
			var q := PhysicsRayQueryParameters3D.create(from_p, from_p + right_dir * (target_x + 0.30), LAYER_WORLD)
			q.collide_with_areas = false
			var hit := world.direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				var hit_d := from_p.distance_to(hit["position"] as Vector3)
				target_x = maxf(0.0, hit_d - 0.30)
		if target_x < _shoulder_off_x:
			_shoulder_off_x = target_x
		else:
			_shoulder_off_x = lerpf(_shoulder_off_x, target_x, 1.0 - exp(-12.0 * delta))
		_camera.position.x = _shoulder_off_x
	if _camera != null:
		var shake_off := Vector3.ZERO
		if _shake_strength > 0.001:
			var sq := _shake_strength * _shake_strength
			var t_ms := float(Time.get_ticks_msec()) * 0.038
			shake_off = Vector3(sin(t_ms * 1.9), cos(t_ms * 2.7), sin(t_ms * 1.3)) * sq * 1.15
			_shake_strength = maxf(0.0, _shake_strength - delta * 2.2)
		_camera.h_offset = shake_off.x
		_camera.v_offset = shake_off.y
		_fov_kick = lerpf(_fov_kick, 0.0, 1.0 - exp(-11.0 * delta))
		var target_fov := 66.0 + (4.5 if is_dodging else 0.0) + _fov_kick
		_camera.fov = lerpf(_camera.fov, target_fov, 1.0 - exp(-16.0 * delta))


func trigger_dodge() -> void:
	if hp <= 0 or is_dodging or _dodge_cd_left > 0.0:
		return
	# Dodge cancels active slash & opens 0.72s Post-Dodge CRIT Window!
	is_slashing = false
	_hit_anim_left = 0.0
	is_dodging = true
	_dodge_left = DODGE_DURATION
	_invuln_left = maxf(_invuln_left, DODGE_DURATION + 0.05)
	post_dodge_crit_left = POST_DODGE_CRIT_WINDOW
	_play_clip("dodge", true, 0.04, 0.533 / DODGE_DURATION)

	var in_x := Input.get_axis("move_left", "move_right")
	var in_y := Input.get_axis("move_up", "move_down")
	if TouchControls.is_touch_active():
		in_x = clampf(in_x + TouchControls.move_vector.x, -1.0, 1.0)
		in_y = clampf(in_y + TouchControls.move_vector.y, -1.0, 1.0)
	var cam_fwd := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw)).normalized()
	var cam_right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw)).normalized()
	var d := cam_right * in_x - cam_fwd * in_y
	if d.length_squared() < 0.01:
		d = cam_fwd
	_dodge_dir = d.normalized()
	_facing_yaw = atan2(-_dodge_dir.x, -_dodge_dir.z)

	if _dash_sfx != null:
		_dash_sfx.pitch_scale = randf_range(0.95, 1.15)
		_dash_sfx.play()
	var p := get_parent()
	if is_instance_valid(p) and not p.is_queued_for_deletion():
		var fx := Explosion3D.new()
		fx.setup(Color(0.18, 0.96, 1.0), 1.9, 0.28, true)
		fx.position = position + Vector3(0.0, 0.9, 0.0)
		p.add_child(fx)


func trigger_slash() -> void:
	if hp <= 0 or is_dodging or is_slashing:
		return
	is_slashing = true
	_hit_anim_left = 0.0
	var step := combo_step
	_active_slash_step = step
	_slash_left = SLASH_DURATIONS[step]
	_combo_reset_left = COMBO_RESET_TIME
	combo_step = (combo_step + 1) % 3

	# Snap facing toward camera forward (or nearest enemy in front!) for crisp 3D melee feel
	var aim_dir := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw)).normalized()
	var best_e: Node3D = null
	var best_d := 5.2
	for node in get_tree().get_nodes_in_group("boarding_enemies"):
		if not is_instance_valid(node) or node.is_queued_for_deletion() or not (node is Node3D):
			continue
		var n3 := node as Node3D
		var to_e := n3.global_position - global_position
		var d_xz := Vector2(to_e.x, to_e.z).length()
		if d_xz < best_d and absf(to_e.y) < 3.5:
			best_d = d_xz
			best_e = n3
	if best_e != null:
		var dir_e := best_e.global_position - global_position
		dir_e.y = 0.0
		if dir_e.length_squared() > 0.01:
			aim_dir = dir_e.normalized()

	_facing_yaw = atan2(-aim_dir.x, -aim_dir.z)
	velocity.x += aim_dir.x * (5.5 if step == 2 else 3.2)
	velocity.z += aim_dir.z * (5.5 if step == 2 else 3.2)

	var is_post_dodge := post_dodge_crit_left > 0.0
	var base_dmg: int = COMBO_DAMAGES[step]
	var landed_crit := false
	var landed_hit := false

	for node in get_tree().get_nodes_in_group("boarding_enemies"):
		if not is_instance_valid(node) or node.is_queued_for_deletion() or not (node is Node3D):
			continue
		var e := node as Node3D
		var to_e := e.global_position - global_position
		var dist_xz := Vector2(to_e.x, to_e.z).length()
		if dist_xz > SLASH_REACH or absf(to_e.y) > 3.6:
			continue
		var flat_to := Vector3(to_e.x, 0.0, to_e.z)
		var horiz := flat_to.normalized() if flat_to.length_squared() > 0.0001 else aim_dir
		if dist_xz > 1.2 and horiz.dot(aim_dir) < 0.15:
			continue

		# Backstab detection: player attack direction aligns with enemy's facing direction!
		var enemy_fwd := -e.global_basis.z
		enemy_fwd.y = 0.0
		if enemy_fwd.length_squared() > 0.001:
			enemy_fwd = enemy_fwd.normalized()
		var is_backstab := horiz.dot(enemy_fwd) > 0.35
		var is_crit := is_post_dodge or is_backstab
		var final_dmg := base_dmg + (2 if is_crit else 0)
		if is_crit:
			landed_crit = true
			crit_landed.emit(e.global_position + Vector3(0.0, 2.2, 0.0), final_dmg)
		if e.has_method("take_damage"):
			landed_hit = true
			e.take_damage(final_dmg, is_crit, aim_dir)
			hit_landed.emit(e.global_position + Vector3(0.0, 2.35, 0.0), final_dmg, is_crit)
			_spawn_hit_sparks(e.position + Vector3(0.0, 1.35, 0.0), is_crit)

	var sc_clip := "slash_%d" % (step + 1)
	var sc_len := 0.600 if step == 2 else 0.467
	_play_clip(sc_clip, true, 0.04, sc_len / SLASH_DURATIONS[step])
	if is_post_dodge:
		post_dodge_crit_left = 0.0

	_spawn_slash_arc_vfx(aim_dir, step, landed_crit or is_post_dodge)
	if _slash_sfx != null:
		_slash_sfx.pitch_scale = 0.80 if step == 2 else randf_range(0.98, 1.16)
		_slash_sfx.play()
	if landed_hit:
		if (landed_crit or step == 2) and _sword_crit_sfx != null:
			_sword_crit_sfx.pitch_scale = randf_range(0.96, 1.08)
			_sword_crit_sfx.play()
		elif _sword_hit_sfx != null:
			_sword_hit_sfx.pitch_scale = randf_range(0.92, 1.10)
			_sword_hit_sfx.play()
	if landed_crit or (landed_hit and step == 2):
		_shake_strength = 0.66 if landed_crit else 0.48
		_fov_kick = -4.2 if landed_crit else -3.0
		UITheme3D.trigger_hit_stop(get_tree(), 0.068 if landed_crit else 0.048, 0.05)
		UITheme3D.trigger_rumble(0.45, 0.88 if landed_crit else 0.58, 0.17)
		if get_parent() != null and step == 2 and DisplayServer.get_name() != "headless":
			# Crisp ground-hugging energy shockwave ring on 3rd-hit overhead slam (ZERO sphere haze!)
			var ring_m := TorusMesh.new()
			ring_m.inner_radius = 0.78
			ring_m.outer_radius = 1.00
			ring_m.rings = 28
			ring_m.ring_segments = 8
			var rmat := StandardMaterial3D.new()
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			# HDR unshaded albedo (> 1.0) drives real energy bloom cleanly in Godot 4 Forward+!
			rmat.albedo_color = Color(3.2, 2.55, 0.42, 0.90) if landed_crit else Color(0.45, 2.85, 3.2, 0.90)
			var rmi := MeshInstance3D.new()
			rmi.mesh = ring_m
			rmi.material_override = rmat
			rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rmi.position = position + aim_dir * 1.65 + Vector3(0.0, 0.08, 0.0)
			rmi.scale = Vector3(0.35, 0.08, 0.35)
			get_parent().add_child(rmi)
			var rtw := rmi.create_tween()
			rtw.set_parallel(true)
			rtw.tween_property(rmi, "scale", Vector3(2.25, 0.06, 2.25), 0.30).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			rtw.tween_property(rmat, "albedo_color", Color(0.0, 0.0, 0.0, 0.0), 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			rtw.chain().tween_callback(rmi.queue_free)
	elif landed_hit:
		_shake_strength = maxf(_shake_strength, 0.28)
		_fov_kick = -1.7
		UITheme3D.trigger_rumble(0.25, 0.34, 0.09)


func _spawn_hit_sparks(local_pos: Vector3, is_crit: bool) -> void:
	if get_parent() == null or DisplayServer.get_name() == "headless":
		return
	var gfx: Node = get_node_or_null("/root/GraphicsSettings")
	var is_mobile := (gfx != null and int(gfx.get("current_preset")) == 2)
	var sp := GPUParticles3D.new()
	sp.position = local_pos
	sp.amount = (10 if is_crit else 6) if is_mobile else (24 if is_crit else 14)
	sp.lifetime = 0.36
	sp.one_shot = true
	sp.explosiveness = 0.96
	var pm := ParticleProcessMaterial.new()
	pm.particle_flag_align_y = true
	pm.spread = 180.0
	pm.initial_velocity_min = 4.5
	pm.initial_velocity_max = 11.5 if is_crit else 8.2
	pm.gravity = Vector3(0.0, -14.0, 0.0)
	sp.process_material = pm
	var m := BoxMesh.new()
	m.size = Vector3(0.035, 0.34, 0.035)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var col := Color(1.0, 0.86, 0.18) if is_crit else Color(0.22, 0.95, 1.0)
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 5.5
	m.material = mat
	sp.draw_pass_1 = m
	sp.emitting = true
	sp.finished.connect(sp.queue_free)
	get_parent().add_child(sp)


static func _get_slash_mesh(step: int) -> ArrayMesh:
	if _slash_meshes.is_empty():
		for s in range(3):
			var segs := 36
			var inner_r := 0.72 if s < 2 else 0.86
			var outer_r := 1.72 if s < 2 else 2.08
			var arc_span := deg_to_rad(138.0 if s < 2 else 178.0)
			var start_a := -arc_span * 0.45 if s != 1 else arc_span * 0.45
			var end_a := arc_span * 0.55 if s != 1 else -arc_span * 0.55
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in range(segs):
				var t0 := float(i) / float(segs)
				var t1 := float(i + 1) / float(segs)
				var a0 := lerpf(start_a, end_a, t0)
				var a1 := lerpf(start_a, end_a, t1)
				var w0 := sin(clampf(t0 * 1.15, 0.0, 1.0) * PI * 0.86)
				var w1 := sin(clampf(t1 * 1.15, 0.0, 1.0) * PI * 0.86)
				var r_in0 := lerpf(outer_r * 0.86, inner_r, w0)
				var r_in1 := lerpf(outer_r * 0.86, inner_r, w1)
				var v_in0 := Vector3(sin(a0) * r_in0, 0.0, -cos(a0) * r_in0)
				var v_out0 := Vector3(sin(a0) * outer_r, 0.0, -cos(a0) * outer_r)
				var v_in1 := Vector3(sin(a1) * r_in1, 0.0, -cos(a1) * r_in1)
				var v_out1 := Vector3(sin(a1) * outer_r, 0.0, -cos(a1) * outer_r)
				st.set_uv(Vector2(t0, 0.0)); st.add_vertex(v_in0)
				st.set_uv(Vector2(t0, 1.0)); st.add_vertex(v_out0)
				st.set_uv(Vector2(t1, 1.0)); st.add_vertex(v_out1)
				st.set_uv(Vector2(t0, 0.0)); st.add_vertex(v_in0)
				st.set_uv(Vector2(t1, 1.0)); st.add_vertex(v_out1)
				st.set_uv(Vector2(t1, 0.0)); st.add_vertex(v_in1)
			_slash_meshes.append(st.commit())
	return _slash_meshes[clampi(step, 0, 2)]


func _spawn_slash_arc_vfx(_aim_dir: Vector3, step: int, is_crit: bool) -> void:
	if _visual == null:
		return
	if _slash_shader == null:
		_slash_shader = load("res://shaders/slash_ribbon.gdshader")

	# Parent directly to _visual so the razor energy crescent sweeps cleanly in front of the Hero's blade tip!
	# Step 2 (3rd-hit overhead slam) tilts cleanly into a dramatic vertical-diagonal execution cleave!
	var holder := Node3D.new()
	holder.position = Vector3(0.18, 1.44 if step == 2 else 1.26, -0.78)
	var tilt := deg_to_rad(-22.0 if step == 0 else (24.0 if step == 1 else 68.0))
	var start_yaw := deg_to_rad(-22.0 if step != 1 else 22.0)
	holder.rotation = Vector3(0.0, start_yaw, tilt)

	var mat := ShaderMaterial.new()
	mat.shader = _slash_shader
	var col := Color(1.0, 0.82, 0.16) if is_crit else Color(0.10, 0.92, 1.0)
	mat.set_shader_parameter("blade_color", col)
	mat.set_shader_parameter("core_color", Color(1.0, 0.99, 0.94))
	mat.set_shader_parameter("intensity", 4.6 if is_crit else 3.8)
	mat.set_shader_parameter("fade_alpha", 1.0)

	var mi := MeshInstance3D.new()
	mi.mesh = _get_slash_mesh(step)
	mi.material_override = mat
	holder.add_child(mi)
	_visual.add_child(holder)

	var swing_delta := deg_to_rad(42.0 if step != 1 else -42.0)
	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_property(holder, "rotation:y", start_yaw + swing_delta, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "scale", Vector3(1.12, 1.0, 1.12), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "shader_parameter/fade_alpha", 0.0, 0.18).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(holder.queue_free)


func heal(amount: int = 1) -> bool:
	if hp <= 0 or hp >= MAX_HP:
		return false
	hp = mini(MAX_HP, hp + amount)
	health_changed.emit(hp, MAX_HP)
	return true


func take_hit(amount: int = 1) -> void:
	if hp <= 0 or is_dodging or _invuln_left > 0.0:
		return
	hp = maxi(0, hp - amount)
	_invuln_left = 1.10
	_hit_flash_left = 0.24
	_hit_anim_left = 0.24
	_shake_strength = 0.72
	UITheme3D.trigger_hit_stop(get_tree(), 0.055, 0.06)
	UITheme3D.trigger_rumble(0.55, 0.85, 0.20)
	if _hit_sfx != null:
		_hit_sfx.play()
	health_changed.emit(hp, MAX_HP)
	damaged.emit()
	if hp <= 0:
		_play_clip("death", true, 0.08, 1.0)
		died.emit()
	elif not is_slashing and not is_dodging:
		_play_clip("hit", true, 0.04, 1.25)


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
		var should_loop := (clip_key == "idle" or clip_key == "run" or clip_key == "fall")
		res.loop_mode = Animation.LOOP_LINEAR if should_loop else Animation.LOOP_NONE
	_anim_player.speed_scale = rate
	_anim_player.play(target_anim, blend)
	if force_restart:
		_anim_player.seek(0.0, true)
	_current_anim = clip_key


func _update_flash(delta: float) -> void:
	var fv := 0.0
	if _hit_flash_left > 0.0:
		_hit_flash_left = maxf(0.0, _hit_flash_left - delta)
		fv = clampf(_hit_flash_left / 0.24, 0.0, 1.0)
	elif _invuln_left > 0.0:
		fv = 0.30 if (int(Time.get_ticks_msec() / 70) % 2 == 0) else 0.0
	for sm in _mats:
		sm.set_shader_parameter("hit_flash", fv)
