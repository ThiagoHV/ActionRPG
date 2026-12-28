extends CharacterBody3D

signal player_hp_changed(current: float, max_hp: float)
signal player_died
signal combat_state_changed(state: Dictionary)

@export_group("Audio")
@export var master_volume_db: float = -15.0

@export_group("Movimento")
@export var move_speed: float = 10.5
@export var accel: float = 56.0
@export var friction: float = 48.0
@export var gravity: float = 28.0
@export var arena_radius: float = 15.0

@export_group("Estamina")
@export var max_stamina: float = 100.0
@export var stamina_regen_rate: float = 30.0
@export var stamina_regen_delay: float = 0.80

@export_group("Dash (Espaco ou Q)")
@export var dash_speed: float = 26.0
@export var dash_duration: float = 0.18
@export var dash_cooldown: float = 0.50
@export var dash_stamina_cost: float = 30.0

@export_group("Parry (RMB)")
@export var parry_window: float = 0.21
@export var parry_cooldown: float = 0.68
@export var parry_stamina_cost: float = 18.0

@export_group("Tecnica Especial (E)")
@export var fusion_cooldown: float = 7.5
@export var fusion_damage: float = 48.0
@export var fusion_range: float = 6.2
@export var fusion_stamina_cost: float = 22.0

@export_group("Vida")
@export var max_hp: float = 5.0

var hp: float = 5.0
var stamina: float = 100.0
var is_dead: bool = false
var victory_locked: bool = false
var is_dashing: bool = false
var is_invulnerable: bool = false
var is_parrying: bool = false

var weapon_index: int = 0
var risk: float = 0.0
var curse_active: bool = false

var _risk_decay_delay: float = 0.0
var _stamina_delay_timer: float = 0.0
var _dash_timer: float = 0.0
var _dash_cd_timer: float = 0.0
var _dash_dir: Vector3 = Vector3.FORWARD
var _slash_cd_timer: float = 0.0
var _parry_timer: float = 0.0
var _parry_cd_timer: float = 0.0
var _fusion_cd_timer: float = 0.0
var _aim_dir: Vector3 = Vector3.FORWARD
var _invuln_flash_timer: float = 0.0
var _step_timer: float = 0.0

var _cam: Camera3D = null
var _parry_ring: MeshInstance3D = null
var _curse_bg_player: AudioStreamPlayer = null

var _sfx_light_swing: AudioStream = null
var _sfx_heavy_swing: AudioStream = null
var _sfx_light_hit: AudioStream = null
var _sfx_heavy_hit: AudioStream = null
var _sfx_parry: AudioStream = null
var _sfx_dash: AudioStream = null
var _sfx_perfect: AudioStream = null
var _sfx_swap: AudioStream = null
var _sfx_fusion: AudioStream = null
var _sfx_curse_on: Array[AudioStream] = []
var _sfx_curse_off: Array[AudioStream] = []
var _sfx_curse_bg: AudioStream = null
var _sfx_steps: Array[AudioStream] = []


func _ready() -> void:
	add_to_group("titan_player")
	hp = max_hp
	stamina = max_stamina
	global_position = Vector3(0.0, 1.5, 8.5)
	_cam = get_viewport().get_camera_3d()
	_load_sfx()
	_create_parry_ring()

	_curse_bg_player = AudioStreamPlayer.new()
	_curse_bg_player.finished.connect(func():
		if curse_active and not is_dead and not victory_locked and _sfx_curse_bg != null:
			_curse_bg_player.volume_db = master_volume_db - 14.0
			_curse_bg_player.play()
	)
	add_child(_curse_bg_player)

	emit_signal("player_hp_changed", hp, max_hp)
	_emit_state()


func lock_for_victory() -> void:
	victory_locked = true
	is_dashing = false
	is_parrying = false
	if _parry_ring != null:
		_parry_ring.visible = false
	if _curse_bg_player != null:
		_curse_bg_player.stop()
	velocity = Vector3.ZERO


func _load_sfx() -> void:
	_sfx_light_swing = _try_load("res://assets/audio/LightSwing.mp3")
	_sfx_heavy_swing = _try_load("res://assets/audio/HeavySwing.mp3")
	_sfx_light_hit = _try_load("res://assets/audio/LightHit.mp3")
	_sfx_heavy_hit = _try_load("res://assets/audio/HeavyHit.mp3")
	_sfx_parry = _try_load("res://assets/audio/Parry.mp3")
	_sfx_dash = _try_load("res://assets/audio/PerfectStep (Esquiva).mp3")
	_sfx_perfect = _try_load("res://assets/audio/PerfectDashMoment.mp3")
	_sfx_swap = _try_load("res://assets/audio/WeaponSwap.mp3")
	_sfx_fusion = _try_load("res://assets/audio/Fusion.mp3")
	_sfx_curse_bg = _try_load("res://assets/audio/CursedBackground.mp3")
	for i in [1, 2, 3]:
		var s := _try_load("res://assets/audio/Step%d.mp3" % i)
		if s != null: _sfx_steps.append(s)
		var co := _try_load("res://assets/audio/CursedOn%d.mp3" % i)
		if co != null: _sfx_curse_on.append(co)
	for i in [1, 2]:
		var cf := _try_load("res://assets/audio/CursedOff%d.mp3" % i)
		if cf != null: _sfx_curse_off.append(cf)


func _try_load(path: String) -> AudioStream:
	return load(path) as AudioStream if ResourceLoader.exists(path) else null


func _create_parry_ring() -> void:
	_parry_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.0
	torus.outer_radius = 1.24
	_parry_ring.mesh = torus
	_parry_ring.position = Vector3(0.0, 0.95, 0.0)
	_parry_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.25, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.15)
	mat.emission_energy_multiplier = 3.5
	_parry_ring.material_override = mat
	_parry_ring.visible = false
	add_child(_parry_ring)


func _consume_stamina(cost: float) -> bool:
	if stamina < cost:
		return false
	stamina -= cost
	_stamina_delay_timer = stamina_regen_delay
	_emit_state()
	return true


func _restore_stamina(amount: float) -> void:
	stamina = clamp(stamina + amount, 0.0, max_stamina)
	_emit_state()


func get_risk_multiplier() -> float:
	if risk >= 95.0: return 2.50
	if risk >= 75.0: return 2.00
	if risk >= 50.0: return 1.60
	if risk >= 25.0: return 1.25
	return 1.00


func _get_total_damage_mult() -> float:
	return get_risk_multiplier() * (1.25 if curse_active else 1.0)


func _add_risk(amount: float) -> void:
	var gain: float = amount * (1.35 if curse_active else 1.0)
	risk = clamp(risk + gain, 0.0, 100.0)
	_risk_decay_delay = 6.0
	_emit_state()


func _emit_state() -> void:
	emit_signal("combat_state_changed", {
		"weapon": weapon_index,
		"risk": risk,
		"mult": get_risk_multiplier(),
		"curse": curse_active,
		"fusion_cd": _fusion_cd_timer,
		"fusion_max": fusion_cooldown,
		"stamina": stamina,
		"max_stamina": max_stamina,
	})


func _physics_process(delta: float) -> void:
	if is_dead or victory_locked:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	_dash_cd_timer = max(0.0, _dash_cd_timer - delta)
	_slash_cd_timer = max(0.0, _slash_cd_timer - delta)
	_parry_cd_timer = max(0.0, _parry_cd_timer - delta)

	var dirty_ui: bool = false
	if _fusion_cd_timer > 0.0:
		_fusion_cd_timer = max(0.0, _fusion_cd_timer - delta)
		dirty_ui = true

	if _stamina_delay_timer > 0.0:
		_stamina_delay_timer -= delta
	elif stamina < max_stamina:
		stamina = min(max_stamina, stamina + stamina_regen_rate * delta)
		dirty_ui = true

	if risk > 0.0:
		if _risk_decay_delay > 0.0:
			_risk_decay_delay -= delta
		else:
			risk = max(0.0, risk - 6.0 * delta)
			dirty_ui = true

	if dirty_ui:
		_emit_state()

	if _invuln_flash_timer > 0.0:
		_invuln_flash_timer -= delta
		visible = (int(_invuln_flash_timer * 20.0) % 2 == 0)
		if _invuln_flash_timer <= 0.0 and not is_dashing:
			is_invulnerable = false
			visible = true

	if _parry_timer > 0.0:
		_parry_timer -= delta
		is_parrying = _parry_timer > 0.0
		if _parry_ring != null:
			_parry_ring.visible = is_parrying
			_parry_ring.rotate_z(9.0 * delta)

	var ix: float = 0.0
	var iz: float = 0.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): ix += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): ix -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): iz += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): iz -= 1.0
	var input_vec := Vector2(ix, iz)
	if input_vec.length() > 1.0:
		input_vec = input_vec.normalized()
	var move_dir := Vector3(input_vec.x, 0.0, input_vec.y)

	_update_mouse_aim(move_dir)

	if not is_dashing and _aim_dir.length_squared() > 0.01:
		var target_yaw: float = atan2(-_aim_dir.x, -_aim_dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 22.0 * delta)

	var speed_now: float = move_speed * (1.20 if curse_active else 1.0)
	if is_dashing:
		_dash_timer -= delta
		velocity.x = _dash_dir.x * dash_speed
		velocity.z = _dash_dir.z * dash_speed
		if _dash_timer <= 0.0:
			is_dashing = false
			if _invuln_flash_timer <= 0.0:
				is_invulnerable = false
	else:
		var target_vel := move_dir * speed_now
		var rate: float = accel if move_dir.length_squared() > 0.01 else friction
		velocity.x = move_toward(velocity.x, target_vel.x, rate * delta)
		velocity.z = move_toward(velocity.z, target_vel.z, rate * delta)

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	move_and_slide()

	if global_position.y < 0.52:
		global_position.y = 0.52
		velocity.y = 0.0

	var flat_pos := Vector2(global_position.x, global_position.z)
	if flat_pos.length() > arena_radius:
		flat_pos = flat_pos.normalized() * arena_radius
		global_position.x = flat_pos.x
		global_position.z = flat_pos.y

	if is_on_floor() and not is_dashing and Vector2(velocity.x, velocity.z).length() > 2.0:
		_step_timer -= delta
		if _step_timer <= 0.0:
			if _sfx_steps.size() > 0:
				_play_sfx(_sfx_steps.pick_random(), -6.0, 0.92, 1.08)
			_step_timer = 0.28
	else:
		_step_timer = 0.05


func _unhandled_input(event: InputEvent) -> void:
	if is_dead or victory_locked:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_try_slash()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_try_parry()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE, KEY_Q: _try_dash()
			KEY_1: _select_weapon(0)
			KEY_2: _select_weapon(1)
			KEY_E: _try_fusion()
			KEY_M: _toggle_curse()


func _select_weapon(idx: int) -> void:
	if weapon_index == idx:
		return
	weapon_index = idx
	_play_sfx(_sfx_swap, -1.0, 0.96, 1.05)
	_apply_hero_tint()
	_emit_state()


func _toggle_curse() -> void:
	curse_active = not curse_active
	if curse_active:
		if _sfx_curse_on.size() > 0:
			_play_sfx(_sfx_curse_on.pick_random(), 1.0, 0.96, 1.04)
		if _sfx_curse_bg != null:
			_curse_bg_player.stream = _sfx_curse_bg
			_curse_bg_player.volume_db = master_volume_db - 14.0
			_curse_bg_player.play()
		_shake_cam(0.25)
	else:
		if _sfx_curse_off.size() > 0:
			_play_sfx(_sfx_curse_off.pick_random(), 0.0, 0.96, 1.04)
		if _curse_bg_player != null:
			_curse_bg_player.stop()
	_apply_hero_tint()
	_emit_state()


func _apply_hero_tint() -> void:
	var visual := get_node_or_null("HeroVisual")
	if visual == null:
		return
	var visor := visual.get_node_or_null("Visor") as MeshInstance3D
	var blade := visual.get_node_or_null("Blade") as MeshInstance3D
	var accent: Color = Color(1.0, 0.18, 0.24) if curse_active else (Color(1.0, 0.68, 0.20) if weapon_index == 1 else Color(0.28, 0.92, 1.0))
	if visor != null and visor.material_override is StandardMaterial3D:
		var vm := visor.material_override as StandardMaterial3D
		vm.albedo_color = accent
		vm.emission = accent
	if blade != null and blade.material_override is StandardMaterial3D:
		var bm := blade.material_override as StandardMaterial3D
		bm.albedo_color = accent
		bm.emission = accent
		blade.scale = Vector3(1.5, 1.3, 1.45) if weapon_index == 1 else Vector3(1.0, 1.0, 1.0)


func _update_mouse_aim(move_dir: Vector3) -> void:
	if _cam == null:
		_cam = get_viewport().get_camera_3d()
	if _cam == null:
		if move_dir.length_squared() > 0.01:
			_aim_dir = move_dir.normalized()
		return
	var mouse_pos := get_viewport().get_mouse_position()
	var ray_origin := _cam.project_ray_origin(mouse_pos)
	var ray_dir := _cam.project_ray_normal(mouse_pos)
	var ground_plane := Plane(Vector3.UP, global_position.y)
	var hit = ground_plane.intersects_ray(ray_origin, ray_dir)
	if hit != null:
		var delta_vec: Vector3 = hit - global_position
		delta_vec.y = 0.0
		if delta_vec.length_squared() > 0.05:
			_aim_dir = delta_vec.normalized()


func _try_dash() -> void:
	if is_dashing or _dash_cd_timer > 0.0:
		return
	if not _consume_stamina(dash_stamina_cost):
		return
	var ix: float = (1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0)
	var iz: float = (1.0 if Input.is_key_pressed(KEY_S) else 0.0) - (1.0 if Input.is_key_pressed(KEY_W) else 0.0)
	var dir := Vector3(ix, 0.0, iz)
	_dash_dir = dir.normalized() if dir.length_squared() > 0.01 else _aim_dir
	is_dashing = true
	is_invulnerable = true
	_dash_timer = dash_duration
	_dash_cd_timer = dash_cooldown
	_play_sfx(_sfx_dash, 0.0, 0.95, 1.08)
	_spawn_dash_flash()


func _try_parry() -> void:
	if is_dashing or _parry_cd_timer > 0.0:
		return
	if not _consume_stamina(parry_stamina_cost):
		return
	_parry_timer = parry_window
	_parry_cd_timer = parry_cooldown
	is_parrying = true
	if _parry_ring != null:
		_parry_ring.visible = true


func _try_slash() -> void:
	if is_dashing or _slash_cd_timer > 0.0:
		return
	var is_heavy: bool = weapon_index == 1
	var cost: float = 28.0 if is_heavy else 12.0
	if not _consume_stamina(cost):
		return
	var s_range: float = 4.4 if is_heavy else 3.2
	var s_half_ang: float = 82.0 if is_heavy else 66.0
	var s_dmg: float = (48.0 if is_heavy else 18.0) * _get_total_damage_mult()
	var s_cd: float = 0.68 if is_heavy else 0.34
	_slash_cd_timer = s_cd

	_play_sfx(_sfx_heavy_swing if is_heavy else _sfx_light_swing, 0.0, 0.92, 1.10)
	_spawn_slash_arc(s_range, is_heavy)

	var cos_limit: float = cos(deg_to_rad(s_half_ang))
	var is_crit: bool = get_risk_multiplier() >= 1.6 or curse_active
	for boss in get_tree().get_nodes_in_group("titan_boss"):
		if not is_instance_valid(boss) or boss.is_dead:
			continue
		var to_boss: Vector3 = boss.global_position - global_position
		to_boss.y = 0.0
		var dist: float = to_boss.length()
		var boss_rad: float = boss.hit_radius if "hit_radius" in boss else 1.8
		if dist <= s_range + boss_rad:
			var dot: float = _aim_dir.dot(to_boss.normalized()) if dist > 0.01 else 1.0
			if dot >= cos_limit or dist <= boss_rad + 0.6:
				boss.take_hit(s_dmg, is_crit)
				_play_sfx(_sfx_heavy_hit if is_heavy else _sfx_light_hit, 1.5, 0.94, 1.08)
				_hitstop(0.065 if is_heavy else 0.042)
				_shake_cam(0.42 if is_heavy else 0.24)


func _try_fusion() -> void:
	if _fusion_cd_timer > 0.0:
		return
	if not _consume_stamina(fusion_stamina_cost):
		return
	_fusion_cd_timer = fusion_cooldown
	_play_sfx(_sfx_fusion, 2.0, 0.96, 1.04)
	_shake_cam(0.42)
	_emit_state()

	var wave := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 1.0
	wave.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.25, 0.92, 1.0, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(0.20, 0.85, 1.0)
	mat.emission_energy_multiplier = 4.5
	wave.material_override = mat
	get_parent().add_child(wave)
	wave.global_position = global_position + Vector3(0.0, 0.9, 0.0)
	wave.scale = Vector3(0.4, 0.35, 0.4)
	var tw := get_tree().create_tween()
	tw.set_parallel(true)
	tw.tween_property(wave, "scale", Vector3(fusion_range, 0.22, fusion_range), 0.30)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.32)
	tw.chain().tween_callback(wave.queue_free)

	var dmg: float = fusion_damage * _get_total_damage_mult()
	for boss in get_tree().get_nodes_in_group("titan_boss"):
		if not is_instance_valid(boss) or boss.is_dead:
			continue
		var d: float = Vector2(boss.global_position.x - global_position.x, boss.global_position.z - global_position.z).length()
		var boss_rad: float = boss.hit_radius if "hit_radius" in boss else 1.8
		if d <= fusion_range + boss_rad * 0.6:
			boss.take_hit(dmg, true)
			_hitstop(0.065)


func receive_boss_attack(damage: float, boss: Node = null) -> void:
	if is_dead or victory_locked:
		return
	if is_parrying:
		_parry_timer = 0.0
		is_parrying = false
		if _parry_ring != null:
			_parry_ring.visible = false
		_restore_stamina(32.0)
		_add_risk(25.0)
		_play_sfx(_sfx_parry, 4.0, 0.96, 1.06)
		_hitstop(0.085)
		_shake_cam(0.45)
		if boss != null and boss.has_method("on_parried"):
			boss.on_parried()
		return
	if is_invulnerable:
		_restore_stamina(dash_stamina_cost)
		_add_risk(20.0)
		_play_sfx(_sfx_perfect, 3.0, 0.96, 1.06)
		_hitstop(0.04)
		return

	risk = 0.0
	var final_dmg: float = damage * (2.0 if curse_active else 1.0)
	hp = max(0.0, hp - final_dmg)
	_invuln_flash_timer = 0.85
	is_invulnerable = true
	_shake_cam(0.55)
	_hitstop(0.055)
	emit_signal("player_hp_changed", hp, max_hp)
	_emit_state()
	if hp <= 0.0:
		is_dead = true
		visible = true
		if _curse_bg_player != null:
			_curse_bg_player.stop()
		emit_signal("player_died")


func _spawn_slash_arc(s_range: float, is_heavy: bool) -> void:
	var arc := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = s_range * 0.48
	torus.outer_radius = s_range
	torus.rings = 22
	torus.ring_segments = 6
	arc.mesh = torus

	var col: Color = Color(1.0, 0.22, 0.28) if curse_active else (Color(1.0, 0.65, 0.18) if is_heavy else Color(0.28, 0.90, 1.0))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(col.r, col.g, col.b, 0.95)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 4.2
	arc.material_override = mat

	get_parent().add_child(arc)
	arc.global_position = global_position + _aim_dir * (s_range * 0.35) + Vector3(0.0, 1.05, 0.0)
	arc.rotation = Vector3(0.0, atan2(-_aim_dir.x, -_aim_dir.z), 0.0)
	arc.scale = Vector3(0.85, 0.08, 0.65)

	var tw := get_tree().create_tween()
	tw.set_parallel(true)
	tw.tween_property(arc, "scale", Vector3(1.18, 0.04, 0.98), 0.16 if is_heavy else 0.13)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.18 if is_heavy else 0.14)
	tw.chain().tween_callback(arc.queue_free)


func _spawn_dash_flash() -> void:
	var ghost := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.42
	cap.height = 1.6
	ghost.mesh = cap
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.25, 0.30, 0.55) if curse_active else Color(0.3, 0.9, 1.0, 0.55)
	ghost.material_override = mat
	get_parent().add_child(ghost)
	ghost.global_position = global_position + Vector3(0.0, 0.9, 0.0)
	var tw := get_tree().create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.22)
	tw.tween_callback(ghost.queue_free)


func _hitstop(duration: float) -> void:
	Engine.time_scale = 0.08
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0


func _shake_cam(amount: float) -> void:
	if _cam != null and _cam.has_method("add_shake"):
		_cam.add_shake(amount)


func _play_sfx(stream: AudioStream, vol_offset_db: float, p_min: float, p_max: float) -> void:
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = master_volume_db + vol_offset_db
	p.pitch_scale = randf_range(p_min, p_max)
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
