extends Sprite3D

@export var health: Node
@export var posture: Node

@onready var hp_bar: ProgressBar = $"../SubViewport/EnemyHPBar"
@onready var posture_bar: ProgressBar = $"../SubViewport/EnemyPostureBar"


func _ready() -> void:
	_style_bar(hp_bar, Color(0.90, 0.20, 0.24))
	_style_bar(posture_bar, Color(0.98, 0.78, 0.18))
	hp_bar.show_percentage = false
	posture_bar.show_percentage = false

	if health != null:
		hp_bar.max_value = health.max_hp
		hp_bar.value = health.current_hp
		health.health_changed.connect(_on_hp_changed)
		health.died.connect(_on_died)
		if health.has_signal("respawned"):
			health.respawned.connect(_on_respawned)

	if posture != null:
		posture_bar.max_value = posture.max_posture
		posture_bar.value = posture.current_posture
		posture.posture_changed.connect(_on_posture_changed)


func _style_bar(bar: ProgressBar, fill_color: Color) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.06, 0.09, 0.90)
	bg.border_color = Color(1.0, 1.0, 1.0, 0.20)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(4)

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(4)

	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)


func _on_hp_changed(current: float, max_value: float) -> void:
	hp_bar.max_value = max_value
	hp_bar.value = current


func _on_posture_changed(current: float, max_value: float) -> void:
	posture_bar.max_value = max_value
	posture_bar.value = current


func _on_died() -> void:
	visible = false


func _on_respawned() -> void:
	visible = true
	if posture != null:
		posture.current_posture = 0.0
		posture_bar.value = 0.0
