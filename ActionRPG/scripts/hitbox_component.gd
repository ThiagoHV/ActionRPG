extends Area3D

@export var damage: float = 20.0
@export var posture_damage: float = 20.0
@export var hitstop_duration: float = 0.055
@export var risk_component: Node
@export var weapon_pivot: Node3D
@export var slash_duration: float = 0.14

var _already_hit: Array[Node] = []
var _swing_tween: Tween = null
var _base_rot: Vector3 = Vector3.ZERO


func _ready() -> void:
	monitoring = false
	visible = false
	area_entered.connect(_on_area_entered)
	if weapon_pivot != null:
		_base_rot = weapon_pivot.rotation_degrees


func start_swing() -> void:
	_already_hit.clear()
	monitoring = true
	_play_slash_animation()


func end_swing() -> void:
	monitoring = false


func _play_slash_animation() -> void:
	if weapon_pivot == null:
		return
	if _swing_tween != null and _swing_tween.is_valid():
		_swing_tween.kill()

	_swing_tween = create_tween()
	# 1. Antecipação curta: direita-alto
	_swing_tween.tween_property(
		weapon_pivot,
		"rotation_degrees",
		_base_rot + Vector3(14.0, -8.0, -10.0),
		0.05
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# 2. Corte: direita-alto -> meio (levemente esquerda)-baixo
	_swing_tween.tween_property(
		weapon_pivot,
		"rotation_degrees",
		_base_rot + Vector3(-115.0, 18.0, 26.0),
		slash_duration
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

	# 3. Volta suave para o repouso
	_swing_tween.tween_property(
		weapon_pivot,
		"rotation_degrees",
		_base_rot,
		0.20
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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
