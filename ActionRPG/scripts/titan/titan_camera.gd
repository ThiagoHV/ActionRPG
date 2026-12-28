extends Camera3D

@export var player: Node3D
@export var boss: Node3D
@export var offset: Vector3 = Vector3(0.0, 16.0, 15.0)
@export var smooth_speed: float = 6.5
@export var boss_focus_weight: float = 0.28

var _shake_strength: float = 0.0
var _shake_decay: float = 14.0


func _ready() -> void:
	if player == null and get_parent() != null:
		player = get_parent().get_node_or_null("Player") as Node3D
	if boss == null and get_parent() != null:
		boss = get_parent().get_node_or_null("Boss") as Node3D


func add_shake(amount: float) -> void:
	_shake_strength = max(_shake_strength, amount)


func _physics_process(delta: float) -> void:
	if player == null:
		return

	var focus_pos: Vector3 = player.global_position
	if boss != null and is_instance_valid(boss) and boss.visible:
		focus_pos = player.global_position.lerp(boss.global_position, boss_focus_weight)

	var desired_pos: Vector3 = focus_pos + offset
	global_position = global_position.lerp(desired_pos, clamp(smooth_speed * delta, 0.0, 1.0))

	var look_target: Vector3 = focus_pos + Vector3(0.0, 1.0, 0.0)
	look_at(look_target, Vector3.UP)

	if _shake_strength > 0.01:
		h_offset = randf_range(-_shake_strength, _shake_strength)
		v_offset = randf_range(-_shake_strength, _shake_strength)
		_shake_strength = move_toward(_shake_strength, 0.0, _shake_decay * delta)
	else:
		h_offset = 0.0
		v_offset = 0.0
