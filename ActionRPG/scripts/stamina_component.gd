extends Node

# Sinal (Observer Pattern): quem quiser mostrar a barra de estamina escuta aqui,
# sem este script precisar saber que existe uma UI!
signal stamina_changed(current: float, max_value: float)

@export var max_stamina: float = 100.0
@export var regen_rate: float = 28.0       # quanto volta por segundo
@export var regen_delay: float = 0.7       # espera após gastar (regra do nosso GDD!)

var current_stamina: float = 100.0
var _regen_timer: float = 0.0


func _ready() -> void:
	current_stamina = max_stamina
	stamina_changed.emit(current_stamina, max_stamina)


func _process(delta: float) -> void:
	if _regen_timer > 0.0:
		_regen_timer -= delta
		return

	if current_stamina < max_stamina:
		current_stamina = min(current_stamina + regen_rate * delta, max_stamina)
		stamina_changed.emit(current_stamina, max_stamina)


func can_spend(amount: float) -> bool:
	return current_stamina >= amount


func spend(amount: float) -> bool:
	if not can_spend(amount):
		return false
	current_stamina -= amount
	_regen_timer = regen_delay
	stamina_changed.emit(current_stamina, max_stamina)
	return true


func restore(amount: float) -> void:
	current_stamina = min(current_stamina + amount, max_stamina)
	stamina_changed.emit(current_stamina, max_stamina)
