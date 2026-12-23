extends CharacterBody3D

@export var speed: float = 7.0
@export var jump_velocity: float = 8.0
@export var gravity: float = 22.0
@export var camera_pivot: Node3D
@export var stamina_bar: ProgressBar

# Parâmetros da Esquiva e Passo Perfeito (alinhados ao GDD)
@export var dodge_speed: float = 16.0
@export var dodge_duration: float = 0.22
@export var dodge_stamina_cost: float = 20.0
@export var perfect_step_window: float = 0.16
@export var perfect_step_stamina_gain: float = 18.0

@onready var stamina: Node = $StaminaComponent

@export var hitbox: Area3D
@export var attack_duration: float = 0.16

var is_attacking: bool = false

var is_dodging: bool = false
var is_invulnerable: bool = false
var _dodge_timer: float = 0.0
var _dodge_direction: Vector3 = Vector3.ZERO
var _incoming_hit_timer: float = 0.0


func _ready() -> void:
	# Conecta o sinal do StaminaComponent na barra da tela
	if stamina_bar != null:
		stamina_bar.max_value = stamina.max_stamina
		stamina_bar.value = stamina.current_stamina
		stamina.stamina_changed.connect(_on_stamina_changed)


func _physics_process(delta: float) -> void:
	# Tecla T (teste temporário): simula um ataque inimigo chegando em 0.16s
	if Input.is_action_just_pressed("debug_incoming_hit"):
		_incoming_hit_timer = perfect_step_window

	if _incoming_hit_timer > 0.0:
		_incoming_hit_timer -= delta

	# Gravidade
	if not is_on_floor():
		velocity.y -= gravity * delta

	# Calcula direção relativa à câmera
	var input_dir: Vector2 = Input.get_vector(
		"move_left", "move_right", "move_forward", "move_back"
	)
	var direction: Vector3 = _get_camera_relative_direction(input_dir)
	if Input.is_action_just_pressed("attack_light") and not is_dodging and not is_attacking:
		_perform_light_attack()
	# Dispara Esquiva (Shift)
	if Input.is_action_just_pressed("dodge") and not is_dodging:
		_try_start_dodge(direction)

	# Se estiver no meio da esquiva, desliza rápido na direção travada
	if is_dodging:
		_dodge_timer -= delta
		velocity.x = _dodge_direction.x * dodge_speed
		velocity.z = _dodge_direction.z * dodge_speed
		if _dodge_timer <= 0.0:
			is_dodging = false
			is_invulnerable = false
	else:
		# Pulo (fora da esquiva)
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = jump_velocity

		# Movimento normal
		if direction != Vector3.ZERO:
			velocity.x = direction.x * speed
			velocity.z = direction.z * speed
		else:
			velocity.x = move_toward(velocity.x, 0.0, speed)
			velocity.z = move_toward(velocity.z, 0.0, speed)

	move_and_slide()


func _get_camera_relative_direction(input_dir: Vector2) -> Vector3:
	if camera_pivot == null:
		return Vector3(input_dir.x, 0.0, input_dir.y)

	var cam_basis: Basis = camera_pivot.global_basis
	var forward: Vector3 = -cam_basis.z
	var right: Vector3 = cam_basis.x
	forward.y = 0.0
	right.y = 0.0
	return (right.normalized() * input_dir.x + forward.normalized() * (-input_dir.y)).normalized()


func _try_start_dodge(direction: Vector3) -> void:
	if not stamina.spend(dodge_stamina_cost):
		return

	# Se estiver parado, esquiva para trás da câmera
	if direction == Vector3.ZERO and camera_pivot != null:
		var back: Vector3 = camera_pivot.global_basis.z
		back.y = 0.0
		_dodge_direction = back.normalized()
	else:
		_dodge_direction = direction if direction != Vector3.ZERO else Vector3.BACK

	is_dodging = true
	is_invulnerable = true
	_dodge_timer = dodge_duration

	# Janela de Passo Perfeito!
	if _incoming_hit_timer > 0.0:
		_incoming_hit_timer = 0.0
		trigger_perfect_step()


func trigger_perfect_step() -> void:
	stamina.restore(dodge_stamina_cost + perfect_step_stamina_gain)
	print("PASSO PERFEITO! +", perfect_step_stamina_gain, " Estamina")
	# Slow-mo do GDD: time_scale = 0.35 por 0.12s REAIS!
	# O 4º parâmetro (true) faz o timer ignorar o slow-mo.
	Engine.time_scale = 0.35
	await get_tree().create_timer(0.12, true, false, true).timeout
	Engine.time_scale = 1.0


func _on_stamina_changed(current: float, max_value: float) -> void:
	if stamina_bar != null:
		stamina_bar.max_value = max_value
		stamina_bar.value = current

func _perform_light_attack() -> void:
	if hitbox == null:
		return
	is_attacking = true
	hitbox.start_swing()
	await get_tree().create_timer(attack_duration).timeout
	hitbox.end_swing()
	is_attacking = false
