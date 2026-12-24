extends CharacterBody3D

@export var speed: float = 7.0
@export var jump_velocity: float = 8.0
@export var gravity: float = 22.0
@export var camera_pivot: Node3D
@export var stamina_bar: ProgressBar
@export var hitbox: Area3D
@export var sfx_manager: Node
@export var respawn_delay: float = 2.5

@export var weapon_light: WeaponData
@export var weapon_heavy: WeaponData
@export var model_light: Node3D
@export var model_heavy: Node3D

@export var perfect_step_window: float = 0.16
@export var perfect_step_stamina_gain: float = 18.0
@export var perfect_step_risk_gain: float = 12.0

@export var parry_window: float = 0.20
@export var parry_stamina_gain: float = 22.0
@export var parry_risk_gain: float = 15.0

@onready var stamina: Node = $StaminaComponent
@onready var risk: Node = $RiskComponent
@onready var health: Node = get_node_or_null("HealthComponent")
@onready var fusion_curse: Node = get_node_or_null("FusionCurseSystem")
@onready var mesh: MeshInstance3D = get_node_or_null("MeshInstance3D")

var current_weapon: WeaponData = null
var is_dead: bool = false
var is_dodging: bool = false
var is_invulnerable: bool = false
var is_attacking: bool = false
var _spawn_position: Vector3 = Vector3.ZERO
var _dodge_timer: float = 0.0
var _dodge_direction: Vector3 = Vector3.ZERO
var _incoming_hit_timer: float = 0.0
var _parry_timer: float = 0.0

var _attack_uses: int = 0
var _parry_uses: int = 0
var _evolved: bool = false
var _evolution_name: String = ""
var _bonus_parry_window: float = 0.0
var _posture_bonus_mult: float = 1.0


func _ready() -> void:
	_spawn_position = global_position

	if stamina_bar != null:
		stamina_bar.max_value = stamina.max_stamina
		stamina_bar.value = stamina.current_stamina
		stamina.stamina_changed.connect(_on_stamina_changed)

	if health != null:
		health.died.connect(_on_died)

	if weapon_light != null:
		equip_weapon(weapon_light)


func _physics_process(delta: float) -> void:
	if is_dead:
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= gravity * delta
		move_and_slide()
		return

	if Input.is_action_just_pressed("weapon_1") and weapon_light != null:
		equip_weapon(weapon_light)
	elif Input.is_action_just_pressed("weapon_2") and weapon_heavy != null:
		equip_weapon(weapon_heavy)

	if Input.is_action_just_pressed("debug_incoming_hit"):
		var bonus: float = fusion_curse.get_perfect_step_bonus() if fusion_curse != null else 0.0
		_incoming_hit_timer = perfect_step_window + bonus
		print("[TESTE] Ataque chegando! Esquive (Q) ou Parry (Botao Direito)!")

	if _incoming_hit_timer > 0.0:
		_incoming_hit_timer -= delta

	if _parry_timer > 0.0:
		_parry_timer -= delta

	var can_cancel: bool = current_weapon == null or current_weapon.can_cancel_attack

	if Input.is_action_just_pressed("parry") and not is_dodging and (not is_attacking or can_cancel):
		_try_parry()

	if not is_on_floor():
		velocity.y -= gravity * delta

	var input_dir: Vector2 = Input.get_vector(
		"move_left", "move_right", "move_forward", "move_back"
	)
	var direction: Vector3 = _get_camera_relative_direction(input_dir)

	if Input.is_action_just_pressed("fusion_skill") and not is_dodging and fusion_curse != null:
		fusion_curse.try_cast_fusion(direction)

	if Input.is_action_just_pressed("attack_light") and not is_dodging and not is_attacking:
		_perform_light_attack()

	if Input.is_action_just_pressed("dodge") and not is_dodging and (not is_attacking or can_cancel):
		_try_start_dodge(direction)

	if is_dodging:
		_dodge_timer -= delta
		var d_speed: float = current_weapon.dodge_speed if current_weapon != null else 16.0
		velocity.x = _dodge_direction.x * d_speed
		velocity.z = _dodge_direction.z * d_speed
		if _dodge_timer <= 0.0:
			is_dodging = false
			is_invulnerable = false
	else:
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = jump_velocity

		var spd_mult: float = fusion_curse.get_speed_multiplier() if fusion_curse != null else 1.0
		var move_speed: float = speed * spd_mult

		if direction != Vector3.ZERO:
			velocity.x = direction.x * move_speed
			velocity.z = direction.z * move_speed
		else:
			velocity.x = move_toward(velocity.x, 0.0, move_speed)
			velocity.z = move_toward(velocity.z, 0.0, move_speed)

	move_and_slide()


func _on_died() -> void:
	if is_dead:
		return
	is_dead = true
	is_dodging = false
	is_invulnerable = false
	is_attacking = false
	_parry_timer = 0.0
	_incoming_hit_timer = 0.0

	if hitbox != null:
		hitbox.end_swing()
	if risk != null:
		risk.reset_risk()

	if mesh != null:
		mesh.rotation_degrees.z = 90.0
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.22, 0.22, 0.25)
		mesh.set_surface_override_material(0, mat)

	print("[VOCE MORREU!] Respawnando em %.1fs..." % respawn_delay)
	await get_tree().create_timer(respawn_delay).timeout
	_respawn()


func _respawn() -> void:
	global_position = _spawn_position
	velocity = Vector3.ZERO
	is_dead = false

	if health != null:
		health.current_hp = health.max_hp
		health.health_changed.emit(health.current_hp, health.max_hp)
	if stamina != null:
		stamina.current_stamina = stamina.max_stamina
		stamina.stamina_changed.emit(stamina.current_stamina, stamina.max_stamina)
	if risk != null:
		risk.reset_risk()

	if mesh != null:
		mesh.rotation_degrees.z = 0.0
		if fusion_curse != null:
			fusion_curse._update_curse_visual()
		else:
			mesh.set_surface_override_material(0, null)

	print("[RESPAWN] De volta ao ponto inicial!")


func equip_weapon(weapon: WeaponData) -> void:
	current_weapon = weapon

	var is_heavy: bool = (weapon == weapon_heavy)
	if model_light != null:
		model_light.visible = not is_heavy
	if model_heavy != null:
		model_heavy.visible = is_heavy

	if hitbox == null:
		return

	hitbox.damage = weapon.damage
	hitbox.posture_damage = weapon.posture_damage * _posture_bonus_mult
	hitbox.scale = weapon.blade_scale
	hitbox.slash_duration = weapon.attack_duration
	_apply_blade_color(weapon.blade_color if not _evolved else _get_evolution_color())
	print("[ARMA] ", weapon.weapon_name, " | Dano: ", hitbox.damage, " | Postura: ", hitbox.posture_damage)


func _apply_blade_color(color: Color) -> void:
	var mesh_node := hitbox.get_node_or_null("MeshInstance3D") as MeshInstance3D
	if mesh_node == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = _evolved
	mat.emission = color
	mat.emission_energy_multiplier = 1.6 if _evolved else 0.0
	mesh_node.set_surface_override_material(0, mat)


func _get_evolution_color() -> Color:
	if _evolution_name == "Guardiao":
		return Color(0.25, 0.85, 1.0)
	return Color(1.0, 0.45, 0.12)


func _check_evolution() -> void:
	if _evolved:
		return
	if _parry_uses >= 3:
		_evolved = true
		_evolution_name = "Guardiao"
		_bonus_parry_window = 0.03
		_apply_blade_color(_get_evolution_color())
		print("[EVOLUCAO!] Eixo GUARDIAO desbloqueado! (+0.03s janela de Parry)")
	elif _attack_uses >= 5:
		_evolved = true
		_evolution_name = "Quebrador"
		_posture_bonus_mult = 1.25
		if current_weapon != null:
			hitbox.posture_damage = current_weapon.posture_damage * _posture_bonus_mult
		_apply_blade_color(_get_evolution_color())
		print("[EVOLUCAO!] Eixo QUEBRADOR desbloqueado! (+25% dano de postura)")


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
	_attack_uses += 1
	_check_evolution()
	if sfx_manager != null:
		sfx_manager.play_swing()
	var dur: float = current_weapon.attack_duration if current_weapon != null else 0.16
	hitbox.start_swing()
	await get_tree().create_timer(dur).timeout
	hitbox.end_swing()
	is_attacking = false


func _try_start_dodge(direction: Vector3) -> void:
	var cost: float = current_weapon.dodge_stamina_cost if current_weapon != null else 20.0
	if not stamina.spend(cost):
		return

	if sfx_manager != null:
		sfx_manager.play_dodge()

	if direction == Vector3.ZERO and camera_pivot != null:
		var back: Vector3 = camera_pivot.global_basis.z
		back.y = 0.0
		_dodge_direction = back.normalized()
	else:
		_dodge_direction = direction if direction != Vector3.ZERO else Vector3.BACK

	is_dodging = true
	is_invulnerable = true
	_dodge_timer = current_weapon.dodge_duration if current_weapon != null else 0.22

	if _incoming_hit_timer > 0.0:
		_incoming_hit_timer = 0.0
		trigger_perfect_step()


func _try_parry() -> void:
	_parry_timer = parry_window + _bonus_parry_window
	if _incoming_hit_timer > 0.0:
		_incoming_hit_timer = 0.0
		_parry_timer = 0.0
		trigger_perfect_parry()


func trigger_perfect_step() -> void:
	if is_dead:
		return
	if sfx_manager != null:
		sfx_manager.play_perfect_step()
	var cost: float = current_weapon.dodge_stamina_cost if current_weapon != null else 20.0
	var risk_mult: float = fusion_curse.get_risk_gain_multiplier() if fusion_curse != null else 1.0
	stamina.restore(cost + perfect_step_stamina_gain)
	risk.add_risk(perfect_step_risk_gain * risk_mult)
	print("PASSO PERFEITO! +", perfect_step_stamina_gain, " Estamina | Risco: ", risk.current_risk, " (", risk.get_damage_multiplier(), "x)")
	Engine.time_scale = 0.35
	await get_tree().create_timer(0.12, true, false, true).timeout
	Engine.time_scale = 1.0


func trigger_perfect_parry() -> void:
	if is_dead:
		return
	if sfx_manager != null:
		sfx_manager.play_parry()
	_parry_uses += 1
	_check_evolution()
	var risk_mult: float = fusion_curse.get_risk_gain_multiplier() if fusion_curse != null else 1.0
	stamina.restore(parry_stamina_gain)
	risk.add_risk(parry_risk_gain * risk_mult)
	print("PARRY PERFEITO! +", parry_stamina_gain, " Estamina | Risco: ", risk.current_risk, " (", risk.get_damage_multiplier(), "x)")
	Engine.time_scale = 0.05
	await get_tree().create_timer(0.06, true, false, true).timeout
	Engine.time_scale = 1.0


func _on_stamina_changed(current: float, max_value: float) -> void:
	if stamina_bar != null:
		stamina_bar.max_value = max_value
		stamina_bar.value = current
