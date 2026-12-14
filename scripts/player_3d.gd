class_name Player3D
extends CharacterBody3D
## Full 3D Starfighter Flight Controller with 100% 2D Feature Parity:
## - Smooth 6-DoF mouse/touch steering (climb UP, dive DOWN, bank into turns!)
## - All 6 AAA Blender Ship Tiers (evolves after each Boarding victory, starts at Tier 1)
## - All 6 Boss Reward Upgrades: Piercing, Ricochet, Dash Nova, Rocket Core, Overclock, Nano Repair
## - All 3 Space Pickups: Health (+1 uncapped), Rapid Fire (3s), Explosive Homing Rockets (3s)
## - Wingman Drone (Tier 4+) + Expanding 3D EMP Pulse Wave (Tier 5+)

signal health_changed(new_hp: int, max_hp_val: int)
signal shield_changed(new_shield: int, max_shield_val: int)
signal tier_changed(tier_index: int, tier_name: String)
signal buff_changed(rapid_left: float, rocket_left: float)
signal died
signal damaged

const SECTOR_RADIUS_XZ: float = 145.0
const SECTOR_LIMIT_Y: float = 75.0
const SHIP_MODEL_SCALE: float = 0.56

const SHIP_TIERS: Array[Dictionary] = [
	{
		"name": "TIER 1 • DELTA INTERCEPTOR",
		"model": "res://assets/models/ships/player_tier1.glb",
		"muzzles": [Vector3(0.0, 0.04, -1.85)],
		"angles": [0.0],
		"damage": 1,
		"bullet_color": Color(0.10, 0.94, 1.00),
		"bullet_scale": 1.0,
		"speed": 34.0,
		"shoot_cd": 0.145,
		"dash_cd": 1.25,
		"drone_interval": 0.0,
		"emp_interval": 0.0,
		"emp_radius": 0.0,
		"emp_damage": 0,
		"thruster_x": 0.44,
		"thruster_z": 1.39,
		"trail_x": 1.56,
		"trail_z": 1.04,
	},
	{
		"name": "TIER 2 • TWIN-CANNON STRIKER",
		"model": "res://assets/models/ships/player_tier2.glb",
		"muzzles": [Vector3(-0.46, 0.08, -1.45), Vector3(0.46, 0.08, -1.45)],
		"angles": [0.0],
		"damage": 1,
		"bullet_color": Color(0.16, 0.96, 1.00),
		"bullet_scale": 1.05,
		"speed": 36.0,
		"shoot_cd": 0.138,
		"dash_cd": 1.15,
		"drone_interval": 0.0,
		"emp_interval": 0.0,
		"emp_radius": 0.0,
		"emp_damage": 0,
		"thruster_x": 0.48,
		"thruster_z": 1.44,
		"trail_x": 1.81,
		"trail_z": 1.08,
	},
	{
		"name": "TIER 3 • VANGUARD CANARD",
		"model": "res://assets/models/ships/player_tier3.glb",
		"muzzles": [Vector3(-1.02, 0.04, -0.24), Vector3(1.02, 0.04, -0.24)],
		"angles": [0.0],
		"damage": 2,
		"bullet_color": Color(1.00, 0.66, 0.14),
		"bullet_scale": 1.16,
		"speed": 38.0,
		"shoot_cd": 0.132,
		"dash_cd": 1.05,
		"drone_interval": 0.0,
		"emp_interval": 0.0,
		"emp_radius": 0.0,
		"emp_damage": 0,
		"thruster_x": 0.50,
		"thruster_z": 1.46,
		"trail_x": 1.82,
		"trail_z": 1.24,
	},
	{
		"name": "TIER 4 • HEAVY ASSAULT + DRONE",
		"model": "res://assets/models/ships/player_tier4.glb",
		"muzzles": [Vector3(-1.04, 0.04, -0.36), Vector3(1.04, 0.04, -0.36)],
		"angles": [0.0],
		"damage": 2,
		"bullet_color": Color(1.00, 0.52, 0.12),
		"bullet_scale": 1.20,
		"speed": 40.0,
		"shoot_cd": 0.126,
		"dash_cd": 0.95,
		"drone_interval": 0.80,
		"emp_interval": 0.0,
		"emp_radius": 0.0,
		"emp_damage": 0,
		"thruster_x": 0.54,
		"thruster_z": 1.49,
		"trail_x": 1.87,
		"trail_z": 1.24,
	},
	{
		"name": "TIER 5 • MAGNETIC RAILGUN + EMP",
		"model": "res://assets/models/ships/player_tier5.glb",
		"muzzles": [Vector3(0.0, 0.05, -3.26), Vector3(-0.98, 0.04, -1.06), Vector3(0.98, 0.04, -1.06)],
		"angles": [0.0],
		"damage": 2,
		"bullet_color": Color(0.68, 0.34, 1.00),
		"bullet_scale": 1.25,
		"speed": 42.0,
		"shoot_cd": 0.118,
		"dash_cd": 0.85,
		"drone_interval": 0.68,
		"emp_interval": 3.4,
		"emp_radius": 18.0,
		"emp_damage": 2,
		"thruster_x": 0.54,
		"thruster_z": 1.54,
		"trail_x": 1.78,
		"trail_z": 0.68,
	},
	{
		"name": "TIER 6 • APEX SOVEREIGN",
		"model": "res://assets/models/ships/player_tier6.glb",
		"muzzles": [Vector3(-0.38, 0.05, -3.45), Vector3(0.38, 0.05, -3.45)],
		"angles": [-6.5, 0.0, 6.5],
		"damage": 2,
		"bullet_color": Color(0.98, 0.25, 0.88),
		"bullet_scale": 1.26,
		"speed": 45.0,
		"shoot_cd": 0.11,
		"dash_cd": 0.75,
		"drone_interval": 0.55,
		"emp_interval": 2.9,
		"emp_radius": 21.0,
		"emp_damage": 3,
		"thruster_x": 0.52,
		"thruster_z": 1.54,
		"trail_x": 1.79,
		"trail_z": 0.85,
	},
]

const BASE_MAX_HP: int = 10
const MAX_SHIELD: int = 3
const SHIELD_REGEN_DELAY: float = 4.6
const SHIELD_REGEN_STEP: float = 3.0

@export var max_hp: int = BASE_MAX_HP
@export var boost_speed: float = 88.0
@export var boost_duration: float = 0.42

var hp: int = BASE_MAX_HP
var max_shield: int = MAX_SHIELD
var shield: int = MAX_SHIELD
var _shield_regen_wait: float = 0.0
var locked_target: Node3D = null
var current_tier: int = 0
var is_dashing: bool = false
var is_showcase_mode: bool = false
var is_space_active: bool = true
var current_throttle: float = 0.35
var steer_norm: Vector2 = Vector2.ZERO
var aim_world_point: Vector3 = Vector3(0, 0, -120)
var using_gamepad_aim: bool = false

# Exact 2D Upgrade Stacks & Timed Buffs!
var pierce_count: int = 0
var ricochet_count: int = 0
var has_dash_nova: bool = false
var rocket_chance: float = 0.0 # +0.20 per stack up to 0.80
var overclock_stacks: int = 0  # up to 3 stacks
var has_nano_repair: bool = false
var nano_kill_counter: int = 0
var rapid_fire_left: float = 0.0
var rocket_buff_left: float = 0.0

var _yaw: float = 0.0
var _pitch: float = 0.0
var _visual_roll: float = 0.0
var _visual_pitch_lag: float = 0.0
var _dash_timer: float = 0.0
var _dash_cd_left: float = 0.0
var _shoot_cd_left: float = 0.0
var _invuln_left: float = 0.0
var _hit_flash_left: float = 0.0
var _recoil_kick: float = 0.0
var _drone_angle: float = 0.0
var _drone_fire_timer: float = 0.0
var _emp_timer: float = 0.0

var _tier_models: Array[Node3D] = []
var _tier_materials: Array[Array] = []
var _drone_node: Node3D = null
var _plume_l: Node3D = null
var _plume_r: Node3D = null
var _trail_l: Trail3D = null
var _trail_r: Trail3D = null
var _pickup_sfx: AudioStreamPlayer = null
var _rocket_sfx: AudioStreamPlayer = null

@onready var visual_pivot: Node3D = $VisualPivot
@onready var model_holder: Node3D = $VisualPivot/ModelHolder
@onready var engine_light: OmniLight3D = $VisualPivot/EngineLight
@onready var body_col: CollisionShape3D = $CollisionShape3D
@onready var shoot_sfx: AudioStreamPlayer = $ShootSFX
@onready var upgrade_sfx: AudioStreamPlayer = $UpgradeSFX
@onready var dash_sfx: AudioStreamPlayer = $DashSFX
@onready var hit_sfx: AudioStreamPlayer = $HitSFX


func _ready() -> void:
	add_to_group("player")
	hp = max_hp
	_load_all_ship_tiers()
	_build_thruster_plumes()
	_build_wingman_drone()
	_pickup_sfx = AudioStreamPlayer.new()
	_pickup_sfx.stream = ResourceLoader.load("res://assets/sfx/pickup.wav")
	_pickup_sfx.volume_db = -4.0
	_pickup_sfx.bus = &"SFX"
	add_child(_pickup_sfx)
	_rocket_sfx = AudioStreamPlayer.new()
	_rocket_sfx.stream = ResourceLoader.load("res://assets/sfx/rocket_shot.wav")
	_rocket_sfx.volume_db = -5.0
	_rocket_sfx.max_polyphony = 4
	_rocket_sfx.bus = &"SFX"
	add_child(_rocket_sfx)
	for sfx_p in [shoot_sfx, upgrade_sfx, dash_sfx, hit_sfx]:
		if sfx_p != null:
			sfx_p.bus = &"SFX"
	set_ship_tier(0, false) # Authentic Tier 1 start (evolves T1 -> T6 across bosses!)
	shield = max_shield
	health_changed.emit(hp, max_hp)
	shield_changed.emit(shield, max_shield)


func _load_all_ship_tiers() -> void:
	_tier_models.clear()
	_tier_materials.clear()
	for i in range(SHIP_TIERS.size()):
		var path: String = SHIP_TIERS[i]["model"]
		var scene := ResourceLoader.load(path) as PackedScene
		var inst: Node3D = null
		var mats: Array = []
		if scene != null:
			inst = scene.instantiate() as Node3D
		if inst == null:
			inst = Node3D.new()
		inst.name = "TierModel_%d" % (i + 1)
		inst.scale = Vector3.ONE * SHIP_MODEL_SCALE
		inst.visible = false
		model_holder.add_child(inst)
		mats = MaterialStylizer.stylize_model(inst, true)
		MaterialStylizer.play_idle_animation(inst)
		_tier_models.append(inst)
		_tier_materials.append(mats)


func _build_thruster_plumes() -> void:
	# AAA 3-Layer Full-Angle Volumetric Mach-Diamond Afterburner Plumes:
	# Uses view-axis-compensated radial_ndv so exhaust exits at ~88% nozzle diameter and tapers smoothly
	# with 4 cohesive nested Mach diamond shock cells across Chase, Menu, Rear-3/4, AND Pure Side Profile!
	var plume_shader := load("res://shaders/starfighter_plume.gdshader") as Shader

	# Layer 1: Wide soft edge-free cobalt plasma gas sheath (~88% nozzle inner diameter!)
	var outer_cone := CylinderMesh.new()
	outer_cone.top_radius = 0.215
	outer_cone.bottom_radius = 0.095
	outer_cone.height = 2.05
	outer_cone.radial_segments = 28
	outer_cone.cap_top = false
	outer_cone.cap_bottom = false

	var outer_mat := ShaderMaterial.new()
	outer_mat.shader = plume_shader
	outer_mat.set_shader_parameter("throat_color", Color(0.46, 0.82, 1.0))
	outer_mat.set_shader_parameter("plasma_color", Color(0.05, 0.48, 1.0))
	outer_mat.set_shader_parameter("tail_color", Color(0.01, 0.14, 0.64))
	outer_mat.set_shader_parameter("intensity", 1.08)
	outer_mat.set_shader_parameter("mach_strength", 0.45)
	outer_mat.set_shader_parameter("edge_power", 3.1)

	# Layer 2: Mid electric-cyan supersonic jet stream carrying primary nested Mach diamond cells!
	var mid_cone := CylinderMesh.new()
	mid_cone.top_radius = 0.155
	mid_cone.bottom_radius = 0.048
	mid_cone.height = 1.68
	mid_cone.radial_segments = 24
	mid_cone.cap_top = false
	mid_cone.cap_bottom = false

	var mid_mat := ShaderMaterial.new()
	mid_mat.shader = plume_shader
	mid_mat.set_shader_parameter("throat_color", Color(0.78, 0.94, 1.0))
	mid_mat.set_shader_parameter("plasma_color", Color(0.14, 0.72, 1.0))
	mid_mat.set_shader_parameter("tail_color", Color(0.03, 0.30, 0.86))
	mid_mat.set_shader_parameter("intensity", 1.24)
	mid_mat.set_shader_parameter("mach_strength", 1.45)
	mid_mat.set_shader_parameter("edge_power", 2.4)

	# Layer 3: Inner incandescent shock-diamond spine (4 crisp progressively shrinking chevron Mach cells!)
	var core_cone := CylinderMesh.new()
	core_cone.top_radius = 0.098
	core_cone.bottom_radius = 0.022
	core_cone.height = 1.32
	core_cone.radial_segments = 20
	core_cone.cap_top = false
	core_cone.cap_bottom = false

	var core_mat := ShaderMaterial.new()
	core_mat.shader = plume_shader
	core_mat.set_shader_parameter("throat_color", Color(0.94, 0.99, 1.0))
	core_mat.set_shader_parameter("plasma_color", Color(0.32, 0.88, 1.0))
	core_mat.set_shader_parameter("tail_color", Color(0.06, 0.44, 0.96))
	core_mat.set_shader_parameter("intensity", 1.28)
	core_mat.set_shader_parameter("mach_strength", 2.35)
	core_mat.set_shader_parameter("edge_power", 1.8)

	var make_jet := func(jname: String) -> Node3D:
		var root_p := Node3D.new()
		root_p.name = jname
		for pair in [[outer_cone, outer_mat, -0.04], [mid_cone, mid_mat, -0.02], [core_cone, core_mat, 0.0]]:
			var cm: CylinderMesh = pair[0]
			var mat: ShaderMaterial = pair[1]
			var z_off: float = pair[2]
			var mi := MeshInstance3D.new()
			mi.mesh = cm
			mi.material_override = mat
			mi.rotation.x = deg_to_rad(-90.0)
			mi.position.z = cm.height * 0.5 + z_off
			root_p.add_child(mi)
		return root_p

	_plume_l = make_jet.call("IonPlume_L")
	model_holder.add_child(_plume_l)
	_plume_r = make_jet.call("IonPlume_R")
	model_holder.add_child(_plume_r)

	# Godot 4.8 native Trail3D razor-thin cyan wingtip contrails (velocity-gated > 16 m/s!)
	for side: float in [-1.0, 1.0]:
		var tr := Trail3D.new()
		tr.position = Vector3(side * 2.10, 0.04, 1.05)
		tr.limit_mode = Trail3D.LIMIT_MODE_LIFETIME
		tr.lifetime = 0.24
		tr.width = 0.055
		tr.min_section_length = 0.25
		tr.mesh_alignment = LineBase3D.MESH_ALIGNMENT_BILLBOARD
		tr.material_mode = LineBase3D.MATERIAL_MODE_ADD
		var wc := Curve.new()
		wc.add_point(Vector2(0.0, 1.0))
		wc.add_point(Vector2(1.0, 0.0))
		tr.width_curve = wc
		var gr := Gradient.new()
		gr.colors = PackedColorArray([Color(0.28, 0.92, 1.0, 0.55), Color(0.08, 0.45, 1.0, 0.0)])
		gr.offsets = PackedFloat32Array([0.0, 1.0])
		tr.color_gradient = gr
		tr.emitting = false
		model_holder.add_child(tr)
		if side < 0.0:
			_trail_l = tr
		else:
			_trail_r = tr


func _build_wingman_drone() -> void:
	var drone_scene := ResourceLoader.load("res://assets/models/ships/wingman_drone.glb") as PackedScene
	if drone_scene != null:
		_drone_node = drone_scene.instantiate() as Node3D
	if _drone_node == null:
		_drone_node = Node3D.new()
	_drone_node.name = "WingmanDrone3D"
	_drone_node.scale = Vector3.ONE * 0.42
	_drone_node.visible = false
	MaterialStylizer.stylize_model(_drone_node, false)
	MaterialStylizer.play_idle_animation(_drone_node)
	# Sleek Starfighter-family volumetric cyan Mach-diamond ion plume attached in local drone space
	var plume_shader := load("res://shaders/starfighter_plume.gdshader") as Shader
	if plume_shader != null:
		var jet := Node3D.new()
		jet.name = "EnemyPlume_0"
		jet.position = Vector3(0.0, 0.25, 0.96)
		for spec in [
			[0.195, 0.028, 1.85, Color(0.86, 0.97, 1.0), Color(0.08, 0.58, 1.0), Color(0.02, 0.18, 0.72), 0.96, 0.45, 3.0, -0.04],
			[0.132, 0.014, 1.48, Color(0.94, 0.99, 1.0), Color(0.18, 0.76, 1.0), Color(0.04, 0.30, 0.88), 1.25, 1.55, 2.3, -0.02],
			[0.080, 0.005, 1.12, Color(1.0, 1.0, 1.0), Color(0.45, 0.92, 1.0), Color(0.08, 0.46, 0.96), 1.65, 2.45, 1.6, 0.00],
		]:
			var cm := CylinderMesh.new()
			cm.top_radius = spec[0]
			cm.bottom_radius = spec[1]
			cm.height = spec[2]
			cm.radial_segments = 24
			cm.cap_top = false
			cm.cap_bottom = false
			var sm := ShaderMaterial.new()
			sm.shader = plume_shader
			sm.set_shader_parameter("throat_color", spec[3])
			sm.set_shader_parameter("plasma_color", spec[4])
			sm.set_shader_parameter("tail_color", spec[5])
			sm.set_shader_parameter("intensity", spec[6])
			sm.set_shader_parameter("mach_strength", spec[7])
			sm.set_shader_parameter("edge_power", spec[8])
			var mi := MeshInstance3D.new()
			mi.mesh = cm
			mi.material_override = sm
			mi.rotation.x = deg_to_rad(-90.0)
			mi.position.z = cm.height * 0.5 + float(spec[9])
			jet.add_child(mi)
		_drone_node.add_child(jet)
	add_child(_drone_node)


func set_space_active(active: bool) -> void:
	is_space_active = active
	visible = active and hp > 0
	set_physics_process(active)
	if body_col != null:
		body_col.set_deferred("disabled", not active or hp <= 0)
	if not active:
		velocity = Vector3.ZERO
		is_dashing = false
		if visual_pivot != null:
			visual_pivot.rotation = Vector3.ZERO
	if _trail_l != null:
		_trail_l.clear()
		_trail_l.emitting = active
	if _trail_r != null:
		_trail_r.clear()
		_trail_r.emitting = active


func set_ship_tier(index: int, play_fx: bool = true) -> void:
	var clamped := clampi(index, 0, SHIP_TIERS.size() - 1)
	if current_tier != clamped and current_tier < _tier_materials.size():
		for sm in _tier_materials[current_tier]:
			sm.set_shader_parameter("hit_flash", 0.0)
	current_tier = clamped
	for i in range(_tier_models.size()):
		_tier_models[i].visible = (i == current_tier)

	var tier := SHIP_TIERS[current_tier]
	var tx: float = float(tier["thruster_x"])
	var tz: float = float(tier["thruster_z"])
	if _plume_l != null:
		_plume_l.position = Vector3(-tx, 0.05, tz - 0.05)
	if _plume_r != null:
		_plume_r.position = Vector3(tx, 0.05, tz - 0.05)
	if engine_light != null:
		engine_light.position = Vector3(0.0, 0.04, tz + 0.72)
		engine_light.omni_range = 3.2
		engine_light.light_energy = 0.36
	var trx: float = float(tier.get("trail_x", 2.10))
	var trz: float = float(tier.get("trail_z", 1.05))
	if _trail_l != null:
		_trail_l.position = Vector3(-trx, 0.04, trz)
		_trail_l.clear()
	if _trail_r != null:
		_trail_r.position = Vector3(trx, 0.04, trz)
		_trail_r.clear()

	if _drone_node != null:
		_drone_node.visible = float(tier["drone_interval"]) > 0.0
	_emp_timer = float(tier["emp_interval"]) * 0.5

	if play_fx:
		if upgrade_sfx != null:
			upgrade_sfx.play()
		var fx := Explosion3D.new()
		fx.setup(Color(0.12, 0.94, 1.0), 4.2, 0.55, true)
		fx.position = global_position
		if get_tree() != null and get_tree().current_scene != null:
			get_tree().current_scene.add_child.call_deferred(fx)

	tier_changed.emit(current_tier, String(tier["name"]))


func apply_upgrade(upgrade_id: String) -> void:
	match upgrade_id:
		"piercing":
			pierce_count += 1
		"ricochet":
			ricochet_count += 1
		"dash_nova":
			has_dash_nova = true
		"rocket_core":
			rocket_chance = minf(0.80, rocket_chance + 0.20)
		"overclock":
			overclock_stacks = mini(3, overclock_stacks + 1)
		"nano_repair":
			has_nano_repair = true
			hp += 2
			max_hp = maxi(max_hp, hp)
			health_changed.emit(hp, max_hp)
	if upgrade_sfx != null:
		upgrade_sfx.play()


func get_upgrade_stack(upgrade_id: String) -> int:
	match upgrade_id:
		"piercing": return pierce_count
		"ricochet": return ricochet_count
		"dash_nova": return 1 if has_dash_nova else 0
		"rocket_core": return int(round(rocket_chance / 0.20))
		"overclock": return overclock_stacks
		"nano_repair": return 1 if has_nano_repair else 0
		_: return 0


func apply_pickup(pickup_type: int) -> void:
	match pickup_type:
		Pickup3D.Type.HEALTH:
			hp += 2 # Generous +2 Hull repair (uncapped) + +1 Deflector Shield!
			max_hp = maxi(max_hp, hp)
			shield = mini(max_shield, shield + 1)
			health_changed.emit(hp, max_hp)
			shield_changed.emit(shield, max_shield)
		Pickup3D.Type.RAPID_FIRE:
			rapid_fire_left = 3.5
			buff_changed.emit(rapid_fire_left, rocket_buff_left)
		Pickup3D.Type.ROCKETS:
			rocket_buff_left = 3.5
			buff_changed.emit(rapid_fire_left, rocket_buff_left)
	if _pickup_sfx != null:
		_pickup_sfx.pitch_scale = randf_range(0.96, 1.08)
		_pickup_sfx.play()


func restore_sector_vitals() -> void:
	## Post-boss / post-boarding hull patch (+3 up to max_hp) & full deflector shield recharge!
	hp = maxi(hp, mini(max_hp, hp + 3))
	shield = max_shield
	_shield_regen_wait = 0.0
	health_changed.emit(hp, max_hp)
	shield_changed.emit(shield, max_shield)


func on_enemy_killed() -> void:
	if not has_nano_repair or hp <= 0:
		return
	nano_kill_counter += 1
	if nano_kill_counter >= 20:
		nano_kill_counter = 0
		hp += 1
		max_hp = maxi(max_hp, hp)
		health_changed.emit(hp, max_hp)


func get_dash_cooldown_ratio() -> float:
	var max_cd: float = float(SHIP_TIERS[current_tier]["dash_cd"])
	if max_cd <= 0.001:
		return 1.0
	return clampf(1.0 - (_dash_cd_left / max_cd), 0.0, 1.0)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or (event is InputEventMouseButton and event.pressed):
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			using_gamepad_aim = false
	elif event is InputEventJoypadButton and event.pressed:
		using_gamepad_aim = true
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.22:
		using_gamepad_aim = true


func _physics_process(delta: float) -> void:
	if hp <= 0 or not is_space_active:
		return

	var tier := SHIP_TIERS[current_tier]
	_shoot_cd_left = maxf(0.0, _shoot_cd_left - delta)
	_dash_cd_left = maxf(0.0, _dash_cd_left - delta)
	_invuln_left = maxf(0.0, _invuln_left - delta)

	# Regenerating Deflector Shield (absorbs stray 3D hits & recharges cleanly out of danger!)
	if shield < max_shield:
		_shield_regen_wait -= delta
		if _shield_regen_wait <= 0.0:
			shield = mini(max_shield, shield + 1)
			_shield_regen_wait = SHIELD_REGEN_STEP
			shield_changed.emit(shield, max_shield)

	var had_buff := (rapid_fire_left > 0.0 or rocket_buff_left > 0.0)
	rapid_fire_left = maxf(0.0, rapid_fire_left - delta)
	rocket_buff_left = maxf(0.0, rocket_buff_left - delta)
	if had_buff:
		buff_changed.emit(rapid_fire_left, rocket_buff_left)

	# 1. Full 3D Steering (Mouse on Desktop, Gamepad Right Stick w/ clean mode switching, OR Dual-Stick on Mobile!)
	var vp_size := get_viewport().get_visible_rect().size
	var smooth_steer := 1.0 - exp(-10.0 * delta)
	if not is_showcase_mode:
		var pads := Input.get_connected_joypads()
		var joy_vec := Vector2.ZERO
		if not pads.is_empty():
			var pad_id := pads[0]
			joy_vec = Vector2(Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_Y))
		if TouchControls.is_touch_active():
			steer_norm = steer_norm.lerp(TouchControls.aim_vector, smooth_steer)
			_yaw -= steer_norm.x * 2.0 * delta
			_pitch = clampf(_pitch - steer_norm.y * 1.5 * delta, deg_to_rad(-68.0), deg_to_rad(68.0))
		elif using_gamepad_aim or joy_vec.length() > 0.18:
			using_gamepad_aim = true
			if joy_vec.length() > 0.18:
				var adj_j := joy_vec.normalized() * clampf((joy_vec.length() - 0.18) / 0.82, 0.0, 1.0)
				steer_norm = steer_norm.lerp(adj_j, smooth_steer)
			else:
				steer_norm = steer_norm.lerp(Vector2.ZERO, 1.0 - exp(-14.0 * delta))
			_yaw -= steer_norm.x * 2.15 * delta
			_pitch = clampf(_pitch - steer_norm.y * 1.65 * delta, deg_to_rad(-68.0), deg_to_rad(68.0))
		elif vp_size.x > 10.0 and vp_size.y > 10.0:
			var mp := get_viewport().get_mouse_position()
			var raw := Vector2((mp.x / vp_size.x) * 2.0 - 1.0, (mp.y / vp_size.y) * 2.0 - 1.0)
			var mag := raw.length()
			if mag > 0.05:
				var adj := raw.normalized() * clampf((mag - 0.05) / 0.85, 0.0, 1.0)
				steer_norm = steer_norm.lerp(adj, smooth_steer)
			else:
				steer_norm = steer_norm.lerp(Vector2.ZERO, 1.0 - exp(-12.0 * delta))
			_yaw -= steer_norm.x * 1.95 * delta
			_pitch = clampf(_pitch - steer_norm.y * 1.48 * delta, deg_to_rad(-68.0), deg_to_rad(68.0))
	else:
		steer_norm = steer_norm.lerp(Vector2.ZERO, 1.0 - exp(-8.0 * delta))

	basis = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch)

	# 2. Full 6-DoF Thrusters
	var fwd_in := Input.get_axis("move_down", "move_up")
	var strafe_in := Input.get_axis("move_left", "move_right")
	var vert_in := Input.get_axis("descend", "ascend")
	if TouchControls.is_touch_active():
		fwd_in = clampf(fwd_in - TouchControls.move_vector.y, -1.0, 1.0)
		strafe_in = clampf(strafe_in + TouchControls.move_vector.x, -1.0, 1.0)
		vert_in = clampf(vert_in + TouchControls.vertical_axis, -1.0, 1.0)

	var want_dash := Input.is_action_just_pressed("dash") or TouchControls.consume_space_dash()
	if want_dash and not is_dashing and _dash_cd_left <= 0.0:
		_start_dash()

	var max_spd: float = float(tier["speed"])
	var forward_vec := -global_basis.z
	var right_vec := global_basis.x
	var up_vec := global_basis.y

	var desired_vel := Vector3.ZERO
	if is_dashing:
		_dash_timer -= delta
		desired_vel = forward_vec * boost_speed + right_vec * (strafe_in * 14.0) + up_vec * (vert_in * 14.0)
		current_throttle = 1.65
		if _dash_timer <= 0.0:
			_end_dash()
	else:
		var cruise_bias := 0.24 if (not is_showcase_mode and absf(fwd_in) < 0.05) else fwd_in
		desired_vel = forward_vec * (cruise_bias * max_spd) \
			+ right_vec * (strafe_in * max_spd * 0.72) \
			+ up_vec * (vert_in * max_spd * 0.72)
		current_throttle = clampf(absf(cruise_bias) + absf(strafe_in) * 0.35 + absf(vert_in) * 0.35, 0.25, 1.15)

	velocity = velocity.lerp(desired_vel, 1.0 - exp(-6.5 * delta))
	move_and_slide()

	global_position.x = clampf(global_position.x, -SECTOR_RADIUS_XZ, SECTOR_RADIUS_XZ)
	global_position.z = clampf(global_position.z, -SECTOR_RADIUS_XZ, SECTOR_RADIUS_XZ)
	global_position.y = clampf(global_position.y, -SECTOR_LIMIT_Y, SECTOR_LIMIT_Y)

	# 3. Expressive Banking, Recoil & Animated Plumes + 4.8 Trail3D boost flare!
	var target_roll := clampf(-steer_norm.x * 0.72 - strafe_in * 0.45, -0.95, 0.95)
	var target_pitch_lag := clampf(-steer_norm.y * 0.22 + vert_in * 0.14, -0.32, 0.32)
	if is_dashing:
		var dt := 1.0 - clampf(_dash_timer / boost_duration, 0.0, 1.0)
		visual_pivot.rotation.z = dt * TAU
	else:
		_visual_roll = lerpf(_visual_roll, target_roll, 1.0 - exp(-7.5 * delta))
		visual_pivot.rotation.z = _visual_roll
	_visual_pitch_lag = lerpf(_visual_pitch_lag, target_pitch_lag, 1.0 - exp(-8.0 * delta))
	visual_pivot.rotation.x = _visual_pitch_lag

	_recoil_kick = lerpf(_recoil_kick, 0.0, 1.0 - exp(-16.0 * delta))
	model_holder.position.z = _recoil_kick
	if _trail_l != null and _trail_r != null:
		var high_spd := is_space_active and (is_dashing or velocity.length() > 16.0)
		var tw := 0.14 if is_dashing else 0.055
		_trail_l.emitting = high_spd
		_trail_r.emitting = high_spd
		_trail_l.width = tw
		_trail_r.width = tw

	var flicker := 0.94 + sin(Time.get_ticks_msec() * 0.045) * 0.08
	var plume_len := (0.86 + current_throttle * 0.60) * flicker
	var plume_rad := (0.92 + current_throttle * 0.16)
	if _plume_l != null:
		_plume_l.scale = Vector3(plume_rad, plume_rad, plume_len)
	if _plume_r != null:
		_plume_r.scale = Vector3(plume_rad, plume_rad, plume_len)
	if engine_light != null:
		engine_light.position = Vector3(0.0, 0.04, float(tier["thruster_z"]) + 0.72)
		engine_light.omni_range = 3.2
		engine_light.light_energy = (0.34 + current_throttle * 0.38) * flicker

	aim_world_point = _compute_3d_aim_point()

	# 4. Primary 3D Fire (+ Rapid Fire / Overclock / Rocket Core! Never double-fires from touch mouse emulation!)
	var desktop_fire := (not TouchControls.is_touch_active()) and Input.is_action_pressed("shoot")
	var want_fire := desktop_fire or TouchControls.is_firing_touch
	if want_fire and not is_showcase_mode and _shoot_cd_left <= 0.0:
		_fire_weapons()

	# 5. Autonomous Wingman Drone & EMP Pulse
	_update_wingman_drone(delta)
	_update_emp_pulse(delta)
	_update_hit_flash(delta)


func _compute_3d_aim_point() -> Vector3:
	locked_target = null
	var cam := get_viewport().get_camera_3d()
	if cam != null and not is_showcase_mode:
		var use_center := TouchControls.is_touch_active() or using_gamepad_aim
		var screen_pt := get_viewport().get_visible_rect().size * 0.5 if use_center else get_viewport().get_mouse_position()
		var ray_o := cam.project_ray_origin(screen_pt)
		var ray_d := cam.project_ray_normal(screen_pt)
		var best_pt := ray_o + ray_d * 135.0
		var best_angle := deg_to_rad(11.5)
		var bolt_spd := 156.0 * (1.0 + 0.10 * float(overclock_stacks))
		for node in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(node) or node.is_queued_for_deletion() or not (node is Node3D):
				continue
			var n3 := node as Node3D
			var to_e := (n3.global_position - ray_o)
			var dist := to_e.length()
			if dist < 5.0 or dist > 185.0:
				continue
			# Never lock onto targets behind our own ship nose (between camera and fighter)!
			if (n3.global_position - global_position).dot(-global_basis.z) < 4.5:
				continue
			var ang := ray_d.angle_to(to_e / dist)
			if ang < best_angle:
				best_angle = ang
				locked_target = n3
				# True 1st-order velocity lead prediction so 3D dogfighting feels crisp & fair!
				var lead_vel := Vector3.ZERO
				if n3 is CharacterBody3D:
					lead_vel = (n3 as CharacterBody3D).velocity
				var tof := clampf(global_position.distance_to(n3.global_position) / maxf(bolt_spd, 40.0), 0.0, 0.75)
				best_pt = n3.global_position + lead_vel * (tof * 0.85)
		return best_pt
	return global_position + (-global_basis.z) * 135.0


func _start_dash() -> void:
	is_dashing = true
	_dash_timer = boost_duration
	_invuln_left = maxf(_invuln_left, boost_duration + 0.16)
	body_col.set_deferred("disabled", true)
	if dash_sfx != null:
		dash_sfx.play()
	var fx := Explosion3D.new()
	fx.setup(Color(0.15, 0.92, 1.0), 2.8, 0.34, true)
	fx.position = global_position
	if get_tree() != null and get_tree().current_scene != null:
		get_tree().current_scene.add_child.call_deferred(fx)

	# DASH NOVA UPGRADE (exact 2D parity: 2 AoE damage around ship!)
	if has_dash_nova and get_tree() != null:
		var nova_fx := Explosion3D.new()
		nova_fx.setup(Color(0.32, 0.96, 1.0), 11.5, 0.52, true)
		nova_fx.position = global_position
		if get_tree().current_scene != null:
			get_tree().current_scene.add_child.call_deferred(nova_fx)
		for node in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(node) or node.is_queued_for_deletion() or not (node is Node3D):
				continue
			var n3 := node as Node3D
			if n3.global_position.distance_to(global_position) <= 22.0 and n3.has_method("take_damage"):
				n3.take_damage(2)


func _end_dash() -> void:
	is_dashing = false
	body_col.set_deferred("disabled", false)
	visual_pivot.rotation.z = _visual_roll
	_dash_cd_left = float(SHIP_TIERS[current_tier]["dash_cd"])


func _fire_weapons() -> void:
	if get_tree() == null or get_tree().current_scene == null:
		return
	var tier := SHIP_TIERS[current_tier]
	var muzzles: Array = tier["muzzles"]
	var angles: Array = tier["angles"]
	var dmg: int = int(tier["damage"])
	var tint: Color = tier["bullet_color"]
	var b_scale: float = float(tier["bullet_scale"])

	var oc_spd_mult := 1.0 + 0.10 * float(overclock_stacks)
	var oc_cd_mult := 1.0 / (1.0 + 0.12 * float(overclock_stacks))
	var rapid_cd_mult := 0.68 if rapid_fire_left > 0.0 else 1.0
	var rapid_spd_mult := 1.35 if rapid_fire_left > 0.0 else 1.0
	var bolt_spd := 156.0 * oc_spd_mult * rapid_spd_mult

	# Rockets buff = 100% rockets; else Rocket Core probability
	var fire_rocket := (rocket_buff_left > 0.0) or (rocket_chance > 0.0 and randf() < rocket_chance)
	if fire_rocket:
		var m_pos := visual_pivot.global_position + visual_pivot.global_basis * Vector3(0.0, -0.10, -2.0)
		var raw_r := aim_world_point - m_pos
		var rdir := raw_r.normalized() if raw_r.length_squared() > 0.0001 else -global_basis.z
		var r := Rocket3D.new()
		r.configure(m_pos, rdir, 88.0 * oc_spd_mult)
		get_tree().current_scene.add_child(r)
		if _rocket_sfx != null:
			_rocket_sfx.pitch_scale = randf_range(0.92, 1.12)
			_rocket_sfx.play()

	if rocket_buff_left <= 0.0:
		if angles.size() > 1:
			var m_pos := visual_pivot.global_position + visual_pivot.global_basis * Vector3(0.0, 0.06, -2.35)
			var raw_b := aim_world_point - m_pos
			var base_dir := raw_b.normalized() if raw_b.length_squared() > 0.0001 else -global_basis.z
			for deg in angles:
				var d := base_dir.rotated(visual_pivot.global_basis.y, deg_to_rad(float(deg)))
				_spawn_bullet(m_pos, d, bolt_spd, dmg, tint, b_scale)
		else:
			for local_m in muzzles:
				var m_pos := visual_pivot.global_position + visual_pivot.global_basis * (local_m as Vector3)
				var raw_d := aim_world_point - m_pos
				var dir := raw_d.normalized() if raw_d.length_squared() > 0.0001 else -global_basis.z
				_spawn_bullet(m_pos, dir, bolt_spd, dmg, tint, b_scale)

	_shoot_cd_left = float(tier["shoot_cd"]) * oc_cd_mult * rapid_cd_mult
	_recoil_kick = 0.16
	if rocket_buff_left <= 0.0 and shoot_sfx != null:
		shoot_sfx.pitch_scale = randf_range(0.88, 1.20)
		shoot_sfx.play()


func _spawn_bullet(pos: Vector3, dir: Vector3, spd: float, dmg: int, tint: Color, b_scale: float) -> void:
	var b := Bullet3D.new()
	b.configure(pos, dir, spd, dmg, tint, b_scale, false, pierce_count, ricochet_count)
	get_tree().current_scene.add_child(b)


func _update_wingman_drone(delta: float) -> void:
	if _drone_node == null or not _drone_node.visible:
		return
	var interval: float = float(SHIP_TIERS[current_tier]["drone_interval"])
	if interval <= 0.0:
		return
	_drone_angle += delta * 2.2
	var orbit_local := Vector3(cos(_drone_angle) * 3.4, sin(_drone_angle * 1.5) * 1.1 + 0.6, sin(_drone_angle) * 2.8)
	_drone_node.global_position = global_position + global_basis * orbit_local

	var target := _find_nearest_enemy()
	if target != null:
		var d_to := target.global_position - _drone_node.global_position
		if d_to.length_squared() > 0.2:
			var up_v := Vector3.UP if absf(d_to.normalized().dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
			_drone_node.look_at(target.global_position, up_v)
		_drone_fire_timer -= delta
		if _drone_fire_timer <= 0.0 and d_to.length() < 120.0 and d_to.length_squared() > 0.0001:
			var drone_dmg: int = int(SHIP_TIERS[current_tier]["damage"])
			var oc_spd_mult := 1.0 + 0.10 * float(overclock_stacks)
			var b := Bullet3D.new()
			b.configure(_drone_node.global_position, d_to.normalized(), 115.0 * oc_spd_mult, drone_dmg, Color(0.15, 0.96, 1.0), 0.9, false, pierce_count, ricochet_count)
			get_tree().current_scene.add_child(b)
			_drone_fire_timer = interval


func _update_emp_pulse(delta: float) -> void:
	var tier := SHIP_TIERS[current_tier]
	var interval: float = float(tier["emp_interval"])
	if interval <= 0.0:
		return
	_emp_timer -= delta
	if _emp_timer <= 0.0:
		_emp_timer = interval
		var rad: float = float(tier["emp_radius"])
		var dmg: int = int(tier["emp_damage"])
		var fx := Explosion3D.new()
		fx.setup(Color(0.22, 0.85, 1.0), rad * 0.45, 0.50, true)
		fx.position = global_position
		if get_tree() != null and get_tree().current_scene != null:
			get_tree().current_scene.add_child.call_deferred(fx)
		for node in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(node) or node.is_queued_for_deletion() or not (node is Node3D):
				continue
			var n3 := node as Node3D
			if n3.global_position.distance_to(global_position) <= rad and n3.has_method("take_damage"):
				n3.take_damage(dmg)


func _find_nearest_enemy() -> Node3D:
	var best: Node3D = null
	var best_d2 := INF
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or node.is_queued_for_deletion() or not (node is Node3D):
			continue
		var n3 := node as Node3D
		var d2 := global_position.distance_squared_to(n3.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = n3
	return best


func take_hit() -> void:
	if hp <= 0 or is_dashing or _invuln_left > 0.0 or not is_space_active:
		return
	_invuln_left = 1.35
	_shield_regen_wait = SHIELD_REGEN_DELAY
	_hit_flash_left = 0.24
	if hit_sfx != null:
		hit_sfx.pitch_scale = 1.28 if shield > 0 else 0.94
		hit_sfx.play()

	# Deflector Shield absorbs hits first before permanent Hull takes damage!
	if shield > 0:
		shield = maxi(0, shield - 1)
		shield_changed.emit(shield, max_shield)
		UITheme3D.trigger_rumble(0.28, 0.42, 0.12)
		var sfx := Explosion3D.new()
		sfx.setup(Color(0.22, 0.86, 1.0), 3.4, 0.34, true)
		sfx.position = global_position
		if get_tree() != null and get_tree().current_scene != null:
			get_tree().current_scene.add_child.call_deferred(sfx)
		return

	hp = maxi(0, hp - 1)
	UITheme3D.trigger_rumble(0.45, 0.75, 0.18)
	health_changed.emit(hp, max_hp)
	damaged.emit()
	if hp <= 0:
		var fx := Explosion3D.new()
		fx.setup(Color(0.15, 0.95, 1.0), 5.0, 0.75)
		fx.position = global_position
		if get_tree() != null and get_tree().current_scene != null:
			get_tree().current_scene.add_child.call_deferred(fx)
		visible = false
		body_col.set_deferred("disabled", true)
		died.emit()


func reset_for_restart() -> void:
	max_hp = BASE_MAX_HP
	hp = max_hp
	max_shield = MAX_SHIELD
	shield = max_shield
	_shield_regen_wait = 0.0
	locked_target = null
	pierce_count = 0
	ricochet_count = 0
	has_dash_nova = false
	rocket_chance = 0.0
	overclock_stacks = 0
	has_nano_repair = false
	nano_kill_counter = 0
	rapid_fire_left = 0.0
	rocket_buff_left = 0.0
	is_dashing = false
	is_space_active = true
	_yaw = 0.0
	_pitch = 0.0
	_invuln_left = 0.0
	_hit_flash_left = 0.0
	_dash_cd_left = 0.0
	_shoot_cd_left = 0.0
	_visual_roll = 0.0
	_visual_pitch_lag = 0.0
	_recoil_kick = 0.0
	steer_norm = Vector2.ZERO
	if visual_pivot != null:
		visual_pivot.rotation = Vector3.ZERO
	if model_holder != null:
		model_holder.position = Vector3.ZERO
	for mat_list in _tier_materials:
		for sm in mat_list:
			sm.set_shader_parameter("hit_flash", 0.0)
	velocity = Vector3.ZERO
	global_position = Vector3(0.0, 0.0, 32.0)
	basis = Basis.IDENTITY
	reset_physics_interpolation()
	if _trail_l != null: _trail_l.clear()
	if _trail_r != null: _trail_r.clear()
	set_ship_tier(0, false)
	visible = true
	set_physics_process(true)
	body_col.set_deferred("disabled", false)
	health_changed.emit(hp, max_hp)
	shield_changed.emit(shield, max_shield)
	buff_changed.emit(0.0, 0.0)


func _update_hit_flash(delta: float) -> void:
	var flash_val := 0.0
	if _hit_flash_left > 0.0:
		_hit_flash_left = maxf(0.0, _hit_flash_left - delta)
		flash_val = clampf(_hit_flash_left / 0.24, 0.0, 1.0) * 0.75
	elif _invuln_left > 0.0:
		flash_val = 0.12 if (int(Time.get_ticks_msec() / 85) % 2 == 0) else 0.0

	if current_tier < _tier_materials.size():
		for sm in _tier_materials[current_tier]:
			if sm is ShaderMaterial:
				(sm as ShaderMaterial).set_shader_parameter("hit_flash", flash_val)
