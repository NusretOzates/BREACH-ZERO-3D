class_name Boss3D
extends CharacterBody3D
## Unified 5-Boss 3D Dreadnought Controller with full 2D attack & Phase-2 parity:
## 0: THE SENTINEL        (HP 70,  Score 25) - Aimed volleys + P2 Sweeping 3D Thermal Laser!
## 1: CRIMSON CHARGER     (HP 140, Score 40) - Aim-line Telegraph + High-Speed 3D Ram Dash + P2 Double Dash & Wake Bolts!
## 2: HIVE CARRIER        (HP 220, Score 55) - Bio-plasma rings + Minion Squadrons + P2 Double Counter-Rings!
## 3: PRISM CORE          (HP 300, Score 70) - Rotating 6-arm Spiral + P2 Reversing Spiral & Phase-Blink Teleport!
## 4: APEX OVERLORD       (HP 440, Score 85) - Siege Cannons + Volcanic Bursts + P2 3-Mode Cycle (Twin Lasers / Charge / Nova)!

signal health_changed(current_hp: int, max_hp_val: int)
signal phase_changed(new_phase: int)
signal defeated(boss_idx: int, score_val: int, world_pos: Vector3)
signal minion_spawned(world_pos: Vector3)

const BOSS_CONFIGS: Array[Dictionary] = [
	{
		"name": "THE SENTINEL",
		"sub_key": "boss_sub_0",
		"deck_sub_key": "deck_01_sub",
		"model": "res://assets/models/enemies/boss1_sentinel.glb",
		"intro": "res://assets/videos/sentinel_intro.ogv",
		"base_hp": 55,
		"score": 25,
		"scale": 2.65,
		"pitch_deg": -26.0,
		"radius": 10.2,
		"accent": Color(1.0, 0.34, 0.14),
		"bolt_color": Color(1.0, 0.56, 0.14),
	},
	{
		"name": "CRIMSON CHARGER",
		"sub_key": "boss_sub_1",
		"deck_sub_key": "deck_02_sub",
		"model": "res://assets/models/enemies/boss2_crimson_charger.glb",
		"intro": "res://assets/videos/crimson_charger_intro.ogv",
		"base_hp": 100,
		"score": 40,
		"scale": 2.75,
		"pitch_deg": -24.0,
		"radius": 10.6,
		"accent": Color(1.0, 0.18, 0.08),
		"bolt_color": Color(1.0, 0.26, 0.08),
	},
	{
		"name": "HIVE CARRIER",
		"sub_key": "boss_sub_2",
		"deck_sub_key": "deck_03_sub",
		"model": "res://assets/models/enemies/boss3_hive_carrier.glb",
		"intro": "res://assets/videos/hive_carrier_intro.ogv",
		"base_hp": 145,
		"score": 55,
		"scale": 2.85,
		"pitch_deg": -26.0,
		"radius": 11.2,
		"accent": Color(0.88, 0.24, 1.0),
		"bolt_color": Color(0.92, 0.34, 1.0),
	},
	{
		"name": "PRISM CORE",
		"sub_key": "boss_sub_3",
		"deck_sub_key": "deck_04_sub",
		"model": "res://assets/models/enemies/boss4_prism_core.glb",
		"intro": "res://assets/videos/prism_core_intro.ogv",
		"base_hp": 195,
		"score": 70,
		"scale": 2.95,
		"pitch_deg": -36.0,
		"radius": 11.4,
		"accent": Color(0.24, 0.92, 1.0),
		"bolt_color": Color(0.35, 0.96, 1.0),
	},
	{
		"name": "APEX OVERLORD",
		"sub_key": "boss_sub_4",
		"deck_sub_key": "deck_05_sub",
		"model": "res://assets/models/enemies/boss5_apex_overlord.glb",
		"intro": "res://assets/videos/apex_overlord_intro.ogv",
		"base_hp": 270,
		"score": 85,
		"scale": 3.15,
		"pitch_deg": -25.0,
		"radius": 12.6,
		"accent": Color(1.0, 0.36, 0.05),
		"bolt_color": Color(1.0, 0.38, 0.06),
	},
]

var boss_index: int = 0
var loop_count: int = 0
var boss_name: String = "THE SENTINEL"
var boss_subtitle: String = ""
var max_hp: int = 70
var hp: int = 70
var score_value: int = 25
var phase: int = 1
var is_derelict: bool = false

var _anchor_pos: Vector3 = Vector3(0.0, 6.0, -58.0)
var _target: Node3D = null
var _visual: Node3D = null
var _body_col: CollisionShape3D = null
var _core_light: OmniLight3D = null
var _mats: Array[ShaderMaterial] = []
var _plumes: Array[Node3D] = []
var _hit_flash: float = 0.0
var _time: float = 0.0
var _accent: Color = Color(1.0, 0.34, 0.14)
var _bolt_color: Color = Color(1.0, 0.56, 0.14)

# Attack & phase state variables
var _primary_timer: float = 1.4
var _special_timer: float = 3.2
var _spiral_angle: float = 0.0
var _spiral_dir: float = 1.0
var _blink_timer: float = 4.6
var _blink_telegraph_left: float = 0.0
var _blink_dest: Vector3 = Vector3.ZERO
var _derelict_spark_timer: float = 0.0

# Charge state (Boss 1 Crimson Charger & Boss 4 Overlord Mode 1)
var _charge_state: int = 0 # 0=IDLE, 1=AIM, 2=DASH, 3=STUN
var _charge_timer: float = 2.6
var _charge_dir: Vector3 = Vector3.FORWARD
var _charge_chain_left: int = 0
var _wake_timer: float = 0.0
var _aim_beam: MeshInstance3D = null

# Sweeping Laser Beam state (Boss 0 Sentinel P2 & Boss 4 Overlord P2 Mode 0)
var _laser_state: int = 0 # 0=OFF, 1=CHARGE, 2=SWEEP
var _laser_timer: float = 3.6
var _laser_progress: float = 0.0
var _laser_base_dir: Vector3 = Vector3.FORWARD
var _laser_pivot_1: Node3D = null
var _laser_mesh_1: MeshInstance3D = null
var _laser_pivot_2: Node3D = null
var _laser_mesh_2: MeshInstance3D = null
var _laser_mat_charge: ShaderMaterial = null
var _laser_mat_fire: ShaderMaterial = null

# Overlord P2 3-mode cycle
var _overlord_mode: int = 0
var _overlord_mode_timer: float = 5.5


static func get_config(idx: int) -> Dictionary:
	return BOSS_CONFIGS[clampi(idx, 0, BOSS_CONFIGS.size() - 1)]


func setup(p_boss_index: int, p_loop_count: int, target_player: Node3D, anchor: Vector3 = Vector3(0.0, 6.0, -58.0)) -> void:
	boss_index = clampi(p_boss_index, 0, BOSS_CONFIGS.size() - 1)
	loop_count = maxi(0, p_loop_count)
	_target = target_player
	_anchor_pos = anchor
	var cfg := BOSS_CONFIGS[boss_index]
	boss_name = String(cfg["name"])
	boss_subtitle = String(cfg["sub_key"])
	var hp_mult := 1.0 + float(loop_count) * 0.5
	max_hp = int(round(float(cfg["base_hp"]) * hp_mult))
	hp = max_hp
	score_value = int(cfg["score"])
	_accent = cfg["accent"]
	_bolt_color = cfg["bolt_color"]


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("bosses")
	collision_layer = 2
	collision_mask = 1

	var cfg := BOSS_CONFIGS[boss_index]
	_body_col = CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = float(cfg["radius"])
	_body_col.shape = sph
	add_child(_body_col)

	var packed := ResourceLoader.load(String(cfg["model"])) as PackedScene
	if packed != null:
		_visual = packed.instantiate() as Node3D
	if _visual == null:
		_visual = Node3D.new()
	_visual.scale = Vector3.ONE * float(cfg["scale"])
	# Tilt dorsal armor deck cleanly toward the player camera so all turrets, reactors, & spikes shine!
	_visual.rotation.x = deg_to_rad(float(cfg["pitch_deg"]))
	add_child(_visual)
	_mats = MaterialStylizer.stylize_model(_visual, true)
	MaterialStylizer.play_idle_animation(_visual)
	_build_boss_thruster_plumes()

	# Immediately face player on spawn (NEVER start turned backward showing rear thrusters!)
	if is_instance_valid(_target):
		var init_dir := (_target.global_position - global_position)
		if init_dir.length_squared() > 0.5:
			var up_i := Vector3.UP if absf(init_dir.normalized().dot(Vector3.UP)) < 0.94 else Vector3.RIGHT
			basis = Basis.looking_at(init_dir.normalized(), up_i)
	reset_physics_interpolation()

	_core_light = OmniLight3D.new()
	_core_light.position = Vector3(0.0, 4.2, 0.0)
	_core_light.light_color = _accent
	_core_light.light_energy = 14.0
	_core_light.omni_range = 44.0
	add_child(_core_light)

	_build_telegraph_and_laser_nodes()
	health_changed.emit(hp, max_hp)


func _build_boss_thruster_plumes() -> void:
	# Capital-Class 3-Layer Volumetric Supersonic Mach-Diamond Engine Plumes attached in _visual local space!
	var plume_shader := load("res://shaders/starfighter_plume.gdshader") as Shader
	if plume_shader == null or _visual == null:
		return
	var mounts: Array = []
	var c_throat := Color(1.0, 0.96, 0.80)
	var c_plasma := Color(1.0, 0.44, 0.08)
	var c_tail := Color(0.82, 0.10, 0.02)
	if boss_index == 0:
		# Iron Sentinel: Triple EQUALIZED Colossal Stern Thruster Bells (center slightly aft per boss1_sentinel.png!)
		mounts = [
			[Vector3(-1.82, 0.08, 4.02), 0.56, 4.35],
			[Vector3( 0.00, 0.08, 4.20), 0.55, 4.55],
			[Vector3( 1.82, 0.08, 4.02), 0.56, 4.35],
		]
	elif boss_index == 1:
		# Crimson Charger R2: Twin Colossal Overdrive Ramming Engines (X=+-1.76, Y=+0.26, Z=+4.32)
		c_throat = Color(1.0, 0.97, 0.86)
		c_plasma = Color(1.0, 0.30, 0.04)
		c_tail = Color(0.76, 0.04, 0.01)
		mounts = [
			[Vector3(-1.76, 0.26, 4.32), 0.64, 5.20],
			[Vector3( 1.76, 0.26, 4.32), 0.64, 5.20],
		]
	elif boss_index == 2:
		# Hive Carrier R2: TWIN FULL-DIAMETER Volumetric Bio-Ion Mach-Diamond Torches (fills entire 0.74m 12-petal bell, 6.4m long!)
		c_throat = Color(0.96, 0.82, 1.00)
		c_plasma = Color(0.82, 0.18, 1.00)
		c_tail = Color(0.36, 0.03, 0.72)
		mounts = [
			[Vector3(-1.76, 0.18, 4.30), 0.74, 6.40],
			[Vector3( 1.76, 0.18, 4.30), 0.74, 6.40],
		]
	elif boss_index == 3:
		# Prism Core R2: TWIN FULL-DIAMETER Incandescent Crystalline-Ion Thrusters w/ razor-stacked supersonic Mach shock diamonds!
		c_throat = Color(0.95, 1.00, 1.00)
		c_plasma = Color(0.08, 0.78, 1.00)
		c_tail = Color(0.30, 0.10, 0.86)
		mounts = [
			[Vector3(-1.42, 0.00, 4.34), 0.62, 6.20],
			[Vector3( 1.42, 0.00, 4.34), 0.62, 6.20],
		]
	elif boss_index == 4:
		# Apex Overlord R2: TRIPLE COLOSSAL Volcanic Dreadnought Engines matching boss5_apex_overlord.png (Giant Center + Twin Massive Flanks!)
		c_throat = Color(1.00, 0.92, 0.72)
		c_plasma = Color(1.00, 0.30, 0.03)
		c_tail = Color(0.68, 0.04, 0.008)
		mounts = [
			[Vector3(-2.02, 0.04, 4.92), 0.72, 6.40],
			[Vector3( 0.00, 0.00, 5.62), 0.84, 7.50],
			[Vector3( 2.02, 0.04, 4.92), 0.72, 6.40],
		]
	if mounts.is_empty():
		return

	for mi_idx in range(mounts.size()):
		var pos: Vector3 = mounts[mi_idx][0]
		var rad: float = float(mounts[mi_idx][1])
		var plen: float = float(mounts[mi_idx][2])
		var jet := Node3D.new()
		jet.name = "BossPlume_%d" % mi_idx
		jet.position = pos
		# Silky feathered outer translucent plasma shear layer (mach_strength=0.0 -> ZERO floating onion-ring halos!)
		# wrapping concentrated central axial supersonic Mach shock diamonds + incandescent white-blue core throat!
		var mid_mach := 3.10 if (boss_index == 3 or boss_index == 4) else 1.95
		var core_mach := 4.45 if (boss_index == 3 or boss_index == 4) else 3.25
		for spec in [
			[rad * 0.94, rad * 0.11, plen * 1.05, c_throat, c_plasma, c_tail, 0.54, 0.00, 3.8, -0.10],
			[rad * 0.60, rad * 0.05, plen * 0.88, Color(0.95, 0.99, 1.00), c_plasma.lerp(Color(0.86, 0.96, 1.00) if boss_index == 3 else Color(1.0, 0.80, 0.42), 0.34), c_tail, 1.15, mid_mach, 2.9, -0.06],
			[rad * 0.34, rad * 0.02, plen * 0.72, Color(1.00, 1.00, 0.98), Color(0.92, 0.98, 1.00) if boss_index == 3 else Color(1.00, 0.90, 0.58), c_plasma, 1.72, core_mach, 2.0, -0.02],
		]:
			var cm := CylinderMesh.new()
			cm.top_radius = float(spec[0])
			cm.bottom_radius = float(spec[1])
			cm.height = float(spec[2])
			cm.radial_segments = 28
			cm.cap_top = false
			cm.cap_bottom = false
			var sm := ShaderMaterial.new()
			sm.shader = plume_shader
			sm.set_shader_parameter("throat_color", spec[3])
			sm.set_shader_parameter("plasma_color", spec[4])
			sm.set_shader_parameter("tail_color", spec[5])
			sm.set_shader_parameter("intensity", float(spec[6]))
			sm.set_shader_parameter("mach_strength", float(spec[7]))
			sm.set_shader_parameter("edge_power", float(spec[8]))
			var mi := MeshInstance3D.new()
			mi.mesh = cm
			mi.material_override = sm
			mi.rotation.x = deg_to_rad(-90.0)
			mi.position.z = cm.height * 0.5 + float(spec[9])
			jet.add_child(mi)
		_visual.add_child(jet)
		_plumes.append(jet)

	# Localized shadow-casting interior flight-deck floodlight strictly inside recessed ventral Boarding Hangar Bays (ZERO bleed through solid hull!)
	var gfx_n: Node = get_node_or_null("/root/GraphicsSettings")
	var bay_shadows := not (gfx_n != null and int(gfx_n.get("current_preset")) == 2)
	if boss_index == 0:
		var hangar_l := OmniLight3D.new()
		hangar_l.name = "VentralHangarBayLight"
		hangar_l.light_color = Color(1.0, 0.78, 0.42)
		hangar_l.light_energy = 4.2
		hangar_l.omni_range = 4.2
		hangar_l.shadow_enabled = bay_shadows
		hangar_l.position = Vector3(0.0, -1.16, 0.0)
		_visual.add_child(hangar_l)
	elif boss_index == 1:
		# Dual-tone shadow-enabled interior Boarding Engine-Deck Bay lighting (crisp cool-white work lights on trusses + warm aft airlock glow, ZERO hull bleed!)
		var bay_spot := SpotLight3D.new()
		bay_spot.name = "VentralHangarBayLight"
		bay_spot.light_color = Color(0.84, 0.92, 1.00)
		bay_spot.light_energy = 11.5
		bay_spot.spot_range = 3.10
		bay_spot.spot_angle = 68.0
		bay_spot.spot_attenuation = 1.4
		bay_spot.shadow_enabled = bay_shadows
		bay_spot.position = Vector3(0.0, -0.72, 0.15)
		bay_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		_visual.add_child(bay_spot)
		var bay_warm := SpotLight3D.new()
		bay_warm.name = "VentralHangarWarmFill"
		bay_warm.light_color = Color(1.0, 0.62, 0.24)
		bay_warm.light_energy = 7.5
		bay_warm.spot_range = 2.80
		bay_warm.spot_angle = 64.0
		bay_warm.spot_attenuation = 1.5
		bay_warm.shadow_enabled = bay_shadows
		bay_warm.position = Vector3(0.0, -0.72, -0.85)
		bay_warm.rotation_degrees = Vector3(-78.0, 0.0, 0.0)
		_visual.add_child(bay_warm)
	elif boss_index == 2:
		# Dual-tone shadow-enabled interior Ventral Bio-Boarding Hangar Bay (Deck 3!) lighting (cool-lavender overhead + deep violet aft, ZERO hull bleed!)
		var hive_spot := SpotLight3D.new()
		hive_spot.name = "VentralHangarBayLight"
		hive_spot.light_color = Color(0.86, 0.72, 1.00)
		hive_spot.light_energy = 12.0
		hive_spot.spot_range = 3.25
		hive_spot.spot_angle = 68.0
		hive_spot.spot_attenuation = 1.4
		hive_spot.shadow_enabled = bay_shadows
		hive_spot.position = Vector3(0.0, -0.72, 0.10)
		hive_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		_visual.add_child(hive_spot)
		var hive_warm := SpotLight3D.new()
		hive_warm.name = "VentralHangarWarmFill"
		hive_warm.light_color = Color(1.0, 0.82, 0.55)
		hive_warm.light_energy = 6.0
		hive_warm.spot_range = 2.80
		hive_warm.spot_angle = 62.0
		hive_warm.spot_attenuation = 1.5
		hive_warm.shadow_enabled = bay_shadows
		hive_warm.position = Vector3(0.0, -0.72, -0.95)
		hive_warm.rotation_degrees = Vector3(-76.0, 0.0, 0.0)
		_visual.add_child(hive_warm)
	elif boss_index == 3:
		# Dual-tone shadow-enabled interior Ventral Deck 4 Prism Sanctum Boarding Bay lighting (ice-cyan + celestial gold, ZERO hull bleed!)
		var prism_spot := SpotLight3D.new()
		prism_spot.name = "VentralHangarBayLight"
		prism_spot.light_color = Color(0.55, 0.92, 1.00)
		prism_spot.light_energy = 11.5
		prism_spot.spot_range = 3.40
		prism_spot.spot_angle = 70.0
		prism_spot.spot_attenuation = 1.4
		prism_spot.shadow_enabled = bay_shadows
		prism_spot.position = Vector3(0.0, -0.72, 0.00)
		prism_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		_visual.add_child(prism_spot)
		var prism_gold := SpotLight3D.new()
		prism_gold.name = "VentralHangarGoldFill"
		prism_gold.light_color = Color(1.00, 0.78, 0.34)
		prism_gold.light_energy = 8.5
		prism_gold.spot_range = 3.10
		prism_gold.spot_angle = 65.0
		prism_gold.spot_attenuation = 1.4
		prism_gold.shadow_enabled = bay_shadows
		prism_gold.position = Vector3(0.0, -0.78, -0.95)
		prism_gold.rotation_degrees = Vector3(-76.0, 0.0, 0.0)
		_visual.add_child(prism_gold)
	elif boss_index == 4:
		# Dual-tone shadow-enabled interior Ventral Deck 5 Overlord Throne Boarding Bay lighting (fiery molten amber + cool work fill, ZERO hull bleed!)
		var ov_spot := SpotLight3D.new()
		ov_spot.name = "VentralHangarBayLight"
		ov_spot.light_color = Color(1.00, 0.54, 0.16)
		ov_spot.light_energy = 13.5
		ov_spot.spot_range = 3.80
		ov_spot.spot_angle = 72.0
		ov_spot.spot_attenuation = 1.35
		ov_spot.shadow_enabled = bay_shadows
		ov_spot.position = Vector3(0.0, -0.76, 0.15)
		ov_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		_visual.add_child(ov_spot)
		var ov_cool := SpotLight3D.new()
		ov_cool.name = "VentralHangarCoolFill"
		ov_cool.light_color = Color(0.84, 0.90, 1.00)
		ov_cool.light_energy = 6.5
		ov_cool.spot_range = 3.20
		ov_cool.spot_angle = 64.0
		ov_cool.spot_attenuation = 1.45
		ov_cool.shadow_enabled = bay_shadows
		ov_cool.position = Vector3(0.0, -0.78, -1.15)
		ov_cool.rotation_degrees = Vector3(-75.0, 0.0, 0.0)
		_visual.add_child(ov_cool)


func _build_telegraph_and_laser_nodes() -> void:
	# Charger aim line (used by Boss 1 & Boss 4)
	if boss_index == 1 or boss_index == 4:
		var aim_cyl := CylinderMesh.new()
		aim_cyl.top_radius = 0.22
		aim_cyl.bottom_radius = 0.22
		aim_cyl.height = 130.0
		var aim_mat := StandardMaterial3D.new()
		aim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		aim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		aim_mat.albedo_color = Color(1.0, 0.16, 0.06, 0.72)
		aim_mat.emission_enabled = true
		aim_mat.emission = Color(1.0, 0.20, 0.06)
		aim_mat.emission_energy_multiplier = 4.2
		_aim_beam = MeshInstance3D.new()
		_aim_beam.mesh = aim_cyl
		_aim_beam.material_override = aim_mat
		_aim_beam.rotation.x = deg_to_rad(90.0)
		_aim_beam.position = Vector3(0.0, 0.0, -65.0)
		_aim_beam.visible = false
		add_child(_aim_beam)

	# Sweeping 3D volumetric thermal laser beams (used by Boss 0 Sentinel P2 & Boss 4 Overlord P2)
	if boss_index == 0 or boss_index == 4:
		var laser_sh := load("res://shaders/thermal_laser.gdshader") as Shader
		_laser_mat_charge = ShaderMaterial.new()
		_laser_mat_charge.shader = laser_sh
		_laser_mat_charge.set_shader_parameter("core_color", Color(1.0, 0.65, 0.30))
		_laser_mat_charge.set_shader_parameter("outer_color", Color(1.0, 0.16, 0.04))
		_laser_mat_charge.set_shader_parameter("intensity", 2.4)
		_laser_mat_charge.set_shader_parameter("charge_mode", 1.0)

		_laser_mat_fire = ShaderMaterial.new()
		_laser_mat_fire.shader = laser_sh
		_laser_mat_fire.set_shader_parameter("core_color", Color(1.0, 0.98, 0.88))
		_laser_mat_fire.set_shader_parameter("outer_color", Color(1.0, 0.24, 0.04))
		_laser_mat_fire.set_shader_parameter("intensity", 4.6)
		_laser_mat_fire.set_shader_parameter("charge_mode", 0.0)

		var pair1 := _create_laser_beam(Vector3(0.0, 0.6, -8.2) if boss_index == 0 else Vector3(-6.2, 0.4, -9.8))
		_laser_pivot_1 = pair1[0]
		_laser_mesh_1 = pair1[1]
		if boss_index == 4:
			var pair2 := _create_laser_beam(Vector3(6.2, 0.4, -9.8))
			_laser_pivot_2 = pair2[0]
			_laser_mesh_2 = pair2[1]


func _create_laser_beam(local_origin: Vector3) -> Array:
	var pivot := Node3D.new()
	pivot.position = local_origin
	pivot.visible = false
	add_child(pivot)

	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.10
	cyl.bottom_radius = 1.10
	cyl.height = 145.0
	cyl.radial_segments = 16
	cyl.cap_top = false
	cyl.cap_bottom = false

	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.rotation.x = deg_to_rad(90.0)
	mi.position = Vector3(0.0, 0.0, -72.5)
	mi.material_override = _laser_mat_charge
	pivot.add_child(mi)

	# Razor-thin blinding white-gold inner plasma core filament inside the fiery outer sheath!
	var core_cyl := CylinderMesh.new()
	core_cyl.top_radius = 0.24
	core_cyl.bottom_radius = 0.24
	core_cyl.height = 145.0
	core_cyl.radial_segments = 10
	core_cyl.cap_top = false
	core_cyl.cap_bottom = false
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(1.0, 0.99, 0.92)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.96, 0.80)
	core_mat.emission_energy_multiplier = 7.5
	var core_mi := MeshInstance3D.new()
	core_mi.mesh = core_cyl
	core_mi.material_override = core_mat
	mi.add_child(core_mi)

	# Glowing emitter muzzle flare orb at beam origin!
	var orb_m := SphereMesh.new()
	orb_m.radius = 1.55
	orb_m.height = 3.1
	var orb := MeshInstance3D.new()
	orb.mesh = orb_m
	orb.material_override = _laser_mat_fire
	pivot.add_child(orb)
	return [pivot, mi]


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	_time += delta

	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 5.0)
		for sm in _mats:
			sm.set_shader_parameter("hit_flash", _hit_flash)

	# Rhythmic capital-engine Mach-diamond plume surge (intensifies in Phase 2, cuts out when derelict!)
	if not _plumes.is_empty():
		var p_mult := 0.0 if is_derelict else ((1.18 if phase == 2 else 1.0) + 0.14 * sin(_time * 4.2))
		for pj in _plumes:
			if is_instance_valid(pj):
				pj.visible = not is_derelict
				pj.scale = Vector3(1.0, 1.0, p_mult)

	# Derelict smoking hull state while waiting for Boarding clearance!
	if is_derelict:
		_hide_beams()
		rotate_z(delta * 0.14)
		rotate_x(delta * 0.08)
		_derelict_spark_timer -= delta
		if _derelict_spark_timer <= 0.0:
			_derelict_spark_timer = 0.55
			if get_tree() != null and get_tree().current_scene != null:
				var fx := Explosion3D.new()
				fx.setup(_accent, 4.2, 0.42)
				fx.position = global_position + Vector3(randf_range(-5.5, 5.5), randf_range(-3.0, 3.0), randf_range(-5.5, 5.5))
				get_tree().current_scene.add_child.call_deferred(fx)
		return

	if not is_instance_valid(_target) or not _target.visible:
		return

	var to_p := _target.global_position - global_position
	var dist := to_p.length()
	var dir_to_p := to_p / maxf(dist, 0.001)

	# Hull collision damage if player flies straight into the dreadnought
	var touch_r: float = float(BOSS_CONFIGS[boss_index]["radius"]) + 1.75
	if dist < touch_r and _target.has_method("take_hit"):
		_target.take_hit()

	match boss_index:
		0: _tick_sentinel(delta, dist, dir_to_p)
		1: _tick_charger(delta, dist, dir_to_p)
		2: _tick_hive(delta, dist, dir_to_p)
		3: _tick_prism(delta, dist, dir_to_p)
		4: _tick_overlord(delta, dist, dir_to_p)

	# Clamp inside space sector so bosses never drift out of reach
	global_position.x = clampf(global_position.x, -125.0, 125.0)
	global_position.y = clampf(global_position.y, -55.0, 55.0)
	global_position.z = clampf(global_position.z, -125.0, 125.0)


func _patrol_motion(delta: float, amp_x: float, amp_y: float, amp_z: float, spd: float) -> void:
	# Keep boss smartly anchored inside forward combat frustum so it NEVER drifts off-screen!
	if is_instance_valid(_target):
		var ideal := _target.global_position + (-_target.global_basis.z) * 58.0 + Vector3(0.0, 5.5, 0.0)
		ideal.x = clampf(ideal.x, -95.0, 95.0)
		ideal.y = clampf(ideal.y, -35.0, 35.0)
		ideal.z = clampf(ideal.z, -95.0, 95.0)
		_anchor_pos = _anchor_pos.lerp(ideal, clampf(delta * 0.55, 0.0, 1.0))
	var desired := _anchor_pos + Vector3(
		sin(_time * spd) * amp_x * 0.55,
		sin(_time * spd * 1.45) * amp_y * 0.65,
		cos(_time * spd * 0.78) * amp_z * 0.55
	)
	global_position = global_position.lerp(desired, clampf(delta * 1.8, 0.0, 1.0))


func _face_dir(dir: Vector3, rate: float) -> void:
	if dir.length_squared() < 0.001:
		return
	var up_v := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.94 else Vector3.RIGHT
	basis = basis.slerp(Basis.looking_at(dir, up_v), clampf(rate, 0.0, 1.0))


# ==============================================================================
# BOSS 0: THE SENTINEL (3-way/5-way spreads + P2 Sweeping 3D Thermal Laser)
# ==============================================================================
func _tick_sentinel(delta: float, dist: float, dir_to_p: Vector3) -> void:
	_patrol_motion(delta, 30.0, 12.0, 16.0, 0.55 if phase == 2 else 0.40)
	if _laser_state == 0:
		_face_dir(dir_to_p, delta * 2.2)

	_primary_timer -= delta
	if _primary_timer <= 0.0 and dist < 165.0 and _laser_state != 2:
		_primary_timer = 1.05 if phase == 2 else 1.42
		var angles: PackedFloat32Array = PackedFloat32Array([-12.0, -6.0, 0.0, 6.0, 12.0]) if phase == 2 else PackedFloat32Array([-8.0, 0.0, 8.0])
		for deg in angles:
			var d := dir_to_p.rotated(global_basis.y, deg_to_rad(deg))
			_fire_boss_bolt(global_position + d * 8.5, d, 56.0, _bolt_color, 1.45)

	if phase == 1:
		_special_timer -= delta
		if _special_timer <= 0.0 and dist < 165.0:
			_special_timer = 4.6
			_fire_radial_ring(dir_to_p, 8, 46.0, _accent, 1.35)
		_tick_laser_sweep(delta, dir_to_p, false)
	else:
		_tick_laser_sweep(delta, dir_to_p, false)


# ==============================================================================
# BOSS 1: CRIMSON CHARGER (Aim-Line + High-Speed 3D Ram Dash + P2 Wake Bolts)
# ==============================================================================
func _tick_charger(delta: float, dist: float, dir_to_p: Vector3) -> void:
	_charge_timer -= delta
	if _charge_state == 0: # PATROL & CANNONS
		_patrol_motion(delta, 28.0, 11.0, 16.0, 0.50)
		_face_dir(dir_to_p, delta * 2.6)
		_primary_timer -= delta
		if _primary_timer <= 0.0 and dist < 165.0:
			_primary_timer = 1.25 if phase == 2 else 1.65
			for side: float in [-1.0, 1.0]:
				var origin := global_position + (-global_basis.z) * 7.0 + global_basis.x * (side * 5.2)
				_fire_boss_bolt(origin, dir_to_p, 58.0, _bolt_color, 1.50)
		if _charge_timer <= 0.0 and dist < 155.0:
			_charge_state = 1
			_charge_timer = 0.65 if phase == 2 else 0.85
			_charge_chain_left = 1 if phase == 2 else 0
			if _aim_beam != null:
				_aim_beam.visible = true
	elif _charge_state == 1: # AIM TELEGRAPH
		_face_dir(dir_to_p, delta * 9.0)
		_charge_dir = -global_basis.z
		if _charge_timer <= 0.0:
			_charge_state = 2
			_charge_timer = 0.92
			_wake_timer = 0.14
			if _aim_beam != null:
				_aim_beam.visible = false
	elif _charge_state == 2: # HIGH-SPEED 3D RAM DASH!
		velocity = _charge_dir * (102.0 if phase == 2 else 86.0)
		move_and_slide()
		if is_instance_valid(_target) and _target.has_method("take_hit"):
			for ci in range(get_slide_collision_count()):
				if get_slide_collision(ci).get_collider() == _target:
					_target.take_hit()
					break
		if phase == 2:
			_wake_timer -= delta
			if _wake_timer <= 0.0:
				_wake_timer = 0.16
				for side: float in [-1.0, 1.0]:
					var wdir := (global_basis.x * side + (-_charge_dir) * 0.35).normalized()
					_fire_boss_bolt(global_position + wdir * 6.0, wdir, 42.0, Color(1.0, 0.58, 0.10), 1.35)
		if _charge_timer <= 0.0:
			_anchor_pos = global_position
			if _charge_chain_left > 0:
				_charge_chain_left -= 1
				_charge_state = 1
				_charge_timer = 0.52
				if _aim_beam != null:
					_aim_beam.visible = true
			else:
				_charge_state = 3
				_charge_timer = 1.15
				if phase == 2:
					_fire_radial_ring(dir_to_p, 10, 48.0, _accent, 1.45)
	else: # STUN RECOVERY
		velocity = velocity.lerp(Vector3.ZERO, clampf(delta * 5.0, 0.0, 1.0))
		move_and_slide()
		if _charge_timer <= 0.0:
			_charge_state = 0
			_charge_timer = 2.6 if phase == 2 else 3.4


# ==============================================================================
# BOSS 2: HIVE CARRIER (Bio-Rings + Drone Swarms + P2 Counter-Rotating Rings)
# ==============================================================================
func _tick_hive(delta: float, dist: float, dir_to_p: Vector3) -> void:
	_patrol_motion(delta, 34.0, 14.0, 20.0, 0.36)
	_face_dir(dir_to_p, delta * 1.8)

	_primary_timer -= delta
	if _primary_timer <= 0.0 and dist < 170.0:
		_primary_timer = 1.65 if phase == 2 else 2.2
		_fire_radial_ring(dir_to_p, 10 if phase == 2 else 8, 44.0, _bolt_color, 1.40)
		if phase == 2:
			_fire_radial_ring(dir_to_p, 6, 56.0, Color(1.0, 0.55, 1.0), 1.25, 0.31)

	_special_timer -= delta
	if _special_timer <= 0.0 and dist < 175.0:
		_special_timer = 4.5 if phase == 2 else 6.0
		var active_enemies := get_tree().get_nodes_in_group("enemies").size() if get_tree() != null else 99
		if active_enemies < 10:
			var count := 3 if phase == 2 else 2
			for i in range(count):
				var offset := global_basis.x * ((float(i) - float(count - 1) * 0.5) * 9.5) + global_basis.y * randf_range(-3.0, 3.0)
				minion_spawned.emit(global_position + offset)


# ==============================================================================
# BOSS 3: PRISM CORE (6-Arm Spiral + P2 Reversing Spiral & Phase-Blink Teleport)
# ==============================================================================
func _tick_prism(delta: float, dist: float, dir_to_p: Vector3) -> void:
	_patrol_motion(delta, 26.0, 15.0, 18.0, 0.42)
	rotate_y(delta * (1.25 if phase == 2 else 0.72) * _spiral_dir)

	_primary_timer -= delta
	if _primary_timer <= 0.0 and dist < 175.0:
		_primary_timer = 0.52 if phase == 2 else 0.72
		var arms := 6
		_spiral_angle += (0.28 if phase == 2 else 0.22) * _spiral_dir
		for i in range(arms):
			var a := _spiral_angle + TAU * float(i) / float(arms)
			var spread := (Vector3(cos(a), sin(a * 0.5) * 0.32, sin(a))).normalized()
			var d := (spread * 0.72 + dir_to_p * 0.28).normalized()
			_fire_boss_bolt(global_position + d * 8.0, d, 48.0, _bolt_color, 1.32)

	# Phase-Blink 3D Teleport (P1 slower, P2 rapid) with 0.55s golden destination ring telegraph!
	if _blink_telegraph_left > 0.0:
		_blink_telegraph_left -= delta
		if _blink_telegraph_left <= 0.0:
			if get_tree() != null and get_tree().current_scene != null:
				var fx_out := Explosion3D.new()
				fx_out.setup(Color(0.35, 0.96, 1.0), 8.5, 0.45, true)
				fx_out.position = global_position
				get_tree().current_scene.add_child.call_deferred(fx_out)
			global_position = _blink_dest
			_anchor_pos = _blink_dest
			reset_physics_interpolation()
			var new_dir := (_target.global_position - global_position).normalized()
			_fire_radial_ring(new_dir, 12 if phase == 2 else 8, 50.0, Color(1.0, 0.86, 0.30), 1.40)
	else:
		_blink_timer -= delta
		if _blink_timer <= 0.0:
			_blink_timer = 4.6 if phase == 2 else 6.8
			_spiral_dir *= -1.0
			var angle := randf_range(0.0, TAU)
			_blink_dest = _target.global_position + Vector3(cos(angle) * 56.0, randf_range(-12.0, 16.0), sin(angle) * 56.0)
			_blink_dest.x = clampf(_blink_dest.x, -105.0, 105.0)
			_blink_dest.y = clampf(_blink_dest.y, -40.0, 40.0)
			_blink_dest.z = clampf(_blink_dest.z, -105.0, 105.0)
			_blink_telegraph_left = 0.55
			if get_tree() != null and get_tree().current_scene != null:
				var fx_tel := Explosion3D.new()
				fx_tel.setup(Color(1.0, 0.86, 0.28), 9.5, 0.55, true)
				fx_tel.position = _blink_dest
				get_tree().current_scene.add_child.call_deferred(fx_tel)


# ==============================================================================
# BOSS 4: APEX OVERLORD (Siege Cannons + Nova + P2 3-Mode Cycle!)
# ==============================================================================
func _tick_overlord(delta: float, dist: float, dir_to_p: Vector3) -> void:
	if phase == 1:
		if _charge_state != 0:
			_tick_charger(delta, dist, dir_to_p)
			return
		_patrol_motion(delta, 34.0, 14.0, 18.0, 0.35)
		_face_dir(dir_to_p, delta * 1.6)
		_primary_timer -= delta
		if _primary_timer <= 0.0 and dist < 175.0:
			_primary_timer = 1.65
			_fire_overlord_siege(dir_to_p)
		_special_timer -= delta
		if _special_timer <= 0.0 and dist < 175.0:
			_special_timer = 5.0
			_fire_radial_ring(dir_to_p, 10, 46.0, Color(1.0, 0.62, 0.08), 1.50)
		_charge_timer -= delta
		if _charge_timer <= 0.0 and dist < 145.0:
			_charge_state = 1
			_charge_timer = 0.85
			if _aim_beam != null:
				_aim_beam.visible = true
		return

	# Phase 2: 3-Mode Cycle (0=Twin Sweeping Lasers, 1=Volcanic Ram Charge, 2=Nova + Minions)
	_overlord_mode_timer -= delta
	if _overlord_mode_timer <= 0.0 and _laser_state == 0 and _charge_state == 0:
		_overlord_mode = (_overlord_mode + 1) % 3
		_overlord_mode_timer = 5.6
		if _overlord_mode == 0:
			_laser_timer = 0.35
		elif _overlord_mode == 1:
			_charge_timer = 0.35

	match _overlord_mode:
		0: # Twin Sweeping Lava Lasers + steady facing
			_face_dir(dir_to_p, delta * 2.2)
			_tick_laser_sweep(delta, dir_to_p, true)
		1: # Volcanic Ram Charge
			_tick_charger(delta, dist, dir_to_p)
		2: # Nova Barrage + Escort Minions
			_patrol_motion(delta, 34.0, 14.0, 18.0, 0.48)
			_face_dir(dir_to_p, delta * 2.0)
			_primary_timer -= delta
			if _primary_timer <= 0.0 and dist < 175.0:
				_primary_timer = 1.25
				_fire_overlord_siege(dir_to_p)
			_special_timer -= delta
			if _special_timer <= 0.0:
				_special_timer = 2.8
				_fire_radial_ring(dir_to_p, 14, 52.0, Color(1.0, 0.45, 0.06), 1.55)
				if get_tree() != null and get_tree().get_nodes_in_group("enemies").size() < 8:
					minion_spawned.emit(global_position + global_basis.x * 11.0)
					minion_spawned.emit(global_position - global_basis.x * 11.0)


func _fire_overlord_siege(aim_dir: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		var origin := global_position + (-global_basis.z) * 8.8 + global_basis.x * (side * 6.4)
		for deg: float in [-5.5, 0.0, 5.5]:
			var d := aim_dir.rotated(global_basis.y, deg_to_rad(deg))
			_fire_boss_bolt(origin, d, 58.0, _bolt_color, 1.65)


func _tick_laser_sweep(delta: float, dir_to_p: Vector3, twin_mode: bool) -> void:
	if _laser_pivot_1 == null:
		return
	if _laser_state == 0:
		_laser_timer -= delta
		if _laser_timer <= 0.0:
			_laser_state = 1
			_laser_timer = 0.85
			_laser_base_dir = dir_to_p
			_laser_pivot_1.visible = true
			_laser_mesh_1.material_override = _laser_mat_charge
			_laser_mesh_1.scale = Vector3(0.32, 1.0, 0.32)
			if twin_mode and _laser_pivot_2 != null:
				_laser_pivot_2.visible = true
				_laser_mesh_2.material_override = _laser_mat_charge
				_laser_mesh_2.scale = Vector3(0.32, 1.0, 0.32)
			_orient_laser_pivots(-32.0, twin_mode)
	elif _laser_state == 1: # TELEGRAPH CHARGE (keep pivots locked to sweep start so telegraph never drifts/snaps!)
		_laser_timer -= delta
		_orient_laser_pivots(-32.0, twin_mode)
		var blink := 0.35 + absf(sin(_time * 24.0)) * 0.65
		_laser_mesh_1.scale = Vector3(0.28 * blink, 1.0, 0.28 * blink)
		if twin_mode and _laser_mesh_2 != null:
			_laser_mesh_2.scale = Vector3(0.28 * blink, 1.0, 0.28 * blink)
		if _laser_timer <= 0.0:
			_laser_state = 2
			_laser_progress = 0.0
			_laser_mesh_1.material_override = _laser_mat_fire
			_laser_mesh_1.scale = Vector3(1.15, 1.0, 1.15)
			if twin_mode and _laser_mesh_2 != null:
				_laser_mesh_2.material_override = _laser_mat_fire
				_laser_mesh_2.scale = Vector3(1.15, 1.0, 1.15)
	elif _laser_state == 2: # ACTIVE 3D SWEEP!
		_laser_progress += delta / 1.75
		var deg := lerpf(-32.0, 32.0, clampf(_laser_progress, 0.0, 1.0))
		_orient_laser_pivots(deg, twin_mode)
		_check_beam_hit(_laser_pivot_1)
		if twin_mode and _laser_pivot_2 != null:
			_check_beam_hit(_laser_pivot_2)
		if _laser_progress >= 1.0:
			_laser_state = 0
			_laser_timer = 3.4
			_hide_beams()


func _orient_laser_pivots(sweep_deg: float, twin_mode: bool) -> void:
	if _laser_pivot_1 != null:
		var d1 := _laser_base_dir.rotated(Vector3.UP, deg_to_rad(sweep_deg))
		var up1 := Vector3.UP if absf(d1.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
		_laser_pivot_1.look_at(_laser_pivot_1.global_position + d1 * 40.0, up1)
	if twin_mode and _laser_pivot_2 != null:
		var d2 := _laser_base_dir.rotated(Vector3.UP, deg_to_rad(-sweep_deg))
		var up2 := Vector3.UP if absf(d2.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
		_laser_pivot_2.look_at(_laser_pivot_2.global_position + d2 * 40.0, up2)


func _check_beam_hit(pivot: Node3D) -> void:
	if not is_instance_valid(_target) or not _target.visible:
		return
	var origin := pivot.global_position
	var bdir := -pivot.global_basis.z
	var to_t := _target.global_position - origin
	var proj := to_t.dot(bdir)
	if proj > 2.0 and proj < 145.0:
		var closest := origin + bdir * proj
		if closest.distance_to(_target.global_position) < 2.6 and _target.has_method("take_hit"):
			_target.take_hit()


func _hide_beams() -> void:
	if _aim_beam != null:
		_aim_beam.visible = false
	if _laser_pivot_1 != null:
		_laser_pivot_1.visible = false
	if _laser_pivot_2 != null:
		_laser_pivot_2.visible = false


func _fire_radial_ring(aim_dir: Vector3, count: int, spd: float, col: Color, b_scale: float, angle_off: float = 0.0) -> void:
	for i in range(count):
		var a := TAU * float(i) / float(count) + angle_off + _time * 0.35
		var spread := (global_basis.x * cos(a) + global_basis.y * sin(a)) * 0.36
		var d := (aim_dir + spread).normalized()
		_fire_boss_bolt(global_position + d * 8.5, d, spd, col, b_scale)


func _fire_boss_bolt(origin: Vector3, dir: Vector3, spd: float, col: Color, b_scale: float) -> void:
	if get_tree() == null or get_tree().current_scene == null:
		return
	var b := Bullet3D.new()
	b.configure(origin, dir, spd * 0.82, 1, col, b_scale, true)
	get_tree().current_scene.add_child(b)
	if get_tree().current_scene.has_method("play_enemy_shoot_sfx"):
		get_tree().current_scene.play_enemy_shoot_sfx()


func take_damage(amount: int) -> void:
	if is_queued_for_deletion() or is_derelict:
		return
	hp = maxi(0, hp - amount)
	_hit_flash = 0.36
	for sm in _mats:
		sm.set_shader_parameter("hit_flash", 0.36)
	health_changed.emit(hp, max_hp)

	# Phase 2 escalation at <= 50% HP (cleanly reset active states & beams so Overlord never locks in Mode 0!)
	if phase == 1 and hp > 0 and hp <= int(max_hp * 0.5):
		phase = 2
		_laser_state = 0
		_charge_state = 0
		_hide_beams()
		_laser_timer = 1.2
		_charge_timer = 1.2
		_blink_timer = 2.0
		_overlord_mode = 0
		_overlord_mode_timer = 5.0
		if _core_light != null:
			_core_light.light_energy = 22.0
		if get_tree() != null and get_tree().current_scene != null:
			var fx := Explosion3D.new()
			fx.setup(_accent, 11.0, 0.72, true)
			fx.position = global_position
			get_tree().current_scene.add_child.call_deferred(fx)
		phase_changed.emit(2)

	if hp <= 0:
		enter_derelict_state()
		defeated.emit(boss_index, score_value, global_position)


func enter_derelict_state() -> void:
	is_derelict = true
	_hide_beams()
	remove_from_group("enemies")
	if _body_col != null:
		_body_col.set_deferred("disabled", true)
	if _core_light != null:
		_core_light.light_energy = 5.0


func detonate_wreck() -> void:
	if is_queued_for_deletion():
		return
	var pos := global_position
	if get_tree() != null and get_tree().current_scene != null:
		var offsets: Array[Vector3] = [
			Vector3.ZERO, Vector3(-7.0, 3.0, 4.0), Vector3(7.0, -3.0, -4.0),
			Vector3(0.0, 5.5, -6.0), Vector3(-5.0, -4.0, -5.0), Vector3(6.5, 4.0, 5.0)
		]
		for off in offsets:
			var fx := Explosion3D.new()
			fx.setup(_accent, 12.5, 1.15)
			fx.position = pos + off
			get_tree().current_scene.add_child.call_deferred(fx)
	queue_free()
