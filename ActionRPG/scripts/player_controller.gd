extends CharacterBody3D

@export var speed: float = 7.0
@export var jump_velocity: float = 8.0
@export var gravity: float = 22.0
@export var camera_pivot: Node3D


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	var input_dir: Vector2 = Input.get_vector(
		"move_left", "move_right", "move_forward", "move_back"
	)

	var direction: Vector3 = Vector3.ZERO
	if camera_pivot != null:
		# Pega os vetores "frente" e "direita" atuais da câmera
		var cam_basis: Basis = camera_pivot.global_basis
		var forward: Vector3 = -cam_basis.z
		var right: Vector3 = cam_basis.x
		# Achata no plano XZ para olhar pra cima/baixo não afetar a velocidade
		forward.y = 0.0
		right.y = 0.0
		forward = forward.normalized()
		right = right.normalized()
		# input_dir.y é -1 quando aperta W, por isso o sinal de menos
		direction = (right * input_dir.x + forward * (-input_dir.y)).normalized()
	else:
		direction = Vector3(input_dir.x, 0.0, input_dir.y)

	if direction != Vector3.ZERO:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed)
		velocity.z = move_toward(velocity.z, 0.0, speed)

	move_and_slide()
