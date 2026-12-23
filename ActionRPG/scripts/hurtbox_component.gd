extends Area3D

@export var health: Node
@export var posture: Node
@export var damage_multiplier: float = 1.0  # 1.0 corpo comum | 2.0 ponto fraco!


func receive_hit(base_damage: float, posture_damage: float) -> void:
	var final_damage: float = base_damage * damage_multiplier
	if health != null:
		health.take_damage(final_damage)
	if posture != null:
		posture.add_posture(posture_damage)
