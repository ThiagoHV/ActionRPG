extends StaticBody3D

@export var player: CharacterBody3D
@export var attack_damage: float = 18.0
@export var attack_range: float = 4.2
@export var telegraph_duration: float = 0.85
@export var attack_cooldown: float = 2.0
@export var parry_posture_return: float = 25.0
@export var max_posture_damage_bonus: float = 0.50
@export var rage_posture_percent: float = 0.60
@export var stagger_duration: float = 3.2

@onready var mesh: MeshInstance3D = get_node_or_null("MeshInstance3D")
@onready var health: Node = get_node_or_null("HealthComponent")
@onready var posture: Node = get_node_or_null("PostureComponent")

var _is_dead: bool = false
var _is_staggered: bool = false
var _is_attacking_loop: bool = false
var _base_material: Material = null
var _base_rotation: Vector3 = Vector3.ZERO
var _dizzy_pivot: Node3D = null


func _ready() -> void:
	_base_rotation = rotation_degrees
	if mesh != null:
		_base_material = mesh.get_surface_override_material(0)

	if health != null:
		health.died.connect(_on_died)
		if health.has_signal("respawned"):
			health.respawned.connect(_on_respawned)

	if posture != null:
		posture.posture_broken.connect(_on_posture_broken)

	_create_dizzy_fx()
	_start_attack_loop()


func _process(delta: float) -> void:
	if _is_staggered and _dizzy_pivot != null:
		_dizzy_pivot.rotate_y(4.5 * delta)


func _create_dizzy_fx() -> void:
	_dizzy_pivot = Node3D.new()
	_dizzy_pivot.position = Vector3(0.0, 1.35, 0.0)
	_dizzy_pivot.visible = false
	add_child(_dizzy_pivot)

	for i in range(3):
		var angle: float = (TAU / 3.0) * i
		var swirl := Label3D.new()
		swirl.text = "✦" if i % 2 == 0 else "●"
		swirl.font_size = 54 if i % 2 == 0 else 42
		swirl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		swirl.no_depth_test = true
		swirl.outline_size = 10
		swirl.outline_modulate = Color(0.0, 0.0, 0.0, 0.95)
		swirl.modulate = Color(0.15, 0.12, 0.22) if i % 2 == 1 else Color(0.95, 0.85, 0.28)
		swirl.position = Vector3(cos(angle) * 0.72, 0.0, sin(angle) * 0.72)
		_dizzy_pivot.add_child(swirl)


func _on_posture_broken() -> void:
	if _is_dead or _is_staggered:
		return
	_is_staggered = true
	if posture != null:
		posture.is_locked = true
	scale = Vector3.ONE
	rotation_degrees = _base_rotation + Vector3(0.0, 0.0, 18.0)
	_set_glow(Color(0.35, 0.30, 0.40), 0.8)
	if _dizzy_pivot != null:
		_dizzy_pivot.visible = true

	print("[STAGGERED!] ", name, " atordoado por %.1fs!" % stagger_duration)
	await get_tree().create_timer(stagger_duration).timeout

	_end_stagger()


func _end_stagger() -> void:
	_is_staggered = false
	if posture != null:
		posture.is_locked = false
	rotation_degrees = _base_rotation
	if _dizzy_pivot != null:
		_dizzy_pivot.visible = false
	if not _is_dead:
		_restore_material()


func _start_attack_loop() -> void:
	if _is_attacking_loop:
		return
	_is_attacking_loop = true

	while is_inside_tree():
		await get_tree().create_timer(attack_cooldown).timeout
		if _is_dead or _is_staggered or player == null or player.is_dead:
			continue

		var dist: float = global_position.distance_to(player.global_position)
		if dist > attack_range + 2.5:
			continue

		_set_glow(Color(1.0, 0.35, 0.08), 2.5)
		var base_scale: Vector3 = scale
		var tw := create_tween()
		tw.tween_property(self, "scale", base_scale * Vector3(1.18, 0.94, 1.18), telegraph_duration)
		await get_tree().create_timer(telegraph_duration).timeout

		if _is_dead or _is_staggered or player.is_dead:
			scale = base_scale
			if not _is_staggered:
				_restore_material()
			continue

		_set_glow(Color(1.0, 0.05, 0.12), 4.0)
		scale = base_scale
		_resolve_strike_on_player()

		await get_tree().create_timer(0.18).timeout
		if not _is_staggered:
			_restore_material()

	_is_attacking_loop = false


func _resolve_strike_on_player() -> void:
	if player == null or player.is_dead or _is_staggered:
		return
	if global_position.distance_to(player.global_position) > attack_range:
		return

	if player._parry_timer > 0.0:
		player._parry_timer = 0.0
		player.trigger_perfect_parry()
		if posture != null:
			posture.add_posture(parry_posture_return)
		return

	if player.is_invulnerable:
		player.trigger_perfect_step()
		return

	var posture_mult: float = _get_posture_damage_multiplier()
	var fusion_curse := player.get_node_or_null("FusionCurseSystem")
	var curse_mult: float = fusion_curse.get_damage_taken_multiplier() if fusion_curse != null else 1.0
	var final_damage: float = attack_damage * posture_mult * curse_mult

	var player_hp := player.get_node_or_null("HealthComponent")
	if player_hp != null:
		player_hp.take_damage(final_damage)

	var player_risk := player.get_node_or_null("RiskComponent")
	if player_risk != null:
		player_risk.reset_risk()

	print("[HIT!] Dano: %.1f (Furia inimigo: %.2fx | Maldicao: %.2fx) | Seu Risco zerado." % [final_damage, posture_mult, curse_mult])


func _get_posture_damage_multiplier() -> float:
	if posture == null or posture.max_posture <= 0.0 or rage_posture_percent <= 0.0:
		return 1.0
	var pct: float = posture.current_posture / posture.max_posture
	var ratio: float = clamp(pct / rage_posture_percent, 0.0, 1.0)
	return 1.0 + ratio * max_posture_damage_bonus


func _set_glow(color: Color, energy: float) -> void:
	if mesh == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mesh.set_surface_override_material(0, mat)


func _restore_material() -> void:
	if mesh == null:
		return
	mesh.set_surface_override_material(0, _base_material)


func _on_died() -> void:
	_is_dead = true
	_end_stagger()
	_restore_material()


func _on_respawned() -> void:
	_is_dead = false
