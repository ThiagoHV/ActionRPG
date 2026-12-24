extends Node

# Os 3 slots modulares da Fusão (alinhados ao GDD)
@export var slot_movement: String = "Avanco Linear"
@export var slot_action: String = "Onda de Repulsao"
@export var slot_element: String = "Faisca Eletrica"

@export var fusion_stamina_cost: float = 28.0
@export var fusion_cooldown: float = 2.5
@export var fusion_damage: float = 34.0
@export var fusion_posture_damage: float = 30.0
@export var fusion_radius: float = 4.5
@export var dash_impulse: float = 22.0
@export var is_raining: bool = false  # futuro WeatherManager!

# Maldição v1: Marca da Pele Despida
var curse_active: bool = false
var _cooldown_timer: float = 0.0

@onready var player: CharacterBody3D = get_parent() as CharacterBody3D
@onready var stamina: Node = get_parent().get_node_or_null("StaminaComponent")
@onready var risk: Node = get_parent().get_node_or_null("RiskComponent")
@onready var player_mesh: MeshInstance3D = get_parent().get_node_or_null("MeshInstance3D")


func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta

	if Input.is_action_just_pressed("toggle_curse"):
		toggle_curse()


func try_cast_fusion(direction: Vector3) -> void:
	if _cooldown_timer > 0.0:
		print("[FUSAO] Em recarga: %.1fs" % _cooldown_timer)
		return
	if stamina != null and not stamina.spend(fusion_stamina_cost):
		return

	_cooldown_timer = fusion_cooldown

	# 1. FORMA/MOVIMENTO: Avanço Linear
	var dir: Vector3 = direction
	if dir == Vector3.ZERO and player.camera_pivot != null:
		dir = -player.camera_pivot.global_basis.z
		dir.y = 0.0
	dir = dir.normalized()
	player.velocity.x = dir.x * dash_impulse
	player.velocity.z = dir.z * dash_impulse

	# 2. ELEMENTO: Faísca Elétrica (dobra área na chuva!)
	var final_radius: float = fusion_radius * (2.0 if is_raining else 1.0)
	var risk_mult: float = risk.get_damage_multiplier() if risk != null else 1.0

	# 3. AÇÃO: Onda de Repulsão em área
	_spawn_shockwave_ring(final_radius)
	var hits: int = 0
	for target in get_tree().get_nodes_in_group("lock_on_targets"):
		if target is Node3D:
			var dist: float = player.global_position.distance_to(target.global_position)
			if dist <= final_radius:
				var hurtbox := target.get_node_or_null("HurtboxComponent")
				if hurtbox != null and hurtbox.has_method("receive_hit"):
					hurtbox.receive_hit(fusion_damage * risk_mult, fusion_posture_damage)
					hits += 1

	print("[FUSAO!] ", slot_movement, " + ", slot_action, " + ", slot_element, " | Raio: ", final_radius, "m | Alvos: ", hits)


func toggle_curse() -> void:
	curse_active = not curse_active
	_update_curse_visual()
	if curse_active:
		print("[MALDICAO ATIVA] Marca da Pele Despida: +35% dano recebido | +15% vel | +0.05s Passo Perfeito | +25% Risco")
	else:
		print("[MALDICAO DESATIVADA]")


func get_speed_multiplier() -> float:
	return 1.15 if curse_active else 1.0


func get_perfect_step_bonus() -> float:
	return 0.05 if curse_active else 0.0


func get_risk_gain_multiplier() -> float:
	return 1.25 if curse_active else 1.0


func get_damage_taken_multiplier() -> float:
	return 1.35 if curse_active else 1.0


func _update_curse_visual() -> void:
	if player_mesh == null:
		return
	if curse_active:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.95, 0.25, 0.45)
		mat.emission_enabled = true
		mat.emission = Color(0.90, 0.15, 0.40)
		mat.emission_energy_multiplier = 2.0
		player_mesh.set_surface_override_material(0, mat)
	else:
		player_mesh.set_surface_override_material(0, null)


func _spawn_shockwave_ring(radius: float) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.75
	torus.outer_radius = 1.0
	ring.mesh = torus

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.90, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.15, 0.85, 1.0)
	mat.emission_energy_multiplier = 3.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.set_surface_override_material(0, mat)

	get_tree().current_scene.add_child(ring)
	ring.global_position = player.global_position + Vector3(0.0, 0.3, 0.0)
	ring.scale = Vector3(0.3, 0.4, 0.3)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(radius, 0.25, radius), 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.32)
	tween.chain().tween_callback(ring.queue_free)
