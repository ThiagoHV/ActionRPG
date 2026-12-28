extends CharacterBody3D

signal player_hp_changed(current: float, max_hp: float)
signal player_died

@export_group("Movimento")
@export var move_speed: float = 10.5
@export var accel: float = 56.0
@export var friction: float = 48.0
@export var gravity: float = 28.0
@export var arena_radius: float = 15.0

@export_group("Dash (Espaco ou Q)")
@export var dash_speed: float = 26.0
@export var dash_duration: float = 0.18
@export var dash_cooldown: float = 0.36

@export_group("Ataque (LMB)")
@export var slash_damage: float = 24.0
@export var slash_range: float = 3.5
@export var slash_half_angle_deg: float = 72.0
@export var slash_cooldown: float = 0.28

@export_group("Parry (RMB)")
@export var parry_window: float = 0.28
@export var parry_cooldown: float = 0.42

@export_group("Vida")
@export var max_hp: float = 5.0

var hp: float = 5.0
var is_dead: bool = false
var is_dashing: bool = false
var is_invulnerable: bool = false
var is_parrying: bool = false

var _dash_timer: float = 0.0
var _dash_cd_timer: float = 0.0
var _dash_dir: Vector3 = Vector3.FORWARD
var _slash_cd_timer: float = 0.0
var _parry_timer: float = 0.0
var _parry_cd_timer: float = 0.0
var _aim_dir: Vector3 = Vector3.FORWARD
var _invuln_flash_timer: float = 0.0
var _step_timer: float = 0.0

var _cam: Camera3D = null
var _parry_ring: MeshInstance3D = null

var _sfx_swing: AudioStream = null
var _sfx_hit: AudioStream = null
var _sfx_parry: AudioStream = null
var _sfx_dash: AudioStream = null
var _sfx_perfect: AudioStream = null
var _sfx_steps: Array[AudioStream] = []


func _ready() -> void:
	add_to_group("titan_player")
	hp = max_hp
	global_position = Vector3(0.0, 1.5, 8.5)
	_cam = get_viewport().get_camera_3d()
	_load_sfx()
	_create_parry_ring()
	emit_signal("player_hp_changed", hp, max_hp)


func _load_sfx() -> void:
	_sfx_swing = _try_load("res://assets/audio/LightSwing.mp3")
	_sfx_hit = _try_load("res://assets/audio/LightHit.mp3")
	_sfx_parry = _try_load("res://assets/audio/Parry.mp3")
	_sfx_dash = _try_load("res://assets/audio/PerfectStep (Esquiva).mp3")
	_sfx_perfect = _try_load("res://assets/audio/PerfectDashMoment.mp3")
	for i in [1, 2, 3]:
		var s := _try_load("res://assets/audio/Step%d.mp3" % i)
		if s != null:
			_sfx_steps.append(s)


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


func _physics_process(delta: float) -> void:
	if is_dead:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	_dash_cd_timer = max(0.0, _dash_cd_timer - delta)
	_slash_cd_timer = max(0.0, _slash_cd_timer - delta)
	_parry_cd_timer = max(0.0, _parry_cd_timer - delta)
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

	# Movimento WASD / Setas (limpo, sem conflito!)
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

	if is_dashing:
		_dash_timer -= delta
		velocity.x = _dash_dir.x * dash_speed
		velocity.z = _dash_dir.z * dash_speed
		if _dash_timer <= 0.0:
			is_dashing = false
			if _invuln_flash_timer <= 0.0:
				is_invulnerable = false
	else:
		var target_vel := move_dir * move_speed
		var rate: float = accel if move_dir.length_squared() > 0.01 else friction
		velocity.x = move_toward(velocity.x, target_vel.x, rate * delta)
		velocity.z = move_toward(velocity.z, target_vel.z, rate * delta)

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	move_and_slide()

	# Segurança: nunca cai abaixo do chão nem sai da arena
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
				_play_sfx(_sfx_steps.pick_random(), -9.0, 0.92, 1.08)
			_step_timer = 0.26
	else:
		_step_timer = 0.05


func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_try_slash()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_try_parry()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_Q:
			_try_dash()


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
	var ix: float = (1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0)
	var iz: float = (1.0 if Input.is_key_pressed(KEY_S) else 0.0) - (1.0 if Input.is_key_pressed(KEY_W) else 0.0)
	var dir := Vector3(ix, 0.0, iz)
	_dash_dir = dir.normalized() if dir.length_squared() > 0.01 else _aim_dir
	is_dashing = true
	is_invulnerable = true
	_dash_timer = dash_duration
	_dash_cd_timer = dash_cooldown
	_play_sfx(_sfx_dash, -3.0, 0.95, 1.08)
	_spawn_dash_flash()


func _try_parry() -> void:
	if is_dashing or _parry_cd_timer > 0.0:
		return
	_parry_timer = parry_window
	_parry_cd_timer = parry_cooldown
	is_parrying = true
	if _parry_ring != null:
		_parry_ring.visible = true


func _try_slash() -> void:
	if is_dashing or _slash_cd_timer > 0.0:
		return
	_slash_cd_timer = slash_cooldown
	_play_sfx(_sfx_swing, -2.0, 0.92, 1.12)
	_spawn_slash_arc()

	var cos_limit: float = cos(deg_to_rad(slash_half_angle_deg))
	for boss in get_tree().get_nodes_in_group("titan_boss"):
		if not is_instance_valid(boss) or boss.is_dead:
			continue
		var to_boss: Vector3 = boss.global_position - global_position
		to_boss.y = 0.0
		var dist: float = to_boss.length()
		var boss_rad: float = boss.hit_radius if "hit_radius" in boss else 1.75
		if dist <= slash_range + boss_rad:
			var dot: float = _aim_dir.dot(to_boss.normalized()) if dist > 0.01 else 1.0
			if dot >= cos_limit or dist <= boss_rad + 0.6:
				boss.take_hit(slash_damage)
				_play_sfx(_sfx_hit, 0.0, 0.95, 1.10)
				_hitstop(0.05)
				_shake_cam(0.28)


func receive_boss_attack(damage: float, boss: Node = null) -> void:
	if is_dead:
		return
	if is_parrying:
		_parry_timer = 0.0
		is_parrying = false
		if _parry_ring != null:
			_parry_ring.visible = false
		_play_sfx(_sfx_parry, 3.0, 0.96, 1.06)
		_hitstop(0.085)
		_shake_cam(0.45)
		if boss != null and boss.has_method("on_parried"):
			boss.on_parried()
		print("[PARRY PERFEITO!]")
		return
	if is_invulnerable:
		_play_sfx(_sfx_perfect, 2.0, 0.96, 1.06)
		_hitstop(0.04)
		print("[ESQUIVA PERFEITA!]")
		return

	hp = max(0.0, hp - damage)
	_invuln_flash_timer = 0.85
	is_invulnerable = true
	_shake_cam(0.55)
	_hitstop(0.055)
	emit_signal("player_hp_changed", hp, max_hp)
	if hp <= 0.0:
		is_dead = true
		visible = true
		emit_signal("player_died")


func _spawn_slash_arc() -> void:
	var arc := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = slash_range * 0.50
	torus.outer_radius = slash_range
	torus.rings = 20
	torus.ring_segments = 6
	arc.mesh = torus

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.85, 0.96, 1.0, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(0.28, 0.88, 1.0)
	mat.emission_energy_multiplier = 4.2
	arc.material_override = mat

	get_parent().add_child(arc)
	arc.global_position = global_position + _aim_dir * (slash_range * 0.35) + Vector3(0.0, 1.05, 0.0)
	arc.rotation = Vector3(0.0, atan2(-_aim_dir.x, -_aim_dir.z), 0.0)
	arc.scale = Vector3(0.85, 0.08, 0.65)

	var tw := get_tree().create_tween()
	tw.set_parallel(true)
	tw.tween_property(arc, "scale", Vector3(1.18, 0.04, 0.98), 0.14)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.16)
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
	mat.albedo_color = Color(0.3, 0.9, 1.0, 0.55)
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


func _play_sfx(stream: AudioStream, vol_db: float, p_min: float, p_max: float) -> void:
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = vol_db
	p.pitch_scale = randf_range(p_min, p_max)
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
