extends Node

@export var player: CharacterBody3D
@export var enemy_health: Node

@export_group("Combate")
@export var sfx_light_swing: AudioStream
@export var vol_light_swing_db: float = 0.0
@export var light_swing_delay: float = 0.16
@export var sfx_heavy_swing: AudioStream
@export var vol_heavy_swing_db: float = 0.0
@export var heavy_swing_delay: float = 0.34
@export var sfx_light_hit: AudioStream
@export var vol_light_hit_db: float = 1.5
@export var sfx_heavy_hit: AudioStream
@export var vol_heavy_hit_db: float = 2.0
@export var sfx_parry: AudioStream
@export var vol_parry_db: float = 4.0

@export_group("Movimento")
@export var sfx_dodge: AudioStream
@export var vol_dodge_db: float = 1.0
@export var sfx_perfect_dash: AudioStream
@export var vol_perfect_dash_db: float = 3.0
@export var sfx_jump: AudioStream
@export var vol_jump_db: float = 0.0
@export var sfx_footsteps: Array[AudioStream] = []
@export var vol_footsteps_db: float = -4.0
@export var footstep_interval: float = 0.34

@export_group("Poderes & UI")
@export var sfx_fusion: AudioStream
@export var vol_fusion_db: float = 2.0
@export var fusion_sound_delay: float = 0.18
@export var sfx_curse_on: Array[AudioStream] = []
@export var vol_curse_on_db: float = 2.0
@export var sfx_curse_off: Array[AudioStream] = []
@export var vol_curse_off_db: float = 0.0
@export var sfx_curse_bg: AudioStream
@export var vol_curse_bg_db: float = -16.0
@export var sfx_weapon_swap: AudioStream
@export var vol_weapon_swap_db: float = 0.0
@export var sfx_save: AudioStream
@export var vol_save_db: float = 0.0
@export var sfx_load: AudioStream
@export var vol_load_db: float = 0.0

@export_group("Geral")
@export var master_volume_db: float = -2.0

var _step_timer: float = 0.0
var _last_enemy_hp: float = -1.0
var _last_weapon: Resource = null
var _last_curse: bool = false
var _last_fusion_cd: float = 0.0
var _was_on_floor: bool = true
var _curse_bg_player: AudioStreamPlayer = null


func _ready() -> void:
	_curse_bg_player = AudioStreamPlayer.new()
	_curse_bg_player.finished.connect(_on_curse_bg_finished)
	add_child(_curse_bg_player)

	if enemy_health != null:
		_last_enemy_hp = enemy_health.current_hp
		enemy_health.health_changed.connect(_on_enemy_hp_changed)
	if player != null:
		_last_weapon = player.current_weapon
		_was_on_floor = player.is_on_floor()
		var fc := player.get_node_or_null("FusionCurseSystem")
		if fc != null:
			_last_curse = fc.curse_active
			if _last_curse:
				_start_curse_bg()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("save_game"):
		play_sfx(sfx_save, 1.0, 1.0, vol_save_db)
	elif event.is_action_pressed("load_game"):
		play_sfx(sfx_load, 1.0, 1.0, vol_load_db)


func _process(delta: float) -> void:
	if player == null or player.is_dead:
		return

	var horizontal_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	if player.is_on_floor() and horizontal_speed > 1.2 and not player.is_dodging:
		_step_timer -= delta
		if _step_timer <= 0.0:
			if sfx_footsteps.size() > 0:
				play_sfx(sfx_footsteps.pick_random(), 0.92, 1.08, vol_footsteps_db)
			_step_timer = footstep_interval
	else:
		_step_timer = 0.08

	if _was_on_floor and not player.is_on_floor() and player.velocity.y > 0.5:
		play_sfx(sfx_jump, 0.95, 1.05, vol_jump_db)
	_was_on_floor = player.is_on_floor()

	if player.current_weapon != _last_weapon:
		if _last_weapon != null:
			play_sfx(sfx_weapon_swap, 0.96, 1.04, vol_weapon_swap_db)
		_last_weapon = player.current_weapon

	var fc := player.get_node_or_null("FusionCurseSystem")
	if fc != null:
		if fc.curse_active != _last_curse:
			_last_curse = fc.curse_active
			if fc.curse_active:
				if sfx_curse_on.size() > 0:
					play_sfx(sfx_curse_on.pick_random(), 0.96, 1.04, vol_curse_on_db)
				_start_curse_bg()
			else:
				if sfx_curse_off.size() > 0:
					play_sfx(sfx_curse_off.pick_random(), 0.96, 1.04, vol_curse_off_db)
				_stop_curse_bg()

		if fc._cooldown_timer > _last_fusion_cd + 0.2:
			_play_sfx_delayed(sfx_fusion, fusion_sound_delay, 0.96, 1.04, vol_fusion_db)
		_last_fusion_cd = fc._cooldown_timer


func _start_curse_bg() -> void:
	if _curse_bg_player == null or sfx_curse_bg == null:
		return
	_curse_bg_player.stream = sfx_curse_bg
	_curse_bg_player.volume_db = master_volume_db + vol_curse_bg_db
	if not _curse_bg_player.playing:
		_curse_bg_player.play()


func _stop_curse_bg() -> void:
	if _curse_bg_player != null and _curse_bg_player.playing:
		_curse_bg_player.stop()


func _on_curse_bg_finished() -> void:
	if _last_curse and sfx_curse_bg != null:
		_curse_bg_player.volume_db = master_volume_db + vol_curse_bg_db
		_curse_bg_player.play()


func _is_heavy_equipped() -> bool:
	return player != null and player.current_weapon != null and player.current_weapon == player.weapon_heavy


func play_swing() -> void:
	if _is_heavy_equipped():
		_play_sfx_delayed(sfx_heavy_swing, heavy_swing_delay, 0.92, 1.08, vol_heavy_swing_db)
	else:
		_play_sfx_delayed(sfx_light_swing, light_swing_delay, 0.92, 1.08, vol_light_swing_db)


func play_hit() -> void:
	if _is_heavy_equipped():
		play_sfx(sfx_heavy_hit, 0.92, 1.08, vol_heavy_hit_db)
	else:
		play_sfx(sfx_light_hit, 0.92, 1.08, vol_light_hit_db)


func play_parry() -> void:
	play_sfx(sfx_parry, 0.96, 1.06, vol_parry_db)


func play_dodge() -> void:
	play_sfx(sfx_dodge, 0.94, 1.06, vol_dodge_db)


func play_perfect_step() -> void:
	play_sfx(sfx_perfect_dash, 0.95, 1.06, vol_perfect_dash_db)


func _play_sfx_delayed(stream: AudioStream, delay: float, pitch_min: float, pitch_max: float, vol_offset_db: float) -> void:
	if stream == null:
		return
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	play_sfx(stream, pitch_min, pitch_max, vol_offset_db)


func play_sfx(stream: AudioStream, pitch_min: float = 0.92, pitch_max: float = 1.08, vol_offset_db: float = 0.0) -> void:
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.pitch_scale = randf_range(pitch_min, pitch_max)
	p.volume_db = master_volume_db + vol_offset_db
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func _on_enemy_hp_changed(current: float, _max_value: float) -> void:
	if _last_enemy_hp >= 0.0 and current < _last_enemy_hp:
		play_hit()
	_last_enemy_hp = current
