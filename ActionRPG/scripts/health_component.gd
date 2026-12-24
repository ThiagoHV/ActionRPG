extends Node

signal health_changed(current: float, max_value: float)
signal died
signal respawned

@export var max_hp: float = 100.0
@export var auto_respawn: bool = false
@export var respawn_delay: float = 1.8

var current_hp: float = 100.0


func _ready() -> void:
	current_hp = max_hp
	health_changed.emit(current_hp, max_hp)


func take_damage(amount: float) -> void:
	if current_hp <= 0.0:
		return
	current_hp = max(current_hp - amount, 0.0)
	health_changed.emit(current_hp, max_hp)
	print("[VIDA] ", get_parent().name, ": ", current_hp, " / ", max_hp)
	if current_hp <= 0.0:
		died.emit()
		print("[MORREU] ", get_parent().name, "!")
		if auto_respawn:
			_respawn_after_delay()


func _respawn_after_delay() -> void:
	await get_tree().create_timer(respawn_delay).timeout
	current_hp = max_hp
	health_changed.emit(current_hp, max_hp)
	respawned.emit()
	print("[RESPAWN] ", get_parent().name, " voltou com vida cheia!")
