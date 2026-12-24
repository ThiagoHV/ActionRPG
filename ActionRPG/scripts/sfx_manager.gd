extends Node

@export var player: CharacterBody3D
@export var enemy_health: Node

@export var sfx_light_swing: AudioStream
@export var sfx_heavy_swing: AudioStream
@export var sfx_light_hit: AudioStream
@export var sfx_heavy_hit: AudioStream
@export var sfx_parry: AudioStream
@export var sfx_dodge: AudioStream
@export var sfx_perfect_dash: AudioStream
@export var sfx_footsteps: Array[AudioStream] = []

@export var footstep_interval: float = 0.34
@export var volume_db: float = -4.0

var _step_timer: float = 0.0
var _last_enemy_hp: float = -1.0


func _ready() -> void:
	if enemy_health != null:
		_last_enemy_hp = enemy_health.current_hp
		enemy_health.health_changed.connect(_on_enemy_hp_changed)


func _process(delta: float) -> void:
	if player == null or player.is_dead:
		return

	# Passos sorteados entre Step1, Step2 e Step3 + pitch variado!
	var horizontal_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	if player.is_on_floor() and horizontal_speed > 1.2 and not player.is_dodging:
		_step_timer -= delta
		if _step_timer <= 0.0:
			if sfx_footsteps.size() > 0:
				play_sfx(sfx_footsteps.pick_random(), 0.92, 1.08, volume_db - 4.0)
			_step_timer = footstep_interval
	else:
		_step_timer = 0.08


func _is_heavy_equipped() -> bool:
	return player != null and player.current_weapon != null and player.current_weapon == player.weapon_heavy


func play_swing() -> void:
	var stream: AudioStream = sfx_heavy_swing if _is_heavy_equipped() else sfx_light_swing
	play_sfx(stream, 0.92, 1.08, volume_db)


func play_hit() -> void:
	var stream: AudioStream = sfx_heavy_hit if _is_heavy_equipped() else sfx_light_hit
	play_sfx(stream, 0.92, 1.08, volume_db + 1.5)


func play_parry() -> void:
	play_sfx(sfx_parry, 0.96, 1.06, volume_db + 4.0)


func play_dodge() -> void:
	play_sfx(sfx_dodge, 0.94, 1.06, volume_db + 1.0)


func play_perfect_step() -> void:
	play_sfx(sfx_perfect_dash, 0.95, 1.06, volume_db + 3.0)


func play_sfx(stream: AudioStream, pitch_min: float = 0.92, pitch_max: float = 1.08, vol_db: float = -4.0) -> void:
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.pitch_scale = randf_range(pitch_min, pitch_max)
	p.volume_db = vol_db
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func _on_enemy_hp_changed(current: float, _max_value: float) -> void:
	if _last_enemy_hp >= 0.0 and current < _last_enemy_hp:
		play_hit()
	_last_enemy_hp = current
