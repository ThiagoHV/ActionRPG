extends Area3D

@export var damage: float = 20.0
@export var posture_damage: float = 20.0
@export var hitstop_duration: float = 0.055
@export var risk_component: Node

var _already_hit: Array[Node] = []


func _ready() -> void:
	monitoring = false
	visible = false
	area_entered.connect(_on_area_entered)


func start_swing() -> void:
	_already_hit.clear()
	monitoring = true
	visible = true


func end_swing() -> void:
	monitoring = false
	visible = false


func _on_area_entered(area: Area3D) -> void:
	if area in _already_hit:
		return
	if area.has_method("receive_hit"):
		_already_hit.append(area)
		var mult: float = risk_component.get_damage_multiplier() if risk_component != null else 1.0
		area.receive_hit(damage * mult, posture_damage)
		_trigger_hitstop()


func _trigger_hitstop() -> void:
	Engine.time_scale = 0.05
	await get_tree().create_timer(hitstop_duration, true, false, true).timeout
	Engine.time_scale = 1.0
