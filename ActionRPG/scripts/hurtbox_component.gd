extends Area3D

@export var health: Node
@export var posture: Node
@export var damage_multiplier: float = 1.0   # 1.0 corpo comum | 2.0 ponto fraco!
@export var crit_chance: float = 0.18         # 18% chance de crítico p/ testar já!
@export var crit_multiplier: float = 1.75


func receive_hit(base_damage: float, posture_damage: float) -> void:
	if health != null and health.current_hp <= 0.0:
		return

	var is_crit: bool = damage_multiplier >= 1.5 or randf() < crit_chance
	var final_damage: float = base_damage * damage_multiplier
	if is_crit and damage_multiplier < 1.5:
		final_damage *= crit_multiplier

	_spawn_damage_popup(int(round(final_damage)), is_crit)

	if health != null:
		health.take_damage(final_damage)
	if posture != null:
		posture.add_posture(posture_damage)


func _spawn_damage_popup(amount: int, is_crit: bool) -> void:
	var popup := Label3D.new()
	popup.text = "%d!" % amount if is_crit else "%d" % amount
	popup.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	popup.no_depth_test = true
	popup.font_size = 64 if is_crit else 44
	popup.outline_size = 10
	popup.outline_modulate = Color(0.0, 0.0, 0.0, 0.92)
	popup.modulate = Color(0.95, 0.12, 0.18) if is_crit else Color(1.0, 0.85, 0.22)

	get_tree().current_scene.add_child(popup)
	var offset := Vector3(randf_range(-0.45, 0.45), 1.45, randf_range(-0.3, 0.3))
	popup.global_position = global_position + offset

	var tween := popup.create_tween()
	tween.set_parallel(true)
	var rise: float = 1.35 if is_crit else 0.95
	tween.tween_property(popup, "global_position:y", popup.global_position.y + rise, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 0.0, 0.72).set_delay(0.18)
	tween.chain().tween_callback(popup.queue_free)
