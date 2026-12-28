extends Node3D

@onready var player: CharacterBody3D = get_node_or_null("Player")
@onready var cam: Camera3D = get_node_or_null("Camera3D")
@onready var ground: StaticBody3D = get_node_or_null("Ground")
@onready var env_node: WorldEnvironment = get_node_or_null("WorldEnvironment")
@onready var sun: DirectionalLight3D = get_node_or_null("DirectionalLight3D")

var _boss: Node3D = null
var _boss_hp_bar: ProgressBar = null
var _boss_phase_label: Label = null
var _player_hp_label: Label = null
var _stamina_bar: ProgressBar = null
var _risk_label: Label = null
var _risk_bar: ProgressBar = null
var _status_label: Label = null
var _banner_label: Label = null


func _ready() -> void:
	Engine.time_scale = 1.0
	if cam != null and "offset" in cam:
		cam.offset = Vector3(0.0, 12.0, 11.5)
	_setup_atmosphere()
	_setup_arena_visuals()
	_setup_player_visual()
	_spawn_boss()
	_setup_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		Engine.time_scale = 1.0
		get_tree().reload_current_scene()


func _setup_atmosphere() -> void:
	if env_node != null:
		var env := Environment.new()
		var sky := Sky.new()
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.08, 0.11, 0.24)
		sky_mat.sky_horizon_color = Color(0.55, 0.30, 0.24)
		sky_mat.ground_bottom_color = Color(0.05, 0.06, 0.12)
		sky_mat.ground_horizon_color = Color(0.24, 0.14, 0.18)
		sky.sky_material = sky_mat
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.85
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.glow_enabled = true
		env.glow_intensity = 0.55
		env.glow_bloom = 0.16
		env_node.environment = env

	if sun != null:
		sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
		sun.light_color = Color(1.0, 0.88, 0.72)
		sun.light_energy = 1.55
		sun.shadow_enabled = true


func _setup_arena_visuals() -> void:
	if ground != null:
		var g_mesh := ground.get_node_or_null("MeshInstance3D") as MeshInstance3D
		if g_mesh != null:
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.16, 0.18, 0.24)
			mat.roughness = 0.90
			g_mesh.material_override = mat

	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 15.65
	torus.outer_radius = 16.2
	torus.rings = 64
	torus.ring_segments = 12
	rim.mesh = torus
	rim.position = Vector3(0.0, 0.55, 0.0)
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.95, 0.72, 0.28)
	rim_mat.emission_enabled = true
	rim_mat.emission = Color(1.0, 0.62, 0.18)
	rim_mat.emission_energy_multiplier = 1.4
	rim.material_override = rim_mat
	add_child(rim)

	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.albedo_color = Color(0.24, 0.26, 0.33)
	pillar_mat.roughness = 0.92
	for i in range(4):
		var ang: float = (TAU / 4.0) * i + PI / 4.0
		var p := MeshInstance3D.new()
		var box := BoxMesh.new()
		var h: float = 7.5 if i % 2 == 0 else 5.2
		box.size = Vector3(1.8, h, 1.8)
		p.mesh = box
		p.material_override = pillar_mat
		p.position = Vector3(cos(ang) * 16.2, h * 0.5, sin(ang) * 16.2)
		p.rotation.y = ang
		add_child(p)


func _setup_player_visual() -> void:
	if player == null:
		return
	if player.find_child("HeroVisual", true, false) != null:
		return

	var visual := Node3D.new()
	visual.name = "HeroVisual"
	player.add_child(visual)

	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.44
	cap.height = 1.55
	body.mesh = cap
	body.position = Vector3(0.0, 0.9, 0.0)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.12, 0.14, 0.20)
	body_mat.roughness = 0.5
	body.material_override = body_mat
	visual.add_child(body)

	var visor := MeshInstance3D.new()
	visor.name = "Visor"
	var v_box := BoxMesh.new()
	v_box.size = Vector3(0.58, 0.15, 0.25)
	visor.mesh = v_box
	visor.position = Vector3(0.0, 1.34, -0.35)
	var v_mat := StandardMaterial3D.new()
	v_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	v_mat.albedo_color = Color(0.28, 0.92, 1.0)
	v_mat.emission_enabled = true
	v_mat.emission = Color(0.28, 0.92, 1.0)
	v_mat.emission_energy_multiplier = 3.2
	visor.material_override = v_mat
	visual.add_child(visor)

	var cape := MeshInstance3D.new()
	var c_box := BoxMesh.new()
	c_box.size = Vector3(0.78, 1.18, 0.10)
	cape.mesh = c_box
	cape.position = Vector3(0.0, 0.85, 0.44)
	cape.rotation_degrees = Vector3(16.0, 0.0, 0.0)
	var c_mat := StandardMaterial3D.new()
	c_mat.albedo_color = Color(0.82, 0.14, 0.20)
	c_mat.roughness = 0.78
	cape.material_override = c_mat
	visual.add_child(cape)

	var blade := MeshInstance3D.new()
	blade.name = "Blade"
	var b_box := BoxMesh.new()
	b_box.size = Vector3(0.12, 0.18, 1.65)
	blade.mesh = b_box
	blade.position = Vector3(0.62, 0.95, -0.65)
	var b_mat := StandardMaterial3D.new()
	b_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	b_mat.albedo_color = Color(0.28, 0.92, 1.0)
	b_mat.emission_enabled = true
	b_mat.emission = Color(0.28, 0.92, 1.0)
	b_mat.emission_energy_multiplier = 2.6
	blade.material_override = b_mat
	visual.add_child(blade)


func _spawn_boss() -> void:
	_boss = TitanBoss.new()
	_boss.name = "Boss"
	_boss.position = Vector3(0.0, 0.5, -7.0)
	_boss.player = player
	_boss.cam = cam
	add_child(_boss)

	if cam != null and "boss" in cam:
		cam.boss = _boss

	_boss.hp_changed.connect(_on_boss_hp_changed)
	_boss.phase_changed.connect(_on_boss_phase_changed)
	_boss.boss_died.connect(_on_boss_died)

	if player != null:
		player.player_hp_changed.connect(_on_player_hp_changed)
		player.player_died.connect(_on_player_died)
		if player.has_signal("combat_state_changed"):
			player.combat_state_changed.connect(_on_combat_state_changed)


func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	_player_hp_label = Label.new()
	_player_hp_label.position = Vector2(28, 18)
	_player_hp_label.add_theme_font_size_override("font_size", 28)
	_player_hp_label.add_theme_color_override("font_color", Color(0.35, 0.95, 1.0))
	layer.add_child(_player_hp_label)

	# Barra de Estamina (verde)
	_stamina_bar = ProgressBar.new()
	_stamina_bar.position = Vector2(28, 56)
	_stamina_bar.size = Vector2(210, 10)
	_stamina_bar.max_value = 100.0
	_stamina_bar.value = 100.0
	_stamina_bar.show_percentage = false
	var s_bg := StyleBoxFlat.new()
	s_bg.bg_color = Color(0.08, 0.08, 0.12, 0.85)
	var s_fg := StyleBoxFlat.new()
	s_fg.bg_color = Color(0.22, 0.86, 0.48)
	_stamina_bar.add_theme_stylebox_override("background", s_bg)
	_stamina_bar.add_theme_stylebox_override("fill", s_fg)
	layer.add_child(_stamina_bar)

	# Barra de Risco / Overdrive (dourada)
	_risk_bar = ProgressBar.new()
	_risk_bar.position = Vector2(28, 72)
	_risk_bar.size = Vector2(210, 10)
	_risk_bar.max_value = 100.0
	_risk_bar.show_percentage = false
	var r_bg := StyleBoxFlat.new()
	r_bg.bg_color = Color(0.08, 0.08, 0.12, 0.85)
	var r_fg := StyleBoxFlat.new()
	r_fg.bg_color = Color(1.0, 0.72, 0.18)
	_risk_bar.add_theme_stylebox_override("background", r_bg)
	_risk_bar.add_theme_stylebox_override("fill", r_fg)
	layer.add_child(_risk_bar)

	_risk_label = Label.new()
	_risk_label.position = Vector2(246, 66)
	_risk_label.add_theme_font_size_override("font_size", 14)
	_risk_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
	layer.add_child(_risk_label)

	_status_label = Label.new()
	_status_label.position = Vector2(28, 90)
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color(0.88, 0.90, 0.95, 0.85))
	layer.add_child(_status_label)

	var hint := Label.new()
	hint.text = "WASD Mover | Mouse Mirar | LMB Atacar | RMB Parry | Espaco Dash | 1/2 Arma | E Fusao | M Maldicao | R"
	hint.position = Vector2(28, 112)
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.80, 0.82, 0.88, 0.60))
	layer.add_child(hint)

	if player != null:
		_on_player_hp_changed(player.hp, player.max_hp)
		_on_combat_state_changed({
			"weapon": player.weapon_index,
			"risk": player.risk,
			"mult": player.get_risk_multiplier(),
			"curse": player.curse_active,
			"fusion_cd": 0.0,
			"fusion_max": player.fusion_cooldown,
			"stamina": player.stamina,
			"max_stamina": player.max_stamina,
		})

	var container := VBoxContainer.new()
	container.anchor_left = 0.2
	container.anchor_right = 0.8
	container.anchor_top = 0.87
	container.anchor_bottom = 0.96
	layer.add_child(container)

	_boss_phase_label = Label.new()
	_boss_phase_label.text = "COLOSSO DA RUINA"
	_boss_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_phase_label.add_theme_font_size_override("font_size", 20)
	_boss_phase_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.55))
	container.add_child(_boss_phase_label)

	_boss_hp_bar = ProgressBar.new()
	_boss_hp_bar.custom_minimum_size = Vector2(0, 22)
	_boss_hp_bar.show_percentage = false
	_boss_hp_bar.max_value = _boss.max_hp
	_boss_hp_bar.value = _boss.hp
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.08, 0.12, 0.88)
	bg.border_color = Color(0.85, 0.65, 0.25)
	bg.set_border_width_all(2)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Color(0.88, 0.22, 0.26)
	_boss_hp_bar.add_theme_stylebox_override("background", bg)
	_boss_hp_bar.add_theme_stylebox_override("fill", fg)
	container.add_child(_boss_hp_bar)

	_banner_label = Label.new()
	_banner_label.anchor_left = 0.0
	_banner_label.anchor_right = 1.0
	_banner_label.anchor_top = 0.36
	_banner_label.anchor_bottom = 0.56
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 48)
	_banner_label.visible = false
	layer.add_child(_banner_label)


func _on_combat_state_changed(s: Dictionary) -> void:
	if _stamina_bar != null and s.has("stamina"):
		_stamina_bar.max_value = s["max_stamina"]
		_stamina_bar.value = s["stamina"]
	if _risk_bar != null:
		_risk_bar.value = s["risk"]
	if _risk_label != null:
		var mult: float = s["mult"]
		_risk_label.text = ("OVERDRIVE 2.50x!" if mult >= 2.5 else "RISCO %.2fx" % mult)
		_risk_label.add_theme_color_override("font_color", Color(1.0, 0.28, 0.30) if mult >= 2.0 else Color(1.0, 0.82, 0.35))
	if _status_label != null:
		var w_txt: String = "ESPADAO (2)" if s["weapon"] == 1 else "ADAGA (1)"
		var f_txt: String = "FUSAO PRONTA (E)" if s["fusion_cd"] <= 0.05 else "FUSAO %.1fs" % s["fusion_cd"]
		var c_txt: String = "  |  MALDICAO ATIVA (M)" if s["curse"] else ""
		_status_label.text = "%s  |  %s%s" % [w_txt, f_txt, c_txt]


func _on_boss_hp_changed(cur: float, mx: float) -> void:
	if _boss_hp_bar != null:
		_boss_hp_bar.max_value = mx
		_boss_hp_bar.value = cur


func _on_boss_phase_changed(phase: int) -> void:
	if _boss_phase_label != null and phase >= 2:
		_boss_phase_label.text = "COLOSSO DA RUINA  —  DESPERTAR"
		_boss_phase_label.add_theme_color_override("font_color", Color(1.0, 0.28, 0.30))


func _on_boss_died() -> void:
	if _banner_label != null:
		_banner_label.text = "COLOSSO DERROTADO!\n(R para lutar novamente)"
		_banner_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
		_banner_label.visible = true


func _on_player_hp_changed(cur: float, mx: float) -> void:
	if _player_hp_label != null:
		var hearts: String = ""
		for i in range(int(mx)):
			hearts += "◆ " if i < int(ceil(cur)) else "◇ "
		_player_hp_label.text = hearts.strip_edges()


func _on_player_died() -> void:
	if _banner_label != null:
		_banner_label.text = "DERROTADO\n(Aperte R)"
		_banner_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.28))
		_banner_label.visible = true


class TitanBoss extends Node3D:
	signal hp_changed(current: float, max_hp: float)
	signal phase_changed(phase: int)
	signal boss_died

	var player: CharacterBody3D = null
	var cam: Camera3D = null
	var max_hp: float = 460.0
	var hp: float = 460.0
	var hit_radius: float = 1.8
	var is_dead: bool = false
	var phase: int = 1

	var _is_stunned: bool = false
	var _stun_timer: float = 0.0
	var _attack_index: int = 0
	var _body_root: Node3D = null
	var _core_mat: StandardMaterial3D = null
	var _armor_mat: StandardMaterial3D = null
	var _arena_radius: float = 13.5
	var _sfx_hit: AudioStream = null

	func _ready() -> void:
		add_to_group("titan_boss")
		_sfx_hit = load("res://assets/audio/HeavyHit.mp3") as AudioStream if ResourceLoader.exists("res://assets/audio/HeavyHit.mp3") else null
		_build_visual()
		emit_signal("hp_changed", hp, max_hp)
		_ai_loop()

	func _build_visual() -> void:
		_body_root = Node3D.new()
		add_child(_body_root)

		_armor_mat = StandardMaterial3D.new()
		_armor_mat.albedo_color = Color(0.20, 0.22, 0.28)
		_armor_mat.roughness = 0.5
		_armor_mat.metallic = 0.45

		_core_mat = StandardMaterial3D.new()
		_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_core_mat.albedo_color = Color(1.0, 0.72, 0.20)
		_core_mat.emission_enabled = true
		_core_mat.emission = Color(1.0, 0.58, 0.10)
		_core_mat.emission_energy_multiplier = 3.5

		var torso := MeshInstance3D.new()
		var t_box := BoxMesh.new()
		t_box.size = Vector3(2.4, 3.0, 1.6)
		torso.mesh = t_box
		torso.position = Vector3(0.0, 2.2, 0.0)
		torso.material_override = _armor_mat
		_body_root.add_child(torso)

		var head := MeshInstance3D.new()
		var h_box := BoxMesh.new()
		h_box.size = Vector3(1.1, 1.0, 1.1)
		head.mesh = h_box
		head.position = Vector3(0.0, 4.15, 0.0)
		head.material_override = _armor_mat
		_body_root.add_child(head)

		for side in [-1.0, 1.0]:
			var sh := MeshInstance3D.new()
			var s_box := BoxMesh.new()
			s_box.size = Vector3(1.2, 1.2, 1.2)
			sh.mesh = s_box
			sh.position = Vector3(side * 2.1, 3.25, 0.0)
			sh.rotation_degrees = Vector3(0.0, 0.0, side * 18.0)
			sh.material_override = _armor_mat
			_body_root.add_child(sh)

		var core := MeshInstance3D.new()
		var oct := SphereMesh.new()
		oct.radius = 0.58
		oct.height = 1.16
		core.mesh = oct
		core.position = Vector3(0.0, 2.45, -0.80)
		core.material_override = _core_mat
		_body_root.add_child(core)

	func _process(delta: float) -> void:
		if is_dead:
			return
		var t: float = Time.get_ticks_msec() * 0.0025
		_body_root.position.y = sin(t) * 0.22
		if _is_stunned:
			_stun_timer -= delta
			_body_root.rotation_degrees.x = lerpf(_body_root.rotation_degrees.x, 18.0, 8.0 * delta)
			if _stun_timer <= 0.0:
				_is_stunned = false
				_refresh_core_color()
		else:
			_body_root.rotation_degrees.x = lerpf(_body_root.rotation_degrees.x, 0.0, 6.0 * delta)
			if player != null and not player.is_dead:
				var d := player.global_position - global_position
				d.y = 0.0
				if d.length_squared() > 0.1:
					rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 4.0 * delta)

	func take_hit(damage: float, is_crit: bool = false) -> void:
		if is_dead:
			return
		var mult: float = 2.0 if _is_stunned else 1.0
		var final_dmg: float = damage * mult
		hp = max(0.0, hp - final_dmg)
		emit_signal("hp_changed", hp, max_hp)
		_spawn_damage_popup(final_dmg, is_crit or _is_stunned)

		_armor_mat.emission_enabled = true
		_armor_mat.emission = Color(1.0, 1.0, 1.0)
		_armor_mat.emission_energy_multiplier = 1.6
		get_tree().create_timer(0.08).timeout.connect(func():
			if is_instance_valid(self) and _armor_mat != null:
				_armor_mat.emission_enabled = false
		)

		if phase == 1 and hp <= max_hp * 0.5 and hp > 0.0:
			phase = 2
			emit_signal("phase_changed", 2)
			_refresh_core_color()
			_shake(0.55)

		if hp <= 0.0:
			is_dead = true
			emit_signal("boss_died")
			var tw := get_tree().create_tween()
			tw.tween_property(_body_root, "scale", Vector3(0.01, 0.01, 0.01), 0.75)

	func _spawn_damage_popup(amount: float, crit: bool) -> void:
		var lbl := Label3D.new()
		lbl.text = ("%d!" % int(round(amount))) if crit else ("%d" % int(round(amount)))
		lbl.font_size = 72 if crit else 54
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.outline_size = 10
		lbl.outline_modulate = Color(0.0, 0.0, 0.0, 0.9)
		lbl.modulate = Color(1.0, 0.28, 0.24) if crit else Color(1.0, 0.88, 0.35)
		get_parent().add_child(lbl)
		lbl.global_position = global_position + Vector3(randf_range(-1.1, 1.1), 4.6, randf_range(-0.6, 0.6))
		var tw := get_tree().create_tween()
		tw.set_parallel(true)
		tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 1.8, 0.55)
		tw.tween_property(lbl, "modulate:a", 0.0, 0.55)
		tw.chain().tween_callback(lbl.queue_free)

	func on_parried() -> void:
		_is_stunned = true
		_stun_timer = 2.8
		_core_mat.albedo_color = Color(0.3, 0.95, 1.0)
		_core_mat.emission = Color(0.2, 0.9, 1.0)
		_core_mat.emission_energy_multiplier = 5.0

	func _refresh_core_color() -> void:
		if phase >= 2:
			_core_mat.albedo_color = Color(1.0, 0.18, 0.22)
			_core_mat.emission = Color(1.0, 0.10, 0.15)
		else:
			_core_mat.albedo_color = Color(1.0, 0.72, 0.20)
			_core_mat.emission = Color(1.0, 0.58, 0.10)
		_core_mat.emission_energy_multiplier = 3.5

	func _ai_loop() -> void:
		await get_tree().create_timer(2.0).timeout
		while is_inside_tree() and not is_dead:
			if _is_stunned or player == null or player.is_dead:
				await get_tree().create_timer(0.25).timeout
				continue

			var speed_mult: float = 0.78 if phase >= 2 else 1.0
			match _attack_index % 3:
				0: await _attack_slam(speed_mult)
				1: await _attack_beam(speed_mult)
				2: await _attack_charge(speed_mult)
			_attack_index += 1
			await get_tree().create_timer(0.95 * speed_mult).timeout

	func _attack_slam(spd: float) -> void:
		var radius: float = 6.2
		var telegraph := _spawn_circle_telegraph(global_position, radius, 1.0 * spd)
		await get_tree().create_timer(1.0 * spd).timeout
		if is_instance_valid(telegraph):
			telegraph.queue_free()
		if is_dead or _is_stunned:
			return
		_shake(0.45)
		_play(_sfx_hit, 2.0)
		_spawn_shockwave_ring(global_position, radius)
		if player != null and not player.is_dead:
			var flat_d: float = Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
			if flat_d <= radius:
				player.receive_boss_attack(1.0, self)

	func _attack_beam(spd: float) -> void:
		if player == null:
			return
		var dir := player.global_position - global_position
		dir.y = 0.0
		dir = dir.normalized() if dir.length_squared() > 0.01 else Vector3.BACK
		var length: float = 20.0
		var width: float = 2.4
		var bar := _spawn_line_telegraph(global_position + dir * (length * 0.5), dir, width, length, 0.9 * spd)
		await get_tree().create_timer(0.9 * spd).timeout
		if is_instance_valid(bar):
			bar.queue_free()
		if is_dead or _is_stunned:
			return
		_shake(0.38)
		_play(_sfx_hit, 1.5)
		_spawn_beam_blast(global_position + dir * (length * 0.5), dir, width, length)
		if player != null and not player.is_dead:
			var rel := player.global_position - global_position
			rel.y = 0.0
			var along: float = rel.dot(dir)
			var perp: float = abs(rel.cross(dir).y)
			if along >= 0.0 and along <= length and perp <= width * 0.55:
				player.receive_boss_attack(1.0, self)

	func _attack_charge(spd: float) -> void:
		if player == null:
			return
		var dir := player.global_position - global_position
		dir.y = 0.0
		dir = dir.normalized() if dir.length_squared() > 0.01 else Vector3.BACK
		var dist: float = 12.0
		var target := global_position + dir * dist
		var flat_t := Vector2(target.x, target.z)
		if flat_t.length() > _arena_radius:
			flat_t = flat_t.normalized() * _arena_radius
			target = Vector3(flat_t.x, global_position.y, flat_t.y)

		var line := _spawn_line_telegraph((global_position + target) * 0.5, dir, 3.0, global_position.distance_to(target), 0.78 * spd)
		await get_tree().create_timer(0.78 * spd).timeout
		if is_instance_valid(line):
			line.queue_free()
		if is_dead or _is_stunned:
			return

		var start := global_position
		var elapsed: float = 0.0
		var dur: float = 0.34
		var hit_done: bool = false
		while elapsed < dur and not is_dead and not _is_stunned:
			elapsed += get_process_delta_time()
			global_position = start.lerp(target, clamp(elapsed / dur, 0.0, 1.0))
			if not hit_done and player != null and not player.is_dead:
				var d: float = Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
				if d <= 2.3:
					hit_done = true
					player.receive_boss_attack(1.0, self)
			await get_tree().process_frame
		_shake(0.32)

	func _spawn_circle_telegraph(pos: Vector3, radius: float, dur: float) -> MeshInstance3D:
		var m := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius
		cyl.height = 0.06
		m.mesh = cyl
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.18, 0.22, 0.18)
		m.material_override = mat
		get_parent().add_child(m)
		m.global_position = Vector3(pos.x, 0.56, pos.z)
		var tw := get_tree().create_tween()
		tw.tween_property(mat, "albedo_color:a", 0.62, dur)
		return m

	func _spawn_shockwave_ring(pos: Vector3, radius: float) -> void:
		var m := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = radius * 0.72
		torus.outer_radius = radius
		m.mesh = torus
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.42, 0.18, 0.95)
		m.material_override = mat
		get_parent().add_child(m)
		m.global_position = Vector3(pos.x, 0.7, pos.z)
		m.scale = Vector3(0.25, 0.3, 0.25)
		var tw := get_tree().create_tween()
		tw.set_parallel(true)
		tw.tween_property(m, "scale", Vector3(1.15, 0.15, 1.15), 0.24)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.26)
		tw.chain().tween_callback(m.queue_free)

	func _spawn_line_telegraph(center: Vector3, dir: Vector3, width: float, length: float, dur: float) -> MeshInstance3D:
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(width, 0.06, length)
		m.mesh = box
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.15, 0.20, 0.18)
		m.material_override = mat
		get_parent().add_child(m)
		m.global_position = Vector3(center.x, 0.56, center.z)
		m.rotation.y = atan2(-dir.x, -dir.z)
		var tw := get_tree().create_tween()
		tw.tween_property(mat, "albedo_color:a", 0.65, dur)
		return m

	func _spawn_beam_blast(center: Vector3, dir: Vector3, width: float, length: float) -> void:
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(width * 0.9, 1.6, length)
		m.mesh = box
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.35, 0.25, 0.92)
		m.material_override = mat
		get_parent().add_child(m)
		m.global_position = Vector3(center.x, 1.35, center.z)
		m.rotation.y = atan2(-dir.x, -dir.z)
		var tw := get_tree().create_tween()
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.22)
		tw.tween_callback(m.queue_free)

	func _shake(amount: float) -> void:
		if cam != null and cam.has_method("add_shake"):
			cam.add_shake(amount)

	func _play(stream: AudioStream, vol_offset_db: float) -> void:
		if stream == null:
			return
		var base_db: float = player.master_volume_db if (player != null and "master_volume_db" in player) else -15.0
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.volume_db = base_db + vol_offset_db
		add_child(p)
		p.play()
		p.finished.connect(p.queue_free)
