extends SceneTree
## BREACH ZERO 3D — Comprehensive Automated Headless Regression Suite.
## Tests EVERY 2D-parity feature in 3D: Start Menu, EN/TR Localization, Graphics Presets,
## Settings Load-Before-Save, 6 Ship Tiers, 6 Upgrades & Caps, 3 Pickups, Bullets/Rockets,
## 4 Mini-Bosses, All 5 Bosses & Phase 2, All 5 Third-Person 3D Boarding Decks, CRIT Combat,
## Loop 2+ Scaling, Pause Menu, Best Score Persistence, and Clean Restart!

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % msg)
	else:
		_failed += 1
		push_error("  [FAIL] %s" % msg)
		print("  [FAIL] %s" % msg)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== BREACH ZERO 3D REGRESSION SUITE START ===")
	var main_packed := ResourceLoader.load("res://scenes/main_3d.tscn") as PackedScene
	_assert(main_packed != null, "Main3D scene loads cleanly")
	if main_packed == null:
		_finish()
		return

	var main := main_packed.instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame

	# 1. Start Menu & Settings Persistence (load-before-save)
	print("[1] Start Menu, Localization & Graphics Presets")
	_assert(main.game_state == main.State.START_MENU, "Game boots into START_MENU")
	_assert(main.player.current_tier == 0, "Player starts at Tier 1 (index 0)")

	var locale := root.get_node("Locale")
	var gfx := root.get_node("GraphicsSettings")
	locale.set_language("tr")
	gfx.set_preset(gfx.Preset.MOBILE)
	main._toggle_music()
	main._toggle_sfx()
	var cfg := ConfigFile.new()
	_assert(cfg.load("user://settings.cfg") == OK, "settings.cfg saved cleanly")
	_assert(String(cfg.get_value("general", "language", "")) == "tr", "Language persisted without overwrite")
	_assert(int(cfg.get_value("graphics", "preset", -1)) == gfx.Preset.MOBILE, "Graphics preset persisted without overwrite")
	_assert(bool(cfg.get_value("audio", "music_muted", false)) == true, "Audio music mute persisted without overwrite")
	_assert(bool(cfg.get_value("audio", "sfx_muted", false)) == true, "Audio SFX mute persisted without overwrite")
	_assert(AudioServer.get_bus_index(&"Music") >= 0 and AudioServer.get_bus_index(&"SFX") >= 0 and AudioServer.get_bus_index(&"UI") >= 0, "Godot 4.8 AudioBusLayout (Music/SFX/UI) loaded cleanly")
	_assert(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")), "SFX mute toggle mutes SFX bus cleanly")
	var ui_theme_cls := ResourceLoader.load("res://scripts/ui_theme_3d.gd") as GDScript
	var t_res: Theme = ui_theme_cls.call("get_theme")
	_assert(t_res != null and t_res.has_sound(&"pressed_sound", &"Button"), "Godot 4.8 Theme Sounds wired cleanly")
	locale.set_language("en")
	gfx.set_preset(gfx.Preset.ULTRA)
	main._toggle_music()
	main._toggle_sfx()
	_assert(main.world_env.environment.tonemap_mode == Environment.TONE_MAPPER_AGX, "Godot 4.8 AgX Cinema Tonemap active")

	# 2. Mission Launch & All 6 Ship Tiers
	print("[2] Mission Launch & All 6 Ship Tiers")
	main._start_new_mission()
	await process_frame
	_assert(main.game_state == main.State.SPACE, "Launching mission enters SPACE state")
	_assert(main.player.hp == 10 and main.player.max_hp == 10, "Player launches with 10/10 Hull HP")
	_assert(main.player.shield == 3 and main.player.max_shield == 3, "Player launches with 3/3 Deflector Shield")
	main.player.take_hit()
	_assert(main.player.shield == 2 and main.player.hp == 10, "Deflector Shield absorbs damage before Hull HP")
	main.player._invuln_left = 0.0
	main.player.shield = 3
	_assert(main.next_boss_score == 35, "First boss score gap is crisp 35 for 3D pacing")
	for t in range(6):
		main.player.set_ship_tier(t, false)
		_assert(main.player.current_tier == t, "Ship Tier %d activates cleanly" % (t + 1))
	main.player.set_ship_tier(0, false)

	# 3. Pickups & Timed Buffs
	print("[3] Space Pickups (Health, Rapid Fire, Rockets)")
	main.player.apply_pickup(Pickup3D.Type.HEALTH)
	_assert(main.player.hp == 12, "Health pickup heals uncapped (+2 -> 12 HP)")
	main.player.apply_pickup(Pickup3D.Type.RAPID_FIRE)
	_assert(main.player.rapid_fire_left >= 3.4, "Rapid Fire buff sets 3.5s duration")
	main.player.apply_pickup(Pickup3D.Type.ROCKETS)
	_assert(main.player.rocket_buff_left >= 3.4, "Rockets buff sets 3.5s duration")

	# 4. All 6 Upgrades, Caps, Nano Repair & Dash Nova
	print("[4] All 6 Boss Upgrade Cards & Mechanics")
	main.player.apply_upgrade("piercing")
	main.player.apply_upgrade("ricochet")
	main.player.apply_upgrade("dash_nova")
	for _i in range(5):
		main.player.apply_upgrade("rocket_core")
	for _i in range(4):
		main.player.apply_upgrade("overclock")
	var hp_before_nano: int = main.player.hp
	main.player.apply_upgrade("nano_repair")
	_assert(main.player.pierce_count == 1, "Piercing stack = 1")
	_assert(main.player.ricochet_count == 1, "Ricochet stack = 1")
	_assert(main.player.has_dash_nova, "Dash Nova unlocked")
	_assert(is_equal_approx(main.player.rocket_chance, 0.80), "Rocket Core caps cleanly at 80% (4 stacks)")
	_assert(main.player.overclock_stacks == 3, "Overclock caps cleanly at 3 stacks")
	_assert(main.player.hp == hp_before_nano + 2, "Nano Repair immediately heals +2 HP")
	var hp_pre_kills: int = main.player.hp
	for _k in range(20):
		main.player.on_enemy_killed()
	_assert(main.player.hp == hp_pre_kills + 1, "Nano Repair heals +1 HP after 20 kills")

	# Upgrade panel must only offer uncapped upgrades (piercing & ricochet left!)
	main.upgrade_panel.open_for_player(main.player)
	_assert(main.upgrade_panel._current_ids.size() == 2, "UpgradePanel excludes all 4 maxed-out upgrades")
	main.upgrade_panel.visible = false

	# Dash Nova AoE damage test
	var target_e := Enemy3D.new()
	target_e.setup(true, main.player, 1, 0) # 3 HP tank
	target_e.position = main.player.global_position + Vector3(0, 0, -10.0)
	main.add_child(target_e)
	await physics_frame
	main.player._start_dash()
	_assert(target_e.hp == 1, "Dash Nova deals 2 AoE damage to enemies within 22m")
	target_e.queue_free()
	main.player._end_dash()

	# 5. Homing Rocket AoE & Bullet Ricochet->Pierce Logic
	print("[5] Homing Rocket AoE & Bullet Ricochet->Pierce Parity")
	var r_e1 := Enemy3D.new()
	r_e1.setup(true, main.player, 3, 0) # 5 HP
	r_e1.position = Vector3(0, 0, -40.0)
	main.add_child(r_e1)
	var r_e2 := Enemy3D.new()
	r_e2.setup(true, main.player, 3, 0) # 5 HP
	r_e2.position = Vector3(6.0, 0, -40.0) # within 14.5m AoE
	main.add_child(r_e2)
	await physics_frame
	var rkt := Rocket3D.new()
	rkt.configure(Vector3(0, 0, -40.0), Vector3.FORWARD)
	main.add_child(rkt)
	rkt._on_hit(r_e1)
	_assert(r_e1.hp == 2, "Rocket deals 3 direct damage (5 -> 2)")
	_assert(r_e2.hp == 2, "Rocket deals 3 AoE blast damage to nearby target (5 -> 2)")

	var b := Bullet3D.new()
	b.configure(Vector3(0, 0, -40.0), Vector3.FORWARD, 100.0, 1, Color.CYAN, 1.0, false, 1, 1)
	main.add_child(b)
	b._process_hit(r_e1)
	_assert(b.ricochet_left == 0 and b.pierce_left == 1, "Bullet consumes Ricochet BEFORE Pierce (exact 2D parity)")
	_assert(not b.is_queued_for_deletion(), "Bullet survives after ricochet")
	b._process_hit(r_e2)
	_assert(b.pierce_left == 0, "Bullet consumes Pierce on second target")
	r_e1.queue_free()
	r_e2.queue_free()
	b.queue_free()
	await process_frame

	# 6. All 4 Mini-Bosses & Mini-Carrier Split Drones
	print("[6] All 4 Mini-Bosses & Mini-Carrier Split")
	for mk in range(4):
		var mb := MiniBoss3D.new()
		mb.setup(mk, 1, main.player) # loop 1 -> +2 HP
		mb.position = Vector3(float(mk) * 12.0, 0, -50.0)
		var split_fired := [false]
		if mk == 2:
			mb.spawn_split_drones.connect(func(_pos): split_fired[0] = true)
		main.add_child(mb)
		await process_frame
		_assert(mb.max_hp == MiniBoss3D.BASE_HP[mk] + 2, "Mini-Boss kind %d loop HP scaling exact" % mk)
		if mk == 2:
			mb.take_damage(99)
			_assert(split_fired[0], "Mini-Carrier emits spawn_split_drones on defeat")
		else:
			mb.queue_free()
	await process_frame

	# 7. All 5 Space Bosses + Phase 2 + Loop 2 HP Scaling
	print("[7] All 5 Space Bosses, Phase 2 & Loop 2 Scaling")
	var expected_hps: Array[int] = [55, 100, 145, 195, 270]
	for bi in range(5):
		var boss := Boss3D.new()
		boss.setup(bi, 0, main.player)
		boss.position = Vector3(0, 6.0, -70.0)
		var p2_emitted := [false]
		boss.phase_changed.connect(func(_p): p2_emitted[0] = true)
		main.add_child(boss)
		await process_frame
		_assert(boss.max_hp == expected_hps[bi], "Boss %d (%s) base HP = %d" % [bi + 1, boss.boss_name, expected_hps[bi]])
		boss.take_damage(int(expected_hps[bi] * 0.55))
		_assert(boss.phase == 2 and p2_emitted[0], "Boss %d enters Phase 2 below 50%% HP" % (bi + 1))
		boss.queue_free()

	var loop2_boss := Boss3D.new()
	loop2_boss.setup(0, 1, main.player) # Loop 2 -> 1.5x HP = 83
	_assert(loop2_boss.max_hp == 83, "Loop 2 Boss HP scales 1.5x (55 -> 83)")
	loop2_boss.free()

	# 8. All 5 Third-Person 3D Boarding Decks & CRIT Combat Parity
	print("[8] All 5 3D Boarding Decks, Rosters, Poise & CRIT Combat")
	var boarding_arena_script := ResourceLoader.load("res://scripts/boarding_arena_3d.gd") as GDScript
	var boarding_enemy_script := ResourceLoader.load("res://scripts/boarding_enemy_3d.gd") as GDScript
	_assert(boarding_arena_script != null and boarding_enemy_script != null, "Boarding scripts load cleanly")
	var expected_rosters: Array[int] = [5, 6, 8, 8, 9]
	for si in range(5):
		var arena: Node3D = boarding_arena_script.new()
		arena.setup(si, si)
		arena.position = Vector3(0, 800.0, 0)
		main.add_child(arena)
		await physics_frame
		await physics_frame
		_assert(arena.enemies_remaining == expected_rosters[si], "Boarding Stage %d spawns exact roster (%d hostiles)" % [si + 1, expected_rosters[si]])
		if si == 1:
			# Test Post-Dodge CRIT window + 3-Hit Combo + Elite Permanent Poise!
			var bp: Node3D = arena.player
			_assert(bp.hp == 8, "Boarding player starts at 8/8 Suit HP")
			bp.take_hit(1)
			_assert(bp.hp == 7 and bp.heal(1) and bp.hp == 8, "Boarding Suit heal sustain works cleanly")
			bp._invuln_left = 0.0
			bp.trigger_dodge()
			_assert(bp.post_dodge_crit_left > 0.6, "Dodge opens 0.85s Post-Dodge CRIT window")
			var enemies := get_nodes_in_group("boarding_enemies")
			var found_elite := false
			for en in enemies:
				if en.get_script() == boarding_enemy_script and en.kind == 1:
					found_elite = true
					_assert(en.has_permanent_poise, "Boarding Heavy Elite has permanent poise")
					var hp_pre: int = en.hp
					# Position player right in front & finish dodge so slash fires with CRIT!
					bp.is_dodging = false
					bp.global_position = (en as Node3D).global_position + Vector3(0, 0, 1.8)
					bp.trigger_slash()
					_assert(en.hp == hp_pre - 4, "Post-Dodge CRIT slash step 1 deals 4 dmg (2 base + 2 CRIT)")
					break
			_assert(found_elite, "Boarding Stage 2 includes Heavy Elite")
		arena.queue_free()
		await process_frame
		await process_frame

	# 9. End-to-End Boss Defeat -> Boarding Victory -> Wreck Detonation -> Tier Evolution -> Upgrade!
	print("[9] Full Boss -> Boarding Victory -> Evolution -> Upgrade Flow")
	main._restart_game()
	await process_frame
	main._spawn_boss_3d(0)
	await process_frame
	_assert(is_instance_valid(main.active_boss), "Boss 1 spawned cleanly")
	main.active_boss.take_damage(999) # Defeat boss -> enters derelict & starts boarding!
	await create_timer(0.18).timeout
	_assert(main.game_state == main.State.BOARDING and is_instance_valid(main.active_boarding), "Boss defeat transitions automatically into 3D Boarding Arena")

	# Clear all boarding enemies -> triggers victory -> returns to space -> detonates wreck -> evolves ship to Tier 2!
	for en in get_nodes_in_group("boarding_enemies"):
		if is_instance_valid(en) and en.has_method("take_damage"):
			en.take_damage(999, false, Vector3.ZERO)
	await create_timer(0.30).timeout
	_assert(main.next_boss_index == 1, "Boarding victory advances next_boss_index (0 -> 1)")
	_assert(main.player.current_tier == 1, "Boarding victory evolves player starfighter to Tier 2!")
	_assert(main.upgrade_panel.visible, "Post-boarding opens UpgradePanel3D cleanly")
	main._on_upgrade_chosen("piercing")
	_assert(main.game_state == main.State.SPACE and not paused, "Choosing upgrade unpauses and resumes Space Sector 2")

	# 10. Pause Menu & Game Over Best Score Persistence
	print("[10] Pause Menu & Best Score Persistence")
	main._toggle_pause()
	_assert(paused and main.pause_menu.visible, "Pause Menu pauses tree & shows cleanly")
	main._toggle_pause()
	_assert(not paused and not main.pause_menu.visible, "Unpausing resumes cleanly")

	main._add_score(321)
	main._trigger_game_over()
	var scfg := ConfigFile.new()
	_assert(scfg.load("user://save.cfg") == OK, "save.cfg persisted cleanly on Game Over")
	_assert(int(scfg.get_value("scores", "best_score", 0)) >= 321, "Best score persisted cleanly (>= 321)")

	# 11. Boss 5 Loop Complete Modal Verification
	print("[11] Boss 5 Defeat -> Loop Complete Modal -> Loop 2 Transition")
	main._restart_game()
	await process_frame
	main.next_boss_index = 4
	main._spawn_boss_3d(4)
	await process_frame
	main.active_boss.take_damage(9999)
	await create_timer(0.18).timeout
	for en in get_nodes_in_group("boarding_enemies"):
		if is_instance_valid(en) and en.has_method("take_damage"):
			en.take_damage(999, false, Vector3.ZERO)
	await create_timer(0.30).timeout
	_assert(main._loop_modal.visible, "Defeating Boss 5 & Boarding opens Loop Complete celebration modal")
	main._on_loop_continue_pressed()
	_assert(not main._loop_modal.visible and main.upgrade_panel.visible, "Continuing from Loop modal opens Upgrade Panel")
	main._on_upgrade_chosen("piercing")
	_assert(main.next_boss_index == 5 and main.game_state == main.State.SPACE, "Loop 2 begins cleanly at next_boss_index = 5")

	# 12. Audit Hardening & Mobile Budget Parity Assertions
	print("[12] Audit Hardening, SpringArm3D, Intro Safety & Mobile Light Cap")
	_assert(not quit_on_go_back, "Android quit_on_go_back disabled cleanly")
	_assert(main.boss_intro_overlay.play_intro("res://nonexistent_video.ogv", "TEST") == false, "BossIntroOverlay3D returns false cleanly on missing stream")
	var gfx_n: Node = root.get_node("GraphicsSettings")
	gfx_n.call("set_preset", 2)
	var mob_arena: Node3D = boarding_arena_script.new()
	mob_arena.setup(3, 0)
	root.add_child(mob_arena)
	await process_frame
	var mob_lights := mob_arena.find_children("*", "Light3D", true, false)
	_assert(mob_lights.size() <= 8, "MOBILE Deck 4 stays within 8-light-per-mesh limit (%d lights)" % mob_lights.size())
	_assert(mob_arena.player._spring_arm != null, "BoardingPlayer3D mounts SpringArm3D anti-wall-clip rig")
	var touch_n := root.get_node_or_null("TouchControls")
	if touch_n != null:
		touch_n.set("_touch_enabled", true)
		var fake_lmb := InputEventMouseButton.new()
		fake_lmb.button_index = MOUSE_BUTTON_LEFT
		fake_lmb.pressed = true
		mob_arena.player._unhandled_input(fake_lmb)
		_assert(not mob_arena.player.is_slashing, "Mobile touch-emulated LMB never triggers accidental boarding slash")
		touch_n.set("_touch_enabled", false)
		mob_arena.player._unhandled_input(fake_lmb)
		_assert(mob_arena.player.is_slashing, "Desktop LMB still triggers boarding slash cleanly")
	mob_arena.queue_free()
	gfx_n.call("set_preset", 0)
	await process_frame

	# 13. Full 18-Asset RTX 4080 Model, Multi-Bone Skeleton3D, Plume & Animation Verification
	print("[13] Full 18-Asset RTX 4080 Models, Skeleton3D Rigs, Plumes & Animations")
	var ship_and_boss_glbs: Array[Array] = [
		["Player Tier 1", "res://assets/models/ships/player_tier1.glb"],
		["Player Tier 2", "res://assets/models/ships/player_tier2.glb"],
		["Player Tier 3", "res://assets/models/ships/player_tier3.glb"],
		["Player Tier 4", "res://assets/models/ships/player_tier4.glb"],
		["Player Tier 5", "res://assets/models/ships/player_tier5.glb"],
		["Player Tier 6", "res://assets/models/ships/player_tier6.glb"],
		["Enemy Drone",   "res://assets/models/enemies/enemy_drone.glb"],
		["Enemy Tank",    "res://assets/models/enemies/enemy_tank.glb"],
		["Wingman Drone", "res://assets/models/ships/wingman_drone.glb"],
		["Boss 1 Sentinel", "res://assets/models/enemies/boss1_sentinel.glb"],
		["Boss 2 Charger",  "res://assets/models/enemies/boss2_crimson_charger.glb"],
		["Boss 3 Hive",     "res://assets/models/enemies/boss3_hive_carrier.glb"],
		["Boss 4 Prism",    "res://assets/models/enemies/boss4_prism_core.glb"],
		["Boss 5 Overlord", "res://assets/models/enemies/boss5_apex_overlord.glb"],
	]
	for item in ship_and_boss_glbs:
		var lbl: String = String(item[0])
		var path: String = String(item[1])
		var ps := ResourceLoader.load(path) as PackedScene
		_assert(ps != null, "%s GLB loads cleanly (%s)" % [lbl, path])
		if ps != null:
			var inst := ps.instantiate() as Node3D
			root.add_child(inst)
			var aps := inst.find_children("*", "AnimationPlayer", true, false)
			var has_idle := false
			for ap_n in aps:
				var ap := ap_n as AnimationPlayer
				for a_name in ap.get_animation_list():
					if "idle" in a_name.to_lower():
						has_idle = true
			_assert(has_idle, "%s exports looping 'idle' AnimationPlayer clip" % lbl)
			inst.free()

	var expected_boss_plumes: Array[int] = [3, 2, 2, 2, 3]
	for bi in range(5):
		var b_chk := Boss3D.new()
		b_chk.setup(bi, 0, main.player)
		main.add_child(b_chk)
		await process_frame
		var plumes_arr: Array = b_chk.get("_plumes")
		_assert(plumes_arr.size() == expected_boss_plumes[bi], "Boss %d mounts exact %d volumetric Mach-diamond plumes" % [bi + 1, expected_boss_plumes[bi]])
		var bay_light := b_chk.find_child("VentralHangarBayLight", true, false)
		_assert(bay_light != null and (bay_light as Light3D).shadow_enabled, "Boss %d mounts shadow-enabled Ventral Boarding Bay light (zero hull bleed)" % (bi + 1))
		b_chk.queue_free()
	await process_frame

	var skel_glbs: Array[Array] = [
		["Hero Boarding Marine", "res://assets/models/boarding/boarding_player.glb", 3],
		["Boarding Trooper",     "res://assets/models/boarding/boarding_trooper.glb", 2],
		["Boarding Elite",       "res://assets/models/boarding/boarding_elite.glb", 2],
		["Boarding Jetpack",     "res://assets/models/boarding/boarding_jetpack.glb", 2],
	]
	for sitem in skel_glbs:
		var slbl: String = String(sitem[0])
		var spath: String = String(sitem[1])
		var min_clips: int = int(sitem[2])
		var sps := ResourceLoader.load(spath) as PackedScene
		_assert(sps != null, "%s GLB loads cleanly" % slbl)
		if sps != null:
			var sinst := sps.instantiate() as Node3D
			root.add_child(sinst)
			var skels := sinst.find_children("*", "Skeleton3D", true, false)
			var bone_cnt := 0
			for sk_n in skels:
				bone_cnt = maxi(bone_cnt, (sk_n as Skeleton3D).get_bone_count())
			var clip_cnt := 0
			for ap_n in sinst.find_children("*", "AnimationPlayer", true, false):
				clip_cnt += (ap_n as AnimationPlayer).get_animation_list().size()
			_assert(bone_cnt >= 14, "%s has full multi-bone Skeleton3D (%d bones >= 14)" % [slbl, bone_cnt])
			_assert(clip_cnt >= min_clips, "%s has %d animation clips (>= %d)" % [slbl, clip_cnt, min_clips])
			sinst.free()

	# 14. Ruthless Code Audit Fix Verification (Pause Freeze, ESC Unpause, Modal Layer, Menu Cam, HP Bar Shader, Auto-Aim & Contact!)
	print("[14] Code Audit Regression Guards (Pause, Modal Layers, Menu Cam, Boarding HP Bar & Space Combat)")
	main._restart_game()
	await process_frame
	# 14a. True Pause Freeze + ESC Unpause via PauseMenu3D (PROCESS_MODE_ALWAYS)
	main._toggle_pause()
	_assert(paused and not main.can_process() and not main.player.can_process(), "Pause genuinely freezes Main3D & Player3D processing")
	_assert(main.pause_menu.can_process() and main._modal_layer.can_process(), "PauseMenu3D & ModalLayer stay alive while paused")
	var esc_ev := InputEventKey.new()
	esc_ev.keycode = KEY_ESCAPE
	esc_ev.pressed = true
	main.pause_menu._unhandled_input(esc_ev)
	_assert(not paused and not main.pause_menu.visible and main.player.can_process(), "ESC on PauseMenu3D cleanly unpauses gameplay")

	# 14b. Start Menu Camera stays locked onto ship over 30 full seconds!
	main._enter_start_menu()
	await process_frame
	var ship_always_framed := true
	for tick_i in range(60):
		main._process(0.5)
		if main.cam.is_position_behind(main.player.global_position):
			ship_always_framed = false
			break
		var cam_fwd: Vector3 = -(main.cam as Camera3D).global_basis.z
		var to_ship: Vector3 = ((main.player as Node3D).global_position - (main.cam as Camera3D).global_position).normalized()
		if cam_fwd.dot(to_ship) < 0.85:
			ship_always_framed = false
			break
	_assert(ship_always_framed, "Start Menu camera keeps starfighter heroically framed for 30s+ (never orbits away)")

	# 14c. Space Auto-Aim never locks behind nose + Mini-Boss contact damage reachable outside Jolt radii
	main._restart_game()
	await process_frame
	var rear_d := Enemy3D.new()
	rear_d.setup(false, main.player, 0, 0)
	rear_d.position = main.player.global_position + Vector3(0.0, 0.0, 5.2) # Behind nose, between ship & 7.1m chase cam!
	main.add_child(rear_d)
	await process_frame
	main.player._compute_3d_aim_point()
	_assert(main.player.locked_target == null, "Space auto-aim never locks onto enemies behind the ship nose")
	rear_d.queue_free()

	main.player._invuln_left = 0.0
	var mb_ram := MiniBoss3D.new()
	mb_ram.setup(1, 0, main.player)
	mb_ram.position = main.player.global_position + Vector3(0.0, 0.0, -4.15) # Outside 2.8 + 1.25 = 4.05m Jolt radii!
	main.add_child(mb_ram)
	var pre_sh: int = main.player.shield
	await physics_frame
	await physics_frame
	_assert(main.player.shield < pre_sh, "Mini-Charger contact/ram deals real shield damage outside Jolt collision radii")
	mb_ram.queue_free()
	await process_frame

	# 14d. Boarding HUD below ModalLayer, HP Bar Shader fill_ratio shrinks, SpringArm centered, & hit_landed fires!
	var b_chk: Node3D = boarding_arena_script.new()
	b_chk.setup(0, 0)
	b_chk.position = Vector3(0.0, 800.0, 0.0)
	main.add_child(b_chk)
	await physics_frame
	_assert(b_chk._hud_layer.layer < main._modal_layer.layer, "Boarding HUD layer (%d) draws strictly below ModalLayer (%d)" % [b_chk._hud_layer.layer, main._modal_layer.layer])
	_assert(is_zero_approx(b_chk.player._spring_arm.position.x), "BoardingPlayer3D SpringArm3D origin centered inside 0.44m capsule")
	var b_ens := get_nodes_in_group("boarding_enemies")
	if not b_ens.is_empty():
		var trp: Node3D = b_ens[0] as Node3D
		var hit_sig := [false]
		b_chk.player.hit_landed.connect(func(_wp, _d, _c): hit_sig[0] = true)
		b_chk.player.global_position = trp.global_position + Vector3(0.0, 0.0, 2.0)
		b_chk.player.trigger_slash()
		var expected_r := clampf(float(trp.get("hp")) / float(maxi(int(trp.get("max_hp")), 1)), 0.0, 1.0)
		var hp_mat := trp.get("_hp_bar_mat") as ShaderMaterial
		var hp_root := trp.get("_hp_bar_root") as Node3D
		var shader_r := float(hp_mat.get_shader_parameter("fill_ratio")) if hp_mat != null else -1.0
		_assert(hit_sig[0], "BoardingPlayer3D emits hit_landed on normal sword slashes")
		_assert(hp_root != null and hp_root.visible and absf(shader_r - expected_r) < 0.01 and shader_r < 0.99, "BoardingEnemy3D billboard shader HP bar visibly shrinks (fill_ratio=%.2f)" % shader_r)
	b_chk.queue_free()
	await process_frame

	# 15. Combat Feel, Sovereign Commander Molten Greatsword GLB & Realistic 48 kHz 3D SFX
	print("[15] Sovereign Commander Greatsword GLB, Cleave Slam & Realistic 48 kHz 3D SFX")
	var cmd_packed := ResourceLoader.load("res://assets/models/boarding/boarding_commander.glb") as PackedScene
	_assert(cmd_packed != null, "Sovereign Commander Molten Greatsword GLB loads cleanly")
	if cmd_packed != null:
		var cmd_inst := cmd_packed.instantiate() as Node3D
		var cmd_skels := cmd_inst.find_children("*", "Skeleton3D", true, false)
		var cmd_aps := cmd_inst.find_children("*", "AnimationPlayer", true, false)
		var cmd_bones := (cmd_skels[0] as Skeleton3D).get_bone_count() if not cmd_skels.is_empty() else 0
		var cmd_clips := (cmd_aps[0] as AnimationPlayer).get_animation_list() if not cmd_aps.is_empty() else PackedStringArray()
		_assert(cmd_bones >= 22, "Commander GLB skeleton has %d bones (>= 22)" % cmd_bones)
		_assert(cmd_clips.size() >= 6, "Commander GLB embeds %d combat animations (>= 6)" % cmd_clips.size())
		cmd_inst.free()

	for sfx_name: String in ["sword_crit.wav", "heavy_axe_swing.wav", "heavy_axe_slam.wav", "land.wav"]:
		var st := ResourceLoader.load("res://assets/sfx/" + sfx_name) as AudioStream
		_assert(st != null, "48 kHz realistic SFX loads cleanly: %s" % sfx_name)

	var d5: Node3D = boarding_arena_script.new()
	d5.setup(4, 0)
	d5.position = Vector3(0.0, 800.0, 0.0)
	main.add_child(d5)
	await physics_frame
	_assert(d5.player.get("_sword_crit_sfx") != null and d5.player.get("_land_sfx") != null, "BoardingPlayer3D mounts realistic CRIT & landing SFX")
	var found_cmd := false
	for en in get_nodes_in_group("boarding_enemies"):
		if en.get("is_commander") == true:
			found_cmd = true
			_assert(en.get("_swing_sfx") != null and en.get("_slam_sfx") != null, "Sovereign Commander mounts 3D positional cleave & slam SFX")
			d5.player.set("_shake_strength", 0.0)
			en.call("_trigger_heavy_slam_impact", 4.0)
			_assert(float(d5.player.get("_shake_strength")) > 0.25, "Commander overhead slam applies proximity seismic camera shake")
			break
	_assert(found_cmd, "Deck 5 Throne spawns Sovereign Guard Commander")
	d5.queue_free()
	await process_frame

	main.queue_free()
	await process_frame
	await process_frame
	await process_frame
	await process_frame
	var bp_script := ResourceLoader.load("res://scripts/boarding_player_3d.gd") as GDScript
	if bp_script != null:
		bp_script.call("clear_static_cache")
	var be_script := ResourceLoader.load("res://scripts/boarding_enemy_3d.gd") as GDScript
	if be_script != null:
		be_script.call("clear_static_cache")
	MaterialStylizer.clear_cache()
	UITheme3D.clear_cache()
	Bullet3D.clear_static_cache()
	Explosion3D.clear_static_cache()
	await create_timer(0.08).timeout
	_finish()


func _finish() -> void:
	print("=== BREACH ZERO 3D REGRESSION RESULTS: Passed=%d, Failures=%d ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
