class_name WeaponData
extends Resource

enum WeightClass { LIGHT, HEAVY }

@export var weapon_name: String = "Arma"
@export var weight_class: WeightClass = WeightClass.LIGHT

@export var damage: float = 16.0
@export var posture_damage: float = 12.0
@export var attack_duration: float = 0.12
@export var can_cancel_attack: bool = true

@export var dodge_speed: float = 19.0
@export var dodge_duration: float = 0.18
@export var dodge_stamina_cost: float = 15.0

@export var blade_scale: Vector3 = Vector3(0.8, 1.0, 0.8)
@export var blade_color: Color = Color(0.55, 0.85, 1.0)
