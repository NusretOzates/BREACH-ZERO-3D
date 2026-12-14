class_name Rocket3D
extends Area3D
## 3D Explosive Homing Rocket (exact 2D parity: 3 direct + 3 AoE blast damage + Godot 4.8 Trail3D ribbon!).

const DIRECT_DAMAGE: int = 3
const AOE_DAMAGE: int = 3
const BLAST_RADIUS: float = 14.5

var direction: Vector3 = Vector3.FORWARD
var speed: float = 86.0
var lifetime: float = 4.2
var _exploded: bool = false
var _visual: Node3D = null


func configure(spawn_pos: Vector3, dir: Vector3, spd: float = 86.0) -> void:
	position = spawn_pos
	direction = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
	speed = spd


func _ready() -> void:
	collision_layer = 4
	collision_mask = 2
	monitoring = true
	monitorable = false

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.85
	col.shape = sph
	add_child(col)

	var packed := ResourceLoader.load("res://assets/models/pickups/rocket.glb") as PackedScene
	if packed != null:
		_visual = packed.instantiate() as Node3D
	if _visual == null:
		_visual = Node3D.new()
	_visual.scale = Vector3.ONE * 0.95
	add_child(_visual)
	MaterialStylizer.stylize_model(_visual, false)
	MaterialStylizer.play_idle_animation(_visual)

	var light := OmniLight3D.new()
	light.position = Vector3(0, 0, 1.1)
	light.light_color = Color(1.0, 0.52, 0.10)
	light.light_energy = 3.2
	light.omni_range = 7.0
	add_child(light)

	# Godot 4.8 native Trail3D fiery rocket exhaust ribbon!
	var trail := Trail3D.new()
	trail.position = Vector3(0.0, 0.0, 1.05)
	trail.limit_mode = Trail3D.LIMIT_MODE_LIFETIME
	trail.lifetime = 0.34
	trail.width = 0.58
	trail.min_section_length = 0.25
	trail.mesh_alignment = LineBase3D.MESH_ALIGNMENT_BILLBOARD
	trail.material_mode = LineBase3D.MATERIAL_MODE_ADD
	var w_curve := Curve.new()
	w_curve.add_point(Vector2(0.0, 1.0))
	w_curve.add_point(Vector2(1.0, 0.05))
	trail.width_curve = w_curve
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(1.0, 0.92, 0.62, 0.95),
		Color(1.0, 0.44, 0.08, 0.72),
		Color(0.55, 0.12, 0.04, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.38, 1.0])
	trail.color_gradient = grad
	trail.emitting = true
	add_child(trail)

	_orient()
	reset_physics_interpolation()
	body_entered.connect(_on_hit)
	area_entered.connect(_on_hit)


func _orient() -> void:
	if direction.length_squared() > 0.0001 and is_inside_tree():
		var up_v := Vector3.UP if absf(direction.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
		look_at(global_position + direction, up_v)


func _physics_process(delta: float) -> void:
	if _exploded:
		return
	var target := _find_homing_target()
	if target != null:
		var desired := (target.global_position - global_position).normalized()
		direction = direction.lerp(desired, 1.0 - exp(-3.8 * delta)).normalized()
		_orient()

	global_position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0 or global_position.length() > 280.0:
		queue_free()


func _find_homing_target() -> Node3D:
	if get_tree() == null:
		return null
	var best: Node3D = null
	var best_d2 := 130.0 * 130.0
	for node in get_tree().get_nodes_in_group(&"enemies"):
		if not is_instance_valid(node) or node.is_queued_for_deletion() or not (node is Node3D):
			continue
		var n3 := node as Node3D
		var to_e := n3.global_position - global_position
		var d2 := to_e.length_squared()
		if d2 > 0.0001 and d2 < best_d2 and to_e.normalized().dot(direction) > 0.25:
			best_d2 = d2
			best = n3
	return best


func _on_hit(target: Node3D) -> void:
	if _exploded or is_queued_for_deletion() or target == null or target.is_queued_for_deletion():
		return
	if not target.is_in_group(&"enemies"):
		return
	_exploded = true
	if target.has_method("take_damage"):
		target.take_damage(DIRECT_DAMAGE)

	var direct_id := target.get_instance_id()
	if get_tree() != null:
		for node in get_tree().get_nodes_in_group(&"enemies"):
			if not is_instance_valid(node) or node.is_queued_for_deletion() or not (node is Node3D):
				continue
			if node.get_instance_id() == direct_id:
				continue
			var n3 := node as Node3D
			if n3.global_position.distance_squared_to(global_position) <= BLAST_RADIUS * BLAST_RADIUS and n3.has_method("take_damage"):
				n3.take_damage(AOE_DAMAGE)

	if get_tree() != null and get_tree().current_scene != null:
		var fx := Explosion3D.new()
		fx.setup(Color(1.0, 0.45, 0.08), 5.6, 0.78)
		fx.position = global_position
		get_tree().current_scene.add_child.call_deferred(fx)
	queue_free()
