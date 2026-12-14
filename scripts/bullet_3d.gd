class_name Bullet3D
extends Area3D
## Zero-Allocation Tapered 3D Plasma Bolt Streak (shared static meshes, materials & shapes!)
## Preserves blazing white filament core, soft translucent outer corona, & exact 2D Ricochet-before-Pierce parity.

var direction: Vector3 = Vector3.FORWARD
var speed: float = 115.0
var damage: int = 1
var is_enemy: bool = false
var lifetime: float = 2.8
var bolt_color: Color = Color(0.10, 0.92, 1.0)
var bolt_scale: float = 1.0
var pierce_left: int = 0
var ricochet_left: int = 0

var _mesh_inst: MeshInstance3D
var _core_inst: MeshInstance3D
var _hit_ids: Dictionary = {}

static var _unit_outer_mesh: CylinderMesh = null
static var _unit_core_mesh: CylinderMesh = null
static var _core_mat: StandardMaterial3D = null
static var _outer_mat_cache: Dictionary = {}
static var _unit_sphere_shape: SphereShape3D = null


static func clear_static_cache() -> void:
	_unit_outer_mesh = null
	_unit_core_mesh = null
	_core_mat = null
	_outer_mat_cache.clear()
	_unit_sphere_shape = null


static func _ensure_shared_resources() -> void:
	if _unit_outer_mesh == null:
		_unit_outer_mesh = CylinderMesh.new()
		_unit_outer_mesh.top_radius = 1.0
		_unit_outer_mesh.bottom_radius = 0.22
		_unit_outer_mesh.height = 1.0
		_unit_outer_mesh.radial_segments = 8
		_unit_outer_mesh.rings = 1
	if _unit_core_mesh == null:
		_unit_core_mesh = CylinderMesh.new()
		_unit_core_mesh.top_radius = 0.42
		_unit_core_mesh.bottom_radius = 0.10
		_unit_core_mesh.height = 0.85
		_unit_core_mesh.radial_segments = 6
		_unit_core_mesh.rings = 1
	if _core_mat == null:
		_core_mat = StandardMaterial3D.new()
		_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_core_mat.albedo_color = Color(0.98, 0.99, 1.0)
		_core_mat.emission_enabled = true
		_core_mat.emission = Color.WHITE
		_core_mat.emission_energy_multiplier = 3.6
	if _unit_sphere_shape == null:
		_unit_sphere_shape = SphereShape3D.new()
		_unit_sphere_shape.radius = 1.0


static func _get_outer_mat(col: Color) -> StandardMaterial3D:
	var key := col.to_html(false)
	if _outer_mat_cache.has(key):
		return _outer_mat_cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(col.r, col.g, col.b, 0.65)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 2.4
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_outer_mat_cache[key] = m
	return m


func _ready() -> void:
	_ensure_shared_resources()
	collision_layer = 8 if is_enemy else 4
	collision_mask = 1 if is_enemy else 2
	monitoring = true
	monitorable = false

	var col := CollisionShape3D.new()
	col.shape = _unit_sphere_shape
	var r := (0.60 if is_enemy else 1.05) * bolt_scale
	col.scale = Vector3.ONE * r
	add_child(col)

	var rad := (0.16 if is_enemy else 0.11) * bolt_scale
	var length := (2.8 if is_enemy else 5.2) * bolt_scale

	_mesh_inst = MeshInstance3D.new()
	_mesh_inst.mesh = _unit_outer_mesh
	_mesh_inst.material_override = _get_outer_mat(bolt_color)
	_mesh_inst.rotation.x = deg_to_rad(-90.0)
	_mesh_inst.scale = Vector3(rad, length, rad)
	add_child(_mesh_inst)

	_core_inst = MeshInstance3D.new()
	_core_inst.mesh = _unit_core_mesh
	_core_inst.material_override = _core_mat
	_core_inst.rotation.x = deg_to_rad(-90.0)
	_core_inst.scale = Vector3(rad, length, rad)
	add_child(_core_inst)

	_orient_along_dir()
	reset_physics_interpolation()
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func configure(spawn_pos: Vector3, dir: Vector3, spd: float, dmg: int, tint: Color, b_scale: float = 1.0, enemy_shot: bool = false, p_pierce: int = 0, p_ricochet: int = 0) -> void:
	position = spawn_pos
	direction = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
	speed = spd
	damage = dmg
	bolt_color = tint
	bolt_scale = b_scale
	is_enemy = enemy_shot
	pierce_left = p_pierce
	ricochet_left = p_ricochet


func _orient_along_dir() -> void:
	if direction.length_squared() > 0.0001 and is_inside_tree():
		var up_vec := Vector3.UP if absf(direction.dot(Vector3.UP)) < 0.97 else Vector3.RIGHT
		look_at(global_position + direction, up_vec)


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0 or global_position.length() > 280.0:
		queue_free()


func _on_body_entered(body: Node3D) -> void:
	_process_hit(body)


func _on_area_entered(area: Area3D) -> void:
	_process_hit(area)


func _process_hit(target: Node3D) -> void:
	if is_queued_for_deletion() or target == null or target.is_queued_for_deletion():
		return
	var tid := target.get_instance_id()
	if _hit_ids.has(tid):
		return

	if is_enemy:
		if target.is_in_group("player") and target.has_method("take_hit"):
			_hit_ids[tid] = true
			target.take_hit()
			_spawn_impact()
			queue_free()
		return

	if not target.is_in_group("enemies") or not target.has_method("take_damage"):
		return

	_hit_ids[tid] = true
	target.take_damage(damage)
	_spawn_impact()

	# Exact 2D parity: check Ricochet FIRST, then Pierce!
	if ricochet_left > 0:
		var next_enemy := _find_nearest_unhit_enemy()
		if next_enemy != null:
			var to_n := next_enemy.global_position - global_position
			if to_n.length_squared() > 0.0001:
				ricochet_left -= 1
				direction = to_n.normalized()
				_orient_along_dir()
				return

	if pierce_left > 0:
		pierce_left -= 1
		return

	queue_free()


func _find_nearest_unhit_enemy() -> Node3D:
	if get_tree() == null:
		return null
	var best: Node3D = null
	var best_d2 := INF
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or node.is_queued_for_deletion() or not (node is Node3D):
			continue
		if _hit_ids.has(node.get_instance_id()):
			continue
		var n3 := node as Node3D
		var d2 := global_position.distance_squared_to(n3.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = n3
	return best


func _spawn_impact() -> void:
	if get_tree() == null or get_tree().current_scene == null:
		return
	# Lightweight shockwave spark on bullet hits (prevents volumetric explosion storm on rapid fire!)
	var fx := Explosion3D.new()
	fx.setup(bolt_color, 0.85 * bolt_scale, 0.22, true)
	fx.position = global_position
	get_tree().current_scene.add_child.call_deferred(fx)
