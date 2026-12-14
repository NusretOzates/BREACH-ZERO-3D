extends Node3D
## BREACH ZERO 3D — Full-Parity Orbital Space Combat & 3D Interior Boarding Controller.
## - Photorealistic NASA Blue Marble planet, Hubble deep-space starfield, & sweeping Capital Armada
## - Complete 2D progression parity: 5 Space Sectors, 4 Mini-Bosses, 5 Bosses w/ .ogv intros & Phase 2,
##   5 Third-Person Over-the-Shoulder 3D Boarding Decks, Wreck Destruction FX, Loop Victory Modal,
##   6 Boss Upgrade Cards, Ship Evolution T1 -> T6, 3 Pickups, Best Score & Settings Persistence,
##   EN/TR Localization, Ultra/High/Mobile Quality Presets, and 7-track Dynamic Music Routing!

const SAVE_PATH := "user://save.cfg"
const SETTINGS_PATH := "user://settings.cfg"

const BOSS_SCORE_GAPS: Array[int] = [35, 65, 95, 130, 170]
const LOOP_BOSS_SCORE_GAP: int = 200
const WAVE_SPAWN_INTERVALS: Array[float] = [2.35, 2.10, 1.90, 1.75, 1.60]
const LOOP_SPAWN_INTERVAL: float = 1.45
const MINI_BOSS_CHANCES: Array[float] = [0.0, 0.14, 0.20, 0.25, 0.30]
const TANK_SPAWN_CHANCE: float = 0.16
const MAX_SPACE_ENEMIES: int = 7

const MUSIC_MENU := "res://assets/music/space_adventure_bpm140.ogg"
const MUSIC_EARLY := "res://assets/music/brute_force_loop.mp3"
const MUSIC_LATE := "res://assets/music/fight_looped.ogg"
const MUSIC_LOOP := "res://assets/music/loop_space_theme.ogg"
const MUSIC_BOSS := "res://assets/music/empacotatron_loop.ogg"
const MUSIC_BOARDING := "res://assets/music/boarding_action.ogg"
const MUSIC_FINAL := "res://assets/music/final_boss_battle.mp3"

const SECTOR_THEMES: Array[Dictionary] = [
	{
		"planet_tint": Color(1.00, 1.00, 1.00),
		"atmo": Color(0.24, 0.64, 1.00),
		"nebula": Color(0.06, 0.12, 0.22),
	},
	{
		"planet_tint": Color(1.12, 0.76, 0.62),
		"atmo": Color(1.00, 0.44, 0.22),
		"nebula": Color(0.18, 0.06, 0.06),
	},
	{
		"planet_tint": Color(0.86, 0.72, 1.15),
		"atmo": Color(0.72, 0.34, 1.00),
		"nebula": Color(0.14, 0.06, 0.22),
	},
	{
		"planet_tint": Color(0.74, 1.08, 1.18),
		"atmo": Color(0.18, 0.92, 1.00),
		"nebula": Color(0.05, 0.16, 0.24),
	},
	{
		"planet_tint": Color(1.18, 0.62, 0.42),
		"atmo": Color(1.00, 0.32, 0.10),
		"nebula": Color(0.22, 0.05, 0.04),
	},
]

enum State { START_MENU, SPACE, BOSS_INTRO, BOARDING, POST_BOSS_MODAL, GAME_OVER }

var game_state: int = State.START_MENU
var score: int = 0
var best_score: int = 0
var _is_new_best: bool = false
var _last_best_save_ms: int = 0
var wave_kills: int = 0
var next_boss_index: int = 0
var next_boss_score: int = BOSS_SCORE_GAPS[0]

var _spawn_timer: float = 1.6
var _pickup_timer: float = 5.0
var _showcase_mode: bool = false
var _sandbox_enabled: bool = false
var _orbit_angle: float = 0.55
var _shake_strength: float = 0.0
var _shake_noise: FastNoiseLite = null
var _shake_time: float = 0.0
var _music_muted: bool = false
var _sfx_muted: bool = false
var _is_paused: bool = false
var _boss_incoming: bool = false
var _transition_active: bool = false
var _run_id: int = 0
var _last_enemy_shoot_ms: int = 0
var _sector_tween: Tween = null
var _enemy_shoot_sfx: AudioStreamPlayer = null
var _speed_dust_node: MultiMeshInstance3D = null
var _played_boss_intros: Dictionary = {}
var _pending_boss_idx: int = 0
var _pending_boss_score: int = 0

var active_boss: Boss3D = null
var active_boarding: BoardingArena3D = null

var _tier_buttons: Array[Button] = []
var _dust_mm: MultiMesh = null
var _dust_positions: Array[Vector3] = []
var _planet_node: MeshInstance3D = null
var _planet_mat: ShaderMaterial = null
var _atmo_mat: ShaderMaterial = null
var _sky_mat: ShaderMaterial = null
var _fleet_root: Node3D = null
var _ringed_worlds: Array[Node3D] = []

# Dynamic UI overlays built cleanly in code (zero fragile scene node paths!)
var _start_panel: Control = null
var _start_title_lbl: Label = null
var _start_sub_lbl: Label = null
var _start_best_lbl: Label = null
var _start_play_btn: Button = null
var _start_lang_btn: Button = null
var _start_quality_btn: Button = null
var _start_exit_btn: Button = null
var _shield_lbl: Label = null
var _shield_bar: ProgressBar = null
var _boost_lbl: Label = null
var _flight_hint_timer: float = 0.0

var _warning_lbl: Label = null
var _buff_lbl: Label = null
var _best_hud_lbl: Label = null
var _transition_fade: ColorRect = null
var _loop_modal: ColorRect = null
var _loop_title_lbl: Label = null
var _loop_body_lbl: Label = null
var _loop_btn: Button = null

var _modal_layer: CanvasLayer = null
var upgrade_panel: UpgradePanel3D = null
var pause_menu: PauseMenu3D = null
var boss_intro_overlay: BossIntroOverlay3D = null

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $SunKeyLight
@onready var planet_bounce: DirectionalLight3D = $PlanetBounceLight
@onready var space_rim_light: DirectionalLight3D = $SpaceRimLight
@onready var player: Player3D = $Player3D
@onready var cam: Camera3D = $Camera3D
@onready var hud_layer: CanvasLayer = $HUD
@onready var hud_overlay: HudOverlay3D = $HUD/FlightOverlay
@onready var top_left_hud: Control = $HUD/TopLeft
@onready var controls_hint: Label = $HUD/ControlsHint
@onready var bottom_bar: PanelContainer = $HUD/BottomBar
@onready var music_player: AudioStreamPlayer = $MusicPlayer
@onready var explosion_sfx: AudioStreamPlayer = $ExplosionSFX
@onready var boss_alarm_sfx: AudioStreamPlayer = $BossAlarmSFX

@onready var hp_bar: ProgressBar = $HUD/TopLeft/HPBar
@onready var hp_label: Label = $HUD/TopLeft/HPLabel
@onready var dash_bar: ProgressBar = $HUD/TopLeft/DashBar
@onready var score_label: Label = $HUD/TopLeft/ScoreLabel
@onready var telemetry_label: Label = $HUD/TopLeft/TelemetryLabel
@onready var tier_label: Label = $HUD/TopLeft/TierLabel
@onready var boss_panel: PanelContainer = $HUD/BossPanel
@onready var boss_name_label: Label = $HUD/BossPanel/VBox/BossName
@onready var boss_bar: ProgressBar = $HUD/BossPanel/VBox/BossBar
@onready var cam_btn: Button = $HUD/BottomBar/HBox/CamBtn
@onready var boss_btn: Button = $HUD/BottomBar/HBox/BossBtn
@onready var game_over_panel: PanelContainer = $HUD/GameOverPanel
@onready var game_over_title: Label = $HUD/GameOverPanel/VBox/Title
@onready var final_score_label: Label = $HUD/GameOverPanel/VBox/FinalScore
@onready var restart_btn: Button = $HUD/GameOverPanel/VBox/RestartBtn


func _exit_tree() -> void:
	_save_best_score()
	for asp in find_children("*", "AudioStreamPlayer", true, false):
		if asp is AudioStreamPlayer:
			(asp as AudioStreamPlayer).stop()
	MaterialStylizer.clear_cache()
	UITheme3D.clear_cache()
	Bullet3D.clear_static_cache()
	BoardingPlayer3D.clear_static_cache()
	BoardingEnemy3D.clear_static_cache()
	Explosion3D.clear_static_cache()
	if Locale != null and Locale.language_changed.is_connected(_on_locale_changed):
		Locale.language_changed.disconnect(_on_locale_changed)
	if GraphicsSettings != null and GraphicsSettings.quality_changed.is_connected(_on_quality_changed):
		GraphicsSettings.quality_changed.disconnect(_on_quality_changed)
	if TouchControls != null and TouchControls.pause_requested.is_connected(_toggle_pause):
		TouchControls.pause_requested.disconnect(_toggle_pause)
	if get_viewport() != null and get_viewport().size_changed.is_connected(_apply_hud_safe_margins):
		get_viewport().size_changed.disconnect(_apply_hud_safe_margins)


func _ready() -> void:
	# Keep Main3D PAUSABLE (default) so get_tree().paused = true freezes EVERY gameplay node!
	# Modals & PauseMenu live on _modal_layer (PROCESS_MODE_ALWAYS, layer = 25).
	if get_tree() != null:
		get_tree().quit_on_go_back = false
	_shake_noise = FastNoiseLite.new()
	_shake_noise.seed = 48001
	_shake_noise.frequency = 1.6
	if cam != null:
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_load_best_score()
	_load_audio_settings()
	_apply_audio_bus_mutes()
	_wire_sky_and_environment()
	_build_orbital_planet_and_armada()
	_build_speed_dust()
	_setup_hud_buttons()
	_build_dynamic_overlays()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_apply_hud_safe_margins):
		get_viewport().size_changed.connect(_apply_hud_safe_margins)

	if music_player != null: music_player.bus = &"Music"
	if explosion_sfx != null: explosion_sfx.bus = &"SFX"
	if boss_alarm_sfx != null: boss_alarm_sfx.bus = &"SFX"

	_enemy_shoot_sfx = AudioStreamPlayer.new()
	_enemy_shoot_sfx.stream = ResourceLoader.load("res://assets/sfx/enemy_shoot.wav")
	_enemy_shoot_sfx.volume_db = -10.0
	_enemy_shoot_sfx.max_polyphony = 6
	_enemy_shoot_sfx.bus = &"SFX"
	add_child(_enemy_shoot_sfx)

	hud_overlay.player_ref = player
	hud_overlay.cam_ref = cam

	player.health_changed.connect(_on_player_hp_changed)
	player.shield_changed.connect(_on_player_shield_changed)
	player.tier_changed.connect(_on_player_tier_changed)
	player.buff_changed.connect(_on_player_buff_changed)
	player.damaged.connect(_on_player_damaged)
	player.died.connect(_on_player_died)

	Locale.language_changed.connect(_on_locale_changed)
	GraphicsSettings.quality_changed.connect(_on_quality_changed)
	TouchControls.pause_requested.connect(_toggle_pause)

	GraphicsSettings.apply_to_scene(world_env.environment, sun_light, get_viewport(), false)
	_apply_sector_visuals(0, false)
	_apply_localization()

	# Boot directly into our live 3D Orbital Start Menu!
	_enter_start_menu()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_save_best_score()
		if not _is_paused and (game_state == State.SPACE or game_state == State.BOARDING) and DisplayServer.get_name() != "headless":
			_toggle_pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if game_state == State.START_MENU:
			get_tree().quit()
		elif game_state == State.SPACE or game_state == State.BOARDING:
			_toggle_pause()


func _wire_sky_and_environment() -> void:
	if world_env != null and world_env.environment != null and world_env.environment.sky != null:
		var sm := world_env.environment.sky.sky_material as ShaderMaterial
		if sm != null:
			_sky_mat = sm


func _build_orbital_planet_and_armada() -> void:
	# 1. COLOSSAL CURVED EARTH-LIKE PLANET WITH PHOTOREALISTIC 2K NASA SATELLITE MAP!
	var planet_r := 760.0
	var planet_mesh := SphereMesh.new()
	planet_mesh.radius = planet_r
	planet_mesh.height = planet_r * 2.0
	planet_mesh.radial_segments = 96
	planet_mesh.rings = 48

	_planet_mat = ShaderMaterial.new()
	_planet_mat.shader = load("res://shaders/orbital_planet.gdshader")
	var planet_tex := ResourceLoader.load("res://assets/textures/orbital_planet_albedo.webp") as Texture2D
	if planet_tex != null:
		_planet_mat.set_shader_parameter("planet_tex", planet_tex)

	_planet_node = MeshInstance3D.new()
	_planet_node.name = "OrbitalPlanetSurface"
	_planet_node.mesh = planet_mesh
	_planet_node.material_override = _planet_mat
	_planet_node.position = Vector3(0.0, -(planet_r + 125.0), -180.0)
	add_child(_planet_node)

	# Glowing Rayleigh atmospheric shell wrapping the curved horizon!
	var atmo_mesh := SphereMesh.new()
	atmo_mesh.radius = planet_r * 1.028
	atmo_mesh.height = planet_r * 2.056
	atmo_mesh.radial_segments = 72
	atmo_mesh.rings = 36
	_atmo_mat = ShaderMaterial.new()
	_atmo_mat.shader = load("res://shaders/orbital_atmosphere.gdshader")
	var atmo_mi := MeshInstance3D.new()
	atmo_mi.name = "OrbitalAtmosphereShell"
	atmo_mi.mesh = atmo_mesh
	atmo_mi.material_override = _atmo_mat
	_planet_node.add_child(atmo_mi)

	# 2. BREACH ZERO COSMIC BACKDROP: Iconic Ringed Gas Giant Moons (faithful to 2D space_bg.png, ZERO foreign ship clones!)
	_fleet_root = Node3D.new()
	_fleet_root.name = "CosmicRingedWorlds"
	add_child(_fleet_root)

	_ringed_worlds.clear()
	# Asymmetric cinematic orbital composition: single majestic distant sapphire ringed gas giant framing the upper-right sky!
	_spawn_ringed_world(Vector3(260.0, 128.0, -590.0), 48.0, Color(0.06, 0.12, 0.24), Color(0.16, 0.29, 0.48), Color(0.42, 0.58, 0.80), Color(0.28, 0.64, 0.98), Vector3(16.0, 18.0, -22.0))


func _spawn_ringed_world(pos: Vector3, radius: float, band_deep: Color, band_mid: Color, band_bright: Color, rim_col: Color, rot_deg: Vector3) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees = rot_deg
	_fleet_root.add_child(holder)
	_ringed_worlds.append(holder)

	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	sph.radial_segments = 64
	sph.rings = 32
	var bmat := ShaderMaterial.new()
	bmat.shader = load("res://shaders/gas_giant_world.gdshader")
	bmat.set_shader_parameter("band_deep", band_deep)
	bmat.set_shader_parameter("band_mid", band_mid)
	bmat.set_shader_parameter("band_bright", band_bright)
	bmat.set_shader_parameter("rim_color", rim_col)
	var bmi := MeshInstance3D.new()
	bmi.mesh = sph
	bmi.material_override = bmat
	holder.add_child(bmi)

	# Multi-band translucent Cassini-division planetary ring disc w/ planet shadow!
	var ring_plane := PlaneMesh.new()
	ring_plane.size = Vector2(2.0, 2.0)
	var rmat := ShaderMaterial.new()
	rmat.shader = load("res://shaders/planetary_ring.gdshader")
	rmat.set_shader_parameter("ring_inner_col", band_mid.lerp(Color.WHITE, 0.28))
	rmat.set_shader_parameter("ring_outer_col", band_bright.lerp(Color.WHITE, 0.35))
	rmat.set_shader_parameter("inner_ratio", 0.56)
	rmat.set_shader_parameter("opacity", 0.64)
	var rmi := MeshInstance3D.new()
	rmi.mesh = ring_plane
	rmi.scale = Vector3(radius * 2.35, 1.0, radius * 2.35)
	rmi.material_override = rmat
	holder.add_child(rmi)


func _build_speed_dust() -> void:
	var count := 150
	_dust_mm = MultiMesh.new()
	_dust_mm.transform_format = MultiMesh.TRANSFORM_3D
	_dust_mm.instance_count = count

	var mote := BoxMesh.new()
	mote.size = Vector3(0.032, 0.032, 0.55)
	_dust_mm.mesh = mote

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.82, 0.90, 1.0, 0.36)
	mat.emission_enabled = true
	mat.emission = Color(0.75, 0.88, 1.0)
	mat.emission_energy_multiplier = 1.4

	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	_dust_positions.clear()
	for i in range(count):
		var p := Vector3(rng.randf_range(-38.0, 38.0), rng.randf_range(-28.0, 28.0), rng.randf_range(-38.0, 38.0))
		_dust_positions.append(p)
		_dust_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))

	_speed_dust_node = MultiMeshInstance3D.new()
	_speed_dust_node.name = "SpeedDust3D"
	_speed_dust_node.multimesh = _dust_mm
	_speed_dust_node.material_override = mat
	_speed_dust_node.visible = false
	add_child(_speed_dust_node)


func _setup_hud_buttons() -> void:
	var hbox: HBoxContainer = $HUD/BottomBar/HBox
	_tier_buttons.clear()
	for i in range(6):
		var btn: Button = hbox.get_node("T%dBtn" % (i + 1)) as Button
		if btn != null:
			var idx := i
			btn.pressed.connect(func(): player.set_ship_tier(idx, true))
			_tier_buttons.append(btn)
	cam_btn.pressed.connect(_toggle_camera_mode)
	boss_btn.pressed.connect(func(): _trigger_next_boss(true))
	restart_btn.pressed.connect(_restart_game)
	bottom_bar.visible = false # Hidden during normal gameplay; toggle via Pause -> Hangar Sandbox!


func _build_dynamic_overlays() -> void:
	# Apply Godot 4.8 Borderless AAA Tactical Theme (Theme Sounds on &"UI" bus + crisp text shadows!)
	var aaa_theme := UITheme3D.get_theme()

	top_left_hud.theme = aaa_theme
	hp_bar.custom_minimum_size = Vector2(246, 9)
	dash_bar.custom_minimum_size = Vector2(246, 5)

	# Regenerating Deflector Shield HUD bar right above Hull HP!
	_shield_lbl = Label.new()
	_shield_lbl.add_theme_font_size_override("font_size", 11)
	_shield_lbl.add_theme_color_override("font_color", Color(0.42, 0.86, 1.0, 0.95))
	top_left_hud.add_child(_shield_lbl)
	top_left_hud.move_child(_shield_lbl, hp_label.get_index())

	_shield_bar = ProgressBar.new()
	_shield_bar.custom_minimum_size = Vector2(246, 6)
	_shield_bar.max_value = Player3D.MAX_SHIELD
	_shield_bar.value = Player3D.MAX_SHIELD
	_shield_bar.show_percentage = false
	var sh_sb := StyleBoxFlat.new()
	sh_sb.bg_color = Color(0.28, 0.78, 1.0, 0.96)
	sh_sb.set_corner_radius_all(2)
	_shield_bar.add_theme_stylebox_override("fill", sh_sb)
	top_left_hud.add_child(_shield_bar)
	top_left_hud.move_child(_shield_bar, hp_label.get_index())

	_boost_lbl = Label.new()
	_boost_lbl.add_theme_font_size_override("font_size", 11)
	_boost_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.24, 0.92))
	top_left_hud.add_child(_boost_lbl)
	top_left_hud.move_child(_boost_lbl, dash_bar.get_index())

	# Borderless sleek top-center Boss Health Bar (NO ugly orange outline box!)
	boss_panel.theme = aaa_theme
	boss_panel.offset_left = -270.0
	boss_panel.offset_right = 270.0
	var empty_sb := StyleBoxEmpty.new()
	boss_panel.add_theme_stylebox_override("panel", empty_sb)
	boss_bar.custom_minimum_size = Vector2(520, 10)

	# Frameless top-right control hint w/ Godot 4.8 resize_font_to_fit bounds!
	controls_hint.theme = aaa_theme
	controls_hint.resize_font_to_fit = true
	controls_hint.minimum_font_size = 10
	controls_hint.maximum_font_size = 13
	_apply_hud_safe_margins()

	game_over_panel.theme = aaa_theme
	game_over_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	var go_sb := StyleBoxFlat.new()
	go_sb.bg_color = Color(0.025, 0.032, 0.052, 0.88)
	go_sb.border_color = Color(1.0, 0.28, 0.18, 0.85)
	go_sb.border_width_left = 4
	go_sb.content_margin_left = 30
	go_sb.content_margin_right = 30
	go_sb.content_margin_top = 24
	go_sb.content_margin_bottom = 24
	game_over_panel.add_theme_stylebox_override("panel", go_sb)
	UITheme3D.make_juicy_button(restart_btn)

	bottom_bar.theme = aaa_theme
	for b in _tier_buttons:
		UITheme3D.make_juicy_button(b)
	UITheme3D.make_juicy_button(cam_btn)
	UITheme3D.make_juicy_button(boss_btn)

	# Extra HUD labels inside TopLeft (Best Score & Active Buffs)
	_best_hud_lbl = Label.new()
	_best_hud_lbl.add_theme_font_size_override("font_size", 12)
	_best_hud_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.34))
	top_left_hud.add_child(_best_hud_lbl)

	_buff_lbl = Label.new()
	_buff_lbl.add_theme_font_size_override("font_size", 13)
	_buff_lbl.add_theme_color_override("font_color", Color(1.0, 0.65, 0.14))
	_buff_lbl.visible = false
	top_left_hud.add_child(_buff_lbl)

	# Warning / Breach Center Banner (4.8 resize_font_to_fit so TR strings never clip!)
	_warning_lbl = Label.new()
	_warning_lbl.theme = aaa_theme
	_warning_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_warning_lbl.offset_left = -460
	_warning_lbl.offset_top = -70
	_warning_lbl.offset_right = 460
	_warning_lbl.offset_bottom = 26
	_warning_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning_lbl.add_theme_font_size_override("font_size", 36)
	_warning_lbl.add_theme_color_override("font_color", Color(1.0, 0.30, 0.14))
	_warning_lbl.resize_font_to_fit = true
	_warning_lbl.minimum_font_size = 18
	_warning_lbl.maximum_font_size = 38
	_warning_lbl.visible = false
	hud_layer.add_child(_warning_lbl)

	# Dedicated top-most Modal CanvasLayer (layer = 25, PROCESS_MODE_ALWAYS) so PauseMenu,
	# UpgradePanel, BossIntro, LoopModal, and TransitionFade ALWAYS draw above BOTH Space & Boarding HUDs!
	_modal_layer = CanvasLayer.new()
	_modal_layer.layer = 25
	_modal_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_modal_layer)

	# BORDERLESS CINEMATIC START SCREEN floating cleanly over left dark orbital space (ZERO clunky cyan box!)
	_start_panel = Control.new()
	_start_panel.theme = aaa_theme
	_start_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_start_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_modal_layer.add_child(_start_panel)

	var left_anchor := Control.new()
	left_anchor.anchor_left = 0.06
	left_anchor.anchor_top = 0.50
	left_anchor.anchor_right = 0.06
	left_anchor.anchor_bottom = 0.50
	left_anchor.offset_top = -190
	left_anchor.offset_right = 440
	left_anchor.offset_bottom = 190
	_start_panel.add_child(left_anchor)

	var svbox := VBoxContainer.new()
	svbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	svbox.alignment = BoxContainer.ALIGNMENT_CENTER
	svbox.add_theme_constant_override("separation", 12)
	left_anchor.add_child(svbox)

	_start_title_lbl = Label.new()
	_start_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_start_title_lbl.add_theme_font_size_override("font_size", 52)
	_start_title_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	svbox.add_child(_start_title_lbl)

	var accent_bar := ColorRect.new()
	accent_bar.custom_minimum_size = Vector2(220, 3)
	accent_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	accent_bar.color = Color(0.22, 0.92, 1.0, 0.90)
	svbox.add_child(accent_bar)

	_start_sub_lbl = Label.new()
	_start_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_start_sub_lbl.add_theme_font_size_override("font_size", 15)
	_start_sub_lbl.add_theme_color_override("font_color", Color(0.74, 0.88, 1.0, 0.92))
	svbox.add_child(_start_sub_lbl)

	_start_best_lbl = Label.new()
	_start_best_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_start_best_lbl.add_theme_font_size_override("font_size", 16)
	_start_best_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.30))
	svbox.add_child(_start_best_lbl)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	svbox.add_child(spacer)

	_start_play_btn = Button.new()
	_start_play_btn.custom_minimum_size = Vector2(320, 54)
	_start_play_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_start_play_btn.add_theme_font_size_override("font_size", 20)
	_start_play_btn.pressed.connect(_start_new_mission)
	UITheme3D.make_juicy_button(_start_play_btn)
	svbox.add_child(_start_play_btn)

	_start_quality_btn = Button.new()
	_start_quality_btn.custom_minimum_size = Vector2(320, 44)
	_start_quality_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_start_quality_btn.add_theme_font_size_override("font_size", 15)
	_start_quality_btn.pressed.connect(func(): GraphicsSettings.cycle_preset())
	UITheme3D.make_juicy_button(_start_quality_btn)
	svbox.add_child(_start_quality_btn)

	_start_lang_btn = Button.new()
	_start_lang_btn.custom_minimum_size = Vector2(320, 44)
	_start_lang_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_start_lang_btn.add_theme_font_size_override("font_size", 15)
	_start_lang_btn.pressed.connect(func(): Locale.toggle_language())
	UITheme3D.make_juicy_button(_start_lang_btn)
	svbox.add_child(_start_lang_btn)

	if not (OS.has_feature("web") or OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")):
		_start_exit_btn = Button.new()
		_start_exit_btn.custom_minimum_size = Vector2(320, 42)
		_start_exit_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_start_exit_btn.add_theme_font_size_override("font_size", 14)
		_start_exit_btn.pressed.connect(func(): get_tree().quit())
		UITheme3D.make_juicy_button(_start_exit_btn)
		svbox.add_child(_start_exit_btn)

	# Loop Complete Celebration Modal (shown after defeating Boss 5 Apex Overlord!)
	_loop_modal = ColorRect.new()
	_loop_modal.theme = aaa_theme
	_loop_modal.process_mode = Node.PROCESS_MODE_ALWAYS
	_loop_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loop_modal.color = Color(0.012, 0.018, 0.036, 0.86)
	_loop_modal.visible = false
	_modal_layer.add_child(_loop_modal)

	var lcenter := CenterContainer.new()
	lcenter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loop_modal.add_child(lcenter)
	var lpanel := PanelContainer.new()
	lpanel.custom_minimum_size = Vector2(560, 0)
	var lsb := StyleBoxFlat.new()
	lsb.bg_color = Color(0.025, 0.038, 0.062, 0.92)
	lsb.border_color = Color(1.0, 0.82, 0.24, 0.85)
	lsb.border_width_left = 4
	lsb.content_margin_left = 34
	lsb.content_margin_right = 34
	lsb.content_margin_top = 28
	lsb.content_margin_bottom = 28
	lpanel.add_theme_stylebox_override("panel", lsb)
	lcenter.add_child(lpanel)
	var lvbox := VBoxContainer.new()
	lvbox.add_theme_constant_override("separation", 18)
	lpanel.add_child(lvbox)

	_loop_title_lbl = Label.new()
	_loop_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loop_title_lbl.add_theme_font_size_override("font_size", 28)
	_loop_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24))
	lvbox.add_child(_loop_title_lbl)

	_loop_body_lbl = Label.new()
	_loop_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loop_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loop_body_lbl.add_theme_font_size_override("font_size", 16)
	lvbox.add_child(_loop_body_lbl)

	_loop_btn = Button.new()
	_loop_btn.custom_minimum_size = Vector2(280, 48)
	_loop_btn.add_theme_font_size_override("font_size", 18)
	_loop_btn.pressed.connect(_on_loop_continue_pressed)
	UITheme3D.make_juicy_button(_loop_btn)
	lvbox.add_child(_loop_btn)

	# Upgrade Panel, Pause Menu, Boss Intro Overlay, and Transition Fade
	upgrade_panel = UpgradePanel3D.new()
	upgrade_panel.upgrade_chosen.connect(_on_upgrade_chosen)
	_modal_layer.add_child(upgrade_panel)

	boss_intro_overlay = BossIntroOverlay3D.new()
	_modal_layer.add_child(boss_intro_overlay)

	pause_menu = PauseMenu3D.new()
	pause_menu.resume_requested.connect(_toggle_pause)
	pause_menu.music_toggle_requested.connect(_toggle_music)
	pause_menu.sfx_toggle_requested.connect(_toggle_sfx)
	pause_menu.sandbox_toggle_requested.connect(_toggle_sandbox)
	pause_menu.exit_requested.connect(func(): get_tree().quit())
	_modal_layer.add_child(pause_menu)

	_transition_fade = ColorRect.new()
	_transition_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_transition_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_modal_layer.add_child(_transition_fade)


func _enter_start_menu() -> void:
	game_state = State.START_MENU
	_is_paused = false
	get_tree().paused = false
	player.is_showcase_mode = true
	player.set_space_active(true)
	player.set_physics_process(false)
	player.global_position = Vector3(0.0, 0.0, 32.0)
	player.basis = Basis.IDENTITY
	player.reset_physics_interpolation()
	_orbit_angle = 0.0
	cam.current = true
	cam.global_position = player.global_position + Vector3(sin(0.56) * 9.15, 2.45, cos(0.56) * 9.15)
	cam.fov = 52.0
	var init_to := (player.global_position - cam.global_position).normalized()
	var init_r := init_to.cross(Vector3.UP).normalized()
	cam.look_at(player.global_position - init_r * 1.45 + Vector3(0.0, 0.35, -1.2), Vector3.UP)
	if _speed_dust_node != null: _speed_dust_node.visible = false
	hud_overlay.active_flight = false
	top_left_hud.visible = false
	controls_hint.visible = false
	boss_panel.visible = false
	game_over_panel.visible = false
	bottom_bar.visible = false
	_start_panel.visible = true
	_start_play_btn.grab_focus()
	TouchControls.set_mode(TouchControls.Mode.HIDDEN)
	_play_music(MUSIC_MENU)


func _start_new_mission() -> void:
	_start_panel.visible = false
	_restart_game()


func _restart_game() -> void:
	_run_id += 1
	_transition_active = false
	_clear_all_space_combatants()
	if is_instance_valid(active_boarding):
		active_boarding.queue_free()
		active_boarding = null
	_set_space_world_visible(true)

	game_state = State.SPACE
	_is_paused = false
	get_tree().paused = false
	score = 0
	wave_kills = 0
	_is_new_best = false
	next_boss_index = 0
	next_boss_score = BOSS_SCORE_GAPS[0]
	_boss_incoming = false
	_played_boss_intros.clear()
	active_boss = null
	_spawn_timer = 1.1
	_pickup_timer = 5.0

	player.is_showcase_mode = _showcase_mode
	player.reset_for_restart()
	cam.current = true
	cam.global_position = player.global_position + Vector3(0.0, 2.5, 7.2)
	cam.look_at(player.global_position + Vector3(0.0, 0.3, -26.0), Vector3.UP)

	hud_overlay.active_flight = true
	top_left_hud.visible = true
	_flight_hint_timer = 10.0
	var show_hint := not TouchControls.is_touch_active()
	controls_hint.visible = show_hint
	controls_hint.modulate.a = 1.0
	boss_panel.visible = false
	game_over_panel.visible = false
	bottom_bar.visible = _sandbox_enabled
	_warning_lbl.visible = false
	_loop_modal.visible = false
	upgrade_panel.visible = false
	pause_menu.visible = false

	_apply_sector_visuals(0, false)
	_refresh_score_labels()
	TouchControls.set_mode(TouchControls.Mode.SPACE)
	_play_music(_get_sector_music_path())


func _clear_all_space_combatants(keep_boss: bool = false) -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and not (keep_boss and node == active_boss):
			node.queue_free()
	for node in get_tree().get_nodes_in_group("pickups"):
		if is_instance_valid(node):
			node.queue_free()
	for child in get_children():
		if child is Bullet3D or child is Rocket3D or (child is Boss3D and not keep_boss):
			child.queue_free()


func _set_space_world_visible(vis: bool) -> void:
	if _planet_node != null: _planet_node.visible = vis
	if _fleet_root != null: _fleet_root.visible = vis
	if _speed_dust_node != null: _speed_dust_node.visible = vis and game_state == State.SPACE
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("sun_visibility", 1.0 if vis else 0.0)


func play_enemy_shoot_sfx() -> void:
	if _enemy_shoot_sfx == null or game_state == State.GAME_OVER:
		return
	var now_ms := Time.get_ticks_msec()
	if now_ms - _last_enemy_shoot_ms < 75:
		return
	_last_enemy_shoot_ms = now_ms
	_enemy_shoot_sfx.pitch_scale = randf_range(0.88, 1.12)
	_enemy_shoot_sfx.play()


func _unhandled_input(event: InputEvent) -> void:
	if _is_paused and event.is_action_pressed(&"ui_cancel") and (game_state == State.SPACE or game_state == State.BOARDING):
		get_viewport().set_input_as_handled()
		_toggle_pause()
		return
	if event is InputEventJoypadButton and event.pressed:
		var jb: int = (event as InputEventJoypadButton).button_index
		if jb == JOY_BUTTON_START and (game_state == State.SPACE or game_state == State.BOARDING):
			get_viewport().set_input_as_handled()
			_toggle_pause()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: Key = event.keycode
		if kc == KEY_ESCAPE and (game_state == State.SPACE or game_state == State.BOARDING):
			get_viewport().set_input_as_handled()
			_toggle_pause()
			return
		if _is_paused:
			return
		if kc == KEY_M:
			_toggle_music()
		elif kc == KEY_F8 and (game_state == State.START_MENU or game_state == State.SPACE) and not _transition_active:
			if _start_panel != null:
				_start_panel.visible = false
			next_boss_index = 4
			_start_boarding_sequence(4)
		elif kc == KEY_R and game_state == State.GAME_OVER:
			_restart_game()
		elif _sandbox_enabled and game_state == State.SPACE:
			if event.shift_pressed and kc >= KEY_1 and kc <= KEY_5 and not _transition_active:
				next_boss_index = kc - KEY_1
				_start_boarding_sequence(kc - KEY_1)
			elif kc >= KEY_1 and kc <= KEY_6:
				player.set_ship_tier(kc - KEY_1, true)
			elif kc == KEY_C:
				_toggle_camera_mode()
			elif kc == KEY_B:
				_trigger_next_boss(true)
			elif kc == KEY_N and not _transition_active:
				_start_boarding_sequence(next_boss_index % 5)


func _process(delta: float) -> void:
	if _planet_node != null:
		_planet_node.rotation.y += delta * 0.003
		if game_state == State.SPACE and is_instance_valid(player):
			_planet_node.position = Vector3(player.global_position.x * 0.62, -(760.0 + 125.0), player.global_position.z * 0.62 - 185.0)
	if _fleet_root != null:
		_fleet_root.rotation.y += delta * 0.0015

	# Bounded Cinematic Rear-Quarter Hero Sway on Start Screen (ship NEVER leaves frame!)
	if game_state == State.START_MENU:
		_orbit_angle += delta * 0.28
		var yaw := 0.56 + sin(_orbit_angle) * 0.28
		var rad := 8.6 + cos(_orbit_angle * 0.65) * 0.55
		var elev := 2.45 + sin(_orbit_angle * 0.85) * 0.42
		var desired := player.global_position + Vector3(sin(yaw) * rad, elev, cos(yaw) * rad)
		cam.global_position = cam.global_position.lerp(desired, 1.0 - exp(-3.5 * delta))
		cam.fov = 52.0
		var to_ship := (player.global_position - cam.global_position).normalized()
		var cam_right := to_ship.cross(Vector3.UP).normalized()
		cam.look_at(player.global_position - cam_right * 1.45 + Vector3(0.0, 0.35, -1.2), Vector3.UP)
		return

	if _is_paused or (game_state != State.SPACE and game_state != State.POST_BOSS_MODAL):
		return

	# 1. Chase Camera OR Showcase Orbit Camera (interpolated transform + trauma^2 noise shake!)
	var p_xf := player.get_global_transform_interpolated()
	var p_pos := p_xf.origin
	var ship_b := p_xf.basis
	if _showcase_mode:
		_orbit_angle += delta * 0.45
		var rad := 6.4
		var target_pos := p_pos + Vector3(sin(_orbit_angle) * rad, 3.4, cos(_orbit_angle) * rad)
		cam.global_position = cam.global_position.lerp(target_pos, 1.0 - exp(-6.0 * delta))
		cam.fov = lerpf(cam.fov, 40.0, 1.0 - exp(-6.0 * delta))
		cam.look_at(p_pos + Vector3(0.0, 0.25, 0.0), Vector3.UP)
	else:
		var behind_dist := 8.0 if player.is_dashing else 7.1
		var above_dist := 2.35
		var lateral_lag := -player.steer_norm.x * 1.15
		var vert_lag := player.steer_norm.y * 0.72
		var desired_cam := p_pos + ship_b * Vector3(lateral_lag, above_dist + vert_lag, behind_dist)
		var look_ahead := p_pos + ship_b * Vector3(player.steer_norm.x * 3.0, -player.steer_norm.y * 2.0 + 0.35, -28.0)

		if _shake_strength > 0.001:
			_shake_time += delta * 28.0
			var sq := _shake_strength * _shake_strength
			var nx := _shake_noise.get_noise_1d(_shake_time) if _shake_noise != null else randf_range(-1.0, 1.0)
			var ny := _shake_noise.get_noise_1d(_shake_time + 91.7) if _shake_noise != null else randf_range(-1.0, 1.0)
			var nz := _shake_noise.get_noise_1d(_shake_time + 213.4) if _shake_noise != null else randf_range(-1.0, 1.0)
			desired_cam += Vector3(nx, ny, nz) * sq * 1.45
			_shake_strength = maxf(0.0, _shake_strength - delta * 1.8)

		cam.global_position = cam.global_position.lerp(desired_cam, 1.0 - exp(-10.0 * delta))
		var target_fov := 72.0 if player.is_dashing else (58.0 + player.current_throttle * 5.0)
		cam.fov = lerpf(cam.fov, target_fov, 1.0 - exp(-6.0 * delta))
		var up_vec := ship_b.y.lerp(Vector3.UP, 0.65).normalized()
		cam.look_at(look_ahead, up_vec)

	_update_speed_dust()
	if game_state != State.SPACE:
		return

	# 2. Live Starfighter Telemetry HUD (localized & orbital!)
	dash_bar.value = player.get_dash_cooldown_ratio() * 100.0
	telemetry_label.text = Locale.t("telemetry_fmt") % [
		int(player.velocity.length()),
		(next_boss_index % 5) + 1,
	]
	if _flight_hint_timer > 0.0:
		_flight_hint_timer -= delta
		if _flight_hint_timer < 2.0:
			var a := clampf(_flight_hint_timer / 2.0, 0.0, 1.0)
			controls_hint.modulate.a = a
			if a <= 0.01:
				controls_hint.visible = false

	# 3. 4-Second Pickup Spawner (generous 3D health & buff support!)
	_pickup_timer -= delta
	if _pickup_timer <= 0.0:
		_pickup_timer = 4.0
		if get_tree().get_nodes_in_group("pickups").size() < 4:
			_spawn_pickup_3d()

	# 4. Boss Score Trigger Check!
	if not _boss_incoming and not is_instance_valid(active_boss) and score >= next_boss_score:
		_trigger_next_boss(false)
		return

	# 5. Enemy Squadron Spawning (Fair, Tactical 3D Squadrons — never endless swarming!)
	if not _boss_incoming and not is_instance_valid(active_boss):
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			var enemy_count := get_tree().get_nodes_in_group("enemies").size()
			if enemy_count < MAX_SPACE_ENEMIES:
				_spawn_wave_unit()
				if enemy_count + 1 < MAX_SPACE_ENEMIES and randf() < 0.25:
					_spawn_wave_unit()
			var loop_count := int(next_boss_index / BOSS_SCORE_GAPS.size())
			_spawn_timer = LOOP_SPAWN_INTERVAL if loop_count >= 1 else WAVE_SPAWN_INTERVALS[next_boss_index % BOSS_SCORE_GAPS.size()]


func _update_speed_dust() -> void:
	if _dust_mm == null or _speed_dust_node == null:
		return
	var spd := player.velocity.length()
	_speed_dust_node.visible = (game_state == State.SPACE and spd > 14.0)
	if not _speed_dust_node.visible:
		return
	var ppos := player.global_position
	var vel := player.velocity
	var stretch := clampf(spd * 0.045, 0.35, 3.2)
	var b := Basis.IDENTITY
	if vel.length_squared() > 1.0:
		var vdir := vel.normalized()
		var up_v := Vector3.UP if absf(vdir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
		b = Basis.looking_at(vdir, up_v).scaled(Vector3(1.0, 1.0, stretch))
	for i in range(_dust_positions.size()):
		var dp := _dust_positions[i]
		var rel := dp - ppos
		if rel.x > 38.0: dp.x -= 76.0
		elif rel.x < -38.0: dp.x += 76.0
		if rel.y > 28.0: dp.y -= 56.0
		elif rel.y < -28.0: dp.y += 56.0
		if rel.z > 38.0: dp.z -= 76.0
		elif rel.z < -38.0: dp.z += 76.0
		_dust_positions[i] = dp
		_dust_mm.set_instance_transform(i, Transform3D(b, dp))


func _get_forward_spawn_pos(min_d: float = 65.0, max_d: float = 115.0) -> Vector3:
	var fwd := -player.global_basis.z
	var right_v := player.global_basis.x
	var up_v := player.global_basis.y
	var sp := player.global_position \
		+ fwd * randf_range(min_d, max_d) \
		+ right_v * randf_range(-42.0, 42.0) \
		+ up_v * randf_range(-22.0, 22.0)
	sp.x = clampf(sp.x, -135.0, 135.0)
	sp.y = clampf(sp.y, -64.0, 64.0)
	sp.z = clampf(sp.z, -135.0, 135.0)
	return sp


func _spawn_wave_unit() -> void:
	var loop_count := int(next_boss_index / BOSS_SCORE_GAPS.size())
	var unlocked_minis := mini(next_boss_index, 4)
	var mini_chance: float = MINI_BOSS_CHANCES[unlocked_minis]
	var tank_chance: float = TANK_SPAWN_CHANCE if (score >= 10 or next_boss_index > 0) else 0.0
	var roll := randf()

	if unlocked_minis > 0 and roll < mini_chance:
		var mini := MiniBoss3D.new()
		mini.setup(randi() % unlocked_minis, loop_count, player)
		mini.position = _get_forward_spawn_pos(72.0, 118.0)
		mini.defeated.connect(_on_enemy_defeated)
		mini.spawn_split_drones.connect(_on_spawn_minion_pair)
		add_child(mini)
	elif roll < mini_chance + tank_chance:
		var tank := Enemy3D.new()
		tank.setup(true, player, loop_count, next_boss_index)
		tank.position = _get_forward_spawn_pos()
		tank.defeated.connect(_on_enemy_defeated)
		add_child(tank)
	else:
		var drone := Enemy3D.new()
		drone.setup(false, player, loop_count, next_boss_index)
		drone.position = _get_forward_spawn_pos()
		drone.defeated.connect(_on_enemy_defeated)
		add_child(drone)


func _on_spawn_minion_pair(origin: Vector3) -> void:
	if game_state != State.SPACE or _boss_incoming or (is_instance_valid(active_boss) and active_boss.is_derelict):
		return
	var run_token := _run_id
	var loop_count := int(next_boss_index / BOSS_SCORE_GAPS.size())
	for off_x: float in [-4.5, 4.5]:
		var d := Enemy3D.new()
		d.setup(false, player, loop_count, next_boss_index)
		d.position = origin + Vector3(off_x, randf_range(-2.0, 2.0), 0.0)
		d.defeated.connect(_on_enemy_defeated)
		_add_space_enemy_guarded.call_deferred(d, run_token)


func _on_boss_minion_spawned(world_pos: Vector3) -> void:
	if game_state != State.SPACE or _boss_incoming or (is_instance_valid(active_boss) and active_boss.is_derelict):
		return
	var run_token := _run_id
	var loop_count := int(next_boss_index / BOSS_SCORE_GAPS.size())
	var d := Enemy3D.new()
	d.setup(false, player, loop_count, next_boss_index)
	d.position = world_pos
	d.defeated.connect(_on_enemy_defeated)
	_add_space_enemy_guarded.call_deferred(d, run_token)


func _add_space_enemy_guarded(d: Enemy3D, run_token: int) -> void:
	if not is_instance_valid(d):
		return
	if not is_inside_tree() or _run_id != run_token or game_state != State.SPACE or _boss_incoming or (is_instance_valid(active_boss) and active_boss.is_derelict):
		d.free()
		return
	add_child(d)


func _spawn_pickup_3d() -> void:
	var pk := Pickup3D.new()
	var p_type := randi() % 3
	# Helpful Health bias whenever Hull HP is damaged!
	if player.hp < player.max_hp and randf() < 0.55:
		p_type = Pickup3D.Type.HEALTH
	pk.setup(p_type, player)
	pk.position = _get_forward_spawn_pos(38.0, 68.0)
	add_child(pk)


# ==============================================================================
# BOSS ENCOUNTER -> .OGV INTRO -> 5-BOSS FIGHT -> 3D BOARDING -> WRECK FX!
# ==============================================================================
func _trigger_next_boss(skip_warning_delay: bool = false) -> void:
	if _boss_incoming or is_instance_valid(active_boss) or game_state != State.SPACE:
		return
	_boss_incoming = true
	var boss_idx := next_boss_index % Boss3D.BOSS_CONFIGS.size()
	var cfg := Boss3D.get_config(boss_idx)

	# Clear leftover wave drones, mini-bosses & in-flight enemy bullets cleanly!
	_clear_all_space_combatants(true)

	_warning_lbl.text = Locale.t("warning_boss") + "\n" + String(cfg["name"])
	_warning_lbl.visible = true
	var alarm_path := "res://assets/sfx/final_boss_alarm.wav" if boss_idx == 4 else "res://assets/sfx/boss_alarm.wav"
	var alarm_stream := ResourceLoader.load(alarm_path) as AudioStream
	if alarm_stream != null:
		boss_alarm_sfx.stream = alarm_stream
	boss_alarm_sfx.play()
	_shake_strength = 0.55

	var delay_s := 0.05 if (skip_warning_delay or DisplayServer.get_name() == "headless") else 1.85
	var run_token := _run_id
	await get_tree().create_timer(delay_s, false).timeout
	if not is_inside_tree() or _run_id != run_token or game_state != State.SPACE:
		if _warning_lbl != null:
			_warning_lbl.visible = false
		if boss_alarm_sfx != null:
			boss_alarm_sfx.stop()
		_boss_incoming = false
		return
	_warning_lbl.visible = false

	# Play .ogv Boss Intro Cutscene on first encounter in this run!
	if not _played_boss_intros.has(boss_idx) and DisplayServer.get_name() != "headless":
		_played_boss_intros[boss_idx] = true
		if boss_intro_overlay.play_intro(String(cfg["intro"]), String(cfg["name"])):
			game_state = State.BOSS_INTRO
			boss_alarm_sfx.stop()
			TouchControls.set_mode(TouchControls.Mode.HIDDEN)
			music_player.stream_paused = true
			get_tree().paused = true
			await boss_intro_overlay.finished
			if not is_inside_tree() or _run_id != run_token:
				return
			await get_tree().process_frame
			if not is_inside_tree() or _run_id != run_token:
				return
			while TouchControls.is_orientation_blocked():
				await TouchControls.orientation_block_changed
				if not is_inside_tree() or _run_id != run_token:
					return
			Input.action_release("ascend")
			Input.action_release("dash")
			get_tree().paused = false
			game_state = State.SPACE
			TouchControls.set_mode(TouchControls.Mode.SPACE)
			if not _music_muted:
				music_player.stream_paused = false

	_spawn_boss_3d(boss_idx)


func _spawn_boss_3d(boss_idx: int) -> void:
	var loop_count := int(next_boss_index / Boss3D.BOSS_CONFIGS.size())
	var fwd := -player.global_basis.z
	var anchor := player.global_position + fwd * 82.0 + Vector3(0.0, 6.0, 0.0)
	anchor.x = clampf(anchor.x, -95.0, 95.0)
	anchor.y = clampf(anchor.y, -35.0, 35.0)
	anchor.z = clampf(anchor.z, -95.0, 95.0)

	var boss := Boss3D.new()
	boss.setup(boss_idx, loop_count, player, anchor)
	boss.position = anchor + fwd * 28.0
	boss.health_changed.connect(_on_boss_hp_changed)
	boss.phase_changed.connect(_on_boss_phase_changed)
	boss.defeated.connect(_on_boss_defeated)
	boss.minion_spawned.connect(_on_boss_minion_spawned)
	add_child(boss)
	active_boss = boss
	_boss_incoming = false

	boss_panel.visible = true
	boss_name_label.text = "%s • %s" % [boss.boss_name, Locale.t(boss.boss_subtitle)]
	boss_bar.max_value = boss.max_hp
	boss_bar.value = boss.hp
	_play_music(MUSIC_FINAL if boss_idx == 4 else MUSIC_BOSS)


func _on_boss_hp_changed(cur_hp: int, max_hp_val: int) -> void:
	boss_bar.max_value = max_hp_val
	boss_bar.value = cur_hp


func _on_boss_phase_changed(_new_phase: int) -> void:
	if is_instance_valid(active_boss):
		boss_name_label.text = "%s • %s" % [active_boss.boss_name, Locale.t("phase_2_tag")]
	_shake_strength = 0.65


func _on_boss_defeated(boss_idx: int, score_val: int, _pos: Vector3) -> void:
	_pending_boss_idx = boss_idx
	_pending_boss_score = score_val
	boss_panel.visible = false
	_shake_strength = 0.95
	UITheme3D.trigger_hit_stop(get_tree(), 0.075, 0.05)
	UITheme3D.trigger_rumble(0.75, 1.0, 0.32)
	explosion_sfx.pitch_scale = 0.78
	explosion_sfx.play()

	# Clear all remaining wave minions, bullets, & rockets so player can't die during hull breach transition!
	_clear_all_space_combatants(true)

	var cfg := Boss3D.get_config(boss_idx)
	_warning_lbl.text = Locale.t("boarding_breach") % String(cfg["name"])
	_warning_lbl.visible = true

	var wait_s := 0.05 if DisplayServer.get_name() == "headless" else 1.45
	var run_token := _run_id
	await get_tree().create_timer(wait_s, false).timeout
	if not is_inside_tree() or _run_id != run_token or game_state != State.SPACE:
		if _warning_lbl != null:
			_warning_lbl.visible = false
		return
	_warning_lbl.visible = false
	_start_boarding_sequence(boss_idx)


func _start_boarding_sequence(stage_idx: int) -> void:
	var run_token := _run_id
	_transition_active = true
	game_state = State.BOARDING
	_clear_all_space_combatants(true)
	await _fade_screen(1.0, 0.25)
	if not is_inside_tree() or _run_id != run_token:
		_transition_active = false
		return

	# Freeze & hide Space flight, space world meshes, AND derelict boss wreck while inside Boarding!
	_clear_all_space_combatants(true)
	if is_instance_valid(active_boss):
		active_boss.visible = false
		active_boss.set_physics_process(false)
	player.set_space_active(false)
	_set_space_world_visible(false)
	hud_overlay.active_flight = false
	top_left_hud.visible = false
	controls_hint.visible = false
	bottom_bar.visible = false
	boss_panel.visible = false
	sun_light.visible = false
	planet_bounce.visible = false
	if space_rim_light != null: space_rim_light.visible = false

	active_boarding = BoardingArena3D.new()
	active_boarding.setup(stage_idx, next_boss_index)
	active_boarding.position = Vector3(0.0, 800.0, 0.0)
	active_boarding.boarding_finished.connect(_on_boarding_finished)
	add_child(active_boarding)

	# Activate Godot 4.8 Forward+ SSR, SSIL, & VolumetricFog tailored to this ship's interior atmosphere!
	GraphicsSettings.apply_to_scene(world_env.environment, sun_light, get_viewport(), true, active_boarding.get_fog_color())

	_play_music(MUSIC_FINAL if stage_idx == 4 else MUSIC_BOARDING)
	await _fade_screen(0.0, 0.30)
	if not is_inside_tree() or _run_id != run_token:
		return
	_transition_active = false


func _on_boarding_finished(victory: bool) -> void:
	var run_token := _run_id
	_transition_active = true
	await _fade_screen(1.0, 0.25)
	if not is_inside_tree() or _run_id != run_token:
		_transition_active = false
		return

	if is_instance_valid(active_boarding):
		active_boarding.queue_free()
		active_boarding = null

	_set_space_world_visible(true)
	sun_light.visible = true
	planet_bounce.visible = true
	if space_rim_light != null: space_rim_light.visible = true
	GraphicsSettings.apply_to_scene(world_env.environment, sun_light, get_viewport(), false)
	cam.current = true
	TouchControls.set_mode(TouchControls.Mode.HIDDEN)

	if not victory:
		await _fade_screen(0.0, 0.25)
		if not is_inside_tree() or _run_id != run_token:
			return
		_transition_active = false
		_trigger_game_over()
		return

	# Boarding Victory! Restore space ship & DETONATE the derelict boss wreck in orbit!
	player.set_space_active(true)
	hud_overlay.active_flight = true
	top_left_hud.visible = true
	controls_hint.visible = false
	bottom_bar.visible = _sandbox_enabled
	game_state = State.POST_BOSS_MODAL

	await _fade_screen(0.0, 0.30)
	if not is_inside_tree() or _run_id != run_token:
		return
	_transition_active = false

	if is_instance_valid(active_boss):
		active_boss.visible = true
		active_boss.detonate_wreck()
		active_boss = null
		_shake_strength = 1.10
		explosion_sfx.pitch_scale = 0.65
		explosion_sfx.play()

	_add_score(_pending_boss_score)
	var defeated_idx := _pending_boss_idx
	next_boss_index += 1
	@warning_ignore("integer_division")
	var loop_count := next_boss_index / BOSS_SCORE_GAPS.size()
	var next_gap := LOOP_BOSS_SCORE_GAP if loop_count >= 1 else BOSS_SCORE_GAPS[next_boss_index % BOSS_SCORE_GAPS.size()]
	next_boss_score = score + next_gap

	# Ship Tier Evolution (Tier 1 -> Tier 6 across first 5 bosses!) + Sector Vitals Patch!
	player.restore_sector_vitals()
	player.set_ship_tier(mini(next_boss_index, Player3D.SHIP_TIERS.size() - 1), true)
	_apply_sector_visuals(next_boss_index % SECTOR_THEMES.size(), true)

	var post_wait := 0.05 if DisplayServer.get_name() == "headless" else 1.15
	await get_tree().create_timer(post_wait, false).timeout
	if not is_inside_tree() or _run_id != run_token or game_state != State.POST_BOSS_MODAL:
		return

	# Pause space while choosing Upgrade (and show Loop Complete modal after Boss 5!)
	get_tree().paused = true
	if defeated_idx == 4:
		@warning_ignore("integer_division")
		var cleared_loop := maxi(1, next_boss_index / 5)
		_loop_title_lbl.text = Locale.t("loop_victory_title") % cleared_loop
		_loop_body_lbl.text = Locale.t("loop_victory_body") % ["APEX OVERLORD", cleared_loop + 1]
		_loop_btn.text = Locale.t("loop_victory_continue") % (cleared_loop + 1)
		_loop_modal.visible = true
		_loop_btn.grab_focus()
	else:
		upgrade_panel.open_for_player(player)


func _on_loop_continue_pressed() -> void:
	_loop_modal.visible = false
	upgrade_panel.open_for_player(player)


func _on_upgrade_chosen(upgrade_id: String) -> void:
	upgrade_panel.visible = false
	player.apply_upgrade(upgrade_id)
	Input.action_release("ascend")
	Input.action_release("dash")
	if not TouchControls.is_orientation_blocked():
		get_tree().paused = false
	game_state = State.SPACE
	TouchControls.set_mode(TouchControls.Mode.SPACE)
	_play_music(_get_sector_music_path())


func _fade_screen(target_alpha: float, dur: float) -> void:
	if _transition_fade == null:
		return
	if DisplayServer.get_name() == "headless":
		_transition_fade.color.a = target_alpha
		return
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	tw.tween_property(_transition_fade, "color:a", target_alpha, dur)
	await tw.finished


# ==============================================================================
# SCORE, SECTOR ATMOSPHERE, PAUSE, SETTINGS, MUSIC, & LOCALIZATION
# ==============================================================================
func _on_enemy_defeated(pts: int, _pos: Vector3) -> void:
	wave_kills += 1
	player.on_enemy_killed()
	_add_score(pts)
	_shake_strength = maxf(_shake_strength, 0.22)
	explosion_sfx.pitch_scale = randf_range(0.88, 1.15)
	explosion_sfx.play()


func _add_score(pts: int) -> void:
	score += pts
	if score > best_score:
		best_score = score
		_is_new_best = true
		var now_ms := Time.get_ticks_msec()
		if now_ms - _last_best_save_ms > 2000:
			_last_best_save_ms = now_ms
			_save_best_score()
	_refresh_score_labels()


func _refresh_score_labels() -> void:
	score_label.text = Locale.t("score") % score
	if _best_hud_lbl != null:
		_best_hud_lbl.text = Locale.t("best_score") % best_score
	if _start_best_lbl != null:
		_start_best_lbl.text = Locale.t("best_score") % best_score


func _apply_sector_visuals(sector_idx: int, animate: bool) -> void:
	var clamped_s := clampi(sector_idx, 0, SECTOR_THEMES.size() - 1)
	var theme := SECTOR_THEMES[clamped_s]
	var p_tint: Color = theme["planet_tint"]
	var a_col: Color = theme["atmo"]
	var n_col: Color = theme["nebula"]
	# Shift ringed moon positions & orbital framing subtly per sector so Sector 5 feels distinct from Sector 1!
	if _ringed_worlds.size() >= 2:
		var ang := float(clamped_s) * 0.72
		_ringed_worlds[0].position = Vector3(172.0 * cos(ang) - 45.0 * sin(ang), 96.0 + float(clamped_s) * 8.0, -480.0 - float(clamped_s) * 18.0)
		_ringed_worlds[1].position = Vector3(-225.0 * cos(ang * 0.8), 118.0 - float(clamped_s) * 6.0, -540.0 + float(clamped_s) * 14.0)
	if not animate or DisplayServer.get_name() == "headless":
		if _planet_mat != null:
			_planet_mat.set_shader_parameter("sector_tint", p_tint)
			_planet_mat.set_shader_parameter("atmo_blue", a_col)
		if _atmo_mat != null:
			_atmo_mat.set_shader_parameter("atmo_color", a_col)
		if _sky_mat != null:
			_sky_mat.set_shader_parameter("sector_nebula_tint", n_col)
		return
	if _sector_tween != null and _sector_tween.is_valid():
		_sector_tween.kill()
	_sector_tween = create_tween()
	_sector_tween.set_parallel(true)
	if _planet_mat != null:
		_sector_tween.tween_property(_planet_mat, "shader_parameter/sector_tint", p_tint, 1.5)
		_sector_tween.tween_property(_planet_mat, "shader_parameter/atmo_blue", a_col, 1.5)
	if _atmo_mat != null:
		_sector_tween.tween_property(_atmo_mat, "shader_parameter/atmo_color", a_col, 1.5)
	if _sky_mat != null:
		_sector_tween.tween_property(_sky_mat, "shader_parameter/sector_nebula_tint", n_col, 1.5)


func _on_player_hp_changed(new_hp: int, max_hp_val: int) -> void:
	hp_bar.max_value = max_hp_val
	hp_bar.value = new_hp
	hp_label.text = Locale.t("hp_fraction") % [new_hp, max_hp_val]


func _on_player_shield_changed(new_shield: int, max_shield_val: int) -> void:
	if _shield_bar != null:
		_shield_bar.max_value = max_shield_val
		_shield_bar.value = new_shield
	if _shield_lbl != null:
		_shield_lbl.text = Locale.t("shield_fraction") % [new_shield, max_shield_val]


func _on_player_tier_changed(tier_index: int, _tier_name: String) -> void:
	tier_label.text = Locale.t("tier_%d" % clampi(tier_index, 0, 5))
	for i in range(_tier_buttons.size()):
		_tier_buttons[i].disabled = (i == tier_index)


func _on_player_buff_changed(rapid_left: float, rocket_left: float) -> void:
	if _buff_lbl == null:
		return
	var parts: PackedStringArray = PackedStringArray()
	if rapid_left > 0.05:
		parts.append(Locale.t("buff_rapid") % rapid_left)
	if rocket_left > 0.05:
		parts.append(Locale.t("buff_rockets") % rocket_left)
	_buff_lbl.visible = not parts.is_empty()
	_buff_lbl.text = "  •  ".join(parts)


func _on_player_damaged() -> void:
	_shake_strength = 0.55


func _on_player_died() -> void:
	explosion_sfx.pitch_scale = 0.65
	explosion_sfx.play()
	_trigger_game_over()


func _trigger_game_over() -> void:
	game_state = State.GAME_OVER
	_is_paused = false
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_save_best_score()
	hud_overlay.active_flight = false
	boss_panel.visible = false
	bottom_bar.visible = false
	if _warning_lbl != null:
		_warning_lbl.visible = false
	if boss_alarm_sfx != null:
		boss_alarm_sfx.stop()
	if pause_menu != null:
		pause_menu.visible = false
	game_over_title.text = Locale.t("game_over")
	var best_txt := (Locale.t("new_best") % best_score) if _is_new_best else (Locale.t("best_score") % best_score)
	final_score_label.text = "%s\n%s" % [Locale.t("score") % score, best_txt]
	restart_btn.text = Locale.t("play_again")
	game_over_panel.visible = true
	restart_btn.grab_focus()
	TouchControls.set_mode(TouchControls.Mode.HIDDEN)
	_play_music(MUSIC_MENU)


func _toggle_pause() -> void:
	if _transition_active or TouchControls.is_orientation_blocked():
		return
	if game_state != State.SPACE and game_state != State.BOARDING:
		return
	_is_paused = not _is_paused
	get_tree().paused = _is_paused
	if _is_paused:
		Engine.time_scale = 1.0
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		pause_menu.open_menu(_music_muted, _sandbox_enabled, _sfx_muted)
	else:
		pause_menu.visible = false
		Input.action_release("dash")
		Input.action_release("dodge")
		Input.action_release("ascend")
		Input.action_release("jump")
		if game_state == State.BOARDING and is_instance_valid(active_boarding) and not active_boarding._resolved and not TouchControls.is_touch_active() and DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _toggle_sandbox() -> void:
	_sandbox_enabled = not _sandbox_enabled
	bottom_bar.visible = _sandbox_enabled and game_state == State.SPACE
	pause_menu.sync_states(_music_muted, _sandbox_enabled, _sfx_muted)


func _toggle_camera_mode() -> void:
	_showcase_mode = not _showcase_mode
	player.is_showcase_mode = _showcase_mode
	cam_btn.text = Locale.t("cam_orbit") if _showcase_mode else Locale.t("cam_chase")


func _get_sector_music_path() -> String:
	var sector := next_boss_index % BOSS_SCORE_GAPS.size()
	var loop_count := int(next_boss_index / BOSS_SCORE_GAPS.size())
	if sector == BOSS_SCORE_GAPS.size() - 1:
		return MUSIC_FINAL
	if loop_count >= 1:
		return MUSIC_LOOP
	return MUSIC_LATE if next_boss_index >= 2 else MUSIC_EARLY


func _play_music(path: String) -> void:
	var track := ResourceLoader.load(path) as AudioStream
	if track == null:
		return
	if _music_muted:
		music_player.stream = track
		music_player.stop()
		return
	if music_player.stream == track and music_player.playing:
		return
	music_player.stream = track
	music_player.stream_paused = false
	music_player.play()


func _toggle_music() -> void:
	_music_muted = not _music_muted
	_apply_audio_bus_mutes()
	_save_audio_settings()
	if _music_muted:
		music_player.stop()
	elif music_player.stream != null and game_state != State.BOSS_INTRO:
		music_player.stream_paused = false
		music_player.play()
	if pause_menu != null:
		pause_menu.sync_states(_music_muted, _sandbox_enabled, _sfx_muted)


func _toggle_sfx() -> void:
	_sfx_muted = not _sfx_muted
	_apply_audio_bus_mutes()
	_save_audio_settings()
	if pause_menu != null:
		pause_menu.sync_states(_music_muted, _sandbox_enabled, _sfx_muted)


func _apply_audio_bus_mutes() -> void:
	var m_idx := AudioServer.get_bus_index(&"Music")
	if m_idx >= 0:
		AudioServer.set_bus_mute(m_idx, _music_muted)
	var s_idx := AudioServer.get_bus_index(&"SFX")
	if s_idx >= 0:
		AudioServer.set_bus_mute(s_idx, _sfx_muted)
	var u_idx := AudioServer.get_bus_index(&"UI")
	if u_idx >= 0:
		AudioServer.set_bus_mute(u_idx, _sfx_muted)


func _on_locale_changed(_lang: String) -> void:
	_apply_localization()


func _on_quality_changed(_preset: int) -> void:
	var indoors := (game_state == State.BOARDING and is_instance_valid(active_boarding))
	var fcol := active_boarding.get_fog_color() if indoors else Color(0.08, 0.14, 0.24)
	GraphicsSettings.apply_to_scene(world_env.environment, sun_light, get_viewport(), indoors, fcol)
	if _start_quality_btn != null:
		_start_quality_btn.text = Locale.t(GraphicsSettings.get_preset_locale_key())


func _apply_hud_safe_margins() -> void:
	var safe := UITheme3D.get_safe_margins(get_viewport())
	var l_pad := float(safe["left"])
	var t_pad := float(safe["top"])
	var r_pad := float(safe["right"])
	if top_left_hud != null:
		top_left_hud.offset_left = 152.0 + l_pad
		top_left_hud.offset_top = 20.0 + t_pad
		top_left_hud.offset_right = 460.0 + l_pad
		top_left_hud.offset_bottom = 205.0 + t_pad
	if boss_panel != null:
		boss_panel.offset_top = 18.0 + t_pad
	if controls_hint != null:
		controls_hint.offset_left = -660.0 - r_pad
		controls_hint.offset_top = 20.0 + t_pad
		controls_hint.offset_right = -24.0 - r_pad
		controls_hint.offset_bottom = 46.0 + t_pad


func _apply_localization() -> void:
	if _start_title_lbl != null:
		_start_title_lbl.text = Locale.t("game_title")
		_start_sub_lbl.text = Locale.t("game_subtitle")
		_start_play_btn.text = Locale.t("press_to_start")
		_start_lang_btn.text = Locale.t("lang_button")
		_start_quality_btn.text = Locale.t(GraphicsSettings.get_preset_locale_key())
		if _start_exit_btn != null:
			_start_exit_btn.text = Locale.t("exit_game")
	if _boost_lbl != null:
		_boost_lbl.text = Locale.t("boost_label")
	controls_hint.text = Locale.t("space_controls")
	tier_label.text = Locale.t("tier_%d" % clampi(player.current_tier, 0, 5))
	cam_btn.text = Locale.t("cam_orbit") if _showcase_mode else Locale.t("cam_chase")
	boss_btn.text = Locale.t("summon_boss")
	if is_instance_valid(active_boss):
		var b_sub := Locale.t("phase_2_tag") if active_boss.phase == 2 else Locale.t(active_boss.boss_subtitle)
		boss_name_label.text = "%s • %s" % [active_boss.boss_name, b_sub]
	_refresh_score_labels()
	hp_label.text = Locale.t("hp_fraction") % [player.hp, player.max_hp]
	if _shield_lbl != null:
		_shield_lbl.text = Locale.t("shield_fraction") % [player.shield, player.max_shield]
	telemetry_label.text = Locale.t("telemetry_fmt") % [
		int(player.velocity.length()),
		(next_boss_index % 5) + 1,
	]
	game_over_title.text = Locale.t("game_over")
	var best_txt := (Locale.t("new_best") % best_score) if _is_new_best else (Locale.t("best_score") % best_score)
	final_score_label.text = "%s\n%s" % [Locale.t("score") % score, best_txt]
	restart_btn.text = Locale.t("play_again")


func _load_best_score() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best_score = maxi(0, int(cfg.get_value("scores", "best_score", 0)))


func _save_best_score() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("scores", "best_score", best_score)
	cfg.save(SAVE_PATH)


func _load_audio_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		_music_muted = bool(cfg.get_value("audio", "music_muted", false))
		_sfx_muted = bool(cfg.get_value("audio", "sfx_muted", false))


func _save_audio_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("audio", "music_muted", _music_muted)
	cfg.set_value("audio", "sfx_muted", _sfx_muted)
	cfg.save(SETTINGS_PATH)
