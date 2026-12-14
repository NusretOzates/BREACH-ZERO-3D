class_name Enemy3D
extends CharacterBody3D
## Full-3D pursuing enemy starfighter (Scout Drone or Heavy Tank) flying freely in X, Y, Z space.
## Exact 2D parity: Drone (1 pt, 1 HP + loop), Tank (2 pts, 2 HP + loop), loop speed scaling.

signal defeated(score_value: int, world_pos: Vector3)

var max_hp: int = 1
var hp: int = 1
var move_speed: float = 21.0
var score_value: int = 1
var fire_interval: float = 2.6
var is_tank: bool = false

var _fire_timer: float = 1.6
var _hit_flash: float = 0.0
var _strafe_phase: float = 0.0
var _mats: Array[ShaderMaterial] = []
var _visual: Node3D
var _target: Node3D = null


func setup(tank_mode: bool, target_player: Node3D, loop_count: int = 0, boss_tier: int = 0) -> void:
	is_tank = tank_mode
	_target = target_player
	_strafe_phase = randf_range(0.0, TAU)
	var spd_bonus := minf(float(boss_tier) * 1.1, 7.0)
	if is_tank:
		max_hp = 2 + loop_count
		move_speed = 12.5 + spd_bonus * 0.7
		score_value = 4
		fire_interval = maxf(2.0, 2.9 - float(loop_count) * 0.15)
	else:
		max_hp = 1 + loop_count
		move_speed = 17.5 + spd_bonus
		score_value = 2
		fire_interval = maxf(2.2, 3.3 - float(loop_count) * 0.15)
	hp = max_hp


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 2
	collision_mask = 1

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.6 if is_tank else 1.95
	col.shape = sph
	add_child(col)

	var model_path := "res://assets/models/enemies/enemy_tank.glb" if is_tank else "res://assets/models/enemies/enemy_drone.glb"
	var packed := ResourceLoader.load(model_path) as PackedScene
	if packed != null:
		_visual = packed.instantiate() as Node3D
	if _visual == null:
		_visual = Node3D.new()
	_visual.scale = Vector3.ONE * (1.02 if is_tank else 0.82)
	add_child(_visual)
	_mats = MaterialStylizer.stylize_model(_visual, true)
	MaterialStylizer.play_idle_animation(_visual)
	_build_enemy_thruster_plumes()
	_fire_timer = randf_range(1.1, fire_interval)


func _build_enemy_thruster_plumes() -> void:
	# Razor-sharp supersonic 3-layer volumetric Mach-diamond exhaust plumes (zero blurry cotton-candy blobs!).
	var plume_shader := load("res://shaders/starfighter_plume.gdshader") as Shader
	if plume_shader == null:
		return
	var outer_cone := CylinderMesh.new()
	outer_cone.top_radius = 0.205 if is_tank else 0.165
	outer_cone.bottom_radius = 0.024 if is_tank else 0.028
	outer_cone.height = 2.65 if is_tank else 1.55
	outer_cone.radial_segments = 24
	outer_cone.cap_top = false
	outer_cone.cap_bottom = false

	var outer_mat := ShaderMaterial.new()
	outer_mat.shader = plume_shader
	outer_mat.set_shader_parameter("throat_color", Color(1.0, 0.78, 0.34))
	outer_mat.set_shader_parameter("plasma_color", Color(0.98, 0.30, 0.04))
	outer_mat.set_shader_parameter("tail_color", Color(0.50, 0.05, 0.01))
	outer_mat.set_shader_parameter("intensity", 1.10 if is_tank else 0.98)
	outer_mat.set_shader_parameter("mach_strength", 0.55 if is_tank else 0.35)
	outer_mat.set_shader_parameter("edge_power", 3.0 if is_tank else 3.1)

	var mid_cone := CylinderMesh.new()
	mid_cone.top_radius = 0.148 if is_tank else 0.120
	mid_cone.bottom_radius = 0.014 if is_tank else 0.016
	mid_cone.height = 2.18 if is_tank else 1.24
	mid_cone.radial_segments = 24
	mid_cone.cap_top = false
	mid_cone.cap_bottom = false

	var mid_mat := ShaderMaterial.new()
	mid_mat.shader = plume_shader
	mid_mat.set_shader_parameter("throat_color", Color(1.0, 0.94, 0.68))
	mid_mat.set_shader_parameter("plasma_color", Color(1.0, 0.48, 0.07))
	mid_mat.set_shader_parameter("tail_color", Color(0.76, 0.12, 0.02))
	mid_mat.set_shader_parameter("intensity", 1.38 if is_tank else 1.18)
	mid_mat.set_shader_parameter("mach_strength", 1.85 if is_tank else 1.35)
	mid_mat.set_shader_parameter("edge_power", 2.4 if is_tank else 2.5)

	var core_cone := CylinderMesh.new()
	core_cone.top_radius = 0.098 if is_tank else 0.078
	core_cone.bottom_radius = 0.005 if is_tank else 0.006
	core_cone.height = 1.78 if is_tank else 0.98
	core_cone.radial_segments = 20
	core_cone.cap_top = false
	core_cone.cap_bottom = false

	var core_mat := ShaderMaterial.new()
	core_mat.shader = plume_shader
	core_mat.set_shader_parameter("throat_color", Color(1.0, 1.00, 0.94))
	core_mat.set_shader_parameter("plasma_color", Color(1.0, 0.76, 0.24))
	core_mat.set_shader_parameter("tail_color", Color(0.96, 0.28, 0.04))
	core_mat.set_shader_parameter("intensity", 1.95 if is_tank else 1.38)
	core_mat.set_shader_parameter("mach_strength", 2.75 if is_tank else 1.95)
	core_mat.set_shader_parameter("edge_power", 1.55 if is_tank else 1.8)

	var offsets: Array = (
		[
			[Vector3(-0.877, 0.061, 2.39), 1.15],
			[Vector3( 0.877, 0.061, 2.39), 1.15],
			[Vector3( 0.000, 0.051, 2.36), 1.00],
			[Vector3(-1.795, 0.020, 1.96), 0.76],
			[Vector3( 1.795, 0.020, 1.96), 0.76],
		]
		if is_tank else
		[[Vector3(-0.525, 0.205, 1.87), 1.0], [Vector3(0.525, 0.205, 1.87), 1.0], [Vector3(0.0, 0.045, 1.87), 0.88]]
	)
	for idx in range(offsets.size()):
		var jet := Node3D.new()
		jet.name = "EnemyPlume_%d" % idx
		jet.position = offsets[idx][0]
		var sc: float = offsets[idx][1]
		jet.scale = Vector3(sc, sc, sc)
		for pair in [[outer_cone, outer_mat, -0.05], [mid_cone, mid_mat, -0.03], [core_cone, core_mat, -0.01]]:
			var cm: CylinderMesh = pair[0]
			var mat: ShaderMaterial = pair[1]
			var z_off: float = pair[2]
			var mi := MeshInstance3D.new()
			mi.mesh = cm
			mi.material_override = mat
			mi.rotation.x = deg_to_rad(-90.0)
			mi.position.z = cm.height * 0.5 + z_off
			jet.add_child(mi)
		add_child(jet)


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	_strafe_phase += delta * 1.45
	# Subtle rhythmic thrust plume surge synced with nozzle breathing
	var plume_pulse := 1.0 + 0.14 * sin(_strafe_phase * 2.2)
	for ch in get_children():
		if ch is Node3D and ch.name.begins_with("EnemyPlume_"):
			var n3 := ch as Node3D
			var base_xy := n3.scale.x
			n3.scale.z = base_xy * plume_pulse
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 5.0)
		for sm in _mats:
			sm.set_shader_parameter("hit_flash", _hit_flash)

	if is_instance_valid(_target) and _target.visible:
		var to_p := _target.global_position - global_position
		var dist := to_p.length()
		if dist > 0.2:
			var dir := to_p / dist
			var up_v := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
			var target_basis := Basis.looking_at(dir, up_v)
			basis = basis.slerp(target_basis, clampf(delta * 4.2, 0.0, 1.0))

			# Weave in 3D when approaching, orbit/flank when close
			var orbit_side := global_basis.x * sin(_strafe_phase) + global_basis.y * cos(_strafe_phase * 0.8) * 0.55
			var approach := 1.0 if dist > 30.0 else (0.18 if dist > 16.0 else -0.35)
			velocity = (dir * approach + orbit_side * 0.52).normalized() * move_speed
		move_and_slide()

		var contact_hit := dist < (4.15 if is_tank else 3.50)
		if not contact_hit:
			for ci in range(get_slide_collision_count()):
				if get_slide_collision(ci).get_collider() == _target:
					contact_hit = true
					break
		if contact_hit and _target.has_method("take_hit"):
			_target.take_hit()

		_fire_timer -= delta
		if _fire_timer <= 0.0 and dist < 110.0 and dist > 14.0:
			# Fair 3D combat: never snipe the player invisibly from far behind their camera!
			var player_fwd := -_target.global_basis.z
			var from_player := (global_position - _target.global_position) / maxf(dist, 0.001)
			var in_front := from_player.dot(player_fwd) > 0.12
			if in_front or dist < 36.0:
				_fire_timer = (fire_interval if in_front else fire_interval * 1.6) + randf_range(-0.25, 0.45)
				_fire_at_player(to_p.normalized())
			else:
				_fire_timer = 0.65


func _fire_at_player(dir: Vector3) -> void:
	if get_tree() == null or get_tree().current_scene == null:
		return
	var shots: PackedFloat32Array = PackedFloat32Array([-7.0, 0.0, 7.0]) if is_tank else PackedFloat32Array([0.0])
	if get_tree().current_scene.has_method("play_enemy_shoot_sfx"):
		get_tree().current_scene.play_enemy_shoot_sfx()
	for deg in shots:
		var d := dir.rotated(Vector3.UP, deg_to_rad(deg))
		var b := Bullet3D.new()
		b.configure(global_position + d * 2.2, d, 36.0 if is_tank else 40.0, 1, Color(1.0, 0.24, 0.12), 1.10, true)
		get_tree().current_scene.add_child(b)


func take_damage(amount: int) -> void:
	if is_queued_for_deletion():
		return
	hp -= amount
	_hit_flash = 0.75
	for sm in _mats:
		sm.set_shader_parameter("hit_flash", 0.75)
	if hp <= 0:
		var pos := global_position
		var fx := Explosion3D.new()
		fx.setup(Color(1.0, 0.48, 0.10), 4.2 if is_tank else 2.8, 0.52)
		fx.position = pos
		if get_tree() != null and get_tree().current_scene != null:
			get_tree().current_scene.add_child.call_deferred(fx)
		queue_free()
		defeated.emit(score_value, pos)
