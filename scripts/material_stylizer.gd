class_name MaterialStylizer
extends RefCounted
## Applies high-contrast AAA brushed metallic PBR, matte cloth, faceted crystal, & animated plasma
## shaders across all imported Blender starships, bosses, boarding characters, and 5-deck ship architecture.

static var _metal_shader: Shader = null
static var _plasma_shader: Shader = null
static var _crystal_shader: Shader = null
static var _canopy_shader: Shader = null
static var _cockpit_glass_shader: Shader = null
static var _hit_flash_shader: Shader = null
static var _hull_nrm_tex: Texture2D = null
static var _hull_orm_tex: Texture2D = null
static var _hull_win_tex: Texture2D = null
static var _cache: Dictionary = {}


static func clear_cache() -> void:
	_cache.clear()
	_metal_shader = null
	_plasma_shader = null
	_crystal_shader = null
	_canopy_shader = null
	_cockpit_glass_shader = null
	_hit_flash_shader = null
	_hull_nrm_tex = null
	_hull_orm_tex = null
	_hull_win_tex = null


static func _ensure_shaders() -> void:
	if _metal_shader == null:
		_metal_shader = load("res://shaders/aerospace_titanium.gdshader")
	if _plasma_shader == null:
		_plasma_shader = load("res://shaders/plasma_energy.gdshader")
	if _crystal_shader == null:
		_crystal_shader = load("res://shaders/crystal_prism.gdshader")
	if _canopy_shader == null:
		_canopy_shader = load("res://shaders/canopy_glass.gdshader")
	if _cockpit_glass_shader == null:
		_cockpit_glass_shader = load("res://shaders/cockpit_glass.gdshader")
	if _hit_flash_shader == null and ResourceLoader.exists("res://shaders/hit_flash_overlay.gdshader"):
		_hit_flash_shader = load("res://shaders/hit_flash_overlay.gdshader")
	if _hull_nrm_tex == null and ResourceLoader.exists("res://assets/textures/hull_detail_normal.png"):
		_hull_nrm_tex = ResourceLoader.load("res://assets/textures/hull_detail_normal.png") as Texture2D
	if _hull_orm_tex == null and ResourceLoader.exists("res://assets/textures/hull_detail_orm.png"):
		_hull_orm_tex = ResourceLoader.load("res://assets/textures/hull_detail_orm.png") as Texture2D
	if _hull_win_tex == null and ResourceLoader.exists("res://assets/textures/hull_windows_emissive.png"):
		_hull_win_tex = ResourceLoader.load("res://assets/textures/hull_windows_emissive.png") as Texture2D


static func _bind_hull_pbr(sm: ShaderMaterial, p_scale: float = 0.34, p_str: float = 0.85, nrm_str: float = 0.72, wear_str: float = 0.42, win_str: float = 0.0) -> void:
	if _hull_nrm_tex != null:
		sm.set_shader_parameter("detail_normal_tex", _hull_nrm_tex)
	if _hull_orm_tex != null:
		sm.set_shader_parameter("detail_orm_tex", _hull_orm_tex)
	if _hull_win_tex != null:
		sm.set_shader_parameter("detail_window_tex", _hull_win_tex)
	sm.set_shader_parameter("panel_scale", p_scale)
	sm.set_shader_parameter("panel_strength", p_str)
	sm.set_shader_parameter("normal_strength", nrm_str)
	sm.set_shader_parameter("edge_wear_strength", wear_str)
	sm.set_shader_parameter("window_glow_strength", win_str)


static func stylize_model(root: Node, unique_for_flash: bool = false, accent_override: Color = Color(-1, -1, -1)) -> Array[ShaderMaterial]:
	_ensure_shaders()
	var used_mats: Array[ShaderMaterial] = []
	var seen: Dictionary = {}
	var pbr_flash_overlay: ShaderMaterial = null
	if unique_for_flash and _hit_flash_shader != null:
		pbr_flash_overlay = ShaderMaterial.new()
		pbr_flash_overlay.shader = _hit_flash_shader
		pbr_flash_overlay.set_shader_parameter("hit_flash", 0.0)
	_walk_and_apply(root, unique_for_flash, accent_override, used_mats, seen, pbr_flash_overlay)
	return used_mats


static func _walk_and_apply(node: Node, unique_for_flash: bool, accent_override: Color, out_mats: Array[ShaderMaterial], seen: Dictionary, pbr_flash_overlay: ShaderMaterial = null) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var has_native_pbr := false
			var sc := mi.mesh.get_surface_count()
			for i in range(sc):
				var orig := mi.get_active_material(i)
				var mat_name := orig.resource_name if orig != null else ""
				if mat_name.to_lower().begins_with("pbr_"):
					has_native_pbr = true
					continue
				var sm := _resolve_material(mat_name, orig, unique_for_flash, accent_override)
				if sm != null:
					mi.set_surface_override_material(i, sm)
					if not seen.has(sm):
						seen[sm] = true
						out_mats.append(sm)
			if has_native_pbr and pbr_flash_overlay != null:
				mi.material_overlay = pbr_flash_overlay
				if not seen.has(pbr_flash_overlay):
					seen[pbr_flash_overlay] = true
					out_mats.append(pbr_flash_overlay)
	for child in node.get_children():
		_walk_and_apply(child, unique_for_flash, accent_override, out_mats, seen, pbr_flash_overlay)


static func _resolve_material(mat_name: String, orig: Material, unique_copy: bool, accent_override: Color) -> ShaderMaterial:
	var key := _classify_name(mat_name, orig)
	if key == "":
		return null
	var use_custom_accent := (key == "arch_accent_glow" and accent_override.r >= 0.0)
	var cache_key := key if not use_custom_accent else (key + "_" + accent_override.to_html(false))
	if not unique_copy and _cache.has(cache_key):
		return _cache[cache_key]

	var sm := _build_material(key, accent_override if use_custom_accent else Color(-1, -1, -1))
	if not unique_copy:
		_cache[cache_key] = sm
	return sm


static func _classify_name(mat_name: String, orig: Material) -> String:
	var n := mat_name.to_lower()

	# New Sculpted BREACH ZERO Boarding Characters (exact 2D sprite color & RTX 4080 PBR material separation!)
	if "hero_titanium_dark" in n: return "hero_armor_slate"
	if "hero_titanium_plate" in n: return "hero_plate_light"
	if "hero_undersuit" in n: return "hero_ballistic_weave"
	if "hero_steel_trim" in n: return "hero_gunmetal"
	if "hero_visor_cyan" in n: return "hero_visor_hud"
	if "hero_blade_cyan" in n: return "hero_plasma_blade"
	if "hero_blade_core" in n: return "hero_blade_filament"

	if "trooper_crimson_armor" in n: return "boarding_crimson"
	if "trooper_crimson_hi" in n: return "boarding_crimson_hi"
	if "trooper_dark_armor" in n: return "boarding_trooper_dark"
	if "trooper_charcoal_suit" in n: return "hero_ballistic_weave"
	if "trooper_steel_hose" in n: return "trooper_hose_steel"
	if "trooper_visor_red" in n: return "trooper_visor_hud"
	if "trooper_blade_molten" in n: return "trooper_molten_blade"
	if "trooper_blade_core" in n: return "trooper_molten_core"
	if "jetpack_core_orange" in n: return "volcanic_lava"

	if "elite_obsidian_iron" in n: return "boarding_elite_iron"
	if "elite_obsidian_plate" in n: return "boarding_elite_plate"
	if "elite_charcoal_suit" in n: return "hero_ballistic_weave"
	if "elite_bronze_gold" in n: return "elite_bronze_trim"
	if "elite_crimson_soot" in n: return "crimson_cloth_soot"
	if "elite_crimson_cape" in n: return "crimson_cloth"
	if "elite_visor_magma" in n: return "elite_visor_hud"
	if "elite_axe_magma" in n: return "elite_axe_magma"
	if "elite_axe_core" in n: return "elite_axe_core"
	if "jetpack_pouch_leather" in n: return "jetpack_pouch_leather"
	if "jetpack_rifle_glow" in n: return "elite_axe_magma"
	if "jetpack_thruster_core" in n: return "elite_axe_core"
	if "jetpack_visor_glow" in n: return "jetpack_visor_crimson"

	# New Sculpted 5-Deck Modular Boarding Architecture Kit!
	if "arch_dark_steel" in n: return "arch_dark_steel"
	if "arch_hull_plate" in n: return "arch_hull_plate"
	if "arch_steel_trim" in n: return "machined_steel"
	if "arch_copper_pipe" in n: return "aero_accent"
	if "arch_accent_glow" in n: return "arch_accent_glow"
	if "charger_crimson_hull" in n: return "crimson_armor"
	if "charger_vent_glow" in n or "reactor_plasma_core" in n: return "volcanic_lava"
	if "hive_arch_chitin" in n: return "hive_chitin"
	if "hive_arch_bone" in n: return "hive_bone"
	if "hive_arch_bioglow" in n: return "violet_bio_glow"
	if "prism_gold_core" in n: return "amber_core"
	if "prism_cyan_crystal" in n: return "crystal_cyan"
	if "prism_pink_crystal" in n: return "crystal_magenta"
	if "overlord_obs_iron" in n: return "obsidian_armor"
	if "overlord_steel_trim" in n: return "arch_hull_plate"
	if "overlord_magma_vein" in n: return "volcanic_lava"

	# Player Starfighter AAA materials
	if "wingmantitanium" in n: return "wingman_titanium"
	if "wingmanalloy" in n: return "wingman_alloy"
	if "wingmananodized" in n or "wingmancyan" in n: return "wingman_anodized_cyan"
	if "wingmanstealthcarbon" in n or "wingmancarbon" in n: return "wingman_stealth_carbon"
	if "wingmangoldprism" in n: return "wingman_gold_prism"
	if "wingmansapphireglass" in n: return "wingman_sapphire_glass"
	if "compressorbladeti" in n: return "compressor_blade_ti"
	if "aerotitanium" in n: return "aero_titanium"
	if "alloyplate" in n: return "alloy_plate"
	if "stealthcarbon" in n or "carboncomposite" in n: return "stealth_carbon"
	if "darkchassis" in n: return "dark_chassis"
	if "machinedsteel" in n: return "machined_steel"
	if "aeroaccent" in n or "coppertitanium" in n: return "aero_accent"
	if "armoredhose" in n: return "armored_hose"
	if "canopyamber" in n or "visoramber" in n or "dronecanopy" in n or "chargercanopy" in n: return "canopy_amber"
	if "cockpitglass" in n or "cockpit_glass" in n: return "cockpit_canopy_glass"
	if "cockpithud" in n or "cockpit_hud" in n: return "cockpit_hud_glow"
	if "cockpitseat" in n or "cockpit_seat" in n: return "hero_ballistic_weave"
	if "nozzleinconel" in n or "nozzle_inconel" in n: return "nozzle_inconel"
	if "enemyintakebounce" in n: return "enemy_intake_bounce"
	if "intakebounce" in n or "intake_bounce" in n: return "intake_bounce_glow"
	if "navgreen" in n or "nav_green" in n: return "emerald_glow"
	if "navred" in n or "nav_red" in n: return "crimson_energy"
	if "warningstencil" in n or "warning_stencil" in n or "cautionamber" in n: return "warning_stencil"
	if "anodizedcyan" in n or "anodized_cyan" in n or "cyantrim" in n: return "anodized_cyan_trim"
	if "canopy" in n: return "canopy_glass"
	if "plasmacyan" in n: return "plasma_cyan"
	if "reactorcore" in n: return "reactor_core"
	if "railcoil" in n: return "rail_coil"
	if "navled" in n: return "nav_led"

	# Boss 1-5 & Space Enemy materials (small craft satin military vs capital-ship windowed armor!)
	if "enemycrimsonhi" in n or "dronecrimsonhi" in n: return "enemy_crimson_hi"
	if "enemycrimsonhull" in n or "dronecrimson" in n: return "enemy_crimson_hull"
	if "enemyforgedsteel" in n or "enemysteeledge" in n or "dronesteel" in n: return "enemy_forged_steel"
	if "dronelensobsidian" in n: return "drone_lens_obsidian"
	if "droneamberpupil" in n: return "drone_amber_pupil"
	if "droneamberglass" in n or "ambercanopyglass" in n: return "drone_amber_glass"
	if "droneambercore" in n or "tankgoldcore" in n: return "amber_core"
	if "enemyintakebounce" in n: return "enemy_intake_bounce"
	if "enemythrustercore" in n: return "enemy_thruster_core"
	if "tankpurplehi" in n or "siegepurplehi" in n: return "tank_purple_hi"
	if "tankpurple" in n or "siegepurple" in n: return "tank_purple_armor"
	if "tankcrimsonera" in n: return "tank_crimson_era"
	if "tankfurnacecore" in n: return "tank_furnace_core"
	if "tankreactorglass" in n: return "tank_reactor_glass"
	if "tankscalewindow" in n: return "tank_scale_window"
	if "chargercrimsonhi" in n: return "charger_crimson_hi"
	if "chargercrimsonarmor" in n: return "charger_crimson_armor"
	if "chargerdarkcrimson" in n: return "charger_dark_crimson"
	if "chargergunmetal" in n: return "charger_gunmetal"
	if "chargertacticalstripe" in n: return "charger_tactical_stripe"
	if "chargerheatblued" in n: return "charger_heat_blued"
	if "chargerdecklightcool" in n: return "charger_deck_light_cool"
	if "chargermoltenycore" in n: return "charger_molten_y_core"
	if "chargermoltenyedge" in n: return "charger_molten_y_edge"
	if "chargerbridgeglass" in n: return "charger_bridge_glass"
	if "sentinelcrimsonhi" in n: return "sentinel_crimson_hi"
	if "sentinelcrimsonarmor" in n or "sentinelcrimson" in n: return "sentinel_crimson_armor"
	if "sentinelhulliron" in n: return "sentinel_hull_iron"
	if "sentinelhulldeck" in n: return "sentinel_hull_deck"
	if "sentinelsoot" in n: return "sentinel_soot_plate"
	if "sentineldeckwindowdim" in n: return "sentinel_deck_window_dim"
	if "sentineldeckwindow" in n: return "sentinel_deck_window"
	if "sentinelradiatorglow" in n: return "sentinel_radiator_glow"
	if "chargercrimson" in n or "enemycrimson" in n or "rocketred" in n: return "crimson_armor"
	if "sentinelredhi" in n or "chargerredhi" in n: return "crimson_hi"
	if "sentinelamber" in n or "prismgoldcore" in n or "rocketflame" in n or "tankgoldcore" in n: return "amber_core"
	if "hiveengineobsidian" in n: return "hive_engine_obsidian"
	if "hivechitinhi" in n: return "hive_chitin_hi"
	if "hivechitinarmor" in n: return "hive_chitin_armor"
	if "hivebonecrest" in n: return "hive_bone_crest"
	if "hivemembrane" in n: return "hive_membrane"
	if "hivegunmetalbio" in n: return "hive_gunmetal_bio"
	if "hivebioplasmacore" in n: return "hive_bio_plasma_core"
	if "hivebioplasmalava" in n or "hivebioplasemadeep" in n or "hivebioplasmadeep" in n: return "hive_bio_plasma_deep"
	if "hivebioglass" in n: return "hive_bio_glass"
	if "hivedeckwindow" in n: return "hive_deck_window"
	if "hivechitin" in n: return "hive_chitin"
	if "hivebone" in n: return "hive_bone"
	if "hivedarkbio" in n: return "obsidian_armor"
	if "overlordobsidianarmor" in n: return "overlord_obsidian_armor"
	if "overlordironplate" in n: return "overlord_iron_plate"
	if "overlordmagmaclaw" in n: return "overlord_magma_claw"
	if "overlordcharredcrimson" in n: return "overlord_charred_crimson"
	if "overlordmagmafissure" in n: return "overlord_magma_fissure"
	if "overlordfurnacecore" in n: return "overlord_furnace_core"
	if "overlordcrimsonheat" in n: return "overlord_crimson_heat"
	if "prismringslate" in n: return "prism_ring_slate"
	if "prismringsteel" in n: return "prism_ring_steel"
	if "prismgoldtrim" in n: return "prism_gold_trim"
	if "prismdarkchasm" in n: return "prism_dark_chasm"
	if "prismcrystalspire" in n: return "prism_crystal_spire"
	if "prismcrystalamethyst" in n: return "prism_crystal_amethyst"
	if "prismgoldsingularity" in n: return "prism_gold_singularity"
	if "prismcyanconduit" in n: return "prism_cyan_conduit"
	if "prismdeckwindowcool" in n: return "prism_deck_window_cool"
	if "prismpinkcrystal" in n or "prism_pink" in n: return "crystal_magenta"
	if "prismcyancrystal" in n or "prism_cyan" in n: return "crystal_cyan"
	if "hivebioglow" in n or "hiveheartcore" in n: return "violet_bio_glow"
	if "prismgunmetal" in n: return "aero_titanium"
	if "pickup_health" in n: return "emerald_glow"
	if "pickup_rapid_fire" in n: return "amber_core"
	if "pickup_rockets" in n: return "crimson_energy"

	# Generic fallbacks
	if "lava" in n or "magma" in n or "ember" in n or "core_hot" in n or "glow_orange" in n or "fire" in n:
		return "volcanic_lava"
	if "glow_red" in n or "crimson_glow" in n or "eye" in n or "laser" in n:
		return "crimson_energy"
	if "obsidian" in n or "carapace" in n or "charred" in n or "dark" in n:
		return "obsidian_armor"
	if "crimson" in n or "blood" in n or "red" in n:
		return "crimson_armor"
	if "gold" in n or "brass" in n or "bronze" in n:
		return "aero_accent"
	if "steel" in n or "chrome" in n or "metal" in n or "gunmetal" in n:
		return "machined_steel"
	if "cyan" in n or "plasma" in n or "shield" in n or "energy" in n:
		return "plasma_cyan"

	if orig is BaseMaterial3D:
		var bm := orig as BaseMaterial3D
		if bm.emission_enabled and bm.emission_energy_multiplier > 0.3:
			if bm.emission.r > bm.emission.b * 1.4:
				return "volcanic_lava"
			return "plasma_cyan"
		if bm.albedo_color.r > bm.albedo_color.b * 1.5 and bm.albedo_color.r > 0.25:
			return "crimson_armor"
		if bm.albedo_color.v < 0.20:
			return "obsidian_armor"
		return "aero_titanium"
	return "aero_titanium"


static func _build_material(key: String, custom_accent: Color) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	match key:
		"aero_titanium":
			# AAA RTX 4080 satin military gunmetal-slate titanium (#3D4A5C, ZERO baby-blue foil or mirror glare!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.060, 0.072, 0.094))
			sm.set_shader_parameter("color_light", Color(0.185, 0.214, 0.258))
			sm.set_shader_parameter("metallic_val", 0.78)
			sm.set_shader_parameter("rough_min", 0.42)
			sm.set_shader_parameter("rough_max", 0.56)
			sm.set_shader_parameter("specular_val", 0.46)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("clearcoat_rough", 0.28)
			sm.set_shader_parameter("rim_color", Color(0.32, 0.42, 0.56))
			sm.set_shader_parameter("rim_strength", 0.01)
		"alloy_plate":
			# Secondary satin machined titanium-grey armor plates, hatches, cowlings & structural frames (ZERO specular glare flare!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.128, 0.144, 0.172))
			sm.set_shader_parameter("color_light", Color(0.285, 0.314, 0.358))
			sm.set_shader_parameter("metallic_val", 0.80)
			sm.set_shader_parameter("rough_min", 0.42)
			sm.set_shader_parameter("rough_max", 0.56)
			sm.set_shader_parameter("specular_val", 0.42)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("clearcoat_rough", 0.28)
			sm.set_shader_parameter("rim_color", Color(0.40, 0.48, 0.60))
			sm.set_shader_parameter("rim_strength", 0.01)
		"anodized_cyan_trim":
			# PURE satin painted/anodized metallic cyan-steel armor (#277EA0, ZERO white sun-glint clipping!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.046, 0.178, 0.256))
			sm.set_shader_parameter("color_light", Color(0.135, 0.435, 0.575))
			sm.set_shader_parameter("metallic_val", 0.72)
			sm.set_shader_parameter("rough_min", 0.44)
			sm.set_shader_parameter("rough_max", 0.56)
			sm.set_shader_parameter("specular_val", 0.36)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.16, 0.52, 0.68))
			sm.set_shader_parameter("rim_strength", 0.01)
		"warning_stencil":
			# Restrained matte military aviation stencil amber-orange (intake danger chevrons & rail caution marks!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.42, 0.18, 0.03))
			sm.set_shader_parameter("color_light", Color(0.76, 0.38, 0.07))
			sm.set_shader_parameter("metallic_val", 0.14)
			sm.set_shader_parameter("rough_min", 0.58)
			sm.set_shader_parameter("rough_max", 0.72)
			sm.set_shader_parameter("specular_val", 0.28)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.70, 0.40, 0.12))
			sm.set_shader_parameter("rim_strength", 0.0)
		"stealth_carbon":
			# Forged matte radar-absorbing carbon-titanium stealth composite (subtle machined edge-sheen, ZERO rubber look!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.024, 0.029, 0.036))
			sm.set_shader_parameter("color_light", Color(0.068, 0.078, 0.094))
			sm.set_shader_parameter("metallic_val", 0.44)
			sm.set_shader_parameter("rough_min", 0.56)
			sm.set_shader_parameter("rough_max", 0.72)
			sm.set_shader_parameter("specular_val", 0.36)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("clearcoat_rough", 0.30)
			sm.set_shader_parameter("rim_color", Color(0.24, 0.32, 0.44))
			sm.set_shader_parameter("rim_strength", 0.01)
		"nozzle_inconel":
			# Authentic soot-charred heat-tempered burnt inconel / titanium nozzle petals (matte-satin oxidation, ZERO chrome mirror!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.048, 0.036, 0.038))
			sm.set_shader_parameter("color_light", Color(0.245, 0.168, 0.118))
			sm.set_shader_parameter("metallic_val", 0.86)
			sm.set_shader_parameter("rough_min", 0.36)
			sm.set_shader_parameter("rough_max", 0.56)
			sm.set_shader_parameter("specular_val", 0.44)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.22, 0.34, 0.72))
			sm.set_shader_parameter("rim_strength", 0.12)
		"wingman_titanium":
			# Weathered satin military gunmetal-slate titanium matching Player T1-T6 fleet DNA w/ crisp panel patina & chamfer wear!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.058, 0.072, 0.096))
			sm.set_shader_parameter("color_light", Color(0.195, 0.228, 0.278))
			sm.set_shader_parameter("metallic_val", 0.78)
			sm.set_shader_parameter("rough_min", 0.34)
			sm.set_shader_parameter("rough_max", 0.54)
			sm.set_shader_parameter("specular_val", 0.48)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.32, 0.44, 0.60))
			sm.set_shader_parameter("rim_strength", 0.015)
		"wingman_alloy":
			# Secondary lighter machined titanium access hatches, bezels & gimbal housings w/ high tonal contrast & bevel glints!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.140, 0.158, 0.190))
			sm.set_shader_parameter("color_light", Color(0.335, 0.368, 0.418))
			sm.set_shader_parameter("metallic_val", 0.84)
			sm.set_shader_parameter("rough_min", 0.30)
			sm.set_shader_parameter("rough_max", 0.48)
			sm.set_shader_parameter("specular_val", 0.50)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.42, 0.52, 0.66))
			sm.set_shader_parameter("rim_strength", 0.015)
		"wingman_anodized_cyan":
			# Weathered satin anodized metallic cyan-steel leading edges & trim matching Player fleet DNA (ZERO white sun glare!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.044, 0.175, 0.255))
			sm.set_shader_parameter("color_light", Color(0.140, 0.445, 0.590))
			sm.set_shader_parameter("metallic_val", 0.72)
			sm.set_shader_parameter("rough_min", 0.44)
			sm.set_shader_parameter("rough_max", 0.58)
			sm.set_shader_parameter("specular_val", 0.36)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.18, 0.56, 0.74))
			sm.set_shader_parameter("rim_strength", 0.012)
		"wingman_stealth_carbon":
			# Textured aerospace RAM carbon-titanium stealth composite (crisp composite micro-weave & wear, ZERO matte-black rubber!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.026, 0.032, 0.042))
			sm.set_shader_parameter("color_light", Color(0.088, 0.102, 0.124))
			sm.set_shader_parameter("metallic_val", 0.50)
			sm.set_shader_parameter("rough_min", 0.44)
			sm.set_shader_parameter("rough_max", 0.66)
			sm.set_shader_parameter("specular_val", 0.42)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.28, 0.38, 0.52))
			sm.set_shader_parameter("rim_strength", 0.015)
		"compressor_blade_ti":
			# Bright precision-machined raw titanium-silver compressor fan blades, IGVs & spinner (flashes crisply inside dark S-duct!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.32, 0.36, 0.42))
			sm.set_shader_parameter("color_light", Color(0.76, 0.81, 0.88))
			sm.set_shader_parameter("metallic_val", 0.94)
			sm.set_shader_parameter("rough_min", 0.18)
			sm.set_shader_parameter("rough_max", 0.28)
			sm.set_shader_parameter("specular_val", 0.64)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.62, 0.84, 1.00))
			sm.set_shader_parameter("rim_strength", 0.22)
		"wingman_gold_prism":
			# Bloom-controlled precision faceted warm-gold quantum AI core (matches 2D Color(1.0, 0.92, 0.45), ZERO white clipping!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.68, 0.38, 0.02))
			sm.set_shader_parameter("color_mid", Color(1.00, 0.78, 0.16))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.92, 0.48))
			sm.set_shader_parameter("emission_strength", 1.52)
			sm.set_shader_parameter("turbulence_scale", 14.0)
			sm.set_shader_parameter("flow_speed", 1.2)
		"wingman_sapphire_glass":
			# Crystal-clear faceted stealth-delta sapphire optical armor glass (razor specular edge glint, ZERO milky bubble!)
			sm.shader = _cockpit_glass_shader
			sm.set_shader_parameter("glass_deep", Color(0.008, 0.022, 0.038))
			sm.set_shader_parameter("glass_tint", Color(0.055, 0.165, 0.265))
			sm.set_shader_parameter("hud_glow", Color(0.28, 0.84, 1.00))
			sm.set_shader_parameter("hud_strength", 0.28)
			sm.set_shader_parameter("min_alpha", 0.06)
			sm.set_shader_parameter("max_alpha", 0.36)
		"intake_bounce_glow":
			# Crisp cool ice-blue internal compressor duct pre-ionization rim so spinning titanium fan blades shine in RTX!
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.04, 0.18, 0.32))
			sm.set_shader_parameter("color_mid", Color(0.14, 0.48, 0.74))
			sm.set_shader_parameter("color_hot", Color(0.46, 0.84, 1.00))
			sm.set_shader_parameter("emission_strength", 1.48)
			sm.set_shader_parameter("turbulence_scale", 10.0)
			sm.set_shader_parameter("flow_speed", 1.2)
		"enemy_crimson_hull":
			# Authentic weathered dark military oxblood-crimson composite (#7A1C1C under AgX sun, ZERO cherry plastic!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.068, 0.010, 0.011))
			sm.set_shader_parameter("color_light", Color(0.220, 0.032, 0.029))
			sm.set_shader_parameter("metallic_val", 0.34)
			sm.set_shader_parameter("rough_min", 0.46)
			sm.set_shader_parameter("rough_max", 0.66)
			sm.set_shader_parameter("specular_val", 0.36)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.58, 0.20, 0.14))
			sm.set_shader_parameter("rim_strength", 0.015)
		"enemy_crimson_hi":
			# Secondary panel-varied weathered military crimson armor plate for distinct bolted-plate tonal separation!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.112, 0.016, 0.016))
			sm.set_shader_parameter("color_light", Color(0.315, 0.048, 0.042))
			sm.set_shader_parameter("metallic_val", 0.42)
			sm.set_shader_parameter("rough_min", 0.42)
			sm.set_shader_parameter("rough_max", 0.60)
			sm.set_shader_parameter("specular_val", 0.40)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.68, 0.26, 0.18))
			sm.set_shader_parameter("rim_strength", 0.015)
		"enemy_forged_steel":
			# Battle-hardened brushed gunmetal forged titanium (#5A636E linear-calibrated — ZERO nuclear chrome bloom!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.095, 0.106, 0.122))
			sm.set_shader_parameter("color_light", Color(0.232, 0.252, 0.284))
			sm.set_shader_parameter("metallic_val", 0.84)
			sm.set_shader_parameter("rough_min", 0.38)
			sm.set_shader_parameter("rough_max", 0.52)
			sm.set_shader_parameter("specular_val", 0.44)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.48, 0.54, 0.64))
			sm.set_shader_parameter("rim_strength", 0.01)
		"drone_lens_obsidian":
			# Deep glossy obsidian-sapphire curved AI sensor eyeball dome providing razor contrast for golden reticle/pupil!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.008, 0.010, 0.016))
			sm.set_shader_parameter("color_light", Color(0.026, 0.032, 0.044))
			sm.set_shader_parameter("metallic_val", 0.25)
			sm.set_shader_parameter("rough_min", 0.04)
			sm.set_shader_parameter("rough_max", 0.09)
			sm.set_shader_parameter("specular_val", 0.95)
			sm.set_shader_parameter("clearcoat_val", 1.0)
			sm.set_shader_parameter("clearcoat_rough", 0.02)
			sm.set_shader_parameter("rim_color", Color(0.95, 0.52, 0.12))
			sm.set_shader_parameter("rim_strength", 0.08)
		"drone_amber_pupil":
			# Focused bloom-controlled golden-amber optical targeting reticle & directional AI pupil (ZERO ping-pong washout!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.76, 0.24, 0.01))
			sm.set_shader_parameter("color_mid", Color(1.00, 0.62, 0.06))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.92, 0.45))
			sm.set_shader_parameter("emission_strength", 2.35)
			sm.set_shader_parameter("turbulence_scale", 14.0)
			sm.set_shader_parameter("flow_speed", 1.8)
		"drone_amber_glass":
			# Rich smoked dichroic amber-obsidian armored sensor canopy revealing mechanical 6-blade iris & directional eye!
			sm.shader = _cockpit_glass_shader
			sm.set_shader_parameter("glass_deep", Color(0.042, 0.015, 0.002))
			sm.set_shader_parameter("glass_tint", Color(0.36, 0.145, 0.018))
			sm.set_shader_parameter("hud_glow", Color(1.00, 0.54, 0.06))
			sm.set_shader_parameter("hud_strength", 0.58)
			sm.set_shader_parameter("min_alpha", 0.22)
			sm.set_shader_parameter("max_alpha", 0.86)
		"enemy_intake_bounce":
			# Crisp warm crimson-amber internal compressor duct illumination so twisted brushed-steel fan blades flash crisply!
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.26, 0.04, 0.01))
			sm.set_shader_parameter("color_mid", Color(0.68, 0.18, 0.04))
			sm.set_shader_parameter("color_hot", Color(0.95, 0.42, 0.10))
			sm.set_shader_parameter("emission_strength", 1.45)
			sm.set_shader_parameter("turbulence_scale", 10.0)
			sm.set_shader_parameter("flow_speed", 1.2)
		"enemy_thruster_core":
			# Disciplined fiery crimson-orange internal afterburner core keeping all 10 burnt-inconel petals razor sharp!
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.58, 0.06, 0.01))
			sm.set_shader_parameter("color_mid", Color(0.96, 0.26, 0.04))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.72, 0.24))
			sm.set_shader_parameter("emission_strength", 1.38)
			sm.set_shader_parameter("turbulence_scale", 6.5)
			sm.set_shader_parameter("flow_speed", 1.85)
		"sentinel_crimson_armor":
			# Matte-satin battle-scarred military oxblood-crimson warship paint w/ bare-metal chipped edge wear (ZERO glossy ABS plastic!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.058, 0.010, 0.011))
			sm.set_shader_parameter("color_light", Color(0.245, 0.032, 0.028))
			sm.set_shader_parameter("metallic_val", 0.24)
			sm.set_shader_parameter("rough_min", 0.52)
			sm.set_shader_parameter("rough_max", 0.76)
			sm.set_shader_parameter("specular_val", 0.30)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.54, 0.20, 0.14))
			sm.set_shader_parameter("rim_strength", 0.008)
		"sentinel_crimson_hi":
			# Secondary panel-varied weathered military oxblood bastion plating w/ chalky worn roughness & steel chamfer chips!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.095, 0.016, 0.015))
			sm.set_shader_parameter("color_light", Color(0.325, 0.048, 0.038))
			sm.set_shader_parameter("metallic_val", 0.28)
			sm.set_shader_parameter("rough_min", 0.48)
			sm.set_shader_parameter("rough_max", 0.70)
			sm.set_shader_parameter("specular_val", 0.32)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.62, 0.24, 0.16))
			sm.set_shader_parameter("rim_strength", 0.008)
		"sentinel_hull_iron":
			# Heavy battle-hardened dark forged battleship gunmetal superstructure & recessed girder trenches!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.036, 0.040, 0.048))
			sm.set_shader_parameter("color_light", Color(0.132, 0.144, 0.166))
			sm.set_shader_parameter("metallic_val", 0.80)
			sm.set_shader_parameter("rough_min", 0.42)
			sm.set_shader_parameter("rough_max", 0.66)
			sm.set_shader_parameter("specular_val", 0.42)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.40, 0.46, 0.56))
			sm.set_shader_parameter("rim_strength", 0.008)
		"sentinel_hull_deck":
			# Battle-scarred weathered forged steel battleship bumpers, turret barbettes & hull ribs (full weathering parity w/ crimson!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.068, 0.074, 0.088))
			sm.set_shader_parameter("color_light", Color(0.215, 0.232, 0.264))
			sm.set_shader_parameter("metallic_val", 0.82)
			sm.set_shader_parameter("rough_min", 0.44)
			sm.set_shader_parameter("rough_max", 0.70)
			sm.set_shader_parameter("specular_val", 0.38)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.46, 0.54, 0.66))
			sm.set_shader_parameter("rim_strength", 0.008)
		"sentinel_soot_plate":
			# Carbon-scorched matte blast shielding around gun breeches, radiator exhausts & thruster cowlings!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.018, 0.019, 0.022))
			sm.set_shader_parameter("color_light", Color(0.062, 0.064, 0.072))
			sm.set_shader_parameter("metallic_val", 0.42)
			sm.set_shader_parameter("rough_min", 0.64)
			sm.set_shader_parameter("rough_max", 0.88)
			sm.set_shader_parameter("specular_val", 0.24)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.26, 0.28, 0.34))
			sm.set_shader_parameter("rim_strength", 0.005)
		"sentinel_deck_window":
			# Micro pinpoint ivory-amber capital-ship crew cabin window slits (true 250m dreadnought scale!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.76, 0.44, 0.12))
			sm.set_shader_parameter("color_mid", Color(1.00, 0.84, 0.46))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.97, 0.86))
			sm.set_shader_parameter("emission_strength", 2.15)
			sm.set_shader_parameter("turbulence_scale", 8.0)
			sm.set_shader_parameter("flow_speed", 0.15)
		"sentinel_deck_window_dim":
			# Secondary dimmed cool-amber crew compartment slits for organic inhabited orbital warship lighting rhythm!
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.32, 0.18, 0.06))
			sm.set_shader_parameter("color_mid", Color(0.68, 0.46, 0.20))
			sm.set_shader_parameter("color_hot", Color(0.88, 0.72, 0.48))
			sm.set_shader_parameter("emission_strength", 1.10)
			sm.set_shader_parameter("turbulence_scale", 8.0)
			sm.set_shader_parameter("flow_speed", 0.12)
		"sentinel_radiator_glow":
			# Restrained deep furnace ember thermal glow strictly recessed behind dark battleship cooling louvers!
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.42, 0.06, 0.01))
			sm.set_shader_parameter("color_mid", Color(0.92, 0.28, 0.04))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.66, 0.18))
			sm.set_shader_parameter("emission_strength", 1.45)
			sm.set_shader_parameter("turbulence_scale", 6.0)
			sm.set_shader_parameter("flow_speed", 1.0)
		"tank_purple_armor":
			# Battle-scarred military slate-violet armored fortress plating w/ crisp panel seams, grime & edge wear (ZERO vinyl plastic!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.056, 0.044, 0.092))
			sm.set_shader_parameter("color_light", Color(0.168, 0.136, 0.244))
			sm.set_shader_parameter("metallic_val", 0.64)
			sm.set_shader_parameter("rough_min", 0.38)
			sm.set_shader_parameter("rough_max", 0.66)
			sm.set_shader_parameter("specular_val", 0.44)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.50, 0.36, 0.68))
			sm.set_shader_parameter("rim_strength", 0.015)
		"tank_purple_hi":
			# Secondary lighter weathered slate-violet armor plate w/ tonal breakup & chipped titanium bevel wear!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.092, 0.074, 0.144))
			sm.set_shader_parameter("color_light", Color(0.242, 0.198, 0.334))
			sm.set_shader_parameter("metallic_val", 0.68)
			sm.set_shader_parameter("rough_min", 0.36)
			sm.set_shader_parameter("rough_max", 0.60)
			sm.set_shader_parameter("specular_val", 0.46)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.58, 0.42, 0.76))
			sm.set_shader_parameter("rim_strength", 0.015)
		"tank_crimson_era":
			# Weathered dark oxblood-crimson Explosive Reactive Armor (ERA) blocks w/ panel-seam grime & bare-steel edge chipping!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.064, 0.010, 0.011))
			sm.set_shader_parameter("color_light", Color(0.255, 0.038, 0.034))
			sm.set_shader_parameter("metallic_val", 0.42)
			sm.set_shader_parameter("rough_min", 0.40)
			sm.set_shader_parameter("rough_max", 0.68)
			sm.set_shader_parameter("specular_val", 0.40)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.62, 0.22, 0.14))
			sm.set_shader_parameter("rim_strength", 0.015)
		"tank_furnace_core":
			# Blinding white-gold incandescent deep reactor furnace plasma heart!
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.95, 0.42, 0.04))
			sm.set_shader_parameter("color_mid", Color(1.00, 0.80, 0.24))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.99, 0.86))
			sm.set_shader_parameter("emission_strength", 3.6)
			sm.set_shader_parameter("turbulence_scale", 10.0)
			sm.set_shader_parameter("flow_speed", 2.4)
		"tank_reactor_glass":
			# Crystal-clear armored optical containment lens (ZERO cloudy orange plastic saucer from oblique angles!)
			sm.shader = _cockpit_glass_shader
			sm.set_shader_parameter("glass_deep", Color(0.010, 0.005, 0.002))
			sm.set_shader_parameter("glass_tint", Color(0.14, 0.065, 0.012))
			sm.set_shader_parameter("hud_glow", Color(1.00, 0.64, 0.14))
			sm.set_shader_parameter("hud_strength", 0.24)
			sm.set_shader_parameter("min_alpha", 0.05)
			sm.set_shader_parameter("max_alpha", 0.34)
		"tank_scale_window":
			# Pinpoint warm-amber orbital warship hull deck & nav scale micro-slits!
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.70, 0.36, 0.06))
			sm.set_shader_parameter("color_mid", Color(1.00, 0.72, 0.22))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.95, 0.72))
			sm.set_shader_parameter("emission_strength", 2.2)
			sm.set_shader_parameter("turbulence_scale", 8.0)
			sm.set_shader_parameter("flow_speed", 0.4)
		"hero_armor_slate":
			# Tier 1: Gritty matte military charcoal-slate composite armor (exact hero_idle.png #232c3b-#2f3b4d, ZERO aqua plastic!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.068, 0.084, 0.118))
			sm.set_shader_parameter("color_light", Color(0.155, 0.192, 0.255))
			sm.set_shader_parameter("metallic_val", 0.36)
			sm.set_shader_parameter("rough_min", 0.52)
			sm.set_shader_parameter("rough_max", 0.74)
			sm.set_shader_parameter("specular_val", 0.42)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.32, 0.40, 0.52))
			sm.set_shader_parameter("rim_strength", 0.03)
			_bind_hull_pbr(sm, 2.2, 0.85, 0.82, 0.62, 0.0)
		"hero_plate_light":
			# Tier 1b: Gritty matte-brushed neutral steel-grey chest carapace, pauldrons & greaves (#5d6b7d, ZERO teal cast!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.20, 0.23, 0.28))
			sm.set_shader_parameter("color_light", Color(0.36, 0.41, 0.48))
			sm.set_shader_parameter("metallic_val", 0.58)
			sm.set_shader_parameter("rough_min", 0.42)
			sm.set_shader_parameter("rough_max", 0.64)
			sm.set_shader_parameter("specular_val", 0.48)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.48, 0.54, 0.62))
			sm.set_shader_parameter("rim_strength", 0.03)
			_bind_hull_pbr(sm, 2.4, 0.85, 0.80, 0.68, 0.0)
		"hero_ballistic_weave":
			# Tier 2: Dead-matte near-black ribbed Kevlar undersuit (ZERO orange/peach sheen on throat/neck!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.018, 0.021, 0.028))
			sm.set_shader_parameter("color_light", Color(0.048, 0.054, 0.068))
			sm.set_shader_parameter("metallic_val", 0.02)
			sm.set_shader_parameter("rough_min", 0.86)
			sm.set_shader_parameter("rough_max", 0.96)
			sm.set_shader_parameter("specular_val", 0.14)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.08, 0.12, 0.18))
			sm.set_shader_parameter("rim_strength", 0.0)
			_bind_hull_pbr(sm, 6.2, 0.82, 0.96, 0.0, 0.0)
		"hero_gunmetal":
			# Tier 3: Dark brushed gunmetal hardware (hilt, thruster bells, belt clasps, ear comms)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.06, 0.07, 0.09))
			sm.set_shader_parameter("color_light", Color(0.16, 0.18, 0.22))
			sm.set_shader_parameter("metallic_val", 0.84)
			sm.set_shader_parameter("rough_min", 0.34)
			sm.set_shader_parameter("rough_max", 0.50)
			sm.set_shader_parameter("specular_val", 0.54)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.28, 0.36, 0.46))
			sm.set_shader_parameter("rim_strength", 0.03)
			_bind_hull_pbr(sm, 3.2, 0.80, 0.72, 0.55, 0.0)
		"hero_visor_hud":
			# Deep smoked sapphire-obsidian reflective ODST visor glass with inner cyan HUD glow (NO pastel sticker!)
			sm.shader = _canopy_shader
			sm.set_shader_parameter("glass_deep", Color(0.004, 0.026, 0.055))
			sm.set_shader_parameter("glass_tint", Color(0.025, 0.28, 0.46))
			sm.set_shader_parameter("hud_glow", Color(0.10, 0.92, 1.00))
			sm.set_shader_parameter("hud_strength", 1.35)
		"hero_plasma_blade":
			# Sleek razor-crisp cyan plasma blade edge (controlled bloom, NO blotchy cloud noise!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.06, 0.76, 1.00))
			sm.set_shader_parameter("color_mid", Color(0.38, 0.94, 1.00))
			sm.set_shader_parameter("color_hot", Color(0.90, 0.99, 1.00))
			sm.set_shader_parameter("emission_strength", 3.1)
			sm.set_shader_parameter("turbulence_scale", 28.0)
			sm.set_shader_parameter("flow_speed", 5.2)
		"hero_blade_filament":
			# Incandescent crisp white-cyan central energy core spine
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.75, 0.96, 1.00))
			sm.set_shader_parameter("color_mid", Color(0.94, 0.99, 1.00))
			sm.set_shader_parameter("color_hot", Color(1.00, 1.00, 1.00))
			sm.set_shader_parameter("emission_strength", 4.4)
			sm.set_shader_parameter("turbulence_scale", 32.0)
			sm.set_shader_parameter("flow_speed", 6.0)
		"boarding_crimson":
			# Matte battle-worn military crimson ceramic-steel with crisp chipped metal edge-wear (ZERO satin plastic!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.145, 0.018, 0.018))
			sm.set_shader_parameter("color_light", Color(0.355, 0.044, 0.038))
			sm.set_shader_parameter("metallic_val", 0.34)
			sm.set_shader_parameter("rough_min", 0.50)
			sm.set_shader_parameter("rough_max", 0.74)
			sm.set_shader_parameter("specular_val", 0.34)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.54, 0.22, 0.16))
			sm.set_shader_parameter("rim_strength", 0.02)
			_bind_hull_pbr(sm, 1.55, 0.65, 0.48, 0.90, 0.0)
		"boarding_crimson_hi":
			# Weathered matte dark-scarlet armor highlights with crisp bare-metal chipped edge wear!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.22, 0.028, 0.026))
			sm.set_shader_parameter("color_light", Color(0.46, 0.064, 0.056))
			sm.set_shader_parameter("metallic_val", 0.38)
			sm.set_shader_parameter("rough_min", 0.50)
			sm.set_shader_parameter("rough_max", 0.72)
			sm.set_shader_parameter("specular_val", 0.40)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.62, 0.26, 0.18))
			sm.set_shader_parameter("rim_strength", 0.02)
			_bind_hull_pbr(sm, 2.4, 0.90, 0.90, 0.88, 0.0)
		"boarding_trooper_dark":
			# Matte battle-scarred dark gunmetal-charcoal helmet, boots & thighs
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.048, 0.052, 0.062))
			sm.set_shader_parameter("color_light", Color(0.135, 0.145, 0.168))
			sm.set_shader_parameter("metallic_val", 0.44)
			sm.set_shader_parameter("rough_min", 0.52)
			sm.set_shader_parameter("rough_max", 0.74)
			sm.set_shader_parameter("specular_val", 0.38)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.32, 0.24, 0.24))
			sm.set_shader_parameter("rim_strength", 0.02)
			_bind_hull_pbr(sm, 2.5, 0.90, 0.90, 0.76, 0.0)
		"trooper_hose_steel":
			# Heavy corrugated brushed forged steel for cyborg hoses, bolts & machete spine!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.12, 0.13, 0.15))
			sm.set_shader_parameter("color_light", Color(0.32, 0.34, 0.38))
			sm.set_shader_parameter("metallic_val", 0.88)
			sm.set_shader_parameter("rough_min", 0.28)
			sm.set_shader_parameter("rough_max", 0.48)
			sm.set_shader_parameter("specular_val", 0.56)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.55, 0.45, 0.40))
			sm.set_shader_parameter("rim_strength", 0.02)
			_bind_hull_pbr(sm, 3.6, 0.85, 0.86, 0.65, 0.0)
		"trooper_visor_hud":
			# Deep crimson-red glowing optical Y-visor (NEVER blows out to white glare!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.42, 0.015, 0.006))
			sm.set_shader_parameter("color_mid", Color(0.95, 0.08, 0.02))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.36, 0.08))
			sm.set_shader_parameter("emission_strength", 2.35)
			sm.set_shader_parameter("turbulence_scale", 22.0)
			sm.set_shader_parameter("flow_speed", 2.4)
		"trooper_molten_blade":
			# Deep molten crimson-red heated machete body (NOT yellow-gold!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.55, 0.015, 0.006))
			sm.set_shader_parameter("color_mid", Color(0.98, 0.09, 0.018))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.38, 0.06))
			sm.set_shader_parameter("emission_strength", 3.1)
			sm.set_shader_parameter("turbulence_scale", 26.0)
			sm.set_shader_parameter("flow_speed", 4.6)
		"trooper_molten_core":
			# Hot incandescent orange-white concentrated strictly along sharpened cutting bevel!
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(1.00, 0.28, 0.04))
			sm.set_shader_parameter("color_mid", Color(1.00, 0.66, 0.22))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.94, 0.72))
			sm.set_shader_parameter("emission_strength", 4.2)
			sm.set_shader_parameter("turbulence_scale", 30.0)
			sm.set_shader_parameter("flow_speed", 5.5)
		"boarding_elite_iron":
			# Heavy battle-scarred forged obsidian-charcoal steel (organic roughness/edge-wear, ZERO grid-tile seams!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.042, 0.044, 0.050))
			sm.set_shader_parameter("color_light", Color(0.155, 0.162, 0.178))
			sm.set_shader_parameter("metallic_val", 0.84)
			sm.set_shader_parameter("rough_min", 0.38)
			sm.set_shader_parameter("rough_max", 0.64)
			sm.set_shader_parameter("specular_val", 0.48)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.65, 0.48, 0.34))
			sm.set_shader_parameter("rim_strength", 0.02)
			_bind_hull_pbr(sm, 1.25, 0.52, 0.34, 0.72, 0.0)
		"boarding_elite_plate":
			# Forged gunmetal-steel beveled highlight plates (helmet ridge, breastplate keel, poleyn centers, sabaton lames)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.088, 0.092, 0.102))
			sm.set_shader_parameter("color_light", Color(0.250, 0.260, 0.282))
			sm.set_shader_parameter("metallic_val", 0.88)
			sm.set_shader_parameter("rough_min", 0.32)
			sm.set_shader_parameter("rough_max", 0.54)
			sm.set_shader_parameter("specular_val", 0.52)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.76, 0.56, 0.38))
			sm.set_shader_parameter("rim_strength", 0.02)
			_bind_hull_pbr(sm, 1.35, 0.50, 0.32, 0.78, 0.0)
		"elite_bronze_trim":
			# Patinated antique hammered bronze / aged burnished brass (tamed roughness floor -> ZERO white glare blowout!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.165, 0.110, 0.058))
			sm.set_shader_parameter("color_light", Color(0.505, 0.345, 0.178))
			sm.set_shader_parameter("metallic_val", 0.88)
			sm.set_shader_parameter("rough_min", 0.38)
			sm.set_shader_parameter("rough_max", 0.58)
			sm.set_shader_parameter("specular_val", 0.44)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.88, 0.66, 0.38))
			sm.set_shader_parameter("rim_strength", 0.015)
			_bind_hull_pbr(sm, 1.50, 0.46, 0.30, 0.64, 0.0)
		"elite_visor_hud":
			# Fierce molten gold-white inner core transitioning to fiery orange-red edges (exact elite_idle.png!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.95, 0.18, 0.02))
			sm.set_shader_parameter("color_mid", Color(1.00, 0.62, 0.08))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.96, 0.72))
			sm.set_shader_parameter("emission_strength", 3.4)
			sm.set_shader_parameter("turbulence_scale", 24.0)
			sm.set_shader_parameter("flow_speed", 2.6)
		"elite_axe_magma":
			# Deep volcanic magma-red-orange cracks & inner cutting bevel (elite_idle.png, ZERO flat peach washout!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.45, 0.025, 0.004))
			sm.set_shader_parameter("color_mid", Color(0.98, 0.19, 0.015))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.58, 0.08))
			sm.set_shader_parameter("emission_strength", 2.9)
			sm.set_shader_parameter("turbulence_scale", 22.0)
			sm.set_shader_parameter("flow_speed", 3.2)
		"elite_axe_core":
			# Blazing incandescent amber-gold razor crescent cutting edge (elite_idle.png!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(1.00, 0.32, 0.02))
			sm.set_shader_parameter("color_mid", Color(1.00, 0.68, 0.12))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.94, 0.60))
			sm.set_shader_parameter("emission_strength", 3.9)
			sm.set_shader_parameter("turbulence_scale", 28.0)
			sm.set_shader_parameter("flow_speed", 4.5)
		"jetpack_pouch_leather":
			# Crisp unmistakable matte saddle-brown leather/polymer tactical pouches & rifle foregrip (jetpack_hover.png!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.155, 0.082, 0.034))
			sm.set_shader_parameter("color_light", Color(0.385, 0.225, 0.098))
			sm.set_shader_parameter("metallic_val", 0.04)
			sm.set_shader_parameter("rough_min", 0.74)
			sm.set_shader_parameter("rough_max", 0.92)
			sm.set_shader_parameter("specular_val", 0.18)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.42, 0.25, 0.12))
			sm.set_shader_parameter("rim_strength", 0.01)
			_bind_hull_pbr(sm, 3.8, 0.45, 0.38, 0.18, 0.0)
		"jetpack_visor_crimson":
			# Fierce molten crimson-orange angular T-visor (exact jetpack_hover.png — NOT pale yellow!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.72, 0.03, 0.008))
			sm.set_shader_parameter("color_mid", Color(1.00, 0.22, 0.025))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.62, 0.12))
			sm.set_shader_parameter("emission_strength", 3.1)
			sm.set_shader_parameter("turbulence_scale", 22.0)
			sm.set_shader_parameter("flow_speed", 2.8)
		"crystal_cyan":
			sm.shader = _crystal_shader
			sm.set_shader_parameter("body_deep", Color(0.03, 0.22, 0.42))
			sm.set_shader_parameter("body_mid", Color(0.08, 0.64, 0.90))
			sm.set_shader_parameter("rim_glow", Color(0.40, 0.96, 1.00))
			sm.set_shader_parameter("emission_strength", 0.92)
		"crystal_magenta":
			sm.shader = _crystal_shader
			sm.set_shader_parameter("body_deep", Color(0.26, 0.04, 0.38))
			sm.set_shader_parameter("body_mid", Color(0.72, 0.16, 0.82))
			sm.set_shader_parameter("rim_glow", Color(1.00, 0.52, 0.98))
			sm.set_shader_parameter("emission_strength", 0.92)
		"dark_chassis":
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.028, 0.036, 0.052))
			sm.set_shader_parameter("color_light", Color(0.064, 0.078, 0.104))
			sm.set_shader_parameter("metallic_val", 0.84)
			sm.set_shader_parameter("rough_min", 0.28)
			sm.set_shader_parameter("rough_max", 0.46)
			sm.set_shader_parameter("grain_scale", 56.0)
			sm.set_shader_parameter("micro_bump", 0.05)
			sm.set_shader_parameter("rim_color", Color(0.14, 0.56, 0.88))
			sm.set_shader_parameter("rim_strength", 0.08)
		"arch_dark_steel":
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.056, 0.068, 0.088))
			sm.set_shader_parameter("color_light", Color(0.124, 0.146, 0.178))
			sm.set_shader_parameter("metallic_val", 0.82)
			sm.set_shader_parameter("rough_min", 0.24)
			sm.set_shader_parameter("rough_max", 0.44)
			sm.set_shader_parameter("grain_scale", 18.0)
			sm.set_shader_parameter("micro_bump", 0.085)
			sm.set_shader_parameter("rim_color", Color(0.38, 0.62, 0.88))
			sm.set_shader_parameter("rim_strength", 0.09)
		"arch_hull_plate":
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.115, 0.138, 0.172))
			sm.set_shader_parameter("color_light", Color(0.215, 0.248, 0.296))
			sm.set_shader_parameter("metallic_val", 0.78)
			sm.set_shader_parameter("rough_min", 0.22)
			sm.set_shader_parameter("rough_max", 0.42)
			sm.set_shader_parameter("grain_scale", 22.0)
			sm.set_shader_parameter("micro_bump", 0.08)
			sm.set_shader_parameter("rim_color", Color(0.48, 0.70, 0.94))
			sm.set_shader_parameter("rim_strength", 0.10)
		"arch_accent_glow":
			var c := custom_accent if custom_accent.r >= 0.0 else Color(1.0, 0.34, 0.10)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", c * 0.35)
			sm.set_shader_parameter("color_mid", c)
			sm.set_shader_parameter("color_hot", c.lerp(Color.WHITE, 0.62))
			sm.set_shader_parameter("emission_strength", 2.8)
			sm.set_shader_parameter("turbulence_scale", 4.5)
			sm.set_shader_parameter("flow_speed", 1.1)
		"machined_steel":
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.24, 0.28, 0.34))
			sm.set_shader_parameter("color_light", Color(0.42, 0.48, 0.55))
			sm.set_shader_parameter("metallic_val", 0.92)
			sm.set_shader_parameter("rough_min", 0.15)
			sm.set_shader_parameter("rough_max", 0.28)
			sm.set_shader_parameter("grain_scale", 48.0)
			sm.set_shader_parameter("micro_bump", 0.035)
			sm.set_shader_parameter("rim_color", Color(0.50, 0.82, 1.0))
			sm.set_shader_parameter("rim_strength", 0.08)
		"aero_accent":
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.38, 0.24, 0.09))
			sm.set_shader_parameter("color_light", Color(0.68, 0.44, 0.16))
			sm.set_shader_parameter("metallic_val", 0.92)
			sm.set_shader_parameter("rough_min", 0.16)
			sm.set_shader_parameter("rough_max", 0.30)
			sm.set_shader_parameter("grain_scale", 48.0)
			sm.set_shader_parameter("micro_bump", 0.04)
			sm.set_shader_parameter("rim_color", Color(1.0, 0.72, 0.28))
			sm.set_shader_parameter("rim_strength", 0.12)
		"armored_hose":
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.020, 0.025, 0.036))
			sm.set_shader_parameter("color_light", Color(0.056, 0.068, 0.088))
			sm.set_shader_parameter("metallic_val", 0.45)
			sm.set_shader_parameter("rough_min", 0.42)
			sm.set_shader_parameter("rough_max", 0.62)
			sm.set_shader_parameter("grain_scale", 32.0)
			sm.set_shader_parameter("micro_bump", 0.12)
			sm.set_shader_parameter("rim_strength", 0.08)
		"crimson_cloth":
			# Heavy weathered dark burgundy-crimson woven wool cape & tabard (subtle fine weave, ZERO panel-grid seams!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.058, 0.008, 0.010))
			sm.set_shader_parameter("color_light", Color(0.240, 0.028, 0.026))
			sm.set_shader_parameter("metallic_val", 0.0)
			sm.set_shader_parameter("rough_min", 0.88)
			sm.set_shader_parameter("rough_max", 0.98)
			sm.set_shader_parameter("specular_val", 0.08)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.28, 0.06, 0.05))
			sm.set_shader_parameter("rim_strength", 0.01)
			_bind_hull_pbr(sm, 9.5, 0.35, 0.28, 0.0, 0.0)
		"crimson_cloth_soot":
			# Dark soot/ash-stained inner cloak lining & frayed lower hem weave for dramatic multi-tonal cloth weathering!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.024, 0.005, 0.006))
			sm.set_shader_parameter("color_light", Color(0.105, 0.014, 0.014))
			sm.set_shader_parameter("metallic_val", 0.0)
			sm.set_shader_parameter("rough_min", 0.90)
			sm.set_shader_parameter("rough_max", 0.99)
			sm.set_shader_parameter("specular_val", 0.06)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.18, 0.04, 0.04))
			sm.set_shader_parameter("rim_strength", 0.01)
			_bind_hull_pbr(sm, 20.0, 0.88, 0.96, 0.0, 0.0)
		"canopy_glass":
			sm.shader = _canopy_shader
			sm.set_shader_parameter("glass_deep", Color(0.008, 0.036, 0.075))
			sm.set_shader_parameter("glass_tint", Color(0.04, 0.20, 0.34))
			sm.set_shader_parameter("hud_glow", Color(0.12, 0.90, 1.00))
			sm.set_shader_parameter("hud_strength", 0.72)
		"cockpit_canopy_glass":
			# Dark smoked supersonic polycarbonate canopy glass — crisp Fresnel glare, ZERO milky cloudiness!
			sm.shader = _cockpit_glass_shader
			sm.set_shader_parameter("glass_deep", Color(0.004, 0.018, 0.036))
			sm.set_shader_parameter("glass_tint", Color(0.024, 0.18, 0.34))
			sm.set_shader_parameter("hud_glow", Color(0.06, 0.84, 1.00))
			sm.set_shader_parameter("hud_strength", 0.46)
			sm.set_shader_parameter("min_alpha", 0.26)
			sm.set_shader_parameter("max_alpha", 0.86)
		"cockpit_hud_glow":
			# Disciplined crisp cyan cockpit MFD telemetry & holographic combiner (NO blinding white floodlight!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.01, 0.36, 0.68))
			sm.set_shader_parameter("color_mid", Color(0.06, 0.82, 0.98))
			sm.set_shader_parameter("color_hot", Color(0.55, 0.96, 1.00))
			sm.set_shader_parameter("emission_strength", 1.55)
			sm.set_shader_parameter("turbulence_scale", 14.0)
			sm.set_shader_parameter("flow_speed", 1.4)
		"canopy_amber":
			sm.shader = _canopy_shader
			sm.set_shader_parameter("glass_deep", Color(0.075, 0.022, 0.005))
			sm.set_shader_parameter("glass_tint", Color(0.28, 0.10, 0.02))
			sm.set_shader_parameter("hud_glow", Color(1.00, 0.56, 0.08))
			sm.set_shader_parameter("hud_strength", 0.95)
		"plasma_cyan":
			# Disciplined precision recessed micro-waveguide cyan slit (ZERO white blowout or wing glare puddle!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.00, 0.18, 0.44))
			sm.set_shader_parameter("color_mid", Color(0.04, 0.62, 0.88))
			sm.set_shader_parameter("color_hot", Color(0.38, 0.88, 0.98))
			sm.set_shader_parameter("emission_strength", 1.28)
			sm.set_shader_parameter("turbulence_scale", 10.0)
			sm.set_shader_parameter("flow_speed", 1.35)
		"reactor_core":
			# Disciplined deep sapphire internal afterburner core so all 10 burnt-inconel petals remain razor sharp!
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.04, 0.32, 0.72))
			sm.set_shader_parameter("color_mid", Color(0.14, 0.68, 0.94))
			sm.set_shader_parameter("color_hot", Color(0.62, 0.92, 1.00))
			sm.set_shader_parameter("emission_strength", 1.24)
			sm.set_shader_parameter("turbulence_scale", 6.5)
			sm.set_shader_parameter("flow_speed", 1.85)
		"rail_coil":
			# Vivid violet-lavender magnetic railgun induction coils (signature Tier 5 plasma focal accent!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.26, 0.08, 0.78))
			sm.set_shader_parameter("color_mid", Color(0.62, 0.34, 1.00))
			sm.set_shader_parameter("color_hot", Color(0.88, 0.76, 1.00))
			sm.set_shader_parameter("emission_strength", 2.35)
			sm.set_shader_parameter("turbulence_scale", 8.0)
			sm.set_shader_parameter("flow_speed", 2.2)
		"nav_led":
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.72, 0.22, 0.02))
			sm.set_shader_parameter("color_mid", Color(1.00, 0.52, 0.05))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.88, 0.35))
			sm.set_shader_parameter("emission_strength", 2.8)
			sm.set_shader_parameter("turbulence_scale", 5.0)
			sm.set_shader_parameter("flow_speed", 0.5)
		"volcanic_lava":
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.42, 0.03, 0.01))
			sm.set_shader_parameter("color_mid", Color(1.00, 0.28, 0.02))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.86, 0.22))
			sm.set_shader_parameter("emission_strength", 3.4)
			sm.set_shader_parameter("turbulence_scale", 4.2)
			sm.set_shader_parameter("flow_speed", 1.25)
		"crimson_energy":
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.45, 0.02, 0.04))
			sm.set_shader_parameter("color_mid", Color(1.00, 0.14, 0.08))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.68, 0.26))
			sm.set_shader_parameter("emission_strength", 3.2)
			sm.set_shader_parameter("turbulence_scale", 5.5)
			sm.set_shader_parameter("flow_speed", 1.65)
		"obsidian_armor":
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.030, 0.028, 0.042))
			sm.set_shader_parameter("color_light", Color(0.095, 0.090, 0.118))
			sm.set_shader_parameter("metallic_val", 0.86)
			sm.set_shader_parameter("rough_min", 0.18)
			sm.set_shader_parameter("rough_max", 0.30)
			sm.set_shader_parameter("clearcoat_val", 0.56)
			sm.set_shader_parameter("panel_scale", 0.85)
			sm.set_shader_parameter("panel_strength", 0.36)
			sm.set_shader_parameter("rim_color", Color(1.0, 0.34, 0.06))
			sm.set_shader_parameter("rim_strength", 0.20)
		"charger_crimson_armor":
			# Desaturated battle-worn matte-satin military oxblood armor (#7C1B1C range) w/ bare-titanium edge chips & scorch (ZERO glossy cherry plastic!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.088, 0.015, 0.015))
			sm.set_shader_parameter("color_light", Color(0.242, 0.038, 0.034))
			sm.set_shader_parameter("metallic_val", 0.26)
			sm.set_shader_parameter("rough_min", 0.54)
			sm.set_shader_parameter("rough_max", 0.78)
			sm.set_shader_parameter("specular_val", 0.28)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.46, 0.16, 0.12))
			sm.set_shader_parameter("rim_strength", 0.02)
		"charger_crimson_hi":
			# Weathered dry military dark-crimson secondary bevel plates (#942725 range) w/ sharp chipped steel edges!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.132, 0.022, 0.020))
			sm.set_shader_parameter("color_light", Color(0.325, 0.052, 0.044))
			sm.set_shader_parameter("metallic_val", 0.28)
			sm.set_shader_parameter("rough_min", 0.50)
			sm.set_shader_parameter("rough_max", 0.72)
			sm.set_shader_parameter("specular_val", 0.32)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.54, 0.20, 0.14))
			sm.set_shader_parameter("rim_strength", 0.025)
		"charger_dark_crimson":
			# Deep carbon-darkened oxblood shadow plates (#5E1315 range) for stark multi-panel military contrast!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.056, 0.010, 0.011))
			sm.set_shader_parameter("color_light", Color(0.148, 0.024, 0.022))
			sm.set_shader_parameter("metallic_val", 0.32)
			sm.set_shader_parameter("rough_min", 0.58)
			sm.set_shader_parameter("rough_max", 0.82)
			sm.set_shader_parameter("specular_val", 0.26)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.34, 0.12, 0.10))
			sm.set_shader_parameter("rim_strength", 0.015)
		"charger_gunmetal":
			# Cold brushed forged military charcoal-titanium structural chassis (#242932, matte-metallic, ZERO glossy black plastic!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.046, 0.052, 0.064))
			sm.set_shader_parameter("color_light", Color(0.165, 0.180, 0.208))
			sm.set_shader_parameter("metallic_val", 0.86)
			sm.set_shader_parameter("rough_min", 0.42)
			sm.set_shader_parameter("rough_max", 0.64)
			sm.set_shader_parameter("specular_val", 0.44)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.46, 0.54, 0.66))
			sm.set_shader_parameter("rim_strength", 0.03)
		"charger_tactical_stripe":
			# Flat weathered dark slate-grey military squadron stencil & tactical hull marking stripe!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.16, 0.17, 0.19))
			sm.set_shader_parameter("color_light", Color(0.34, 0.36, 0.38))
			sm.set_shader_parameter("metallic_val", 0.18)
			sm.set_shader_parameter("rough_min", 0.66)
			sm.set_shader_parameter("rough_max", 0.86)
			sm.set_shader_parameter("specular_val", 0.22)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_strength", 0.01)
		"charger_heat_blued":
			# Heat-blued & soot-oxidized titanium exhaust transition collar ahead of burnt-inconel thrusters!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.075, 0.068, 0.115))
			sm.set_shader_parameter("color_light", Color(0.220, 0.165, 0.235))
			sm.set_shader_parameter("metallic_val", 0.90)
			sm.set_shader_parameter("rough_min", 0.34)
			sm.set_shader_parameter("rough_max", 0.56)
			sm.set_shader_parameter("specular_val", 0.52)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.54, 0.44, 0.72))
			sm.set_shader_parameter("rim_strength", 0.03)
		"charger_deck_light_cool":
			# Crisp cool-white industrial overhead hangar gantry & cabin strip lighting (contrasts warm amber windows!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.55, 0.78, 0.96))
			sm.set_shader_parameter("color_mid", Color(0.84, 0.93, 1.00))
			sm.set_shader_parameter("color_hot", Color(1.00, 1.00, 1.00))
			sm.set_shader_parameter("emission_strength", 2.95)
			sm.set_shader_parameter("turbulence_scale", 6.0)
			sm.set_shader_parameter("flow_speed", 0.05)
		"charger_molten_y_core":
			# Razor-sharp incandescent white-gold central plasma filament of the Y-chevron furnace!
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(1.00, 0.56, 0.08))
			sm.set_shader_parameter("color_mid", Color(1.00, 0.88, 0.46))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.99, 0.90))
			sm.set_shader_parameter("emission_strength", 4.2)
			sm.set_shader_parameter("turbulence_scale", 18.0)
			sm.set_shader_parameter("flow_speed", 2.2)
		"charger_molten_y_edge":
			# Deep blazing molten volcanic crimson-orange Y-chevron furnace recess flanking the incandescent spine!
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.58, 0.04, 0.006))
			sm.set_shader_parameter("color_mid", Color(1.00, 0.24, 0.02))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.62, 0.10))
			sm.set_shader_parameter("emission_strength", 2.75)
			sm.set_shader_parameter("turbulence_scale", 14.0)
			sm.set_shader_parameter("flow_speed", 1.8)
		"charger_bridge_glass":
			# Armored optical quartz canopy over molten furnace — crisp dark-tinted Fresnel reflection, ultra-clear center!
			sm.shader = _cockpit_glass_shader
			sm.set_shader_parameter("glass_deep", Color(0.015, 0.008, 0.008))
			sm.set_shader_parameter("glass_tint", Color(0.18, 0.07, 0.03))
			sm.set_shader_parameter("hud_glow", Color(1.00, 0.42, 0.08))
			sm.set_shader_parameter("hud_strength", 0.22)
			sm.set_shader_parameter("min_alpha", 0.10)
			sm.set_shader_parameter("max_alpha", 0.72)
		"crimson_armor":
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.30, 0.034, 0.032))
			sm.set_shader_parameter("color_light", Color(0.64, 0.098, 0.076))
			sm.set_shader_parameter("metallic_val", 0.74)
			sm.set_shader_parameter("rough_min", 0.16)
			sm.set_shader_parameter("rough_max", 0.28)
			sm.set_shader_parameter("clearcoat_val", 0.68)
			sm.set_shader_parameter("clearcoat_rough", 0.09)
			sm.set_shader_parameter("panel_scale", 0.90)
			sm.set_shader_parameter("panel_strength", 0.36)
			sm.set_shader_parameter("rim_color", Color(1.0, 0.44, 0.16))
			sm.set_shader_parameter("rim_strength", 0.16)
		"crimson_hi":
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.48, 0.060, 0.046))
			sm.set_shader_parameter("color_light", Color(0.80, 0.148, 0.100))
			sm.set_shader_parameter("metallic_val", 0.78)
			sm.set_shader_parameter("rough_min", 0.14)
			sm.set_shader_parameter("rough_max", 0.25)
			sm.set_shader_parameter("clearcoat_val", 0.72)
			sm.set_shader_parameter("clearcoat_rough", 0.08)
			sm.set_shader_parameter("panel_scale", 1.05)
			sm.set_shader_parameter("panel_strength", 0.32)
			sm.set_shader_parameter("rim_color", Color(1.0, 0.58, 0.24))
			sm.set_shader_parameter("rim_strength", 0.16)
		"amber_core":
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.58, 0.20, 0.02))
			sm.set_shader_parameter("color_mid", Color(1.00, 0.62, 0.08))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.94, 0.58))
			sm.set_shader_parameter("emission_strength", 2.8)
			sm.set_shader_parameter("turbulence_scale", 5.5)
			sm.set_shader_parameter("flow_speed", 1.3)
		"hive_chitin_armor":
			# Silky weathered volcanic-plum armored insectoid carapace (ZERO speckled grey asphalt, ZERO glossy vinyl!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.024, 0.011, 0.042))
			sm.set_shader_parameter("color_light", Color(0.118, 0.046, 0.182))
			sm.set_shader_parameter("metallic_val", 0.34)
			sm.set_shader_parameter("rough_min", 0.46)
			sm.set_shader_parameter("rough_max", 0.68)
			sm.set_shader_parameter("specular_val", 0.38)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.68, 0.24, 0.94))
			sm.set_shader_parameter("rim_strength", 0.06)
		"hive_chitin_hi":
			# Battle-scoured pale-amethyst outer chitin ridge armor w/ sharp bone-silver edge wear & directional sheen!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.068, 0.036, 0.112))
			sm.set_shader_parameter("color_light", Color(0.215, 0.132, 0.295))
			sm.set_shader_parameter("metallic_val", 0.32)
			sm.set_shader_parameter("rough_min", 0.44)
			sm.set_shader_parameter("rough_max", 0.66)
			sm.set_shader_parameter("specular_val", 0.40)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.78, 0.40, 1.00))
			sm.set_shader_parameter("rim_strength", 0.065)
		"hive_bone_crest":
			# Fibrous weathered warm-ivory/ash calcified bone ridges, talons & osteoderm spines (ZERO flat Play-Doh chalk!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.135, 0.108, 0.158))
			sm.set_shader_parameter("color_light", Color(0.425, 0.375, 0.468))
			sm.set_shader_parameter("metallic_val", 0.16)
			sm.set_shader_parameter("rough_min", 0.46)
			sm.set_shader_parameter("rough_max", 0.72)
			sm.set_shader_parameter("specular_val", 0.34)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.82, 0.68, 0.92))
			sm.set_shader_parameter("rim_strength", 0.04)
		"hive_membrane":
			# Rich veined blood-plum organic patagium wing webbing & inner muscular joint sinew!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.082, 0.016, 0.038))
			sm.set_shader_parameter("color_light", Color(0.265, 0.056, 0.098))
			sm.set_shader_parameter("metallic_val", 0.10)
			sm.set_shader_parameter("rough_min", 0.34)
			sm.set_shader_parameter("rough_max", 0.62)
			sm.set_shader_parameter("specular_val", 0.42)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.68, 0.16, 0.42))
			sm.set_shader_parameter("rim_strength", 0.06)
		"hive_gunmetal_bio":
			# Dark forged bio-alloy mechanical ribcages, docking cradles & recessed gill framing!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.036, 0.030, 0.052))
			sm.set_shader_parameter("color_light", Color(0.132, 0.118, 0.175))
			sm.set_shader_parameter("metallic_val", 0.84)
			sm.set_shader_parameter("rough_min", 0.36)
			sm.set_shader_parameter("rough_max", 0.58)
			sm.set_shader_parameter("specular_val", 0.48)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.58, 0.38, 0.84))
			sm.set_shader_parameter("rim_strength", 0.045)
		"hive_engine_obsidian":
			# Charred dark plum-obsidian scorched titanium thruster cowls & 12-petal exhaust nozzles (ZERO clashing steampunk bronze!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.022, 0.018, 0.034))
			sm.set_shader_parameter("color_light", Color(0.098, 0.080, 0.128))
			sm.set_shader_parameter("metallic_val", 0.88)
			sm.set_shader_parameter("rough_min", 0.32)
			sm.set_shader_parameter("rough_max", 0.54)
			sm.set_shader_parameter("specular_val", 0.54)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.66, 0.32, 0.96))
			sm.set_shader_parameter("rim_strength", 0.05)
		"hive_bio_plasma_core":
			# Disciplined rich glowing hot orchid-magenta inner heart & brood-egg core (ZERO white cotton-candy blowout!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.42, 0.04, 0.72))
			sm.set_shader_parameter("color_mid", Color(0.86, 0.24, 0.98))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.70, 1.00))
			sm.set_shader_parameter("emission_strength", 2.35)
			sm.set_shader_parameter("turbulence_scale", 22.0)
			sm.set_shader_parameter("flow_speed", 2.6)
		"hive_bio_plasma_deep":
			# Moody deep veined bioluminescent indigo-violet organic sac tissue (preserves crisp internal veins & dark pulse contrast!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.14, 0.01, 0.32))
			sm.set_shader_parameter("color_mid", Color(0.56, 0.08, 0.82))
			sm.set_shader_parameter("color_hot", Color(0.86, 0.28, 0.98))
			sm.set_shader_parameter("emission_strength", 1.38)
			sm.set_shader_parameter("turbulence_scale", 26.0)
			sm.set_shader_parameter("flow_speed", 1.8)
		"hive_bio_glass":
			# Dark smoked translucent violet crystalline brood-chamber lens membrane (lets veined violet core shine cleanly!)
			sm.shader = _cockpit_glass_shader
			sm.set_shader_parameter("glass_deep", Color(0.018, 0.005, 0.032))
			sm.set_shader_parameter("glass_tint", Color(0.12, 0.025, 0.20))
			sm.set_shader_parameter("hud_glow", Color(0.76, 0.22, 0.96))
			sm.set_shader_parameter("hud_strength", 0.24)
			sm.set_shader_parameter("min_alpha", 0.16)
			sm.set_shader_parameter("max_alpha", 0.78)
		"hive_deck_window":
			# Pinpoint recessed cool-violet biomechanical ocelli / pore telemetry lights (ZERO bright yellow/blue human office strips!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.42, 0.12, 0.82))
			sm.set_shader_parameter("color_mid", Color(0.76, 0.42, 0.98))
			sm.set_shader_parameter("color_hot", Color(0.96, 0.82, 1.00))
			sm.set_shader_parameter("emission_strength", 1.95)
			sm.set_shader_parameter("turbulence_scale", 8.0)
			sm.set_shader_parameter("flow_speed", 0.18)
		"hive_chitin":
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.09, 0.024, 0.14))
			sm.set_shader_parameter("color_light", Color(0.26, 0.078, 0.36))
			sm.set_shader_parameter("metallic_val", 0.52)
			sm.set_shader_parameter("rough_min", 0.16)
			sm.set_shader_parameter("rough_max", 0.30)
			sm.set_shader_parameter("clearcoat_val", 0.72)
			sm.set_shader_parameter("clearcoat_rough", 0.10)
			sm.set_shader_parameter("panel_strength", 0.15)
			sm.set_shader_parameter("rim_color", Color(0.88, 0.32, 1.0))
			sm.set_shader_parameter("rim_strength", 0.22)
		"hive_bone":
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.28, 0.23, 0.32))
			sm.set_shader_parameter("color_light", Color(0.52, 0.44, 0.58))
			sm.set_shader_parameter("metallic_val", 0.34)
			sm.set_shader_parameter("rough_min", 0.24)
			sm.set_shader_parameter("rough_max", 0.38)
			sm.set_shader_parameter("clearcoat_val", 0.38)
			sm.set_shader_parameter("panel_strength", 0.10)
			sm.set_shader_parameter("rim_color", Color(0.88, 0.58, 1.0))
			sm.set_shader_parameter("rim_strength", 0.16)
		"violet_bio_glow":
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.38, 0.04, 0.64))
			sm.set_shader_parameter("color_mid", Color(0.92, 0.28, 1.00))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.84, 1.00))
			sm.set_shader_parameter("emission_strength", 3.2)
			sm.set_shader_parameter("turbulence_scale", 6.5)
			sm.set_shader_parameter("flow_speed", 1.5)
		"overlord_obsidian_armor":
			# Hammered, pitted cast volcanic basalt-obsidian warship armor (ZERO barcode streaks, ZERO glossy origami sheet glare, legible ventral bevels!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.042, 0.038, 0.046))
			sm.set_shader_parameter("color_light", Color(0.158, 0.146, 0.168))
			sm.set_shader_parameter("metallic_val", 0.62)
			sm.set_shader_parameter("rough_min", 0.52)
			sm.set_shader_parameter("rough_max", 0.78)
			sm.set_shader_parameter("specular_val", 0.34)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.92, 0.38, 0.14))
			sm.set_shader_parameter("rim_strength", 0.045)
			sm.set_shader_parameter("isotropic_grain", 1.0)
		"overlord_iron_plate":
			# Forged pitted battleship charcoal-iron gun housings, chevron vents, keel ribs & citadel bastions (ZERO barcode streaks!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.072, 0.068, 0.078))
			sm.set_shader_parameter("color_light", Color(0.245, 0.236, 0.258))
			sm.set_shader_parameter("metallic_val", 0.82)
			sm.set_shader_parameter("rough_min", 0.42)
			sm.set_shader_parameter("rough_max", 0.68)
			sm.set_shader_parameter("specular_val", 0.42)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.95, 0.50, 0.22))
			sm.set_shader_parameter("rim_strength", 0.04)
			sm.set_shader_parameter("isotropic_grain", 1.0)
		"overlord_magma_claw":
			# Forged edge-worn faceted volcanic obsidian-steel for the 8 mechanically hinged talons (ZERO glossy black plastic!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.038, 0.032, 0.036))
			sm.set_shader_parameter("color_light", Color(0.195, 0.172, 0.168))
			sm.set_shader_parameter("metallic_val", 0.88)
			sm.set_shader_parameter("rough_min", 0.32)
			sm.set_shader_parameter("rough_max", 0.54)
			sm.set_shader_parameter("specular_val", 0.54)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(1.00, 0.48, 0.12))
			sm.set_shader_parameter("rim_strength", 0.065)
			sm.set_shader_parameter("isotropic_grain", 1.0)
		"overlord_charred_crimson":
			# Soot-scorched matte volcanic rust-crimson slag trim plates, wing trailing edges & breech armor (ZERO barcode streaks!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.095, 0.018, 0.015))
			sm.set_shader_parameter("color_light", Color(0.320, 0.064, 0.042))
			sm.set_shader_parameter("metallic_val", 0.38)
			sm.set_shader_parameter("rough_min", 0.54)
			sm.set_shader_parameter("rough_max", 0.80)
			sm.set_shader_parameter("specular_val", 0.30)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(1.00, 0.36, 0.10))
			sm.set_shader_parameter("rim_strength", 0.04)
			sm.set_shader_parameter("isotropic_grain", 1.0)
		"overlord_magma_fissure":
			# Multi-stop fractured volcanic magma fissures & ribbed lava hoses (dark cracked slag islands over roaring orange-white convection!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.42, 0.025, 0.004))
			sm.set_shader_parameter("color_mid", Color(1.00, 0.28, 0.015))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.90, 0.42))
			sm.set_shader_parameter("emission_strength", 3.35)
			sm.set_shader_parameter("turbulence_scale", 10.5)
			sm.set_shader_parameter("flow_speed", 2.4)
			sm.set_shader_parameter("crust_strength", 0.78)
		"overlord_furnace_core":
			# Boiling recessed volcanic vortex heart w/ white-yellow thermal veins & dark fractured floating slag crust!
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.68, 0.08, 0.008))
			sm.set_shader_parameter("color_mid", Color(1.00, 0.44, 0.03))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.96, 0.68))
			sm.set_shader_parameter("emission_strength", 3.25)
			sm.set_shader_parameter("turbulence_scale", 8.5)
			sm.set_shader_parameter("flow_speed", 3.0)
			sm.set_shader_parameter("crust_strength", 0.58)
		"overlord_crimson_heat":
			# Deep cherry-red recessed weapon radiator cooling slots & furnace vent heat soak!
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.32, 0.015, 0.004))
			sm.set_shader_parameter("color_mid", Color(0.95, 0.14, 0.015))
			sm.set_shader_parameter("color_hot", Color(1.00, 0.56, 0.10))
			sm.set_shader_parameter("emission_strength", 2.35)
			sm.set_shader_parameter("turbulence_scale", 12.0)
			sm.set_shader_parameter("flow_speed", 1.8)
			sm.set_shader_parameter("crust_strength", 0.30)
		"prism_ring_slate":
			# Battle-weathered ancient orbital Dyson-citadel dark titanium-slate armor w/ sharp silver chamfer edge wear & panel breakup!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.038, 0.046, 0.062))
			sm.set_shader_parameter("color_light", Color(0.162, 0.184, 0.224))
			sm.set_shader_parameter("metallic_val", 0.84)
			sm.set_shader_parameter("rough_min", 0.38)
			sm.set_shader_parameter("rough_max", 0.64)
			sm.set_shader_parameter("specular_val", 0.48)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.36, 0.72, 0.94))
			sm.set_shader_parameter("rim_strength", 0.03)
		"prism_ring_steel":
			# Brushed machined celestial-titanium pylon plates, cross-ribs & citadel armor caps w/ bare-silver bevel highlights!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.095, 0.112, 0.142))
			sm.set_shader_parameter("color_light", Color(0.285, 0.320, 0.378))
			sm.set_shader_parameter("metallic_val", 0.88)
			sm.set_shader_parameter("rough_min", 0.30)
			sm.set_shader_parameter("rough_max", 0.56)
			sm.set_shader_parameter("specular_val", 0.54)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.52, 0.82, 1.00))
			sm.set_shader_parameter("rim_strength", 0.03)
		"prism_gold_trim":
			# Rich warm royal burnished imperial gold busbars, clasps & gyro stabilizer halos (ZERO muddy olive-green tint!)
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.28, 0.15, 0.022))
			sm.set_shader_parameter("color_light", Color(0.84, 0.56, 0.135))
			sm.set_shader_parameter("metallic_val", 0.94)
			sm.set_shader_parameter("rough_min", 0.20)
			sm.set_shader_parameter("rough_max", 0.40)
			sm.set_shader_parameter("specular_val", 0.68)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(1.00, 0.84, 0.42))
			sm.set_shader_parameter("rim_strength", 0.03)
		"prism_dark_chasm":
			# Deep matte carbon-titanium recessed mechanical trench, baffle cavities & internal thruster/window wells!
			sm.shader = _metal_shader
			sm.set_shader_parameter("color_dark", Color(0.014, 0.018, 0.026))
			sm.set_shader_parameter("color_light", Color(0.056, 0.064, 0.082))
			sm.set_shader_parameter("metallic_val", 0.54)
			sm.set_shader_parameter("rough_min", 0.56)
			sm.set_shader_parameter("rough_max", 0.80)
			sm.set_shader_parameter("specular_val", 0.28)
			sm.set_shader_parameter("clearcoat_val", 0.0)
			sm.set_shader_parameter("rim_color", Color(0.22, 0.56, 0.82))
			sm.set_shader_parameter("rim_strength", 0.015)
		"prism_crystal_spire":
			# Deep cut midnight-sapphire -> cobalt jewel crystals w/ razor white-cyan facet ridge gleams & subtle violet dispersion (ZERO milky chalk!)
			sm.shader = _crystal_shader
			sm.set_shader_parameter("body_deep", Color(0.004, 0.026, 0.105))
			sm.set_shader_parameter("body_mid", Color(0.020, 0.24, 0.58))
			sm.set_shader_parameter("rim_glow", Color(0.54, 0.96, 1.00))
			sm.set_shader_parameter("secondary_tint", Color(0.56, 0.12, 0.92))
			sm.set_shader_parameter("secondary_mix", 0.26)
			sm.set_shader_parameter("emission_strength", 0.98)
			sm.set_shader_parameter("caustic_strength", 0.22)
			sm.set_shader_parameter("metallic_val", 0.14)
			sm.set_shader_parameter("rough_val", 0.045)
		"prism_crystal_amethyst":
			# Deep cut obsidian-plum -> imperial royal-amethyst crystals w/ electric orchid-cyan facet ridge sparkle (ZERO bubblegum wax!)
			sm.shader = _crystal_shader
			sm.set_shader_parameter("body_deep", Color(0.052, 0.004, 0.120))
			sm.set_shader_parameter("body_mid", Color(0.46, 0.048, 0.62))
			sm.set_shader_parameter("rim_glow", Color(1.00, 0.52, 0.98))
			sm.set_shader_parameter("secondary_tint", Color(0.18, 0.86, 1.00))
			sm.set_shader_parameter("secondary_mix", 0.24)
			sm.set_shader_parameter("emission_strength", 1.12)
			sm.set_shader_parameter("caustic_strength", 0.24)
			sm.set_shader_parameter("metallic_val", 0.14)
			sm.set_shader_parameter("rough_val", 0.045)
		"prism_gold_singularity":
			# Razor-sharp mirror-metallic liquid imperial-gold cut Star-Prism Core w/ crisp solar-white diamond edges (ZERO smudgy butter blotches!)
			sm.shader = _crystal_shader
			sm.set_shader_parameter("body_deep", Color(0.18, 0.075, 0.006))
			sm.set_shader_parameter("body_mid", Color(0.88, 0.58, 0.08))
			sm.set_shader_parameter("rim_glow", Color(1.00, 0.96, 0.68))
			sm.set_shader_parameter("secondary_tint", Color(1.00, 0.44, 0.04))
			sm.set_shader_parameter("secondary_mix", 0.18)
			sm.set_shader_parameter("emission_strength", 1.72)
			sm.set_shader_parameter("caustic_strength", 0.08)
			sm.set_shader_parameter("metallic_val", 0.62)
			sm.set_shader_parameter("rough_val", 0.065)
		"prism_cyan_conduit":
			# High-contrast deep recessed electric-cyan plasma buswork & incandescent thruster throats (disciplined behind armor cages!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.015, 0.22, 0.52))
			sm.set_shader_parameter("color_mid", Color(0.08, 0.78, 1.00))
			sm.set_shader_parameter("color_hot", Color(0.84, 0.99, 1.00))
			sm.set_shader_parameter("emission_strength", 2.35)
			sm.set_shader_parameter("turbulence_scale", 24.0)
			sm.set_shader_parameter("flow_speed", 2.4)
		"prism_deck_window_cool":
			# Razor-tiny cool crisp white-ice 300m monolith observation deck cabin slits (contrasts warm amber SentinelDeckWindow!)
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.32, 0.68, 0.88))
			sm.set_shader_parameter("color_mid", Color(0.76, 0.94, 1.00))
			sm.set_shader_parameter("color_hot", Color(0.96, 0.99, 1.00))
			sm.set_shader_parameter("emission_strength", 2.45)
			sm.set_shader_parameter("turbulence_scale", 8.0)
			sm.set_shader_parameter("flow_speed", 0.08)
		"emerald_glow":
			sm.shader = _plasma_shader
			sm.set_shader_parameter("color_deep", Color(0.02, 0.38, 0.16))
			sm.set_shader_parameter("color_mid", Color(0.14, 0.96, 0.46))
			sm.set_shader_parameter("color_hot", Color(0.75, 1.00, 0.86))
			sm.set_shader_parameter("emission_strength", 3.2)
			sm.set_shader_parameter("turbulence_scale", 6.0)
			sm.set_shader_parameter("flow_speed", 1.3)
		_:
			sm.shader = _metal_shader
	if sm.shader == _metal_shader:
		if key in ["crimson_cloth", "crimson_cloth_soot"]:
			_bind_hull_pbr(sm, 0.25, 0.0, 0.0, 0.0, 0.0)
		elif key == "hero_ballistic_weave":
			_bind_hull_pbr(sm, 6.2, 0.45, 0.55, 0.0, 0.0)
		elif key == "jetpack_pouch_leather":
			_bind_hull_pbr(sm, 3.8, 0.35, 0.32, 0.12, 0.0)
		elif key in ["overlord_obsidian_armor", "overlord_iron_plate", "overlord_charred_crimson"]:
			# Isotropic pitted volcanic cast-obsidian steel w/ subtle clean panel breakup & crisp silver chamfer edge wear (panel_strength=0.22 -> ZERO barcode streaks!)
			_bind_hull_pbr(sm, 0.85, 0.22, 0.20, 0.94, 0.0)
		elif key in ["overlord_magma_claw"]:
			_bind_hull_pbr(sm, 0.95, 0.14, 0.16, 0.88, 0.0)
		elif key in ["prism_ring_slate", "prism_ring_steel"]:
			# Battle-weathered ancient orbital Dyson-monolith titanium armor w/ high-contrast panel seams, grime & razor silver chamfer wear!
			_bind_hull_pbr(sm, 1.95, 0.62, 0.42, 1.00, 0.0)
		elif key in ["prism_gold_trim"]:
			_bind_hull_pbr(sm, 1.85, 0.42, 0.30, 0.82, 0.0)
		elif key in ["prism_dark_chasm"]:
			_bind_hull_pbr(sm, 1.25, 0.28, 0.22, 0.44, 0.0)
		elif key in ["hive_chitin_armor", "hive_chitin_hi"]:
			# Silky weathered armored insectoid carapace w/ crisp bare-edge wear (low panel_strength -> ZERO noisy grey asphalt!)
			_bind_hull_pbr(sm, 1.15, 0.18, 0.16, 0.76, 0.0)
		elif key in ["hive_bone_crest"]:
			# Fibrous calcified bone grain & crevice dirt AO (ZERO smooth Play-Doh chalk!)
			_bind_hull_pbr(sm, 1.55, 0.30, 0.32, 0.48, 0.0)
		elif key in ["hive_membrane"]:
			_bind_hull_pbr(sm, 1.80, 0.22, 0.28, 0.12, 0.0)
		elif key in ["hive_gunmetal_bio", "hive_engine_obsidian"]:
			_bind_hull_pbr(sm, 1.35, 0.32, 0.24, 0.84, 0.0)
		elif key in ["hive_chitin", "hive_bone"]:
			_bind_hull_pbr(sm, 0.22, 0.28, 0.45, 0.15, 0.0)
		elif key in ["hero_armor_slate", "hero_plate_light", "boarding_crimson", "boarding_crimson_hi", "boarding_elite_iron"]:
			_bind_hull_pbr(sm, 0.65, 0.55, 0.48, 0.36, 0.0)
		elif key in ["arch_dark_steel", "arch_hull_plate"]:
			_bind_hull_pbr(sm, 0.16, 0.78, 0.68, 0.30, 0.0)
		elif key in ["wingman_titanium", "wingman_alloy", "wingman_anodized_cyan"]:
			# Weathered small-craft aerospace paneling patina + crisp bare-titanium chamfer edge wear (ZERO smooth toy plastic!)
			_bind_hull_pbr(sm, 0.95, 0.34, 0.16, 0.76, 0.0)
		elif key in ["wingman_stealth_carbon"]:
			# Textured carbon-RAM stealth composite micro-breakup & chamfer edge wear (ZERO matte-black rubber egg!)
			_bind_hull_pbr(sm, 1.35, 0.32, 0.18, 0.46, 0.0)
		elif key in ["compressor_blade_ti"]:
			# Bright brushed raw machined titanium compressor fan & spinner blades!
			_bind_hull_pbr(sm, 0.45, 0.10, 0.0, 0.62, 0.0)
		elif key in ["aero_titanium", "alloy_plate", "anodized_cyan_trim"]:
			# Clean high-freq brushed aerospace grain + crisp 1mm geometric bevel hairline glint (ZERO waffle grid, ZERO cow-spots!)
			_bind_hull_pbr(sm, 0.28, 0.0, 0.0, 0.34, 0.0)
		elif key in ["charger_crimson_armor", "charger_crimson_hi", "charger_dark_crimson"]:
			# Battle-scarred high-freq military hull patina + razor-crisp bare-titanium chipped edge wear & combat soot!
			_bind_hull_pbr(sm, 1.85, 0.54, 0.36, 0.98, 0.0)
		elif key in ["charger_gunmetal", "charger_heat_blued"]:
			# Cold brushed forged military titanium-steel w/ sharp bare-metal edge wear & micro-grain!
			_bind_hull_pbr(sm, 1.65, 0.48, 0.32, 0.92, 0.0)
		elif key in ["charger_tactical_stripe"]:
			_bind_hull_pbr(sm, 1.50, 0.32, 0.22, 0.75, 0.0)
		elif key in ["sentinel_crimson_armor", "sentinel_crimson_hi"]:
			# Battle-scarred orbital dreadnought crimson plating w/ high-contrast panel seams, grime & bare-steel chipped edges!
			_bind_hull_pbr(sm, 0.68, 0.66, 0.42, 0.88, 0.0)
		elif key in ["sentinel_hull_iron", "sentinel_hull_deck", "sentinel_soot_plate"]:
			# Heavy forged battleship steel superstructure & bumpers w/ rich panel breakup, grime & bare-metal edge wear!
			_bind_hull_pbr(sm, 0.72, 0.72, 0.44, 0.90, 0.0)
		elif key in ["tank_purple_armor", "tank_purple_hi", "tank_crimson_era"]:
			# Clean weathered orbital warship patina & crisp 3D-chamfer bare-metal edge wear (ZERO UV/triplanar striping on curved bevels!)
			_bind_hull_pbr(sm, 0.52, 0.22, 0.0, 0.78, 0.0)
		elif key in ["enemy_crimson_hull", "enemy_crimson_hi"]:
			# Weathered military oxblood composite w/ crisp chipped titanium edge-wear glints & zero waffle grid!
			_bind_hull_pbr(sm, 0.32, 0.0, 0.0, 0.68, 0.0)
		elif key in ["enemy_forged_steel"]:
			# Directional brushed forged titanium-steel blades & radome w/ sharp specular edge highlights!
			_bind_hull_pbr(sm, 0.36, 0.0, 0.0, 0.52, 0.0)
		elif key in ["drone_lens_obsidian"]:
			_bind_hull_pbr(sm, 0.40, 0.0, 0.0, 0.0, 0.0)
		elif key in ["warning_stencil"]:
			_bind_hull_pbr(sm, 0.30, 0.0, 0.0, 0.10, 0.0)
		elif key in ["stealth_carbon", "dark_chassis"]:
			# Silky aerospace matte stealth carbon composite (ZERO grey spots on rounded intake lips!)
			_bind_hull_pbr(sm, 0.36, 0.0, 0.0, 0.14, 0.0)
		elif key in ["nozzle_inconel"]:
			_bind_hull_pbr(sm, 0.36, 0.0, 0.0, 0.35, 0.0)
		elif key in ["obsidian_armor", "crimson_armor", "crimson_hi"]:
			# Subtle capital-ship hull paneling + crisp edge wear + delicate micro deck-light slits!
			_bind_hull_pbr(sm, 0.28, 0.86, 0.78, 0.46, 0.75)
		else:
			_bind_hull_pbr(sm, 0.36, 0.84, 0.74, 0.44, 0.0)
	return sm


static func play_idle_animation(root: Node) -> void:
	for child in root.find_children("*", "AnimationPlayer", true, false):
		var ap := child as AnimationPlayer
		if ap == null:
			continue
		var anim_list := ap.get_animation_list()
		if anim_list.is_empty():
			continue
		var chosen := ""
		for a_name in anim_list:
			if "idle" in a_name.to_lower():
				chosen = a_name
				break
		if chosen == "":
			chosen = anim_list[0]
		var anim := ap.get_animation(chosen)
		if anim != null:
			anim.loop_mode = Animation.LOOP_LINEAR
		ap.play(chosen)
