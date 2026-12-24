extends Node

signal posture_changed(current: float, max_value: float)
signal posture_broken

@export var max_posture: float = 60.0

var current_posture: float = 0.0
var is_locked: bool = false  # trava acúmulo durante STAGGERED!


func add_posture(amount: float) -> void:
	if is_locked:
		return
	current_posture = min(current_posture + amount, max_posture)
	posture_changed.emit(current_posture, max_posture)
	print("[POSTURA] ", get_parent().name, ": ", current_posture, " / ", max_posture)
	if current_posture >= max_posture:
		posture_broken.emit()
		print("[QUEBRA DE POSTURA!] ", get_parent().name, " vulneravel (STAGGERED)!")
		current_posture = 0.0
		posture_changed.emit(current_posture, max_posture)
