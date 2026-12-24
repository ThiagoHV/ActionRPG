extends Node

signal risk_changed(risk: float, tier: int, multiplier: float)

@export var max_risk: float = 100.0
@export var decay_delay: float = 6.0
@export var decay_rate: float = 5.0

var current_risk: float = 0.0
var _decay_timer: float = 0.0


func _process(delta: float) -> void:
	if _decay_timer > 0.0:
		_decay_timer -= delta
		return

	if current_risk > 0.0:
		current_risk = max(current_risk - decay_rate * delta, 0.0)
		_emit_state()


func add_risk(amount: float) -> void:
	current_risk = min(current_risk + amount, max_risk)
	_decay_timer = decay_delay
	_emit_state()


func reset_risk() -> void:
	current_risk = 0.0
	_decay_timer = 0.0
	_emit_state()


func get_tier() -> int:
	if current_risk >= 100.0:
		return 4
	elif current_risk >= 75.0:
		return 3
	elif current_risk >= 50.0:
		return 2
	elif current_risk >= 25.0:
		return 1
	return 0


func get_damage_multiplier() -> float:
	match get_tier():
		4: return 2.50
		3: return 2.00
		2: return 1.60
		1: return 1.25
		_: return 1.00


func _emit_state() -> void:
	risk_changed.emit(current_risk, get_tier(), get_damage_multiplier())
