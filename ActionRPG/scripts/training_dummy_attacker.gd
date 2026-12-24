extends StaticBody3D

@export var player: CharacterBody3D
@export var attack_damage: float = 18.0
@export var attack_range: float = 4.2
@export var telegraph_duration: float = 0.72
@export var attack_cooldown: float = 2.0
@export var parry_posture_return: float = 25.0
@export var max_posture_damage_bonus: float = 0.50
@export var rage_posture_percent: float = 0.60
@export var kneel_drop_time: float = 0.40
@export var kneel_hold_time: float = 2.2
@export var stagger_anim: String = "A365_Kneel_on_One_Knee_and_Stand"

@onready var health: Node = get_node_or_null("HealthComponent")
@onready var posture: Node = get_node_or_null("PostureComponent")

var _anim: AnimationPlayer = null
var _is_dead: bool = false
var _is_staggered: bool = false
var _is_attacking_loop: bool = false
var _dizzy_pivot: Node3D = null

const ANIM_IDLE: String = "A000_Idle"
const ANIM_ATTACK: String = "A206_Spartan_Kick"
const ANIM_DEATH: String = "A189_Dying_Backwards"
const ANIM_ARISE: String = "A003_Arise"


func _ready() -> void:
	_anim = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim != null:
		_disable_scale_tracks()
		if _anim.has_animation(ANIM_IDLE):
			_anim.get_animation(ANIM_IDLE).loop_mode = Animation.LOOP_LINEAR
		_play_anim(ANIM_IDLE)

	if health != null:
		health.died.connect(_on_died)
		if health.has_signal("respawned"):
			health.respawned.connect(_on_respawned)

	if posture != null:
		posture.posture_broken.connect(_on_posture_broken)

	_create_dizzy_fx()
	_start_attack_loop()


func _disable_scale_tracks() -> void:
	var disabled_count: int = 0
	for anim_name in _anim.get_animation_list():
		var anim: Animation = _anim.get_animation(anim_name)
		if anim == null:
			continue
		for t in range(anim.get_track_count()):
			if anim.track_get_type(t) == Animation.TYPE_SCALE_3D:
				anim.track_set_enabled(t, false)
				disabled_count += 1
	print("[GUARDIAN] Trilhas de scale desativadas: ", disabled_count)


func _process(delta: float) -> void:
	if _is_staggered and _dizzy_pivot != null:
		_dizzy_pivot.rotate_y(4.5 * delta)

	if not _is_dead and not _is_staggered and player != null and not player.is_dead:
		var dir: Vector3 = player.global_position - global_position
		dir.y = 0.0
		if dir.length_squared() > 0.01:
			var target_yaw: float = atan2(-dir.x, -dir.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, 6.0 * delta)


func _play_anim(anim_name: String, blend: float = 0.18, speed: float = 1.0) -> void:
	if _anim == null or not _anim.has_animation(anim_name):
		return
	_anim.speed_scale = speed
	if _anim.current_animation != anim_name:
		_anim.play(anim_name, blend)


func _create_dizzy_fx() -> void:
	_dizzy_pivot = Node3D.new()
	_dizzy_pivot.position = Vector3(0.0, 1.35, 0.0)
	_dizzy_pivot.visible = false
	add_child(_dizzy_pivot)

	for i in range(3):
		var angle: float = (TAU / 3.0) * i
		var swirl := Label3D.new()
		swirl.text = "✦" if i % 2 == 0 else "●"
		swirl.font_size = 54 if i % 2 == 0 else 42
		swirl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		swirl.no_depth_test = true
		swirl.outline_size = 10
		swirl.outline_modulate = Color(0.0, 0.0, 0.0, 0.95)
		swirl.modulate = Color(0.15, 0.12, 0.22) if i % 2 == 1 else Color(0.95, 0.85, 0.28)
		swirl.position = Vector3(cos(angle) * 0.72, 0.0, sin(angle) * 0.72)
		_dizzy_pivot.add_child(swirl)


func _on_posture_broken() -> void:
	if _is_dead or _is_staggered:
		return
	_is_staggered = true
	if posture != null:
		posture.is_locked = true
	if _dizzy_pivot != null:
		_dizzy_pivot.visible = true

	_play_anim(stagger_anim, 0.12, 1.0)
	await get_tree().create_timer(kneel_drop_time).timeout
	if _is_dead:
		_end_stagger()
		return

	if _anim != null:
		_anim.speed_scale = 0.0
	await get_tree().create_timer(kneel_hold_time).timeout
	if _is_dead:
		_end_stagger()
		return

	if _dizzy_pivot != null:
		_dizzy_pivot.visible = false
	if _anim != null:
		_anim.speed_scale = 1.0
	await get_tree().create_timer(1.1).timeout

	_end_stagger()


func _end_stagger() -> void:
	_is_staggered = false
	if posture != null:
		posture.is_locked = false
	if _dizzy_pivot != null:
		_dizzy_pivot.visible = false
	if _anim != null:
		_anim.speed_scale = 1.0
	if not _is_dead:
		_play_anim(ANIM_IDLE, 0.25, 1.0)


func _start_attack_loop() -> void:
	if _is_attacking_loop:
		return
	_is_attacking_loop = true

	while is_inside_tree():
		await get_tree().create_timer(attack_cooldown).timeout
		if _is_dead or _is_staggered or player == null or player.is_dead:
			continue

		var dist: float = global_position.distance_to(player.global_position)
		if dist > attack_range + 2.5:
			continue

		_play_anim(ANIM_ATTACK, 0.12, 1.0)
		await get_tree().create_timer(telegraph_duration).timeout

		if _is_dead or _is_staggered or player.is_dead:
			continue

		_resolve_strike_on_player()

		await get_tree().create_timer(0.55).timeout
		if not _is_staggered and not _is_dead:
			_play_anim(ANIM_IDLE, 0.25, 1.0)

	_is_attacking_loop = false


func _resolve_strike_on_player() -> void:
	if player == null or player.is_dead or _is_staggered:
		return
	if global_position.distance_to(player.global_position) > attack_range:
		return

	if player._parry_timer > 0.0:
		player._parry_timer = 0.0
		player.trigger_perfect_parry()
		if posture != null:
			posture.add_posture(parry_posture_return)
		return

	if player.is_invulnerable:
		player.trigger_perfect_step()
		return

	var posture_mult: float = _get_posture_damage_multiplier()
	var fusion_curse := player.get_node_or_null("FusionCurseSystem")
	var curse_mult: float = fusion_curse.get_damage_taken_multiplier() if fusion_curse != null else 1.0
	var final_damage: float = attack_damage * posture_mult * curse_mult

	var player_hp := player.get_node_or_null("HealthComponent")
	if player_hp != null:
		player_hp.take_damage(final_damage)

	var player_risk := player.get_node_or_null("RiskComponent")
	if player_risk != null:
		player_risk.reset_risk()

	print("[HIT!] Dano: %.1f (Furia inimigo: %.2fx | Maldicao: %.2fx) | Seu Risco zerado." % [final_damage, posture_mult, curse_mult])


func _get_posture_damage_multiplier() -> float:
	if posture == null or posture.max_posture <= 0.0 or rage_posture_percent <= 0.0:
		return 1.0
	var pct: float = posture.current_posture / posture.max_posture
	var ratio: float = clamp(pct / rage_posture_percent, 0.0, 1.0)
	return 1.0 + ratio * max_posture_damage_bonus


func _on_died() -> void:
	_is_dead = true
	_end_stagger()
	_play_anim(ANIM_DEATH, 0.1, 1.0)


func _on_respawned() -> void:
	_is_dead = false
	_play_anim(ANIM_ARISE, 0.15, 1.0)
	await get_tree().create_timer(1.4).timeout
	if not _is_dead and not _is_staggered:
		_play_anim(ANIM_IDLE, 0.25, 1.0)
