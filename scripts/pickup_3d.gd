class_name Pickup3D
extends Area3D
## 3D Space Pickup Pod (Health, Rapid Fire, Rockets) with magnetic pull & 10s lifetime.

signal collected(pickup_type: int)

enum Type { HEALTH, RAPID_FIRE, ROCKETS }

const MODELS: Array[String] = [
	"res://assets/models/pickups/pickup_health.glb",
	"res://assets/models/pickups/pickup_rapid_fire.glb",
	"res://assets/models/pickups/pickup_rockets.glb",
]
const COLORS: Array[Color] = [
	Color(0.15, 0.96, 0.48),
	Color(1.00, 0.72, 0.10),
	Color(1.00, 0.28, 0.12),
]

var pickup_type: int = Type.HEALTH
var lifetime: float = 16.0
var _player_ref: Node3D = null
var _visual: Node3D = null
var _collected_flag: bool = false
var _t: float = 0.0


func setup(p_type: int, target_player: Node3D) -> void:
	pickup_type = clampi(p_type, 0, 2)
	_player_ref = target_player


func _ready() -> void:
	add_to_group("pickups")
	collision_layer = 16
	collision_mask = 1
	monitoring = true
	monitorable = false

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.6
	col.shape = sph
	add_child(col)

	var packed := ResourceLoader.load(MODELS[pickup_type]) as PackedScene
	if packed != null:
		_visual = packed.instantiate() as Node3D
	if _visual == null:
		_visual = Node3D.new()
	_visual.scale = Vector3.ONE * 1.45
	add_child(_visual)
	MaterialStylizer.stylize_model(_visual, false)
	MaterialStylizer.play_idle_animation(_visual)

	var light := OmniLight3D.new()
	light.light_color = COLORS[pickup_type]
	light.light_energy = 3.2
	light.omni_range = 10.0
	add_child(light)

	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _collected_flag or is_queued_for_deletion():
		return
	_t += delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return

	if _visual != null:
		_visual.rotation.y += delta * 2.2
		_visual.position.y = sin(_t * 4.0) * 0.35

	# Generous 3D magnetic tractor pull when player flies within 38m!
	if is_instance_valid(_player_ref) and _player_ref.visible:
		var to_p := _player_ref.global_position - global_position
		var d := to_p.length()
		if d < 38.0 and d > 0.1:
			var pull_spd := lerpf(56.0, 18.0, d / 38.0)
			global_position += (to_p / d) * pull_spd * delta
		if d < 3.4:
			_collect(_player_ref)


func _on_body_entered(body: Node3D) -> void:
	if body != null and body.is_in_group("player"):
		_collect(body)


func _collect(player_node: Node3D) -> void:
	if _collected_flag or is_queued_for_deletion():
		return
	_collected_flag = true
	if player_node.has_method("apply_pickup"):
		player_node.apply_pickup(pickup_type)
	collected.emit(pickup_type)
	if get_tree() != null and get_tree().current_scene != null:
		var fx := Explosion3D.new()
		fx.setup(COLORS[pickup_type], 2.6, 0.35, true)
		fx.position = global_position
		get_tree().current_scene.add_child.call_deferred(fx)
	queue_free()
