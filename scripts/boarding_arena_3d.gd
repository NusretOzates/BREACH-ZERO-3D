class_name BoardingArena3D
extends Node3D
## AAA Full 3D Third-Person Over-the-Shoulder Ship Interior Boarding Arena (100% 2D Visual & Feature Parity!):
## - Deck 0 (THE SENTINEL):   Chamfered armored warship arches, red warning beacons, & crisp sunlit space viewport!
## - Deck 1 (CRIMSON CHARGER): Crimson ribs, monumental 44m twin-turbine engine bulkhead & plasma spiral reactor!
## - Deck 2 (HIVE CARRIER):    Receding vaulted bio-chitin tunnel arches, oval brood pods, organic chitin cover & drifting spores!
## - Deck 3 (PRISM CORE):      Dedicated sapphire-gold prism arches, monumental octagonal golden solar bulkhead, & non-clipping faceted PBR crystal clusters!
## - Deck 4 (APEX OVERLORD):   Spiked obsidian gothic bridge, elevated royal central walkway, geodesic dome over volcanic world,
##                             stepped circular dais, spiked Overlord Throne, & roaring blackbody fire braziers w/ rising smoke!
## - Pure glossy bolted warship deck floors (ZERO Tron grids!), Mobile <= 6 light budget, dark-glass HUD pills w/ SUIT/ZIRH!

signal boarding_finished(victory: bool)

const STAGE_THEMES: Array[Dictionary] = [
	{
		"name": "THE SENTINEL",
		"sub_key": "deck_01_sub",
		"deck_tint": Color(0.84, 0.92, 1.04),
		"accent": Color(1.0, 0.28, 0.14),
		"ambient": Color(0.42, 0.66, 0.96),
		"fog_color": Color(0.08, 0.15, 0.26),
		"rough_polish": 0.15,
		"troopers": 5, "elites": 0, "jetpacks": 0,
	},
	{
		"name": "CRIMSON CHARGER",
		"sub_key": "deck_02_sub",
		"deck_tint": Color(0.92, 0.68, 0.60),
		"accent": Color(1.0, 0.36, 0.08),
		"ambient": Color(0.78, 0.30, 0.18),
		"fog_color": Color(0.22, 0.07, 0.04),
		"rough_polish": 0.16,
		"troopers": 5, "elites": 1, "jetpacks": 0,
	},
	{
		"name": "HIVE CARRIER",
		"sub_key": "deck_03_sub",
		"deck_tint": Color(0.76, 0.60, 0.96),
		"accent": Color(0.88, 0.26, 1.0),
		"ambient": Color(0.56, 0.24, 0.84),
		"fog_color": Color(0.14, 0.05, 0.24),
		"rough_polish": 0.17,
		"troopers": 4, "elites": 2, "jetpacks": 2,
	},
	{
		"name": "PRISM CORE",
		"sub_key": "deck_04_sub",
		"deck_tint": Color(0.76, 0.90, 1.04),
		"accent": Color(0.20, 0.94, 1.0),
		"ambient": Color(0.36, 0.64, 0.94),
		"fog_color": Color(0.06, 0.16, 0.24),
		"rough_polish": 0.13,
		"troopers": 4, "elites": 2, "jetpacks": 2,
	},
	{
		"name": "APEX OVERLORD",
		"sub_key": "deck_05_sub",
		"deck_tint": Color(0.76, 0.56, 0.48),
		"accent": Color(1.0, 0.36, 0.06),
		"ambient": Color(0.28, 0.42, 0.68),
		"fog_color": Color(0.05, 0.08, 0.15),
		"rough_polish": 0.14,
		"troopers": 4, "elites": 3, "jetpacks": 2,
	},
]

const ARCH_BASE := "res://assets/models/boarding_arch/"

var stage_index: int = 0
var next_boss_idx: int = 0
var player: BoardingPlayer3D = null
var enemies_remaining: int = 0
var _kills_since_heal: int = 0
var _resolved: bool = false
var _deck_mat: ShaderMaterial = null
var _shell_mat: StandardMaterial3D = null
var _spin_node: Node3D = null

var _hud_layer: CanvasLayer = null
var _tl_pill: PanelContainer = null
var _tr_pill: PanelContainer = null
var _cmd_boss_pill: PanelContainer = null
var _deck_lbl: Label = null
var _sub_lbl: Label = null
var _hp_bar: ProgressBar = null
var _hp_lbl: Label = null
var _crit_lbl: Label = null
var _hostiles_lbl: Label = null
var _controls_lbl: Label = null
var _banner_lbl: Label = null
var _popup_lbl: Label = null
var _popup_left: float = 0.0
var _controls_fade_timer: float = 6.5
var _key_spot: SpotLight3D = null
var _explosion_sfx: AudioStreamPlayer = null
var _cmd_boss_lbl: Label = null
var _cmd_boss_bar: ProgressBar = null
var _commander_ref: BoardingEnemy3D = null
var _flicker_lights: Array[OmniLight3D] = []
var _flicker_base: Array[float] = []
var _saved_env: Environment = null
var _saved_vfog_enabled: bool = false
var _saved_vfog_density: float = 0.0
var _saved_vfog_albedo: Color = Color.WHITE
var _saved_vfog_emission: Color = Color.BLACK
var _saved_vfog_aniso: float = 0.2
var _saved_vfog_ambient: float = 0.0


func setup(p_stage_index: int, p_next_boss_idx: int) -> void:
	stage_index = clampi(p_stage_index, 0, STAGE_THEMES.size() - 1)
	next_boss_idx = maxi(0, p_next_boss_idx)


func get_fog_color() -> Color:
	return STAGE_THEMES[stage_index]["fog_color"]


func _ready() -> void:
	var theme := STAGE_THEMES[stage_index]
	_build_materials(theme)
	_build_ship_interior_deck(theme)
	_build_lighting_and_vfx(theme)
	_spawn_player()
	_spawn_enemy_roster(theme)
	_build_boarding_hud(theme)

	_explosion_sfx = AudioStreamPlayer.new()
	_explosion_sfx.stream = ResourceLoader.load("res://assets/sfx/explosion.wav")
	_explosion_sfx.volume_db = -6.0
	_explosion_sfx.max_polyphony = 4
	_explosion_sfx.bus = &"SFX"
	add_child(_explosion_sfx)

	Locale.language_changed.connect(_on_lang_changed)
	GraphicsSettings.quality_changed.connect(_on_quality_changed)
	if TouchControls != null and not TouchControls.touch_state_changed.is_connected(_on_touch_state_changed):
		TouchControls.touch_state_changed.connect(_on_touch_state_changed)
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_apply_hud_safe_margins):
		get_viewport().size_changed.connect(_apply_hud_safe_margins)
	if not TouchControls.is_touch_active() and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	TouchControls.set_mode(TouchControls.Mode.BOARDING)


func _exit_tree() -> void:
	if Locale != null and Locale.language_changed.is_connected(_on_lang_changed):
		Locale.language_changed.disconnect(_on_lang_changed)
	if GraphicsSettings != null and GraphicsSettings.quality_changed.is_connected(_on_quality_changed):
		GraphicsSettings.quality_changed.disconnect(_on_quality_changed)
	if TouchControls != null and TouchControls.touch_state_changed.is_connected(_on_touch_state_changed):
		TouchControls.touch_state_changed.disconnect(_on_touch_state_changed)
	if get_viewport() != null and get_viewport().size_changed.is_connected(_apply_hud_safe_margins):
		get_viewport().size_changed.disconnect(_apply_hud_safe_margins)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _saved_env != null:
		_saved_env.volumetric_fog_enabled = _saved_vfog_enabled
		_saved_env.volumetric_fog_density = _saved_vfog_density
		_saved_env.volumetric_fog_albedo = _saved_vfog_albedo
		_saved_env.volumetric_fog_emission = _saved_vfog_emission
		_saved_env.volumetric_fog_anisotropy = _saved_vfog_aniso
		_saved_env.volumetric_fog_ambient_inject = _saved_vfog_ambient
		_saved_env = null


func _on_touch_state_changed(_enabled: bool) -> void:
	_apply_hud_safe_margins()
	_refresh_hud_text()


func _on_quality_changed(_preset: int) -> void:
	if _key_spot != null:
		_key_spot.shadow_enabled = (GraphicsSettings.current_preset != GraphicsSettings.Preset.MOBILE)


func _on_lang_changed(_lang: String) -> void:
	_refresh_hud_text()


func _build_materials(theme: Dictionary) -> void:
	var deck_tex := ResourceLoader.load("res://assets/textures/boarding_deck_floor.webp") as Texture2D
	_deck_mat = ShaderMaterial.new()
	_deck_mat.shader = load("res://shaders/boarding_deck.gdshader")
	if deck_tex != null:
		_deck_mat.set_shader_parameter("deck_tex", deck_tex)
	_deck_mat.set_shader_parameter("uv_scale", 0.24)
	_deck_mat.set_shader_parameter("theme_tint", theme["deck_tint"])
	_deck_mat.set_shader_parameter("metallic_val", 0.78)
	_deck_mat.set_shader_parameter("rough_polish", float(theme["rough_polish"]))
	_deck_mat.set_shader_parameter("bump_strength", 0.36)

	_shell_mat = StandardMaterial3D.new()
	_shell_mat.albedo_color = Color(0.052, 0.060, 0.082) * (theme["deck_tint"] as Color)
	_shell_mat.metallic = 0.72
	_shell_mat.roughness = 0.46


func _add_collision_box(pos: Vector3, sz: Vector3, rot_deg: Vector3 = Vector3.ZERO, visible_mat: Material = null) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = BoardingPlayer3D.LAYER_WORLD
	body.collision_mask = 0
	body.position = pos
	body.rotation_degrees = rot_deg

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	body.add_child(col)

	if visible_mat != null:
		var bm := BoxMesh.new()
		bm.size = sz
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = visible_mat
		body.add_child(mi)

	add_child(body)
	return body


func _spawn_arch_glb(glb_name: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE, accent_override: Color = Color(-1, -1, -1)) -> Node3D:
	var path := ARCH_BASE + glb_name
	var packed := ResourceLoader.load(path) as PackedScene
	var inst: Node3D = packed.instantiate() as Node3D if packed != null else Node3D.new()
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = sc
	MaterialStylizer.stylize_model(inst, false, accent_override)
	add_child(inst)
	return inst


func _build_ship_interior_deck(theme: Dictionary) -> void:
	var acc: Color = theme["accent"]
	var is_mobile := (GraphicsSettings.current_preset == GraphicsSettings.Preset.MOBILE)
	var use_deck5_sanctum := (stage_index == 4 and ResourceLoader.exists("res://assets/models/environments/deck5_obsidian_sanctum.glb"))

	# 1. Main Deck Floor & Outer Sealed Hull Physics Colliders
	#    (Deck 5 mounts our monolithic 2K-PBR Obsidian Cathedral Sanctum GLB instead of gray BoxMeshes!)
	var floor_mat: Material = null if use_deck5_sanctum else _deck_mat
	var shell_mat: Material = null if use_deck5_sanctum else _shell_mat
	_add_collision_box(Vector3(0.0, -0.5, 0.0), Vector3(44.0, 1.0, 36.0), Vector3.ZERO, floor_mat)
	_add_collision_box(Vector3(-22.6, 5.6, 0.0), Vector3(1.2, 11.6, 38.0), Vector3.ZERO, shell_mat)
	_add_collision_box(Vector3( 22.6, 5.6, 0.0), Vector3(1.2, 11.6, 38.0), Vector3.ZERO, shell_mat)
	_add_collision_box(Vector3(0.0, 5.6, 18.6), Vector3(46.0, 11.6, 1.2), Vector3.ZERO, shell_mat)
	_add_collision_box(Vector3(0.0, 19.8 if use_deck5_sanctum else 11.4, 0.0), Vector3(46.0, 1.2, 38.0), Vector3.ZERO, shell_mat)
	# Invisible North containment collision plane so player never falls out viewport or bio-tunnel!
	_add_collision_box(Vector3(0.0, 5.5, -17.6), Vector3(44.0, 11.0, 0.8))

	if use_deck5_sanctum:
		var s_packed := ResourceLoader.load("res://assets/models/environments/deck5_obsidian_sanctum.glb") as PackedScene
		if s_packed != null:
			var sanctum := s_packed.instantiate() as Node3D
			MaterialStylizer.stylize_model(sanctum, false)
			add_child(sanctum)

	# 3. STAGE-UNIQUE SCULPTED VAULTED RIBS (Decks 1-4 modular arches; Deck 5 uses monolithic cathedral GLB!)
	if not use_deck5_sanctum:
		var arch_glb := "arch_warship.glb"
		match stage_index:
			1: arch_glb = "arch_charger.glb"
			2: arch_glb = "arch_hive.glb"
			3: arch_glb = "arch_prism.glb"
			4: arch_glb = "arch_overlord.glb"

		for rz: float in [-13.2, -4.4, 4.4, 13.2]:
			_spawn_arch_glb(arch_glb, Vector3(0.0, 0.0, rz), Vector3.ZERO, Vector3.ONE, acc)

	# 4. Sculpted Side Catwalks + Exact-Aligned Climbable Ramps (+15.95 deg X: south y=0.0 -> north y=2.40 flush!)
	for side: float in [-1.0, 1.0]:
		var cat_x := side * 16.8
		if not use_deck5_sanctum:
			_spawn_arch_glb("catwalk_assembly.glb", Vector3(cat_x, 0.0, -3.5), Vector3.ZERO, Vector3(side, 1.0, 1.0), acc)
		_add_collision_box(Vector3(cat_x, 2.21, -3.5), Vector3(6.6, 0.38, 14.2))
		_add_collision_box(Vector3(cat_x, 1.027, 7.55), Vector3(5.2, 0.36, 8.74), Vector3(15.945, 0.0, 0.0))
		# Outer safety guardrail collision along catwalk edge (jumpable if desired, prevents accidental slip-off!)
		_add_collision_box(Vector3(cat_x - side * 3.16, 2.86, -3.5), Vector3(0.18, 0.92, 13.8))

	# 5. STAGE-SPECIFIC TACTICAL COVER (breaks arena template repetition!)
	var cover_glb := "cover_barricade.glb"
	var cover_pts: Array[Vector3] = [
		Vector3(-7.4, 0.0, 4.8), Vector3(7.4, 0.0, 4.8),
		Vector3(-8.8, 0.0, -8.8), Vector3(8.8, 0.0, -8.8),
	]
	match stage_index:
		1:
			# Charger Engine Bay: Tight industrial staggered cover around central approach
			cover_pts = [
				Vector3(-8.2, 0.0, 5.2), Vector3(8.2, 0.0, 5.2),
				Vector3(-5.8, 0.0, -7.2), Vector3(5.8, 0.0, -7.2),
			]
		2:
			# Hive Carrier: Organic chitinous bio-pods instead of steel crates!
			cover_glb = "cover_hive_pod.glb"
			cover_pts = [
				Vector3(-7.2, 0.0, 4.4), Vector3(7.2, 0.0, 4.4),
				Vector3(-9.4, 0.0, -7.6), Vector3(9.4, 0.0, -7.6),
			]
		3:
			# Prism Core: Faceted sapphire-crystal prism cover pylons!
			cover_glb = "cover_prism_pylon.glb"
			cover_pts = [
				Vector3(-7.6, 0.0, 4.8), Vector3(7.6, 0.0, 4.8),
				Vector3(-9.0, 0.0, -8.2), Vector3(9.0, 0.0, -8.2),
			]
		4:
			# Overlord Throne Bridge: Flanking cover on outer flanks leaving central royal obsidian bridge wide open!
			cover_pts = [
				Vector3(-8.8, 0.0, 4.2), Vector3(8.8, 0.0, 4.2),
				Vector3(-10.2, 0.0, -7.8), Vector3(10.2, 0.0, -7.8),
			]

	for cp in cover_pts:
		var yaw := (14.0 if cp.x < 0.0 else -14.0) if stage_index in [0, 1] else 0.0
		if not use_deck5_sanctum:
			_spawn_arch_glb(cover_glb, cp, Vector3(0.0, yaw, 0.0), Vector3.ONE, acc)
		_add_collision_box(cp + Vector3(0.0, 0.80, 0.0), Vector3(3.10, 1.60, 1.92), Vector3(0.0, yaw, 0.0))

	# 6. BESPOKE 2D-FAITHFUL NORTH WALL & CENTERPIECE FOR EACH OF THE 5 SHIPS!
	match stage_index:
		0:
			# DECK 1: THE SENTINEL — Wide Chamfered Panoramic Space Viewport (warship_deck_bg.png!)
			_spawn_arch_glb("viewport_warship.glb", Vector3(0.0, 0.0, -18.2), Vector3.ZERO, Vector3.ONE, acc)
			_build_exterior_space_vista(Color(0.88, 0.96, 1.12), Color(0.24, 0.68, 1.0), Vector3(12.0, -48.0, -108.0))
			# Crisp orbital moonlight streaming cleanly through viewport (low fog wash so planet & stars pop!)
			var vp_spot := SpotLight3D.new()
			vp_spot.position = Vector3(0.0, 7.6, -17.5)
			vp_spot.rotation_degrees = Vector3(-18.0, 180.0, 0.0)
			vp_spot.light_color = Color(0.56, 0.82, 1.0)
			vp_spot.light_energy = 18.0
			vp_spot.light_volumetric_fog_energy = 0.85
			vp_spot.spot_range = 44.0
			vp_spot.spot_angle = 64.0
			add_child(vp_spot)
			if not is_mobile:
				# Crisp red warning beacon glow on side stanchions (warship_deck_bg.png!)
				for bx: float in [-13.8, 13.8]:
					var bl := OmniLight3D.new()
					bl.position = Vector3(bx, 5.2, -11.5)
					bl.light_color = Color(1.0, 0.24, 0.14)
					bl.light_energy = 5.5
					bl.omni_range = 18.0
					add_child(bl)
		1:
			# DECK 2: CRIMSON CHARGER — Monumental 44m Twin-Turbine Engine Bulkhead + Plasma Spiral Reactor (charger_deck_bg.png!)
			# ZERO out-of-place campfires! Pure glowing industrial reactor & rotary turbines!
			_spawn_arch_glb("wall_charger_engine.glb", Vector3(0.0, 0.0, -17.2), Vector3.ZERO, Vector3.ONE, acc)
			var r_light := OmniLight3D.new()
			r_light.position = Vector3(0.0, 6.2, -13.0)
			r_light.light_color = Color(1.0, 0.46, 0.10)
			r_light.light_energy = 26.0
			r_light.omni_range = 42.0
			add_child(r_light)
			_flicker_lights.append(r_light)
			_flicker_base.append(26.0)
			if not is_mobile:
				# Warm industrial heat-vent lights illuminating the twin giant rotary turbine drums!
				for tx: float in [-9.2, 9.2]:
					var tl := OmniLight3D.new()
					tl.position = Vector3(tx, 3.8, -13.6)
					tl.light_color = Color(1.0, 0.34, 0.08)
					tl.light_energy = 12.0
					tl.omni_range = 24.0
					add_child(tl)
		2:
			# DECK 3: HIVE CARRIER — Receding Vaulted Bio-Chitin Tunnel + Alien Brood Pods (100% faithful to hive_deck_bg.png!)
			# NO generic center reactor pillar & NO flat pitch-black rear wall!
			for ti in range(3):
				var tz := -19.2 - float(ti) * 6.8
				var sc_xy := 1.0 - float(ti) * 0.14
				_spawn_arch_glb("arch_hive.glb", Vector3(0.0, 0.0, tz), Vector3.ZERO, Vector3(sc_xy, sc_xy, 0.92), acc)
			# Distant deep glowing violet bio-corridor bulkhead closing the receding tunnel seamlessly (wider than ribs so zero straight edges show!)
			var end_mat := StandardMaterial3D.new()
			end_mat.albedo_color = Color(0.035, 0.012, 0.075)
			end_mat.emission_enabled = true
			end_mat.emission = Color(0.28, 0.06, 0.48)
			end_mat.emission_energy_multiplier = 0.42
			_add_collision_box(Vector3(0.0, 5.6, -37.5), Vector3(48.0, 14.0, 1.0), Vector3.ZERO, end_mat)
			# Tunnel floor continuation so the receding corridor gleams continuously!
			_add_collision_box(Vector3(0.0, -0.5, -27.5), Vector3(36.0, 1.0, 20.0), Vector3.ZERO, _deck_mat)
			# Dramatic violet bio-tunnel backlight sculpting every receding chitin rib!
			var tun_l := OmniLight3D.new()
			tun_l.position = Vector3(0.0, 5.2, -23.5)
			tun_l.light_color = Color(0.84, 0.28, 1.0)
			tun_l.light_energy = 15.0
			tun_l.omni_range = 42.0
			add_child(tun_l)
			for pod_pos: Vector3 in [
				Vector3(-15.8, 2.40, -6.5), Vector3(15.8, 2.40, -6.5),
				Vector3(-14.2, 0.0, -15.5), Vector3(14.2, 0.0, -15.5),
			]:
				var yaw := 28.0 if pod_pos.x < 0.0 else -28.0
				_spawn_arch_glb("prop_hive_pod.glb", pod_pos, Vector3(0.0, yaw, 0.0), Vector3.ONE * 0.88, acc)
		3:
			# DECK 4: PRISM CORE — Monumental Octagonal Golden Solar Bulkhead + Non-Clipping Faceted PBR Crystal Clusters (prism_deck_bg.png!)
			_add_collision_box(Vector3(0.0, 5.6, -18.8), Vector3(46.0, 11.6, 1.2), Vector3.ZERO, _shell_mat)
			_spawn_arch_glb("center_prism_sanctum.glb", Vector3(0.0, 0.0, -16.8), Vector3.ZERO, Vector3.ONE, acc)
			_add_collision_box(Vector3(0.0, 4.0, -16.5), Vector3(9.6, 8.0, 3.2))
			# Faceted PBR crystal clusters mounted CLEANLY into upper outer wall sockets behind catwalks (ZERO railing/floor clipping!)
			var crys_specs: Array[Array] = [
				[Vector3(-20.4, 4.2, -10.2), Vector3(0.0, 24.0, -28.0), Vector3.ONE * 1.48],
				[Vector3( 20.4, 4.2, -10.2), Vector3(0.0, -24.0, 28.0), Vector3.ONE * 1.48],
				[Vector3(-20.6, 5.8, -2.6),  Vector3(0.0, 16.0, -34.0), Vector3.ONE * 1.38],
				[Vector3( 20.6, 5.8, -2.6),  Vector3(0.0, -16.0, 34.0), Vector3.ONE * 1.38],
				[Vector3(-20.4, 4.4, 5.0),   Vector3(0.0, 12.0, -24.0), Vector3.ONE * 1.22],
				[Vector3( 20.4, 4.4, 5.0),   Vector3(0.0, -12.0, 24.0), Vector3.ONE * 1.22],
			]
			for cs in crys_specs:
				_spawn_arch_glb("prop_crystal_cluster.glb", cs[0], cs[1], cs[2], acc)
			var gold_l := OmniLight3D.new()
			gold_l.position = Vector3(0.0, 5.6, -12.8)
			gold_l.light_color = Color(1.0, 0.80, 0.28)
			gold_l.light_energy = 20.0
			gold_l.omni_range = 40.0
			add_child(gold_l)
			if not is_mobile:
				for side_c: float in [-1.0, 1.0]:
					var cl := OmniLight3D.new()
					cl.position = Vector3(side_c * 16.2, 5.8, -8.5)
					cl.light_color = Color(0.14, 0.90, 1.0) if side_c < 0.0 else Color(0.96, 0.28, 0.94)
					cl.light_energy = 11.0
					cl.omni_range = 28.0
					add_child(cl)
		4:
			# DECK 5: APEX OVERLORD — Monolithic 2K-PBR Obsidian Cathedral Sanctum + Relativistic Black Hole Cosmic Vista!
			if not use_deck5_sanctum:
				_spawn_arch_glb("viewport_overlord_dome.glb", Vector3(0.0, 0.0, -18.0), Vector3.ZERO, Vector3.ONE, acc)
				_spawn_arch_glb("bridge_overlord.glb", Vector3(0.0, 0.0, 1.8), Vector3.ZERO, Vector3.ONE, acc)
				_spawn_arch_glb("center_overlord_throne.glb", Vector3(0.0, 0.0, -11.5), Vector3.ZERO, Vector3.ONE, acc)
			_build_deck5_cosmic_vista()
			# Exact flush walkability deck + smooth gentle entry slopes matching monolithic sanctum bridge
			_add_collision_box(Vector3(0.0, 0.07, 1.8), Vector3(7.6, 0.14, 16.0))
			_add_collision_box(Vector3(0.0, 0.04, 10.1), Vector3(7.6, 0.10, 0.90), Vector3(9.0, 0.0, 0.0))
			_add_collision_box(Vector3(0.0, 0.04, -6.5), Vector3(7.6, 0.10, 0.90), Vector3(-9.0, 0.0, 0.0))
			# Dramatic cool-blue cosmic accretion spotlight carving subtle volumetric god rays IN through the North cathedral arch!
			var cosmic_shaft := SpotLight3D.new()
			cosmic_shaft.position = Vector3(-11.0, 17.5, -24.0)
			cosmic_shaft.look_at_from_position(cosmic_shaft.position, Vector3(0.8, 1.4, -5.0), Vector3.UP)
			cosmic_shaft.light_color = Color(0.52, 0.78, 1.0)
			cosmic_shaft.light_energy = 28.0
			cosmic_shaft.light_volumetric_fog_energy = 1.25
			cosmic_shaft.spot_range = 56.0
			cosmic_shaft.spot_angle = 48.0
			cosmic_shaft.spot_attenuation = 0.72
			cosmic_shaft.shadow_enabled = not is_mobile
			add_child(cosmic_shaft)
			# Focused warm volcanic rim-key spotlight sculpting the Sovereign Commander's forged Damascus armor & throne!
			var throne_key := SpotLight3D.new()
			throne_key.position = Vector3(5.2, 11.2, -2.0)
			throne_key.look_at_from_position(throne_key.position, Vector3(0.0, 1.8, -10.8), Vector3.UP)
			throne_key.light_color = Color(1.0, 0.54, 0.18)
			throne_key.light_energy = 28.0
			throne_key.light_volumetric_fog_energy = 1.15
			throne_key.spot_range = 32.0
			throne_key.spot_angle = 42.0
			throne_key.shadow_enabled = not is_mobile
			add_child(throne_key)
			# Stepped dais walkability colliders
			_add_collision_box(Vector3(0.0, 0.18, -11.5), Vector3(11.0, 0.36, 11.0))
			_add_collision_box(Vector3(0.0, 0.54, -11.5), Vector3(8.6, 0.36, 8.6))
			_add_collision_box(Vector3(0.0, 0.90, -11.5), Vector3(6.4, 0.36, 6.4))
			_add_collision_box(Vector3(0.0, 3.6, -13.1), Vector3(3.2, 5.6, 1.6))
			# Flanking Spiked Magma Brazier Pillars with Roaring Blackbody Fire + Rising Dark Smoke!
			for sx: float in [-7.6, 7.6]:
				if not use_deck5_sanctum:
					_spawn_arch_glb("prop_magma_pillar.glb", Vector3(sx, 0.0, -13.2), Vector3.ZERO, Vector3.ONE, acc)
				_add_collision_box(Vector3(sx, 2.8, -13.2), Vector3(2.1, 5.6, 2.1))
				_spawn_brazier_fire_fx(Vector3(sx, 5.95, -13.2), 1.05)
				if not is_mobile:
					var fl := OmniLight3D.new()
					fl.position = Vector3(sx, 6.7, -12.6)
					fl.light_color = Color(1.0, 0.42, 0.08)
					fl.light_energy = 24.0
					fl.light_volumetric_fog_energy = 0.85
					fl.omni_range = 28.0
					add_child(fl)
					_flicker_lights.append(fl)
					_flicker_base.append(24.0)
			# Outer towering secondary cathedral braziers (Desktop ULTRA/HIGH!)
			if not is_mobile and use_deck5_sanctum:
				for sx: float in [-11.4, 11.4]:
					_spawn_brazier_fire_fx(Vector3(sx, 7.65, -15.6), 1.18)


func _build_exterior_space_vista(planet_tint: Color, atmo_col: Color, planet_pos: Vector3 = Vector3(12.0, -48.0, -108.0)) -> void:
	var pm := SphereMesh.new()
	pm.radius = 78.0
	pm.height = 156.0
	pm.radial_segments = 56
	pm.rings = 28
	var pmat := ShaderMaterial.new()
	pmat.shader = load("res://shaders/orbital_planet.gdshader")
	var ptex := ResourceLoader.load("res://assets/textures/orbital_planet_albedo.webp") as Texture2D
	if ptex != null:
		pmat.set_shader_parameter("planet_tex", ptex)
	pmat.set_shader_parameter("sector_tint", planet_tint)
	pmat.set_shader_parameter("atmo_blue", atmo_col)
	pmat.set_shader_parameter("sun_dir", Vector3(0.32, 0.58, 0.74).normalized())
	var pmi := MeshInstance3D.new()
	pmi.mesh = pm
	pmi.material_override = pmat
	pmi.position = planet_pos
	add_child(pmi)

	var am := SphereMesh.new()
	am.radius = 80.5
	am.height = 161.0
	am.radial_segments = 48
	am.rings = 24
	var amat := ShaderMaterial.new()
	amat.shader = load("res://shaders/orbital_atmosphere.gdshader")
	amat.set_shader_parameter("atmo_color", atmo_col)
	amat.set_shader_parameter("sun_dir", Vector3(0.32, 0.58, 0.74).normalized())
	var ami := MeshInstance3D.new()
	ami.mesh = am
	ami.material_override = amat
	ami.position = planet_pos
	add_child(ami)


func _build_deck5_cosmic_vista() -> void:
	# 1. High-contrast Volcanic Planet deeply shadowed (45% terminator!) far behind the Black Hole (ZERO plane intersection!)
	var pm := SphereMesh.new()
	pm.radius = 90.0
	pm.height = 180.0
	pm.radial_segments = 64
	pm.rings = 32
	var pmat := ShaderMaterial.new()
	pmat.shader = load("res://shaders/orbital_planet.gdshader")
	var ptex := ResourceLoader.load("res://assets/textures/orbital_planet_albedo.webp") as Texture2D
	if ptex != null:
		pmat.set_shader_parameter("planet_tex", ptex)
	pmat.set_shader_parameter("sector_tint", Color(1.10, 0.46, 0.26))
	pmat.set_shader_parameter("atmo_blue", Color(1.0, 0.38, 0.10))
	var dramatic_sun := Vector3(-0.62, 0.36, 0.32).normalized()
	pmat.set_shader_parameter("sun_dir", dramatic_sun)
	var pmi := MeshInstance3D.new()
	pmi.mesh = pm
	pmi.material_override = pmat
	pmi.position = Vector3(26.0, -78.0, -210.0)
	add_child(pmi)

	var am := SphereMesh.new()
	am.radius = 93.0
	am.height = 186.0
	am.radial_segments = 48
	am.rings = 24
	var amat := ShaderMaterial.new()
	amat.shader = load("res://shaders/orbital_atmosphere.gdshader")
	amat.set_shader_parameter("atmo_color", Color(1.0, 0.40, 0.12))
	amat.set_shader_parameter("sun_dir", dramatic_sun)
	var ami := MeshInstance3D.new()
	ami.mesh = am
	ami.material_override = amat
	ami.position = pmi.position
	add_child(ami)

	# 2. Colossal Relativistic Black Hole + Lensed Curved Starfield + Swirling Plasma Accretion Disk
	#    Positioned strictly IN FRONT of & ABOVE the volcanic planet horizon (ZERO Z-clipping ever!)
	var bh_shader := ResourceLoader.load("res://shaders/black_hole_accretion.gdshader") as Shader
	if bh_shader != null:
		var qm := QuadMesh.new()
		qm.size = Vector2(72.0, 72.0)
		var bh_mat := ShaderMaterial.new()
		bh_mat.shader = bh_shader
		bh_mat.render_priority = -2
		var bh_mi := MeshInstance3D.new()
		bh_mi.mesh = qm
		bh_mi.material_override = bh_mat
		bh_mi.position = Vector3(-11.5, 22.5, -104.0)
		bh_mi.rotation_degrees = Vector3(4.0, 8.0, 0.0)
		bh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bh_mi)


func _configure_deck5_volumetric_fog() -> void:
	if stage_index != 4 or GraphicsSettings.current_preset == GraphicsSettings.Preset.MOBILE:
		return
	var vp := get_viewport()
	if vp == null or vp.world_3d == null or vp.world_3d.environment == null:
		return
	var env := vp.world_3d.environment
	_saved_env = env
	_saved_vfog_enabled = env.volumetric_fog_enabled
	_saved_vfog_density = env.volumetric_fog_density
	_saved_vfog_albedo = env.volumetric_fog_albedo
	_saved_vfog_emission = env.volumetric_fog_emission
	_saved_vfog_aniso = env.volumetric_fog_anisotropy
	_saved_vfog_ambient = env.volumetric_fog_ambient_inject

	# Crisp cinema VolumetricFog: deep charcoal-indigo scatter, ZERO milky washout,
	# obsidian throne & braziers preserve rich blacks while directional light shafts glow subtly!
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0018
	env.volumetric_fog_albedo = Color(0.11, 0.15, 0.24)
	env.volumetric_fog_emission = Color(0.0, 0.0, 0.0)
	env.volumetric_fog_emission_energy = 0.0
	env.volumetric_fog_anisotropy = 0.76
	env.volumetric_fog_length = 44.0
	env.volumetric_fog_ambient_inject = 0.02
	env.volumetric_fog_sky_affect = 0.22


func _build_lighting_and_vfx(theme: Dictionary) -> void:
	var is_mobile := (GraphicsSettings.current_preset == GraphicsSettings.Preset.MOBILE)

	# 1. Interior ReflectionProbe (Desktop ULTRA/HIGH only — skipped on MOBILE for locked 60 FPS!)
	if not is_mobile:
		var probe := ReflectionProbe.new()
		probe.position = Vector3(0.0, 7.5 if stage_index == 4 else 5.2, 0.0)
		probe.size = Vector3(48.0, 22.0 if stage_index == 4 else 14.0, 42.0)
		probe.interior = true
		probe.box_projection = true
		probe.intensity = 1.25 if stage_index == 4 else 1.15
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		probe.ambient_color = (theme["ambient"] as Color) * (0.18 if stage_index == 4 else 0.45)
		probe.ambient_color_energy = 0.24 if stage_index == 4 else 0.72
		add_child(probe)

	call_deferred("_configure_deck5_volumetric_fog")

	# 2. Primary Overhead Volumetric Key SpotLight3D (casts sharp PCF shadows on ULTRA/HIGH!)
	_key_spot = SpotLight3D.new()
	_key_spot.position = Vector3(0.0, 15.8 if stage_index == 4 else 10.2, 2.2)
	_key_spot.rotation_degrees = Vector3(-76.0, 0.0, 0.0)
	_key_spot.light_color = Color(0.58, 0.76, 1.0) if stage_index == 4 else Color(0.94, 0.97, 1.0).lerp(theme["accent"], 0.14)
	_key_spot.light_energy = 12.0 if stage_index == 4 else 20.0
	_key_spot.light_volumetric_fog_energy = 0.75 if stage_index == 4 else 1.8
	_key_spot.spot_range = 52.0 if stage_index == 4 else 46.0
	_key_spot.spot_angle = 72.0 if stage_index == 4 else 78.0
	_key_spot.spot_attenuation = 0.72
	_key_spot.shadow_enabled = not is_mobile
	add_child(_key_spot)

	# Secondary north accent spotlight framing the north deck focal zone!
	if stage_index != 4:
		var north_spot := SpotLight3D.new()
		north_spot.position = Vector3(0.0, 10.2, -9.0)
		north_spot.rotation_degrees = Vector3(-84.0, 0.0, 0.0)
		north_spot.light_color = theme["accent"].lerp(Color.WHITE, 0.25)
		north_spot.light_energy = 16.0
		north_spot.light_volumetric_fog_energy = 1.8
		north_spot.spot_range = 36.0
		north_spot.spot_angle = 74.0
		north_spot.spot_attenuation = 0.78
		add_child(north_spot)

	# Desktop-only side-aisle atmospheric fill lights (skipped on MOBILE; restrained cool rim on Deck 5 for dramatic contrast!)
	if not is_mobile:
		for lx: float in [-15.2, 15.2]:
			for lz: float in [-8.5, 5.2]:
				var sl := OmniLight3D.new()
				sl.position = Vector3(lx, 8.2 if stage_index == 4 else 6.8, lz)
				sl.light_color = theme["ambient"]
				sl.light_energy = 4.6 if stage_index == 4 else 8.2
				sl.light_volumetric_fog_energy = 1.4 if stage_index == 4 else 1.2
				sl.omni_range = 28.0
				add_child(sl)

	# 3. Stage-Themed Ambient GPU Particle Atmosphere
	if not is_mobile and DisplayServer.get_name() != "headless":
		_spawn_ambient_particles(theme)


func _spawn_brazier_fire_fx(pos: Vector3, scale_mult: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var is_mobile := (GraphicsSettings.current_preset == GraphicsSettings.Preset.MOBILE)
	# 1. Blackbody Alpha-Blended Volcanic Flames (vivid turbulent orange/crimson tongues, NEVER white bulb!)
	var fp := GPUParticles3D.new()
	fp.position = pos
	fp.amount = 14 if is_mobile else 30
	fp.lifetime = 0.90
	fp.preprocess = 1.0
	fp.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 8, 6))

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.42 * scale_mult
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 16.0
	pm.initial_velocity_min = 1.6 * scale_mult
	pm.initial_velocity_max = 3.6 * scale_mult
	pm.gravity = Vector3(0.0, 1.6, 0.0)
	pm.scale_min = 0.72 * scale_mult
	pm.scale_max = 1.35 * scale_mult
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.70))
	sc.add_point(Vector2(0.30, 1.10))
	sc.add_point(Vector2(1.0, 0.22))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var gr := Gradient.new()
	gr.colors = PackedColorArray([
		Color(1.0, 0.94, 0.65, 0.96),
		Color(1.0, 0.42, 0.04, 0.90),
		Color(0.68, 0.08, 0.02, 0.55),
		Color(0.14, 0.04, 0.03, 0.0),
	])
	gr.offsets = PackedFloat32Array([0.0, 0.30, 0.72, 1.0])
	var grt := GradientTexture1D.new()
	grt.gradient = gr
	pm.color_ramp = grt
	fp.process_material = pm

	var fmat := ShaderMaterial.new()
	fmat.shader = load("res://shaders/volumetric_fire_billboard.gdshader")
	fmat.set_shader_parameter("tint_core", Color(1.0, 0.96, 0.74))
	fmat.set_shader_parameter("tint_mid", Color(1.0, 0.42, 0.03))
	fmat.set_shader_parameter("tint_edge", Color(0.52, 0.06, 0.01))
	fmat.set_shader_parameter("intensity", 3.2)
	fmat.set_shader_parameter("rise_speed", 3.6)
	fmat.set_shader_parameter("noise_scale", 3.8)

	var q := QuadMesh.new()
	q.size = Vector2(1.30, 1.68)
	q.material = fmat
	fp.draw_pass_1 = q
	fp.emitting = true
	add_child(fp)

	# 2. Dark Rising Brazier Smoke Wisps + Hot Embers (Desktop only)
	if not is_mobile:
		var sp := GPUParticles3D.new()
		sp.position = pos + Vector3(0.0, 1.4, 0.0)
		sp.amount = 14
		sp.lifetime = 1.9
		sp.preprocess = 1.4
		sp.visibility_aabb = fp.visibility_aabb
		var spm := ParticleProcessMaterial.new()
		spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		spm.emission_sphere_radius = 0.45 * scale_mult
		spm.direction = Vector3(0.0, 1.0, 0.0)
		spm.spread = 24.0
		spm.initial_velocity_min = 1.2
		spm.initial_velocity_max = 2.4
		spm.scale_min = 1.15 * scale_mult
		spm.scale_max = 2.10 * scale_mult
		var sgr := Gradient.new()
		sgr.colors = PackedColorArray([Color(0.55, 0.42, 0.36, 0.0), Color(0.28, 0.24, 0.26, 0.42), Color(0.10, 0.10, 0.12, 0.0)])
		sgr.offsets = PackedFloat32Array([0.0, 0.32, 1.0])
		var sgt := GradientTexture1D.new()
		sgt.gradient = sgr
		spm.color_ramp = sgt
		sp.process_material = spm
		var smat := ShaderMaterial.new()
		smat.shader = load("res://shaders/volumetric_smoke_billboard.gdshader")
		smat.set_shader_parameter("smoke_dark", Color(0.04, 0.04, 0.05))
		smat.set_shader_parameter("smoke_lit", Color(0.24, 0.10, 0.04))
		smat.set_shader_parameter("opacity_scale", 0.56)
		var sq := QuadMesh.new()
		sq.size = Vector2(1.5, 1.5)
		sq.material = smat
		sp.draw_pass_1 = sq
		sp.emitting = true
		add_child(sp)


func _spawn_ambient_particles(theme: Dictionary) -> void:
	var ap := GPUParticles3D.new()
	ap.position = Vector3(0.0, 3.2, -2.0)
	ap.amount = 54
	ap.lifetime = 4.5
	ap.preprocess = 3.0
	ap.visibility_aabb = AABB(Vector3(-24, -4, -20), Vector3(48, 14, 40))

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(19.0, 4.0, 15.0)
	pm.direction = Vector3(0.0, 1.0, 0.15)
	pm.spread = 45.0
	pm.initial_velocity_min = 0.45
	pm.initial_velocity_max = 1.55 if stage_index in [1, 4] else 0.90
	pm.gravity = Vector3(0.0, 0.30 if stage_index in [1, 4] else 0.08, 0.0)
	pm.scale_min = 0.05
	pm.scale_max = 0.12
	var gr := Gradient.new()
	var acc: Color = theme["accent"]
	gr.colors = PackedColorArray([
		Color(acc.r, acc.g, acc.b, 0.0),
		acc.lerp(Color.WHITE, 0.35),
		Color(acc.r, acc.g, acc.b, 0.0),
	])
	gr.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var grt := GradientTexture1D.new()
	grt.gradient = gr
	pm.color_ramp = grt
	ap.process_material = pm

	var m := QuadMesh.new()
	m.size = Vector2(0.12, 0.12)
	var orb_grad := Gradient.new()
	orb_grad.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.45), Color(1.0, 1.0, 1.0, 0.0)])
	orb_grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	var orb_tex := GradientTexture2D.new()
	orb_tex.gradient = orb_grad
	orb_tex.fill = GradientTexture2D.FILL_RADIAL
	orb_tex.fill_from = Vector2(0.5, 0.5)
	orb_tex.fill_to = Vector2(0.5, 0.0)
	orb_tex.width = 32
	orb_tex.height = 32
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = orb_tex
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission = acc
	mat.emission_energy_multiplier = 3.2
	m.material = mat
	ap.draw_pass_1 = m
	ap.emitting = true
	add_child(ap)


func _spawn_player() -> void:
	player = BoardingPlayer3D.new()
	player.position = Vector3(0.0, 0.15, 12.2)
	add_child(player)
	player.reset_physics_interpolation()
	player.health_changed.connect(_on_player_hp_changed)
	player.crit_window_changed.connect(_on_crit_window_changed)
	player.crit_landed.connect(_on_crit_landed)
	player.hit_landed.connect(_on_hit_landed)
	player.died.connect(_on_player_died)
	if player.get_camera() != null:
		player.get_camera().current = true


func _spawn_enemy_roster(theme: Dictionary) -> void:
	var hp_bonus := next_boss_idx * 2
	var t_count := int(theme["troopers"])
	var e_count := int(theme["elites"])
	var j_count := int(theme["jetpacks"])

	# Closer, heroically framed tactical combat formations (clear of Dais Step 1 on Deck 5!)
	var trooper_pts: Array[Vector3] = [
		Vector3(-8.4, 0.15, 0.8), Vector3(8.4, 0.15, 0.8),
		Vector3(-4.6, 0.15, -4.4), Vector3(4.6, 0.15, -4.4),
		Vector3(0.0, 0.15, -2.6),
	]
	var elite_pts: Array[Vector3] = [
		Vector3(0.0, 1.25 if stage_index == 4 else 0.15, -10.2 if stage_index == 4 else -7.4),
		Vector3(-7.4 if stage_index == 4 else -9.6, 0.15, -9.8 if stage_index == 4 else -10.2),
		Vector3( 7.4 if stage_index == 4 else  9.6, 0.15, -9.8 if stage_index == 4 else -10.2),
	]
	var jet_pts: Array[Vector3] = [
		Vector3(-12.5, 4.4, -2.8), Vector3(12.5, 4.4, -2.8),
	]

	enemies_remaining = 0
	for i in range(t_count):
		_spawn_one_enemy(BoardingEnemy3D.Kind.TROOPER, hp_bonus, trooper_pts[i % trooper_pts.size()], theme["accent"], false)
	for i in range(e_count):
		var is_cmd := (stage_index == 4 and i == 0)
		_spawn_one_enemy(BoardingEnemy3D.Kind.ELITE, hp_bonus, elite_pts[i % elite_pts.size()], theme["accent"], is_cmd)
	for i in range(j_count):
		_spawn_one_enemy(BoardingEnemy3D.Kind.JETPACK, hp_bonus, jet_pts[i % jet_pts.size()], theme["accent"], false)


func _spawn_one_enemy(k: int, hp_bonus: int, pos: Vector3, accent: Color, is_cmd: bool) -> void:
	var e := BoardingEnemy3D.new()
	e.setup(k, hp_bonus, player, accent, is_cmd)
	e.position = pos
	e.defeated.connect(_on_enemy_defeated)
	if is_cmd:
		_commander_ref = e
		e.health_changed.connect(_on_commander_hp_changed)
	add_child(e)
	e.reset_physics_interpolation()
	enemies_remaining += 1


func _build_boarding_hud(theme: Dictionary) -> void:
	# Layer 9 sits strictly below Main3D's HUD (10) and ModalLayer (25) so Pause & Fade ALWAYS cover Boarding HUD!
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 9
	add_child(_hud_layer)

	var root := Control.new()
	root.theme = UITheme3D.get_theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)

	var acc: Color = theme["accent"]

	# Top-Left Dark-Glass Tactical Deck & Suit Armor Pill
	_tl_pill = PanelContainer.new()
	_tl_pill.add_theme_stylebox_override("panel", UITheme3D.make_hud_pill_style(acc, 3, 0))
	root.add_child(_tl_pill)

	var tl_box := VBoxContainer.new()
	tl_box.add_theme_constant_override("separation", 4)
	_tl_pill.add_child(tl_box)

	_deck_lbl = Label.new()
	_deck_lbl.add_theme_font_size_override("font_size", 19)
	_deck_lbl.add_theme_color_override("font_color", acc.lerp(Color.WHITE, 0.22))
	tl_box.add_child(_deck_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.add_theme_font_size_override("font_size", 12)
	_sub_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98, 0.90))
	tl_box.add_child(_sub_lbl)

	_hp_lbl = Label.new()
	_hp_lbl.add_theme_font_size_override("font_size", 13)
	tl_box.add_child(_hp_lbl)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(238, 10)
	_hp_bar.max_value = BoardingPlayer3D.MAX_HP
	_hp_bar.value = BoardingPlayer3D.MAX_HP
	_hp_bar.show_percentage = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.92, 1.0)
	sb.set_corner_radius_all(2)
	_hp_bar.add_theme_stylebox_override("fill", sb)
	tl_box.add_child(_hp_bar)

	_crit_lbl = Label.new()
	_crit_lbl.add_theme_font_size_override("font_size", 13)
	_crit_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.22))
	_crit_lbl.visible = false
	tl_box.add_child(_crit_lbl)

	# Top-Right Dark-Glass Hostiles Pill
	_tr_pill = PanelContainer.new()
	_tr_pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_tr_pill.add_theme_stylebox_override("panel", UITheme3D.make_hud_pill_style(Color(1.0, 0.44, 0.20), 0, 3))
	root.add_child(_tr_pill)

	_hostiles_lbl = Label.new()
	_hostiles_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hostiles_lbl.add_theme_font_size_override("font_size", 20)
	_hostiles_lbl.add_theme_color_override("font_color", Color(1.0, 0.56, 0.28))
	_tr_pill.add_child(_hostiles_lbl)

	# Top-Center Dark-Glass Sovereign Commander Health Pill (Stage 5)
	if stage_index == 4 and is_instance_valid(_commander_ref):
		_cmd_boss_pill = PanelContainer.new()
		_cmd_boss_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_cmd_boss_pill.add_theme_stylebox_override("panel", UITheme3D.make_hud_pill_style(Color(1.0, 0.34, 0.08), 0, 0))
		root.add_child(_cmd_boss_pill)

		var cmd_box := VBoxContainer.new()
		cmd_box.add_theme_constant_override("separation", 5)
		_cmd_boss_pill.add_child(cmd_box)

		_cmd_boss_lbl = Label.new()
		_cmd_boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_cmd_boss_lbl.add_theme_font_size_override("font_size", 14)
		_cmd_boss_lbl.add_theme_color_override("font_color", Color(1.0, 0.70, 0.32))
		cmd_box.add_child(_cmd_boss_lbl)

		_cmd_boss_bar = ProgressBar.new()
		_cmd_boss_bar.custom_minimum_size = Vector2(460, 10)
		_cmd_boss_bar.max_value = _commander_ref.max_hp
		_cmd_boss_bar.value = _commander_ref.hp
		_cmd_boss_bar.show_percentage = false
		var bfill := StyleBoxFlat.new()
		bfill.bg_color = Color(1.0, 0.30, 0.08)
		bfill.set_corner_radius_all(2)
		_cmd_boss_bar.add_theme_stylebox_override("fill", bfill)
		cmd_box.add_child(_cmd_boss_bar)

	# Compact Bottom Control Hint (4.8 resize_font_to_fit w/ explicit min/max bounds, softly dims after 6.5s!)
	_controls_lbl = Label.new()
	_controls_lbl.anchor_left = 0.14
	_controls_lbl.anchor_right = 0.86
	_controls_lbl.anchor_top = 1.0
	_controls_lbl.anchor_bottom = 1.0
	_controls_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_controls_lbl.add_theme_font_size_override("font_size", 13)
	_controls_lbl.add_theme_color_override("font_color", Color(0.88, 0.94, 1.0, 0.82))
	_controls_lbl.resize_font_to_fit = true
	_controls_lbl.minimum_font_size = 10
	_controls_lbl.maximum_font_size = 13
	root.add_child(_controls_lbl)

	_popup_lbl = Label.new()
	_popup_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_popup_lbl.offset_left = -160
	_popup_lbl.offset_top = -100
	_popup_lbl.offset_right = 160
	_popup_lbl.offset_bottom = -48
	_popup_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_popup_lbl.add_theme_font_size_override("font_size", 34)
	_popup_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.18))
	_popup_lbl.visible = false
	root.add_child(_popup_lbl)

	_banner_lbl = Label.new()
	_banner_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_banner_lbl.offset_left = -440
	_banner_lbl.offset_top = -36
	_banner_lbl.offset_right = 440
	_banner_lbl.offset_bottom = 36
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.add_theme_font_size_override("font_size", 34)
	_banner_lbl.add_theme_color_override("font_color", Color(0.24, 1.0, 0.65))
	_banner_lbl.resize_font_to_fit = true
	_banner_lbl.minimum_font_size = 16
	_banner_lbl.maximum_font_size = 36
	_banner_lbl.visible = false
	root.add_child(_banner_lbl)

	_apply_hud_safe_margins()
	_refresh_hud_text()


func _apply_hud_safe_margins() -> void:
	var safe := UITheme3D.get_safe_margins(get_viewport())
	var l_pad := 24.0 + float(safe["left"])
	var t_pad := 18.0 + float(safe["top"])
	var r_pad := 24.0 + float(safe["right"])
	var b_pad := 14.0 + float(safe["bottom"])
	if _tl_pill != null:
		_tl_pill.offset_left = l_pad
		_tl_pill.offset_top = t_pad
	if _tr_pill != null:
		var touch_shift := 74.0 if (TouchControls != null and TouchControls.is_touch_active()) else 0.0
		_tr_pill.offset_left = -210.0 - r_pad - touch_shift
		_tr_pill.offset_top = t_pad
		_tr_pill.offset_right = -r_pad - touch_shift
	if _cmd_boss_pill != null:
		_cmd_boss_pill.offset_left = -246.0
		_cmd_boss_pill.offset_top = t_pad
		_cmd_boss_pill.offset_right = 246.0
	if _controls_lbl != null:
		_controls_lbl.offset_top = -30.0 - b_pad
		_controls_lbl.offset_bottom = -b_pad


func _refresh_hud_text() -> void:
	if _deck_lbl == null:
		return
	var theme := STAGE_THEMES[stage_index]
	_deck_lbl.text = Locale.t("deck_title") % String(theme["name"])
	_sub_lbl.text = Locale.t(String(theme["sub_key"]))
	var cur_hp := player.hp if player != null else BoardingPlayer3D.MAX_HP
	_hp_lbl.text = Locale.t("suit_fraction") % [cur_hp, BoardingPlayer3D.MAX_HP]
	_hp_bar.value = cur_hp
	_crit_lbl.text = Locale.t("crit_ready")
	_hostiles_lbl.text = Locale.t("hostiles_left") % enemies_remaining
	_controls_lbl.text = Locale.t("boarding_controls_touch") if TouchControls.is_touch_active() else Locale.t("boarding_controls")
	if _cmd_boss_lbl != null:
		_cmd_boss_lbl.text = Locale.t("commander_title")


func _process(delta: float) -> void:
	if _spin_node != null:
		_spin_node.rotate_y(delta * 0.45)
	if not _flicker_lights.is_empty():
		var t_s := float(Time.get_ticks_msec()) * 0.008
		for i in range(_flicker_lights.size()):
			if is_instance_valid(_flicker_lights[i]):
				var fl := 0.90 + 0.10 * sin(t_s * (1.7 + float(i) * 0.6)) + 0.05 * cos(t_s * 4.3 + float(i))
				_flicker_lights[i].light_energy = _flicker_base[i] * fl
	if _popup_left > 0.0:
		_popup_left = maxf(0.0, _popup_left - delta)
		if _popup_left <= 0.0 and _popup_lbl != null:
			_popup_lbl.visible = false
	if _controls_fade_timer > 0.0 and _controls_lbl != null:
		_controls_fade_timer -= delta
		if _controls_fade_timer < 1.5:
			_controls_lbl.modulate.a = lerpf(0.34, 0.85, clampf(_controls_fade_timer / 1.5, 0.0, 1.0))


func _on_player_hp_changed(new_hp: int, max_hp_val: int) -> void:
	if _hp_bar != null:
		_hp_bar.max_value = max_hp_val
		_hp_bar.value = new_hp
	if _hp_lbl != null:
		_hp_lbl.text = Locale.t("suit_fraction") % [new_hp, max_hp_val]


func _on_crit_window_changed(active: bool) -> void:
	if _crit_lbl != null:
		_crit_lbl.visible = active


func _on_crit_landed(_world_pos: Vector3, _dmg: int) -> void:
	# Floating world-anchored "CRIT -N!" popup is rendered cleanly by _on_hit_landed (avoids double stacked text!)
	pass


func _on_hit_landed(world_pos: Vector3, dmg: int, is_crit: bool) -> void:
	if _hud_layer == null or player == null or DisplayServer.get_name() == "headless":
		return
	var cam := player.get_camera()
	if cam == null or cam.is_position_behind(world_pos):
		return
	var sp := cam.unproject_position(world_pos)
	var lbl := Label.new()
	lbl.theme = UITheme3D.get_theme()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = ("CRIT -%d!" % dmg) if is_crit else ("-%d" % dmg)
	lbl.add_theme_font_size_override("font_size", 24 if is_crit else 19)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.22) if is_crit else Color(1.0, 0.96, 0.92))
	lbl.position = sp + Vector2(randf_range(-18.0, 18.0) - 24.0, -18.0)
	_hud_layer.add_child(lbl)
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 46.0, 0.56).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.56).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(lbl.queue_free)


func _on_commander_hp_changed(cur_hp: int, max_hp_val: int) -> void:
	if _cmd_boss_bar != null:
		_cmd_boss_bar.max_value = max_hp_val
		_cmd_boss_bar.value = cur_hp
	if cur_hp <= 0 and _cmd_boss_pill != null:
		_cmd_boss_pill.visible = false


func _on_enemy_defeated(_enemy_node: Node3D) -> void:
	enemies_remaining = maxi(0, enemies_remaining - 1)
	_kills_since_heal += 1
	if _kills_since_heal >= 3 and player != null:
		_kills_since_heal = 0
		if player.heal(1) and _popup_lbl != null:
			_popup_lbl.text = Locale.t("suit_repaired")
			_popup_lbl.visible = true
			_popup_left = 0.90
	if _explosion_sfx != null:
		_explosion_sfx.pitch_scale = randf_range(0.90, 1.15)
		_explosion_sfx.play()
	if _hostiles_lbl != null:
		_hostiles_lbl.text = Locale.t("hostiles_left") % enemies_remaining
	if enemies_remaining <= 0 and not _resolved:
		_finish_boarding(true)


func _on_player_died() -> void:
	if not _resolved:
		_finish_boarding(false)


func _finish_boarding(victory: bool) -> void:
	_resolved = true
	if player != null:
		player.is_controls_enabled = false
		if victory:
			player._invuln_left = 99.0
	if victory and get_tree() != null:
		for proj in get_tree().get_nodes_in_group("boarding_projectiles"):
			if is_instance_valid(proj):
				proj.queue_free()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _banner_lbl != null:
		_banner_lbl.text = Locale.t("deck_cleared") if victory else Locale.t("boarding_failed")
		_banner_lbl.add_theme_color_override("font_color", Color(0.24, 1.0, 0.65) if victory else Color(1.0, 0.28, 0.20))
		_banner_lbl.visible = true
	_emit_after_delay(victory)


func _emit_after_delay(victory: bool) -> void:
	var wait_s := 0.05 if DisplayServer.get_name() == "headless" else (1.8 if victory else 1.4)
	# process_always = false prevents pause/transition deadlock if player pauses during victory banner!
	await get_tree().create_timer(wait_s, false).timeout
	if not is_inside_tree():
		return
	boarding_finished.emit(victory)
