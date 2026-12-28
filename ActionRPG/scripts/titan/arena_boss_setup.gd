extends Node3D

const HollowHUDScript = preload("res://scripts/titan/hollow_hud.gd")

@onready var player: CharacterBody3D = get_node_or_null("Player")
@onready var cam: Camera3D = get_node_or_null("Camera3D")
@onready var ground: StaticBody3D = get_node_or_null("Ground")
@onready var env_node: WorldEnvironment = get_node_or_null("WorldEnvironment")
@onready var sun: DirectionalLight3D = get_node_or_null("DirectionalLight3D")

var _boss: Node3D = null
var _hud: Control = null


func _ready() -> void:
	Engine.time_scale = 1.0
	if cam != null and "offset" in cam:
		cam.offset = Vector3(0.0, 12.2, 11.8)
	_setup_atmosphere()
	_setup_arena_visuals()
	_setup_embers()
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
		sky_mat.sky_top_color = Color(0.05, 0.07, 0.16)
		sky_mat.sky_horizon_color = Color(0.46, 0.24, 0.22)
		sky_mat.ground_bottom_color = Color(0.02, 0.03, 0.06)
		sky_mat.ground_horizon_color = Color(0.18, 0.10, 0.14)
		sky.sky_material = sky_mat
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.78
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.glow_enabled = true
		env.glow_intensity = 0.62
		env.glow_bloom = 0.18
		env_node.environment = env

	if sun != null:
		sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
		sun.light_color = Color(1.0, 0.88, 0.72)
		sun.light_energy = 1.50
		sun.shadow_enabled = true


func _setup_arena_visuals() -> void:
	if ground != null:
		var g_mesh := ground.get_node_or_null("MeshInstance3D") as MeshInstance3D
		if g_mesh != null:
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.12, 0.14, 0.19)
			mat.roughness = 0.88
			g_mesh.material_override = mat

	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 15.65
	torus.outer_radius = 16.2
	torus.rings = 64
	torus.ring_segments = 12
	rim.mesh = torus
	rim.position = Vector3(0.0, 0.55, 0.0)
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.95, 0.72, 0.28)
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(1.0, 0.62, 0.18)
	gold_mat.emission_energy_multiplier = 1.35
	rim.material_override = gold_mat
	add_child(rim)

	var inner_ring := MeshInstance3D.new()
	var it := TorusMesh.new()
	it.inner_radius = 8.4
	it.outer_radius = 8.58
	it.rings = 48
	inner_ring.mesh = it
	inner_ring.position = Vector3(0.0, 0.51, 0.0)
	var rune_mat := StandardMaterial3D.new()
	rune_mat.albedo_color = Color(0.35, 0.30, 0.22)
	rune_mat.emission_enabled = true
	rune_mat.emission = Color(0.85, 0.58, 0.20)
	rune_mat.emission_energy_multiplier = 0.55
	inner_ring.material_override = rune_mat
	add_child(inner_ring)

	for rot_y in [0.0, 90.0]:
		var line := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(0.22, 0.02, 30.8)
		line.mesh = lb
		line.position = Vector3(0.0, 0.51, 0.0)
		line.rotation_degrees.y = rot_y
		line.material_override = rune_mat
		add_child(line)

	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.albedo_color = Color(0.22, 0.24, 0.30)
	pillar_mat.roughness = 0.92
	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.albedo_color = Color(1.0, 0.72, 0.25)
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(1.0, 0.55, 0.15)
	flame_mat.emission_energy_multiplier = 3.2

	for i in range(8):
		var ang: float = (TAU / 8.0) * i + PI / 8.0
		var h: float = 6.2 if i % 2 == 0 else 4.2
		var p := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.4, h, 1.4)
		p.mesh = box
		p.material_override = pillar_mat
		p.position = Vector3(cos(ang) * 16.4, h * 0.5, sin(ang) * 16.4)
		p.rotation.y = ang
		add_child(p)

		var flame := MeshInstance3D.new()
		var fs := SphereMesh.new()
		fs.radius = 0.38
		fs.height = 0.76
		flame.mesh = fs
		flame.material_override = flame_mat
		flame.position = Vector3(cos(ang) * 16.4, h + 0.55, sin(ang) * 16.4)
		add_child(flame)


func _setup_embers() -> void:
	var particles := CPUParticles3D.new()
	particles.amount = 36
	particles.lifetime = 5.5
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = Vector3(16.0, 1.0, 16.0)
	particles.position = Vector3(0.0, 0.8, 0.0)
	particles.direction = Vector3(0.15, 1.0, 0.08)
	particles.spread = 28.0
	particles.initial_velocity_min = 0.8
	particles.initial_velocity_max = 1.9
	particles.gravity = Vector3(0.0, 0.15, 0.0)
	var m := SphereMesh.new()
	m.radius = 0.09
	m.height = 0.18
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.72, 0.28, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.58, 0.18)
	mat.emission_energy_multiplier = 2.8
	m.material = mat
	particles.mesh = m
	add_child(particles)


func _setup_player_visual() -> void:
	if player == null or player.find_child("HeroVisual", true, false) != null:
		return

	var visual := Node3D.new()
	visual.name = "HeroVisual"
	player.add_child(visual)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.11, 0.13, 0.19)
	body_mat.roughness = 0.45

	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.42
	cap.height = 1.5
	body.mesh = cap
	body.position = Vector3(0.0, 0.88, 0.0)
	body.material_override = body_mat
	visual.add_child(body)

	for side in [-1.0, 1.0]:
		var sh := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.32, 0.24, 0.42)
		sh.mesh = sb
		sh.position = Vector3(side * 0.46, 1.15, 0.0)
		sh.material_override = body_mat
		visual.add_child(sh)

	var visor := MeshInstance3D.new()
	visor.name = "Visor"
	var v_box := BoxMesh.new()
	v_box.size = Vector3(0.56, 0.14, 0.24)
	visor.mesh = v_box
	visor.position = Vector3(0.0, 1.32, -0.34)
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
	c_box.size = Vector3(0.76, 1.18, 0.08)
	cape.mesh = c_box
	cape.position = Vector3(0.0, 0.84, 0.42)
	cape.rotation_degrees = Vector3(18.0, 0.0, 0.0)
	var c_mat := StandardMaterial3D.new()
	c_mat.albedo_color = Color(0.84, 0.14, 0.20)
	c_mat.roughness = 0.78
	cape.material_override = c_mat
	visual.add_child(cape)

	var blade := MeshInstance3D.new()
	blade.name = "Blade"
	var b_box := BoxMesh.new()
	b_box.size = Vector3(0.11, 0.16, 1.65)
	blade.mesh = b_box
	blade.position = Vector3(0.62, 0.95, -0.68)
	var b_mat := StandardMaterial3D.new()
	b_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	b_mat.albedo_color = Color(0.28, 0.92, 1.0)
	b_mat.emission_enabled = true
	b_mat.emission = Color(0.28, 0.92, 1.0)
	b_mat.emission_energy_multiplier = 2.6
	blade.material_override = b_mat
	visual.add_child(blade)

	# Luz sutil ciano no herói
	var hero_light := OmniLight3D.new()
	hero_light.position = Vector3(0.0, 1.8, 0.0)
	hero_light.light_color = Color(0.35, 0.85, 1.0)
	hero_light.light_energy = 1.2
	hero_light.omni_range = 5.5
	visual.add_child(hero_light)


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
	_boss.posture_changed.connect(_on_boss_posture_changed)
	_boss.phase_changed.connect(_on_boss_phase_changed)
	_boss.boss_died.connect(_on_boss_died)

	if player != null:
		player.player_hp_changed.connect(_on_player_hp_changed)
		player.player_died.connect(_on_player_died)
		if player.has_signal("combat_state_changed"):
			player.combat_state_changed.connect(_on_combat_state_changed)


func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_hud = HollowHUDScript.new()
	layer.add_child(_hud)

	if _boss != null:
		_hud.boss_hp = _boss.hp
		_hud.boss_max_hp = _boss.max_hp
		_hud._display_boss_hp = _boss.hp
		_hud.boss_max_posture = _boss.max_posture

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


func _on_combat_state_changed(s: Dictionary) -> void:
	if _hud == null:
		return
	_hud.weapon_idx = s["weapon"]
	_hud.risk = s["risk"]
	_hud.risk_mult = s["mult"]
	_hud.curse_active = s["curse"]
	_hud.fusion_cd = s["fusion_cd"]
	_hud.fusion_max = s["fusion_max"]
	if s.has("stamina"):
		_hud.stamina = s["stamina"]
		_hud.max_stamina = s["max_stamina"]


func _on_boss_hp_changed(cur: float, mx: float) -> void:
	if _hud != null:
		_hud.boss_hp = cur
		_hud.boss_max_hp = mx


func _on_boss_posture_changed(cur: float, mx: float) -> void:
	if _hud != null:
		_hud.boss_posture = cur
		_hud.boss_max_posture = mx


func _on_boss_phase_changed(phase: int) -> void:
	if _hud != null:
		_hud.boss_phase = phase
		if phase >= 2:
			_hud.boss_name = "COLOSSO DA RUINA — DESPERTAR"


func _on_boss_died() -> void:
	if player != null and player.has_method("lock_for_victory"):
		player.lock_for_victory()
	if _hud != null:
		_hud.banner_title = "VITORIA"
		_hud.banner_sub = "R para lutar novamente"
		_hud.banner_color = Color(1.0, 0.88, 0.45)


func _on_player_hp_changed(cur: float, mx: float) -> void:
	if _hud != null:
		_hud.player_hp = cur
		_hud.player_max_hp = mx


func _on_player_died() -> void:
	if _hud != null:
		_hud.banner_title = "DERROTADO"
		_hud.banner_sub = "R para tentar novamente"
		_hud.banner_color = Color(1.0, 0.28, 0.30)


class TitanBoss extends Node3D:
	signal hp_changed(current: float, max_hp: float)
	signal posture_changed(current: float, max_posture: float)
	signal phase_changed(phase: int)
	signal boss_died

	var player: CharacterBody3D = null
	var cam: Camera3D = null
	var max_hp: float = 620.0
	var hp: float = 620.0
	var max_posture: float = 160.0
	var posture: float = 0.0
	var hit_radius: float = 1.85
	var is_dead: bool = false
	var phase: int = 1

	var _is_stunned: bool = false
	var _stun_timer: float = 0.0
	var _attack_index: int = 0
	var _body_root: Node3D = null
	var _halo: MeshInstance3D = null
	var _core_light: OmniLight3D = null
	var _dizzy_pivot: Node3D = null
	var _core_mat: StandardMaterial3D = null
	var _armor_mat: StandardMaterial3D = null
	var _arena_radius: float = 13.5
	var _sfx_hit: AudioStream = null

	func _ready() -> void:
		add_to_group("titan_boss")
		_sfx_hit = load("res://assets/audio/HeavyHit.mp3") as AudioStream if ResourceLoader.exists("res://assets/audio/HeavyHit.mp3") else null
		_build_visual()
		emit_signal("hp_changed", hp, max_hp)
		emit_signal("posture_changed", posture, max_posture)
		_ai_loop()

	func _build_visual() -> void:
		_body_root = Node3D.new()
		add_child(_body_root)

		_armor_mat = StandardMaterial3D.new()
		_armor_mat.albedo_color = Color(0.18, 0.20, 0.26)
		_armor_mat.roughness = 0.48
		_armor_mat.metallic = 0.55

		_core_mat = StandardMaterial3D.new()
		_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_core_mat.albedo_color = Color(1.0, 0.72, 0.20)
		_core_mat.emission_enabled = true
		_core_mat.emission = Color(1.0, 0.58, 0.10)
		_core_mat.emission_energy_multiplier = 3.6

		var torso := MeshInstance3D.new()
		var t_box := BoxMesh.new()
		t_box.size = Vector3(2.4, 3.1, 1.6)
		torso.mesh = t_box
		torso.position = Vector3(0.0, 2.25, 0.0)
		torso.material_override = _armor_mat
		_body_root.add_child(torso)

		var head := MeshInstance3D.new()
		var h_box := BoxMesh.new()
		h_box.size = Vector3(1.1, 1.05, 1.1)
		head.mesh = h_box
		head.position = Vector3(0.0, 4.25, 0.0)
		head.material_override = _armor_mat
		_body_root.add_child(head)

		for sx in [-0.24, 0.24]:
			var eye := MeshInstance3D.new()
			var eb := BoxMesh.new()
			eb.size = Vector3(0.22, 0.10, 0.12)
			eye.mesh = eb
			eye.position = Vector3(sx, 4.28, -0.56)
			eye.material_override = _core_mat
			_body_root.add_child(eye)

		var crown := MeshInstance3D.new()
		var ct := TorusMesh.new()
		ct.inner_radius = 0.65
		ct.outer_radius = 0.80
		crown.mesh = ct
		crown.position = Vector3(0.0, 5.2, 0.0)
		crown.material_override = _core_mat
		_body_root.add_child(crown)

		for side in [-1.0, 1.0]:
			var sh := MeshInstance3D.new()
			var s_box := BoxMesh.new()
			s_box.size = Vector3(1.25, 1.2, 1.25)
			sh.mesh = s_box
			sh.position = Vector3(side * 2.15, 3.3, 0.0)
			sh.rotation_degrees = Vector3(0.0, 0.0, side * 18.0)
			sh.material_override = _armor_mat
			_body_root.add_child(sh)

			var fist := MeshInstance3D.new()
			var fb := BoxMesh.new()
			fb.size = Vector3(0.95, 1.45, 0.95)
			fist.mesh = fb
			fist.position = Vector3(side * 2.55, 1.65, -0.4)
			fist.material_override = _armor_mat
			_body_root.add_child(fist)

		var core := MeshInstance3D.new()
		var oct := SphereMesh.new()
		oct.radius = 0.60
		oct.height = 1.20
		core.mesh = oct
		core.position = Vector3(0.0, 2.45, -0.82)
		core.material_override = _core_mat
		_body_root.add_child(core)

		_core_light = OmniLight3D.new()
		_core_light.position = Vector3(0.0, 2.6, -1.2)
		_core_light.light_color = Color(1.0, 0.68, 0.22)
		_core_light.light_energy = 2.6
		_core_light.omni_range = 10.5
		_body_root.add_child(_core_light)

		_halo = MeshInstance3D.new()
		var ht := TorusMesh.new()
		ht.inner_radius = 2.6
		ht.outer_radius = 2.85
		_halo.mesh = ht
		_halo.position = Vector3(0.0, 2.9, 1.1)
		_halo.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_halo.material_override = _core_mat
		_halo.visible = false
		_body_root.add_child(_halo)

		_dizzy_pivot = Node3D.new()
		_dizzy_pivot.position = Vector3(0.0, 5.75, 0.0)
		_dizzy_pivot.visible = false
		add_child(_dizzy_pivot)
		for i in range(3):
			var a: float = (TAU / 3.0) * i
			var star := Label3D.new()
			star.text = "✦"
			star.font_size = 58
			star.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			star.no_depth_test = true
			star.modulate = Color(0.35, 0.95, 1.0)
			star.outline_size = 8
			star.position = Vector3(cos(a) * 1.25, 0.0, sin(a) * 1.25)
			_dizzy_pivot.add_child(star)

	func _process(delta: float) -> void:
		if is_dead:
			return
		var t: float = Time.get_ticks_msec() * 0.0028
		_body_root.position.y = sin(t) * 0.24
		if _halo != null and _halo.visible:
			_halo.rotate_z(2.4 * delta)
		if _is_stunned:
			_stun_timer -= delta
			_dizzy_pivot.rotate_y(4.8 * delta)
			_body_root.rotation_degrees.x = lerpf(_body_root.rotation_degrees.x, 22.0, 8.0 * delta)
			if _stun_timer <= 0.0:
				_end_stagger()
		else:
			_body_root.rotation_degrees.x = lerpf(_body_root.rotation_degrees.x, 0.0, 6.0 * delta)
			if player != null and not player.is_dead:
				var d := player.global_position - global_position
				d.y = 0.0
				if d.length_squared() > 0.1:
					rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 4.5 * delta)

	func _add_posture(amount: float) -> void:
		if _is_stunned or is_dead:
			return
		posture = clamp(posture + amount, 0.0, max_posture)
		emit_signal("posture_changed", posture, max_posture)
		if posture >= max_posture:
			_trigger_stagger()

	func _trigger_stagger() -> void:
		_is_stunned = true
		_stun_timer = 2.8
		posture = 0.0
		emit_signal("posture_changed", posture, max_posture)
		_dizzy_pivot.visible = true
		_core_mat.albedo_color = Color(0.3, 0.95, 1.0)
		_core_mat.emission = Color(0.2, 0.9, 1.0)
		_core_mat.emission_energy_multiplier = 5.0
		if _core_light != null:
			_core_light.light_color = Color(0.25, 0.92, 1.0)
		_shake(0.55)
		_spawn_sparks(global_position + Vector3(0.0, 2.5, 0.0), Color(0.35, 0.95, 1.0), 10)

	func _end_stagger() -> void:
		_is_stunned = false
		_dizzy_pivot.visible = false
		_refresh_core_color()

	func take_hit(damage: float, is_crit: bool = false) -> void:
		if is_dead:
			return
		var mult: float = 2.0 if _is_stunned else 1.0
		var final_dmg: float = damage * mult
		hp = max(0.0, hp - final_dmg)
		emit_signal("hp_changed", hp, max_hp)
		_spawn_damage_popup(final_dmg, is_crit or _is_stunned)
		_add_posture(damage * 0.48)

		_armor_mat.emission_enabled = true
		_armor_mat.emission = Color(1.0, 1.0, 1.0)
		_armor_mat.emission_energy_multiplier = 1.6
		get_tree().create_timer(0.08).timeout.connect(func():
			if is_instance_valid(self) and _armor_mat != null:
				_armor_mat.emission_enabled = false
		)

		if phase == 1 and hp <= max_hp * 0.5 and hp > 0.0:
			phase = 2
			if _halo != null:
				_halo.visible = true
			emit_signal("phase_changed", 2)
			_refresh_core_color()
			_shake(0.65)
			_spawn_sparks(global_position + Vector3(0.0, 2.5, 0.0), Color(1.0, 0.25, 0.28), 16)

		if hp <= 0.0:
			is_dead = true
			_dizzy_pivot.visible = false
			emit_signal("boss_died")
			_shake(0.85)
			_spawn_shockwave_ring(global_position, 14.0, Color(1.0, 0.85, 0.30))
			_spawn_sparks(global_position + Vector3(0.0, 2.5, 0.0), Color(1.0, 0.82, 0.25), 26)
			Engine.time_scale = 0.28
			get_tree().create_timer(0.35, true, false, true).timeout.connect(func():
				Engine.time_scale = 1.0
			)
			var tw := get_tree().create_tween()
			tw.tween_property(_body_root, "scale", Vector3(0.01, 0.01, 0.01), 0.75)

	func on_parried() -> void:
		_spawn_sparks(global_position + Vector3(0.0, 2.2, 0.0), Color(1.0, 0.85, 0.25), 10)
		_add_posture(55.0)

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
		lbl.global_position = global_position + Vector3(randf_range(-1.1, 1.1), 5.0, randf_range(-0.6, 0.6))
		var tw := get_tree().create_tween()
		tw.set_parallel(true)
		tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 1.8, 0.55)
		tw.tween_property(lbl, "modulate:a", 0.0, 0.55)
		tw.chain().tween_callback(lbl.queue_free)

	func _refresh_core_color() -> void:
		if phase >= 2:
			_core_mat.albedo_color = Color(1.0, 0.18, 0.22)
			_core_mat.emission = Color(1.0, 0.10, 0.15)
			if _core_light != null:
				_core_light.light_color = Color(1.0, 0.22, 0.24)
		else:
			_core_mat.albedo_color = Color(1.0, 0.72, 0.20)
			_core_mat.emission = Color(1.0, 0.58, 0.10)
			if _core_light != null:
				_core_light.light_color = Color(1.0, 0.68, 0.22)
		_core_mat.emission_energy_multiplier = 3.6

	func _ai_loop() -> void:
		await get_tree().create_timer(1.4).timeout
		while is_inside_tree() and not is_dead:
			if _is_stunned or player == null or player.is_dead:
				await get_tree().create_timer(0.20).timeout
				continue

			var spd: float = 0.72 if phase >= 2 else 0.92
			match _attack_index % 4:
				0: await _attack_slam(spd)
				1:
					if phase >= 2:
						await _attack_cross_beams(spd)
					else:
						await _attack_beam(spd)
				2: await _attack_meteors(spd)
				3: await _attack_charge(spd)
			_attack_index += 1
			await get_tree().create_timer(0.45 if phase >= 2 else 0.62).timeout

	func _attack_cross_beams(spd: float) -> void:
		var base_ang: float = randf_range(0.0, PI * 0.5)
		var dirs: Array[Vector3] = [
			Vector3(cos(base_ang), 0.0, sin(base_ang)),
			Vector3(-sin(base_ang), 0.0, cos(base_ang)),
		]
		var length: float = 30.0
		var width: float = 2.4
		var bars: Array[MeshInstance3D] = []
		for d in dirs:
			bars.append(_spawn_line_telegraph(global_position, d, width, length, 0.92 * spd))
		await get_tree().create_timer(0.92 * spd).timeout
		for b in bars:
			if is_instance_valid(b):
				b.queue_free()
		if is_dead or _is_stunned:
			return
		_shake(0.48)
		_play(_sfx_hit, 2.0)
		for d in dirs:
			_spawn_beam_blast(global_position, d, width, length)
			if player != null and not player.is_dead:
				var rel := player.global_position - global_position
				rel.y = 0.0
				if abs(rel.dot(d)) <= length * 0.5 and abs(rel.cross(d).y) <= width * 0.55:
					player.receive_boss_attack(1.0, self)

	func _attack_slam(spd: float) -> void:
		var radius: float = 6.2
		var telegraph := _spawn_circle_telegraph(global_position, radius, 0.95 * spd)
		await get_tree().create_timer(0.95 * spd).timeout
		if is_instance_valid(telegraph):
			telegraph.queue_free()
		if is_dead or _is_stunned:
			return
		_shake(0.48)
		_play(_sfx_hit, 2.0)
		_spawn_shockwave_ring(global_position, radius, Color(1.0, 0.42, 0.18))
		_spawn_sparks(global_position + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.55, 0.18), 8)
		if player != null and not player.is_dead:
			var flat_d: float = Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
			if flat_d <= radius:
				player.receive_boss_attack(1.0, self)

		if phase >= 2 and not is_dead and not _is_stunned:
			await get_tree().create_timer(0.42).timeout
			if is_dead or _is_stunned:
				return
			_shake(0.38)
			_play(_sfx_hit, 1.0)
			_spawn_shockwave_ring(global_position, 10.8, Color(1.0, 0.18, 0.28))
			if player != null and not player.is_dead:
				var d2: float = Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
				if d2 >= 5.6 and d2 <= 10.8:
					player.receive_boss_attack(1.0, self)

	func _attack_meteors(spd: float) -> void:
		if player == null:
			return
		var count: int = 7 if phase >= 2 else 5
		var spots: Array[Vector3] = []
		var telegraphs: Array[MeshInstance3D] = []
		var dur: float = 0.98 * spd
		for i in range(count):
			var p: Vector3 = player.global_position
			if i > 0:
				var ang: float = randf() * TAU
				var dist: float = randf_range(2.8, 8.2)
				p = player.global_position + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
			var flat := Vector2(p.x, p.z)
			if flat.length() > _arena_radius:
				flat = flat.normalized() * _arena_radius
				p = Vector3(flat.x, 0.5, flat.y)
			spots.append(p)
			telegraphs.append(_spawn_circle_telegraph(p, 2.7, dur))
			_spawn_falling_meteor(p, dur)

		await get_tree().create_timer(dur).timeout
		for t in telegraphs:
			if is_instance_valid(t):
				t.queue_free()
		if is_dead or _is_stunned:
			return
		_shake(0.45)
		_play(_sfx_hit, 1.8)
		for p in spots:
			_spawn_shockwave_ring(p, 2.7, Color(1.0, 0.30, 0.20))
			_spawn_sparks(p + Vector3(0.0, 0.9, 0.0), Color(1.0, 0.55, 0.20), 5)
			if player != null and not player.is_dead:
				var d: float = Vector2(player.global_position.x - p.x, player.global_position.z - p.z).length()
				if d <= 2.6:
					player.receive_boss_attack(1.0, self)

	func _spawn_falling_meteor(target_pos: Vector3, dur: float) -> void:
		var rock := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.72
		sp.height = 1.44
		rock.mesh = sp
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.albedo_color = Color(1.0, 0.42, 0.14)
		rm.emission_enabled = true
		rm.emission = Color(1.0, 0.32, 0.08)
		rm.emission_energy_multiplier = 3.2
		rock.material_override = rm
		get_parent().add_child(rock)
		rock.global_position = Vector3(target_pos.x, 18.0, target_pos.z)
		var tw := get_tree().create_tween()
		tw.tween_property(rock, "global_position:y", 0.9, dur)
		tw.tween_callback(rock.queue_free)

	func _attack_beam(spd: float) -> void:
		if player == null:
			return
		var dir := player.global_position - global_position
		dir.y = 0.0
		dir = dir.normalized() if dir.length_squared() > 0.01 else Vector3.BACK
		var length: float = 20.0
		var width: float = 2.6
		var bar := _spawn_line_telegraph(global_position + dir * (length * 0.5), dir, width, length, 0.85 * spd)
		await get_tree().create_timer(0.85 * spd).timeout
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
		var dist: float = 12.5
		var target := global_position + dir * dist
		var flat_t := Vector2(target.x, target.z)
		if flat_t.length() > _arena_radius:
			flat_t = flat_t.normalized() * _arena_radius
			target = Vector3(flat_t.x, global_position.y, flat_t.y)

		var line := _spawn_line_telegraph((global_position + target) * 0.5, dir, 3.0, global_position.distance_to(target), 0.72 * spd)
		await get_tree().create_timer(0.72 * spd).timeout
		if is_instance_valid(line):
			line.queue_free()
		if is_dead or _is_stunned:
			return

		var start := global_position
		var elapsed: float = 0.0
		var dur: float = 0.30
		var hit_done: bool = false
		while elapsed < dur and not is_dead and not _is_stunned:
			elapsed += get_process_delta_time()
			global_position = start.lerp(target, clamp(elapsed / dur, 0.0, 1.0))
			if not hit_done and player != null and not player.is_dead:
				var d: float = Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
				if d <= 2.35:
					hit_done = true
					player.receive_boss_attack(1.0, self)
			await get_tree().process_frame
		_shake(0.32)

	func _spawn_circle_telegraph(pos: Vector3, radius: float, dur: float) -> MeshInstance3D:
		var outer := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius
		cyl.height = 0.05
		outer.mesh = cyl
		var o_mat := StandardMaterial3D.new()
		o_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		o_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		o_mat.albedo_color = Color(1.0, 0.16, 0.22, 0.16)
		outer.material_override = o_mat
		get_parent().add_child(outer)
		outer.global_position = Vector3(pos.x, 0.55, pos.z)

		var inner := MeshInstance3D.new()
		var icyl := CylinderMesh.new()
		icyl.top_radius = radius
		icyl.bottom_radius = radius
		icyl.height = 0.07
		inner.mesh = icyl
		var i_mat := StandardMaterial3D.new()
		i_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		i_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		i_mat.albedo_color = Color(1.0, 0.35, 0.20, 0.45)
		inner.material_override = i_mat
		inner.scale = Vector3(0.05, 1.0, 0.05)
		outer.add_child(inner)
		var tw := get_tree().create_tween()
		tw.tween_property(inner, "scale", Vector3(1.0, 1.0, 1.0), dur)
		return outer

	func _spawn_shockwave_ring(pos: Vector3, radius: float, color: Color) -> void:
		var m := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = radius * 0.72
		torus.outer_radius = radius
		m.mesh = torus
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(color.r, color.g, color.b, 0.95)
		m.material_override = mat
		get_parent().add_child(m)
		m.global_position = Vector3(pos.x, 0.7, pos.z)
		m.scale = Vector3(0.25, 0.3, 0.25)
		var tw := get_tree().create_tween()
		tw.set_parallel(true)
		tw.tween_property(m, "scale", Vector3(1.12, 0.15, 1.12), 0.24)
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

	func _spawn_sparks(origin: Vector3, color: Color, count: int) -> void:
		for i in range(count):
			var sp := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.22, 0.22, 0.22)
			sp.mesh = b
			var sm := StandardMaterial3D.new()
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.albedo_color = color
			sp.material_override = sm
			get_parent().add_child(sp)
			sp.global_position = origin
			var dest := origin + Vector3(randf_range(-3.2, 3.2), randf_range(0.5, 3.5), randf_range(-3.2, 3.2))
			var tw := get_tree().create_tween()
			tw.set_parallel(true)
			tw.tween_property(sp, "global_position", dest, 0.38)
			tw.tween_property(sm, "albedo_color:a", 0.0, 0.38)
			tw.chain().tween_callback(sp.queue_free)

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
