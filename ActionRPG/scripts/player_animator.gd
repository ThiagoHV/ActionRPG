extends Node3D

@export var player: CharacterBody3D
@export var camera_pivot: Node3D
@export var facing_yaw_offset_deg: float = 180.0
@export var lock_root_motion_xz: bool = true

@export_group("Velocidades de Combate")
@export var light_slash_speed: float = 1.55
@export var heavy_attack_speed: float = 1.25
@export var parry_speed: float = 1.80
@export var casting_speed: float = 2.00
@export var power_up_speed: float = 1.35
@export var swap_speed: float = 1.75
@export var impact_speed: float = 1.40

@export_group("Arquivos de Animacao")
@export var parry_anim_path: String = "res://assets/player/anims/sword and shield block.fbx"
@export var swap_anim_path: String = "res://assets/player/anims/draw sword 1.fbx"

var _anim: AnimationPlayer = null
var _action_lock_timer: float = 0.0
var _current_action: String = ""
var _last_hp: float = -1.0
var _last_weapon: Resource = null
var _last_curse: bool = false
var _last_fusion_cd: float = 0.0
var _was_dead: bool = false


func _ready() -> void:
	if player == null:
		player = get_parent() as CharacterBody3D
	if camera_pivot == null and player != null:
		camera_pivot = player.get_node_or_null("CameraPivot") as Node3D

	_anim = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim == null:
		push_warning("[PLAYER ANIM] AnimationPlayer nao encontrado em knight_rigged!")
		return

	_load_mixamo_anims()

	if player != null:
		_last_weapon = player.current_weapon
		var hp := player.get_node_or_null("HealthComponent")
		if hp != null:
			_last_hp = hp.current_hp
			hp.health_changed.connect(_on_player_hp_changed)
		var fc := player.get_node_or_null("FusionCurseSystem")
		if fc != null:
			_last_curse = fc.curse_active

	_play_anim("idle", 0.1, 1.0)


func _load_mixamo_anims() -> void:
	var anim_files: Dictionary = {
		"idle": "res://assets/player/anims/sword and shield idle.fbx",
		"run": "res://assets/player/anims/sword and shield run.fbx",
		"slash": "res://assets/player/anims/sword and shield slash.fbx",
		"attack": "res://assets/player/anims/sword and shield attack.fbx",
		"block": parry_anim_path,
		"jump": "res://assets/player/anims/sword and shield jump.fbx",
		"death": "res://assets/player/anims/sword and shield death.fbx",
		"impact": "res://assets/player/anims/sword and shield impact.fbx",
		"casting": "res://assets/player/anims/sword and shield casting.fbx",
		"power_up": "res://assets/player/anims/sword and shield power up.fbx",
		"swap": swap_anim_path,
	}
	var loop_anims: Array[String] = ["idle", "run"]

	var lib := AnimationLibrary.new()
	var loaded_names: Array[String] = []

	for key in anim_files.keys():
		var path: String = anim_files[key]
		if not ResourceLoader.exists(path):
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var inst := packed.instantiate()
		var src_ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if src_ap != null:
			var src_list := src_ap.get_animation_list()
			var picked: String = ""
			for name_item in src_list:
				if name_item != "RESET":
					picked = name_item
					break
			if picked != "":
				var anim_copy: Animation = src_ap.get_animation(picked).duplicate()
				anim_copy.loop_mode = Animation.LOOP_LINEAR if key in loop_anims else Animation.LOOP_NONE
				if lock_root_motion_xz:
					_strip_root_motion_xz(anim_copy)
				lib.add_animation(key, anim_copy)
				loaded_names.append(key)
		inst.free()

	if _anim.has_animation_library("knight"):
		_anim.remove_animation_library("knight")
	_anim.add_animation_library("knight", lib)
	print("[PLAYER ANIM] Animacoes carregadas (%d): %s" % [loaded_names.size(), str(loaded_names)])


func _strip_root_motion_xz(anim: Animation) -> void:
	for t in range(anim.get_track_count()):
		if anim.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		var track_path := String(anim.track_get_path(t))
		if "Hips" in track_path and anim.track_get_key_count(t) > 0:
			var first_pos: Vector3 = anim.track_get_key_value(t, 0)
			for k in range(anim.track_get_key_count(t)):
				var p: Vector3 = anim.track_get_key_value(t, k)
				anim.track_set_key_value(t, k, Vector3(first_pos.x, p.y, first_pos.z))


func _process(delta: float) -> void:
	if player == null or _anim == null:
		return

	if camera_pivot != null and not player.is_dead:
		rotation.y = camera_pivot.rotation.y + deg_to_rad(facing_yaw_offset_deg)

	# 1. Morte tem prioridade absoluta
	if player.is_dead:
		if not _was_dead:
			_was_dead = true
			_action_lock_timer = 0.0
			_current_action = "death"
			_play_anim("death", 0.1, 1.0)
		return
	elif _was_dead:
		_was_dead = false
		_action_lock_timer = 0.0
		_current_action = ""
		_play_anim("idle", 0.2, 1.0)

	# 2. Atualiza ação em andamento
	if _action_lock_timer > 0.0:
		_action_lock_timer -= delta
		if _action_lock_timer <= 0.0:
			_current_action = ""

	var is_busy: bool = _action_lock_timer > 0.0
	var on_floor: bool = player.is_on_floor()

	# 3. Troca de arma (só toca animação se estiver livre e no chão!)
	if player.current_weapon != _last_weapon:
		if _last_weapon != null and not is_busy and on_floor:
			_trigger_action("swap", swap_speed)
			is_busy = true
		_last_weapon = player.current_weapon

	# 4. Fusão (E) e Maldição (M) — só conjura no chão!
	var fc := player.get_node_or_null("FusionCurseSystem")
	if fc != null:
		if fc.curse_active != _last_curse:
			_last_curse = fc.curse_active
			if fc.curse_active and on_floor and not is_busy:
				_trigger_action("power_up", power_up_speed)
				is_busy = true
		if fc._cooldown_timer > _last_fusion_cd + 0.2:
			if on_floor:
				_trigger_action("casting", casting_speed)
				is_busy = true
		_last_fusion_cd = fc._cooldown_timer

	# 5. Espera a animação atual terminar
	if is_busy:
		return

	# 6. Parry (Botão Direito)
	if player._parry_timer > 0.0:
		_trigger_action("block", parry_speed)
		return

	# 7. Ataque (Botão Esquerdo)
	if player.is_attacking:
		var is_heavy: bool = player.current_weapon != null and player.current_weapon == player.weapon_heavy
		if is_heavy:
			_trigger_action("attack", heavy_attack_speed)
		else:
			_trigger_action("slash", light_slash_speed)
		return

	# 8. Pulo / no ar
	if not on_floor:
		_play_anim("jump", 0.12, 1.0)
		return

	# 9. Corrida ou Idle
	var speed_xz: float = Vector2(player.velocity.x, player.velocity.z).length()
	if speed_xz > 0.5:
		_play_anim("run", 0.15, 1.0)
	else:
		_play_anim("idle", 0.18, 1.0)


func _on_player_hp_changed(current: float, _max_value: float) -> void:
	if _last_hp >= 0.0 and current < _last_hp and player != null and not player.is_dead:
		_trigger_action("impact", impact_speed)
	_last_hp = current


func _trigger_action(anim_key: String, speed: float = 1.0) -> void:
	var full_name: String = "knight/" + anim_key
	if not _anim.has_animation(full_name):
		return
	var anim_len: float = _anim.get_animation(full_name).length
	_current_action = anim_key
	_action_lock_timer = max(anim_len / speed, 0.20)
	_play_anim(anim_key, 0.08, speed, true)


func _play_anim(anim_key: String, blend: float = 0.15, speed: float = 1.0, force_restart: bool = false) -> void:
	var full_name: String = "knight/" + anim_key
	if not _anim.has_animation(full_name):
		return
	_anim.speed_scale = speed
	if force_restart or _anim.current_animation != full_name:
		_anim.play(full_name, blend)
