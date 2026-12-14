class_name MiniBoss3D
extends CharacterBody3D
## 4 unlocked Mini-Boss variants (exact 2D parity):
## Kind 0: Mini-Sentinel (aimed bolt every 2.6s)
## Kind 1: Mini-Charger (AIM telegraph -> high-speed 3D dash -> STUN)
## Kind 2: Mini-Carrier (splits into 2 Scout Drones on death!)
## Kind 3: Mini-Prism (spinning 4-way cross volley rotating +45° every 2.1s)

signal defeated(score_value: int, world_pos: Vector3)
signal spawn_split_drones(origin: Vector3)

const MODELS: Array[String] = [
	"res://assets/models/enemies/boss1_sentinel.glb",
	"res://assets/models/enemies/boss2_crimson_charger.glb",
	"res://assets/models/enemies/boss3_hive_carrier.glb",
	"res://assets/models/enemies/boss4_prism_core.glb",
]
const BASE_HP: Array[int] = [4, 5, 6, 7]
const BASE_SCORE: Array[int] = [6, 8, 10, 12]
const BASE_SPEED: Array[float] = [15.5, 17.5, 13.5, 13.0]

var kind: int = 0
var max_hp: int = 4
var hp: int = 4
var score_value: int = 3
var move_speed: float = 19.0

var _target: Node3D = null
var _visual: Node3D = null
var _mats: Array[ShaderMaterial] = []
var _hit_flash: float = 0.0
var _timer: float = 1.2
var _state: int = 0 # Charger: 0=CHASE, 1=AIM, 2=DASH, 3=STUN
var _dash_dir: Vector3 = Vector3.FORWARD
var _prism_offset: float = 0.0
var _aim_beam: MeshInstance3D = null


func setup(mini_kind: int, loop_count: int, target_player: Node3D) -> void:
	kind = clampi(mini_kind, 0, 3)
	_target = target_player
	max_hp = BASE_HP[kind] + loop_count * 2
	hp = max_hp
	score_value = BASE_SCORE[kind]
	move_speed = BASE_SPEED[kind] + minf(float(loop_count) * 2.5, 8.0)


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 2
	collision_mask = 1

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.8
	col.shape = sph
	add_child(col)

	var packed := ResourceLoader.load(MODELS[kind]) as PackedScene
	if packed != null:
		_visual = packed.instantiate() as Node3D
	if _visual == null:
		_visual = Node3D.new()
	_visual.scale = Vector3.ONE * 0.42
	add_child(_visual)
	_mats = MaterialStylizer.stylize_model(_visual, true)
	MaterialStylizer.play_idle_animation(_visual)

	if kind == 1:
		_build_aim_line()
	_timer = randf_range(0.8, 1.6)


func _build_aim_line() -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.09
	cyl.bottom_radius = 0.09
	cyl.height = 48.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.22, 0.08, 0.72)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.22, 0.08)
	mat.emission_energy_multiplier = 3.5
	_aim_beam = MeshInstance3D.new()
	_aim_beam.mesh = cyl
	_aim_beam.material_override = mat
	_aim_beam.rotation.x = deg_to_rad(90.0)
	_aim_beam.position = Vector3(0, 0, -24.0)
	_aim_beam.visible = false
	add_child(_aim_beam)


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 5.0)
		for sm in _mats:
			sm.set_shader_parameter("hit_flash", _hit_flash)

	if not is_instance_valid(_target) or not _target.visible:
		return

	var to_p := _target.global_position - global_position
	var dist := to_p.length()
	var dir := to_p / maxf(dist, 0.001)

	if dist < 4.35 and _target.has_method("take_hit"):
		_target.take_hit()

	match kind:
		0: # Mini-Sentinel
			_face_dir(dir, delta * 4.0)
			velocity = dir * move_speed * (1.0 if dist > 28.0 else 0.35)
			move_and_slide()
			_timer -= delta
			if _timer <= 0.0 and dist < 120.0:
				_timer = 2.6
				_fire_bolt(dir, 56.0, Color(1.0, 0.65, 0.16))
		1: # Mini-Charger (CHASE -> AIM -> DASH -> STUN)
			_timer -= delta
			if _state == 0:
				_face_dir(dir, delta * 4.5)
				velocity = dir * move_speed
				move_and_slide()
				if _timer <= 0.0 and dist < 85.0:
					_state = 1
					_timer = 0.55
					if _aim_beam != null: _aim_beam.visible = true
			elif _state == 1:
				_face_dir(dir, delta * 9.0)
				_dash_dir = -global_basis.z
				if _timer <= 0.0:
					_state = 2
					_timer = 0.48
					if _aim_beam != null: _aim_beam.visible = false
			elif _state == 2:
				velocity = _dash_dir * 72.0
				move_and_slide()
				_check_slide_player_hit()
				if _timer <= 0.0:
					_state = 3
					_timer = 0.85
			else:
				velocity = velocity.lerp(Vector3.ZERO, delta * 8.0)
				move_and_slide()
				if _timer <= 0.0:
					_state = 0
					_timer = 1.8
		2: # Mini-Carrier (direct pursuit, splits into 2 drones on death!)
			_face_dir(dir, delta * 3.5)
			velocity = dir * move_speed
			move_and_slide()
			_check_slide_player_hit()
		3: # Mini-Prism (spinning 4-way rotating cross!)
			rotate_y(delta * 1.4)
			velocity = dir * move_speed
			move_and_slide()
			_timer -= delta
			if _timer <= 0.0 and dist < 125.0:
				_timer = 2.1
				for i in range(4):
					var a := _prism_offset + TAU * float(i) / 4.0
					var bdir := Vector3(cos(a), dir.y * 0.4, sin(a)).normalized()
					_fire_bolt(bdir, 50.0, Color(0.55, 0.92, 1.0))
				_prism_offset += deg_to_rad(45.0)


func _check_slide_player_hit() -> void:
	if not is_instance_valid(_target) or not _target.has_method("take_hit"):
		return
	for ci in range(get_slide_collision_count()):
		if get_slide_collision(ci).get_collider() == _target:
			_target.take_hit()
			return


func _face_dir(dir: Vector3, weight: float) -> void:
	if dir.length_squared() < 0.001:
		return
	var up_v := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
	basis = basis.slerp(Basis.looking_at(dir, up_v), clampf(weight, 0.0, 1.0))


func _fire_bolt(dir: Vector3, spd: float, col: Color) -> void:
	if get_tree() == null or get_tree().current_scene == null:
		return
	var b := Bullet3D.new()
	b.configure(global_position + dir * 2.6, dir, spd, 1, col, 1.15, true)
	get_tree().current_scene.add_child(b)
	if get_tree().current_scene.has_method("play_enemy_shoot_sfx"):
		get_tree().current_scene.play_enemy_shoot_sfx()


func take_damage(amount: int) -> void:
	if is_queued_for_deletion():
		return
	hp -= amount
	_hit_flash = 0.72
	for sm in _mats:
		sm.set_shader_parameter("hit_flash", 0.72)
	if hp <= 0:
		var pos := global_position
		var fx := Explosion3D.new()
		fx.setup(Color(1.0, 0.55, 0.14), 4.6, 0.55)
		fx.position = pos
		if get_tree() != null and get_tree().current_scene != null:
			get_tree().current_scene.add_child.call_deferred(fx)
		if kind == 2:
			spawn_split_drones.emit(pos)
		queue_free()
		defeated.emit(score_value, pos)
