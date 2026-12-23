extends CharacterBody3D

# @export faz a variável aparecer no Inspector do Godot!
# Você pode ajustar esses números sem precisar voltar pro código.
@export var speed: float = 6.0
@export var jump_velocity: float = 7.0
@export var gravity: float = 22.0


func _physics_process(delta: float) -> void:
	# 1. Gravidade: se NÃO estiver pisando no chão, puxa para baixo ao longo do tempo.
	# No Godot, o eixo Y positivo aponta para CIMA.
	if not is_on_floor():
		velocity.y -= gravity * delta

	# 2. Pulo: só dispara no exato frame em que apertou Espaço E está no chão.
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	# 3. Leitura do WASD:
	# Input.get_vector já devolve um Vector2 NORMALIZADO (comprimento máximo 1.0),
	# resolvendo automaticamente aquele problema da diagonal ser 41% mais rápida!
	var input_dir: Vector2 = Input.get_vector(
		"move_left", "move_right", "move_forward", "move_back"
	)

	# 4. Converter 2D (tela) para 3D (mundo):
	# Em 3D no Godot: X = esquerda/direita | Z = frente(-)/trás(+)
	var direction: Vector3 = Vector3(input_dir.x, 0.0, input_dir.y)

	# 5. Aplicar velocidade horizontal (ou parar imediatamente ao soltar a tecla)
	if direction != Vector3.ZERO:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed)
		velocity.z = move_toward(velocity.z, 0.0, speed)

	# 6. Executar o movimento físico e resolver colisões com o chão/paredes.
	move_and_slide()
