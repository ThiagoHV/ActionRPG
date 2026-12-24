extends StaticBody3D

@export var player: CharacterBody3D
@export var attack_damage: float = 18.0
@export var attack_range: float = 4.2
@export var telegraph_duration: float = 0.85
@export var attack_cooldown: float = 2.0
@export var parry_posture_return: float = 25.0

@onready var mesh: MeshInstance3D = get_node_or_null("MeshInstance3D")
@onready var health: Node = get_node_or_null("HealthComponent")
@onready var posture: Node = get_node_or_null("PostureComponent")

var _is_dead: bool = false
var _is_attacking_loop: bool = false
var _base_material: Material = null


func _ready() -> void:
	if mesh != null:
		_base_material = mesh.get_surface_override_material(0)

	if health != null:
		health.died.connect(_on_died)
		if health.has_signal("respawned"):
			health.respawned.connect(_on_respawned)

	_start_attack_loop()


func _start_attack_loop() -> void:
	if _is_attacking_loop:
		return
	_is_attacking_loop = true

	while is_inside_tree():
		await get_tree().create_timer(attack_cooldown).timeout
		if _is_dead or player == null or player.is_dead:
			continue

		var dist: float = global_position.distance_to(player.global_position)
		if dist > attack_range + 2.5:
			continue

		_set_glow(Color(1.0, 0.35, 0.08), 2.5)
		var base_scale: Vector3 = scale
		var tw := create_tween()
		tw.tween_property(self, "scale", base_scale * Vector3(1.18, 0.94, 1.18), telegraph_duration)
		await get_tree().create_timer(telegraph_duration).timeout

		if _is_dead or player.is_dead:
			scale = base_scale
			_restore_material()
			continue

		_set_glow(Color(1.0, 0.05, 0.12), 4.0)
		scale = base_scale
		_resolve_strike_on_player()

		await get_tree().create_timer(0.18).timeout
		_restore_material()

	_is_attacking_loop = false


func _resolve_strike_on_player() -> void:
	if player == null or player.is_dead:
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

	var fusion_curse := player.get_node_or_null("FusionCurseSystem")
	var dmg_mult: float = fusion_curse.get_damage_taken_multiplier() if fusion_curse != null else 1.0
	var final_damage: float = attack_damage * dmg_mult

	var player_hp := player.get_node_or_null("HealthComponent")
	if player_hp != null:
		player_hp.take_damage(final_damage)

	var player_risk := player.get_node_or_null("RiskComponent")
	if player_risk != null:
		player_risk.reset_risk()

	print("[HIT!] Voce recebeu ", final_damage, " de dano! Risco zerado.")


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
	_restore_material()


func _on_respawned() -> void:
	_is_dead = false
