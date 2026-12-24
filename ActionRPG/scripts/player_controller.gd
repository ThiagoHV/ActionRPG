extends CharacterBody3D

@export var speed: float = 7.0
@export var jump_velocity: float = 8.0
@export var gravity: float = 22.0
@export var camera_pivot: Node3D
@export var stamina_bar: ProgressBar
@export var hitbox: Area3D

@export var dodge_speed: float = 16.0
@export var dodge_duration: float = 0.22
@export var dodge_stamina_cost: float = 20.0
@export var attack_duration: float = 0.16

@export var perfect_step_window: float = 0.16
@export var perfect_step_stamina_gain: float = 18.0
@export var perfect_step_risk_gain: float = 12.0

@export var parry_window: float = 0.20
@export var parry_stamina_gain: float = 22.0
@export var parry_risk_gain: float = 15.0

@onready var stamina: Node = $StaminaComponent
@onready var risk: Node = $RiskComponent

var is_dodging: bool = false
var is_invulnerable: bool = false
var is_attacking: bool = false
var _dodge_timer: float = 0.0
var _dodge_direction: Vector3 = Vector3.ZERO
var _incoming_hit_timer: float = 0.0
var _parry_timer: float = 0.0


func _ready() -> void:
	if stamina_bar != null:
		stamina_bar.max_value = stamina.max_stamina
		stamina_bar.value = stamina.current_stamina
		stamina.stamina_changed.connect(_on_stamina_changed)


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("debug_incoming_hit"):
		_incoming_hit_timer = perfect_step_window
		print("[TESTE] Ataque chegando! Esquive (Q) ou Parry (Botao Direito)!")

	if _incoming_hit_timer > 0.0:
		_incoming_hit_timer -= delta

	if _parry_timer > 0.0:
		_parry_timer -= delta

	if Input.is_action_just_pressed("parry") and not is_dodging:
		_try_parry()

	if not is_on_floor():
		velocity.y -= gravity * delta

	var input_dir: Vector2 = Input.get_vector(
		"move_left", "move_right", "move_forward", "move_back"
	)
	var direction: Vector3 = _get_camera_relative_direction(input_dir)

	if Input.is_action_just_pressed("attack_light") and not is_dodging and not is_attacking:
		_perform_light_attack()

	if Input.is_action_just_pressed("dodge") and not is_dodging:
		_try_start_dodge(direction)

	if is_dodging:
		_dodge_timer -= delta
		velocity.x = _dodge_direction.x * dodge_speed
		velocity.z = _dodge_direction.z * dodge_speed
		if _dodge_timer <= 0.0:
			is_dodging = false
			is_invulnerable = false
	else:
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = jump_velocity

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


func _perform_light_attack() -> void:
	if hitbox == null:
		return
	is_attacking = true
	hitbox.start_swing()
	await get_tree().create_timer(attack_duration).timeout
	hitbox.end_swing()
	is_attacking = false


func _try_start_dodge(direction: Vector3) -> void:
	if not stamina.spend(dodge_stamina_cost):
		return

	if direction == Vector3.ZERO and camera_pivot != null:
		var back: Vector3 = camera_pivot.global_basis.z
		back.y = 0.0
		_dodge_direction = back.normalized()
	else:
		_dodge_direction = direction if direction != Vector3.ZERO else Vector3.BACK

	is_dodging = true
	is_invulnerable = true
	_dodge_timer = dodge_duration

	if _incoming_hit_timer > 0.0:
		_incoming_hit_timer = 0.0
		trigger_perfect_step()


func _try_parry() -> void:
	_parry_timer = parry_window
	if _incoming_hit_timer > 0.0:
		_incoming_hit_timer = 0.0
		_parry_timer = 0.0
		trigger_perfect_parry()


func trigger_perfect_step() -> void:
	stamina.restore(dodge_stamina_cost + perfect_step_stamina_gain)
	risk.add_risk(perfect_step_risk_gain)
	print("PASSO PERFEITO! +", perfect_step_stamina_gain, " Estamina | Risco: ", risk.current_risk, " (", risk.get_damage_multiplier(), "x)")
	Engine.time_scale = 0.35
	await get_tree().create_timer(0.12, true, false, true).timeout
	Engine.time_scale = 1.0


func trigger_perfect_parry() -> void:
	stamina.restore(parry_stamina_gain)
	risk.add_risk(parry_risk_gain)
	print("PARRY PERFEITO! +", parry_stamina_gain, " Estamina | Risco: ", risk.current_risk, " (", risk.get_damage_multiplier(), "x)")
	Engine.time_scale = 0.05
	await get_tree().create_timer(0.06, true, false, true).timeout
	Engine.time_scale = 1.0


func _on_stamina_changed(current: float, max_value: float) -> void:
	if stamina_bar != null:
		stamina_bar.max_value = max_value
		stamina_bar.value = current
