extends CanvasLayer

@export var player_health: Node
@export var player_stamina: Node
@export var player_risk: Node

@onready var hp_bar: ProgressBar = $PlayerHPBar
@onready var stamina_bar: ProgressBar = $StaminaBar
@onready var risk_bar: ProgressBar = $RiskBar
@onready var risk_label: Label = $RiskLabel


func _ready() -> void:
	_style_bar(hp_bar, Color(0.88, 0.22, 0.26))
	_style_bar(stamina_bar, Color(0.18, 0.80, 0.44))
	_style_bar(risk_bar, Color(0.96, 0.65, 0.14))

	hp_bar.show_percentage = false
	stamina_bar.show_percentage = false
	risk_bar.show_percentage = false

	if player_health != null:
		hp_bar.max_value = player_health.max_hp
		hp_bar.value = player_health.current_hp
		player_health.health_changed.connect(_on_hp_changed)

	if player_stamina != null:
		stamina_bar.max_value = player_stamina.max_stamina
		stamina_bar.value = player_stamina.current_stamina
		player_stamina.stamina_changed.connect(_on_stamina_changed)

	if player_risk != null:
		risk_bar.max_value = player_risk.max_risk
		risk_bar.value = player_risk.current_risk
		risk_label.text = "%.2fx" % player_risk.get_damage_multiplier()
		player_risk.risk_changed.connect(_on_risk_changed)


func _style_bar(bar: ProgressBar, fill_color: Color) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.09, 0.13, 0.85)
	bg.border_color = Color(1.0, 1.0, 1.0, 0.15)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(6)

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(6)

	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)


func _on_hp_changed(current: float, max_value: float) -> void:
	hp_bar.max_value = max_value
	hp_bar.value = current


func _on_stamina_changed(current: float, max_value: float) -> void:
	stamina_bar.max_value = max_value
	stamina_bar.value = current


func _on_risk_changed(risk: float, tier: int, multiplier: float) -> void:
	risk_bar.value = risk
	if tier == 4:
		risk_label.text = "OVERDRIVE %.2fx" % multiplier
		_style_bar(risk_bar, Color(1.0, 0.28, 0.12))
	elif tier >= 2:
		risk_label.text = "RISCO %d · %.2fx" % [int(risk), multiplier]
		_style_bar(risk_bar, Color(1.0, 0.50, 0.12))
	else:
		risk_label.text = "%.2fx" % multiplier
		_style_bar(risk_bar, Color(0.96, 0.65, 0.14))
