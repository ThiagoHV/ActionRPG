extends Node3D

@export var mouse_sensitivity: float = 0.003
@export var min_pitch_deg: float = -60.0
@export var max_pitch_deg: float = 25.0
@export var lock_on_range: float = 25.0
@export var lock_on_smooth: float = 10.0

@onready var spring_arm: SpringArm3D = $SpringArm3D

var locked_target: Node3D = null


func _ready() -> void:
	# Trava e esconde o mouse dentro da janela do jogo (padrão 3D)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	# ESC solta o mouse; clicar na janela trava novamente
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Ligar/desligar Lock-On com Q
	if event.is_action_pressed("lock_on"):
		_toggle_lock_on()

	# Girar câmera com o mouse (só quando não está em Lock-On)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and locked_target == null:
		# Horizontal (yaw) no CameraPivot
		rotate_y(-event.relative.x * mouse_sensitivity)
		# Vertical (pitch) no SpringArm3D, com limite para não dar cambalhota
		spring_arm.rotate_x(-event.relative.y * mouse_sensitivity)
		spring_arm.rotation.x = clamp(
			spring_arm.rotation.x,
			deg_to_rad(min_pitch_deg),
			deg_to_rad(max_pitch_deg)
		)


func _process(delta: float) -> void:
	if locked_target == null:
		return

	# Se o alvo sumiu ou ficou longe demais, solta o Lock-On
	if not is_instance_valid(locked_target) or global_position.distance_to(locked_target.global_position) > lock_on_range:
		locked_target = null
		return

	# Calcula o ângulo horizontal para encarar o alvo
	var to_target: Vector3 = locked_target.global_position - global_position
	var target_yaw: float = atan2(-to_target.x, -to_target.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, lock_on_smooth * delta)

	# Inclinação vertical suave para manter o alvo enquadrado
	var horizontal_dist: float = Vector2(to_target.x, to_target.z).length()
	var target_pitch: float = atan2(to_target.y, horizontal_dist)
	target_pitch = clamp(target_pitch, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	spring_arm.rotation.x = lerp_angle(spring_arm.rotation.x, target_pitch, lock_on_smooth * delta)


func _toggle_lock_on() -> void:
	if locked_target != null:
		locked_target = null
		return

	var best_target: Node3D = null
	var best_dist: float = lock_on_range

	for node in get_tree().get_nodes_in_group("lock_on_targets"):
		if node is Node3D:
			var dist: float = global_position.distance_to(node.global_position)
			if dist < best_dist:
				best_dist = dist
				best_target = node

	locked_target = best_target
