extends Node3D

const HollowHUDScript = preload("res://scripts/titan/hollow_hud.gd")

@export var boss_model_path: String = "res://assets/stone_sentinel/StoneSentinel.scn"
@export var dagger_model_path: String = "res://assets/dagger_light.glb"
@export var greatsword_model_path: String = "res://assets/greatsword_heavy.glb"

@export_group("Ajuste da Espada no Heroi")
@export var dagger_scale: float = 0.72
@export var greatsword_scale: float = 0.78
@export var weapon_pos: Vector3 = Vector3(0.56, 0.92, -0.22)
@export var weapon_rot_deg: Vector3 = Vector3(-28.0, 22.0, -34.0)

@onready var player: CharacterBody3D = get_node_or_null("Player")
@onready var cam: Camera3D = get_node_or_null("Camera3D")
@onready var ground: StaticBody3D = get_node_or_null("Ground")
@onready var env_node: WorldEnvironment = get_node_or_null("WorldEnvironment")
@onready var sun: DirectionalLight3D = get_node_or_null("DirectionalLight3D")

const RECORDS_PATH: String = "user://boss_records.json"

var _boss: Node3D = null
var _hud: Control = null
var _model_light: Node3D = null
var _model_heavy: Node3D = null
var _hero_visual: Node3D = null
var _hero_cape: MeshInstance3D = null
var _hero_aura: CPUParticles3D = null
var _fallback_blade: MeshInstance3D = null
var _floating_islands: Array[Node3D] = []
var _floating_crystals: Array[MeshInstance3D] = []
var _occluders: Array[MeshInstance3D] = []
var _fight_started: bool = false
var _fight_finished: bool = false
var _tester_mode: bool = false
var _fight_time: float = 0.0
var _took_damage: bool = false
var _best_time: float = -1.0
var _best_no_hit: bool = false
var _title_test_btn: Button = null
var _tester_panel: PanelContainer = null


func _ready() -> void:
	Engine.time_scale = 1.0
	if cam != null and "offset" in cam:
		cam.offset = Vector3(0.0, 16.5, 16.0)
	_load_records()
	_setup_atmosphere()
	_setup_arena_visuals()
	_setup_player_visual()
	_spawn_boss()
	_setup_hud()
	if player != null:
		if "arena_radius" in player:
			player.arena_radius = 26.8
		if "victory_locked" in player:
			player.victory_locked = true


func _process(delta: float) -> void:
	if _fight_started and not _fight_finished and not _tester_mode:
		_fight_time += delta
		if _hud != null:
			_hud.fight_time = _fight_time
	if _tester_mode and player != null:
		player.hp = player.max_hp
		player.is_dead = false
		if _hud != null:
			_hud.player_hp = player.max_hp
	_animate_hero_juice(delta)
	_animate_genshin_world(delta)
	_update_occluder_fade(delta)


func _is_blocking_line(occ_pos: Vector3, cam_pos: Vector3, target_pos: Vector3, pad: float) -> bool:
	var a := Vector2(cam_pos.x, cam_pos.z)
	var b := Vector2(target_pos.x, target_pos.z)
	var p := Vector2(occ_pos.x, occ_pos.z)
	var ab := b - a
	var ab_len_sq: float = ab.length_squared()
	if ab_len_sq < 0.01:
		return false
	var t: float = clamp((p - a).dot(ab) / ab_len_sq, 0.0, 1.0)
	if t <= 0.04 or t >= 0.98:
		return false
	var closest := a + ab * t
	return p.distance_to(closest) <= pad


func _update_occluder_fade(delta: float) -> void:
	if cam == null or player == null:
		return
	var cam_pos: Vector3 = cam.global_position
	var plr_pos: Vector3 = player.global_position
	var boss_pos: Vector3 = _boss.global_position if (_boss != null and is_instance_valid(_boss)) else plr_pos
	for occ in _occluders:
		if not is_instance_valid(occ):
			continue
		var mat := occ.material_override as StandardMaterial3D
		if mat == null:
			continue
		# Esmaece SÓ se estiver literalmente na linha de visão câmera → jogador (ou câmera → chefe)!
		var blocking: bool = _is_blocking_line(occ.global_position, cam_pos, plr_pos, 5.8) or _is_blocking_line(occ.global_position, cam_pos, boss_pos, 5.8)
		var target_a: float = 0.22 if blocking else 1.0
		var next_a: float = lerpf(mat.albedo_color.a, target_a, clamp(10.0 * delta, 0.0, 1.0))
		mat.albedo_color.a = next_a
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if next_a < 0.99 else BaseMaterial3D.TRANSPARENCY_DISABLED


func _animate_genshin_world(delta: float) -> void:
	var t: float = Time.get_ticks_msec() * 0.001
	for i in range(_floating_islands.size()):
		var isl := _floating_islands[i]
		if is_instance_valid(isl):
			isl.position.y += sin(t * 0.7 + i * 1.4) * 0.004
	for c in _floating_crystals:
		if is_instance_valid(c):
			c.rotate_y(1.2 * delta)
			c.position.y += sin(t * 1.8 + c.get_instance_id() * 0.01) * 0.003


func _animate_hero_juice(delta: float) -> void:
	if _hero_visual == null or player == null:
		return
	var speed_xz: float = Vector2(player.velocity.x, player.velocity.z).length()
	var t: float = Time.get_ticks_msec() * 0.008
	# Respiração sutil parado, passada leve correndo + inclinação dinâmica!
	var target_bob: float = (sin(t * 1.8) * 0.06) if speed_xz > 1.5 else (sin(t * 0.55) * 0.025)
	_hero_visual.position.y = lerpf(_hero_visual.position.y, target_bob, 10.0 * delta)
	var target_lean: float = -clamp(speed_xz * 0.85, 0.0, 10.0)
	_hero_visual.rotation_degrees.x = lerpf(_hero_visual.rotation_degrees.x, target_lean, 10.0 * delta)
	if _hero_cape != null:
		var cape_ang: float = 18.0 + clamp(speed_xz * 3.0, 0.0, 32.0) + sin(t * 1.4) * 3.0
		_hero_cape.rotation_degrees.x = lerpf(_hero_cape.rotation_degrees.x, cape_ang, 9.0 * delta)
	if _hero_aura != null:
		_hero_aura.emitting = (player.curse_active or player.get_risk_multiplier() >= 1.6)


func _unhandled_input(event: InputEvent) -> void:
	if not _fight_started:
		if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE):
			_start_fight()
		elif event is InputEventMouseButton and event.pressed:
			# Só inicia se não clicou no botão TESTAR no canto inferior direito
			if _title_test_btn == null or not _title_test_btn.get_global_rect().has_point(event.position):
				_start_fight()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		Engine.time_scale = 1.0
		get_tree().reload_current_scene()


func _start_fight() -> void:
	_fight_started = true
	_tester_mode = false
	_fight_time = 0.0
	_took_damage = false
	if _title_test_btn != null:
		_title_test_btn.visible = false
	if _hud != null:
		_hud.show_title = false
		_hud.fight_time = 0.0
	if player != null and "victory_locked" in player:
		player.victory_locked = false
	if _boss != null and _boss.has_method("start_ai"):
		_boss.start_ai()


func _start_tester_mode() -> void:
	_fight_started = true
	_tester_mode = true
	if _title_test_btn != null:
		_title_test_btn.visible = false
	if _hud != null:
		_hud.show_title = false
		_hud.boss_name = "COLOSSO  —  MODO TESTE"
	if player != null:
		player.victory_locked = false
		player.is_invulnerable = true
	if _boss != null:
		_boss.global_position = Vector3(0.0, 0.5, 0.0)
		_boss.tester_mode = true
	if _tester_panel != null:
		_tester_panel.visible = true


func _load_records() -> void:
	if not FileAccess.file_exists(RECORDS_PATH):
		return
	var f := FileAccess.open(RECORDS_PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if data is Dictionary:
		_best_time = float(data.get("best_time", -1.0))
		_best_no_hit = bool(data.get("best_no_hit", false))


func _save_records() -> void:
	var f := FileAccess.open(RECORDS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"best_time": _best_time,
		"best_no_hit": _best_no_hit,
	}))
	f.close()


func _setup_atmosphere() -> void:
	if env_node != null:
		var env := Environment.new()
		var sky := Sky.new()
		var sky_mat := ProceduralSkyMaterial.new()
		# Atmosfera Shadow of the Colossus (névoa esverdeada-cinza épica!)
		sky_mat.sky_top_color = Color(0.28, 0.34, 0.32)
		sky_mat.sky_horizon_color = Color(0.58, 0.60, 0.52)
		sky_mat.ground_bottom_color = Color(0.18, 0.20, 0.18)
		sky_mat.ground_horizon_color = Color(0.46, 0.48, 0.40)
		sky.sky_material = sky_mat
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.92
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.glow_enabled = true
		env.glow_intensity = 0.45
		env.glow_bloom = 0.12
		env.fog_enabled = true
		env.fog_light_color = Color(0.52, 0.55, 0.46)
		env.fog_density = 0.022
		env_node.environment = env

	if sun != null:
		sun.rotation_degrees = Vector3(-40.0, -35.0, 0.0)
		sun.light_color = Color(0.95, 0.94, 0.84)
		sun.light_energy = 1.40
		sun.shadow_enabled = true


func _setup_arena_visuals() -> void:
	var arena_r: float = 28.0
	if ground != null:
		var g_mesh := ground.get_node_or_null("MeshInstance3D") as MeshInstance3D
		if g_mesh != null:
			var cyl := CylinderMesh.new()
			cyl.top_radius = arena_r
			cyl.bottom_radius = arena_r
			cyl.height = 1.0
			cyl.radial_segments = 48
			g_mesh.mesh = cyl

			var noise := FastNoiseLite.new()
			noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
			noise.frequency = 0.045
			var ntex := NoiseTexture2D.new()
			ntex.width = 512
			ntex.height = 512
			ntex.seamless = true
			ntex.noise = noise
			var grad := Gradient.new()
			grad.set_color(0, Color(0.20, 0.22, 0.18))
			grad.set_color(1, Color(0.36, 0.37, 0.31))
			ntex.color_ramp = grad

			var mat := StandardMaterial3D.new()
			mat.albedo_texture = ntex
			mat.roughness = 0.95
			mat.uv1_scale = Vector3(5.0, 5.0, 5.0)
			g_mesh.material_override = mat

		var g_col := ground.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if g_col != null:
			var cs := CylinderShape3D.new()
			cs.radius = arena_r
			cs.height = 1.0
			g_col.shape = cs

	# Borda de pedra antiga (menos neon, mais colossal!)
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = arena_r - 0.5
	torus.outer_radius = arena_r + 0.6
	torus.rings = 64
	torus.ring_segments = 10
	rim.mesh = torus
	rim.position = Vector3(0.0, 0.58, 0.0)
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.32, 0.33, 0.28)
	stone_mat.roughness = 0.94
	rim.material_override = stone_mat
	add_child(rim)

	# Círculos antigos sutis de orientação no chão
	var rune_mat := StandardMaterial3D.new()
	rune_mat.albedo_color = Color(0.45, 0.44, 0.36)
	rune_mat.roughness = 0.92
	for r_rad in [8.0, 16.0, 23.0]:
		var ring := MeshInstance3D.new()
		var rt := TorusMesh.new()
		rt.inner_radius = r_rad - 0.12
		rt.outer_radius = r_rad + 0.12
		rt.rings = 56
		ring.mesh = rt
		ring.position = Vector3(0.0, 0.51, 0.0)
		ring.material_override = rune_mat
		add_child(ring)

	# Paredões de cânion e ruínas gigantes ao redor (com fade automático na frente da câmera!)
	for i in range(14):
		var ang: float = (TAU / 14.0) * i + randf_range(-0.1, 0.1)
		var dist: float = arena_r + randf_range(3.5, 9.0)
		var pz_c: float = sin(ang) * dist
		# Paredões do fundo ficam gigantes (cinematográfico); os do lado da câmera ficam mais baixos
		var h: float = randf_range(16.0, 32.0) if pz_c < 4.0 else randf_range(7.0, 12.5)
		var w: float = randf_range(6.5, 11.5)
		var cliff := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(w, h, randf_range(5.0, 9.0))
		cliff.mesh = cb
		var c_mat := StandardMaterial3D.new()
		c_mat.albedo_color = Color(0.24, 0.26, 0.21, 1.0)
		c_mat.roughness = 0.98
		cliff.material_override = c_mat
		cliff.position = Vector3(cos(ang) * dist, h * 0.42, pz_c)
		cliff.rotation.y = ang + randf_range(-0.3, 0.3)
		add_child(cliff)
		_occluders.append(cliff)

	# 8 colunas antigas desgastadas dentro do cânion (também esmaecem se taparem a visão!)
	var sigil_mat := StandardMaterial3D.new()
	sigil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sigil_mat.albedo_color = Color(0.45, 0.88, 0.95)
	sigil_mat.emission_enabled = true
	sigil_mat.emission = Color(0.32, 0.82, 0.92)
	sigil_mat.emission_energy_multiplier = 1.6
	for i in range(8):
		var ang: float = (TAU / 8.0) * i + PI / 8.0
		var px: float = cos(ang) * (arena_r - 1.2)
		var pz: float = sin(ang) * (arena_r - 1.2)
		var h: float = randf_range(6.0, 11.5)
		var col := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.8, h, 1.8)
		col.mesh = box
		var col_mat := StandardMaterial3D.new()
		col_mat.albedo_color = Color(0.32, 0.33, 0.28, 1.0)
		col_mat.roughness = 0.94
		col.material_override = col_mat
		col.position = Vector3(px, h * 0.5, pz)
		col.rotation.y = ang
		add_child(col)
		_occluders.append(col)

		var rune := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.45, 0.45, 0.45)
		rune.mesh = rb
		rune.material_override = sigil_mat
		rune.position = Vector3(px, h + 1.0, pz)
		rune.rotation_degrees = Vector3(45.0, 45.0, 0.0)
		add_child(rune)
		_floating_crystals.append(rune)


func _setup_player_visual() -> void:
	if player == null or player.find_child("HeroVisual", true, false) != null:
		return

	var visual := Node3D.new()
	visual.name = "HeroVisual"
	player.add_child(visual)
	_hero_visual = visual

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
	_hero_cape = cape

	# Aura sutil que acende só em Overdrive ou Maldição!
	_hero_aura = CPUParticles3D.new()
	_hero_aura.amount = 14
	_hero_aura.lifetime = 0.65
	_hero_aura.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_hero_aura.emission_sphere_radius = 0.65
	_hero_aura.position = Vector3(0.0, 0.8, 0.0)
	_hero_aura.direction = Vector3(0.0, 1.0, 0.0)
	_hero_aura.spread = 35.0
	_hero_aura.initial_velocity_min = 0.6
	_hero_aura.initial_velocity_max = 1.6
	var am := SphereMesh.new()
	am.radius = 0.07
	am.height = 0.14
	var amat := StandardMaterial3D.new()
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amat.albedo_color = Color(1.0, 0.32, 0.34, 0.85)
	am.material = amat
	_hero_aura.mesh = am
	_hero_aura.emitting = false
	visual.add_child(_hero_aura)

	var holder := Node3D.new()
	holder.name = "WeaponHolder"
	holder.position = weapon_pos
	holder.rotation_degrees = weapon_rot_deg
	visual.add_child(holder)

	if ResourceLoader.exists(dagger_model_path):
		var d_scene := load(dagger_model_path) as PackedScene
		if d_scene != null:
			_model_light = d_scene.instantiate() as Node3D
			_model_light.scale = Vector3(dagger_scale, dagger_scale, dagger_scale)
			holder.add_child(_model_light)

	if ResourceLoader.exists(greatsword_model_path):
		var g_scene := load(greatsword_model_path) as PackedScene
		if g_scene != null:
			_model_heavy = g_scene.instantiate() as Node3D
			_model_heavy.scale = Vector3(greatsword_scale, greatsword_scale, greatsword_scale)
			_model_heavy.visible = false
			holder.add_child(_model_heavy)

	if _model_light == null and _model_heavy == null:
		_fallback_blade = MeshInstance3D.new()
		_fallback_blade.name = "Blade"
		var b_box := BoxMesh.new()
		b_box.size = Vector3(0.11, 0.16, 1.65)
		_fallback_blade.mesh = b_box
		_fallback_blade.position = Vector3(0.0, 0.0, -0.25)
		var b_mat := StandardMaterial3D.new()
		b_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		b_mat.albedo_color = Color(0.28, 0.92, 1.0)
		b_mat.emission_enabled = true
		b_mat.emission = Color(0.28, 0.92, 1.0)
		b_mat.emission_energy_multiplier = 2.6
		_fallback_blade.material_override = b_mat
		holder.add_child(_fallback_blade)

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
	_boss.model_path = boss_model_path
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
	_hud.show_title = true
	_hud.best_time = _best_time
	_hud.best_no_hit = _best_no_hit
	layer.add_child(_hud)
	_build_tester_ui(layer)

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


func _build_tester_ui(layer: CanvasLayer) -> void:
	# Botão minimalista no canto inferior direito da Tela Título
	_title_test_btn = Button.new()
	_title_test_btn.text = "  TESTAR  "
	_title_test_btn.anchor_left = 1.0
	_title_test_btn.anchor_right = 1.0
	_title_test_btn.anchor_top = 1.0
	_title_test_btn.anchor_bottom = 1.0
	_title_test_btn.offset_left = -118.0
	_title_test_btn.offset_right = -24.0
	_title_test_btn.offset_top = -54.0
	_title_test_btn.offset_bottom = -22.0
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.06, 0.06, 0.10, 0.65)
	bsb.border_color = Color(0.95, 0.90, 0.78, 0.55)
	bsb.set_border_width_all(1)
	bsb.set_corner_radius_all(4)
	_title_test_btn.add_theme_stylebox_override("normal", bsb)
	_title_test_btn.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85, 0.88))
	_title_test_btn.pressed.connect(_start_tester_mode)
	layer.add_child(_title_test_btn)

	# Painel compacto do modo Tester (só aparece ao clicar em TESTAR!)
	_tester_panel = PanelContainer.new()
	_tester_panel.anchor_left = 1.0
	_tester_panel.anchor_right = 1.0
	_tester_panel.anchor_top = 0.16
	_tester_panel.anchor_bottom = 0.16
	_tester_panel.offset_left = -176.0
	_tester_panel.offset_right = -18.0
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.04, 0.04, 0.08, 0.78)
	psb.border_color = Color(0.95, 0.90, 0.78, 0.45)
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(6)
	psb.set_content_margin_all(10)
	_tester_panel.add_theme_stylebox_override("panel", psb)
	_tester_panel.visible = false
	layer.add_child(_tester_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_tester_panel.add_child(vbox)

	var p_row := HBoxContainer.new()
	p_row.add_theme_constant_override("separation", 4)
	vbox.add_child(p_row)
	for p_num in [1, 2, 3]:
		var pb := Button.new()
		pb.text = "F%d" % p_num
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.pressed.connect(func():
			if _boss != null:
				_boss.set_tester_phase(p_num)
				_on_boss_phase_changed(p_num)
		)
		p_row.add_child(pb)

	var attacks := [
		["SLAM", "slam"],
		["PEDRAS", "beam"],
		["METEOROS", "meteors"],
		["CRUZ / ESTRELA", "cross"],
		["ESPIRAL", "spiral"],
		["CHARGE", "charge"],
		["CATACLISMO", "cataclysm"],
		["JULGAMENTO", "judgment"],
	]
	for item in attacks:
		var ab := Button.new()
		ab.text = item[0]
		var key: String = item[1]
		ab.pressed.connect(func():
			if _boss != null:
				_boss.trigger_tester_attack(key)
		)
		vbox.add_child(ab)

	var back_btn := Button.new()
	back_btn.text = "VOLTAR (R)"
	back_btn.pressed.connect(func():
		Engine.time_scale = 1.0
		get_tree().reload_current_scene()
	)
	vbox.add_child(back_btn)


func _on_combat_state_changed(s: Dictionary) -> void:
	var w_idx: int = s["weapon"]
	if _model_light != null:
		_model_light.visible = (w_idx == 0)
	if _model_heavy != null:
		_model_heavy.visible = (w_idx == 1)

	if _hud == null:
		return
	_hud.weapon_idx = w_idx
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
		if phase == 2:
			_hud.boss_name = "COLOSSO DA RUINA — FURIA"
		elif phase >= 3:
			_hud.boss_name = "COLOSSO DA RUINA — ULTIMO SUSPIRO"
	if env_node != null and env_node.environment != null:
		var env := env_node.environment
		if phase == 2:
			env.fog_light_color = Color(0.46, 0.36, 0.32)
			env.fog_density = 0.025
		elif phase >= 3:
			env.fog_light_color = Color(0.38, 0.18, 0.18)
			env.fog_density = 0.030


func _on_boss_died() -> void:
	_fight_finished = true
	if player != null and player.has_method("lock_for_victory"):
		player.lock_for_victory()
	var is_new: bool = (_best_time < 0.0 or _fight_time < _best_time)
	if is_new:
		_best_time = _fight_time
	if not _took_damage:
		_best_no_hit = true
	_save_records()
	if _hud != null:
		_hud.best_time = _best_time
		_hud.best_no_hit = _best_no_hit
		_hud.is_new_record = is_new
		_hud.banner_title = "VITORIA"
		var sub: String = "TEMPO %s" % _hud._format_time(_fight_time)
		if not _took_damage:
			sub += "  ✦  SEM DANO!"
		sub += "   (R para reiniciar)"
		_hud.banner_sub = sub
		_hud.banner_color = Color(1.0, 0.88, 0.45)


func _on_player_hp_changed(cur: float, mx: float) -> void:
	if _fight_started and cur < mx:
		_took_damage = true
	if _hud != null:
		_hud.player_hp = cur
		_hud.player_max_hp = mx


func _on_player_died() -> void:
	_fight_finished = true
	if _hud != null:
		_hud.banner_title = "DERROTADO"
		_hud.banner_sub = "R para tentar novamente"
		_hud.banner_color = Color(1.0, 0.28, 0.30)


class TitanBoss extends Node3D:
	signal hp_changed(current: float, max_hp: float)
	signal posture_changed(current: float, max_posture: float)
	signal phase_changed(phase: int)
	signal boss_died

	const ANIM_IDLE: String = "A000_Idle"
	const ANIM_ALERT: String = "A002_Alert"
	const ANIM_SLAM: String = "A255_Angry_Ground_Stomp"
	const ANIM_METEORS: String = "A388_Show_Both_Arm_Muscles"
	const ANIM_CROSS: String = "A257_Angry_Ground_Stomp_2"
	const ANIM_BEAM: String = "A214_Punch_Forward_with_Both_Fists"
	const ANIM_CHARGE: String = "A673_Standard_Forward_Charge"
	const ANIM_CHARGE_STOP: String = "A116_Run_to_Walk_Transition"
	const ANIM_STAGGER: String = "A391_Head_Hold_in_Pain"
	const ANIM_PHASE2: String = "A051_Shouting_Angrily"
	const ANIM_DEATH: String = "A182_Shot_and_Blown_Back"

	var player: CharacterBody3D = null
	var cam: Camera3D = null
	var model_path: String = ""
	var max_hp: float = 2200.0
	var hp: float = 2200.0
	var max_posture: float = 220.0
	var posture: float = 0.0
	var hit_radius: float = 3.1
	var is_dead: bool = false
	var phase: int = 1

	var _is_stunned: bool = false
	var _is_transitioning: bool = false
	var _is_recovering: bool = false
	var _is_spinning: bool = false
	var tester_mode: bool = false
	var _tester_busy: bool = false
	var _stun_timer: float = 0.0
	var _posture_decay_delay: float = 0.0
	var _last_attack: String = ""
	var _close_time: float = 0.0
	var _far_time: float = 0.0
	var _parry_hits_taken: int = 0
	var _feint_unlocked: bool = false
	var _stagger_count: int = 0
	var _judgment_a_done: bool = false
	var _judgment_b_done: bool = false
	var _judgment_queue: int = 0
	var _body_root: Node3D = null
	var _anim: AnimationPlayer = null
	var _phase2_aura: CPUParticles3D = null
	var _core_light: OmniLight3D = null
	var _dizzy_pivot: Node3D = null
	var _core_mat: StandardMaterial3D = null
	var _use_custom_model: bool = false
	var _arena_radius: float = 24.5
	var _sfx_hit: AudioStream = null
	var _sfx_roar: AudioStream = null
	var _sfx_whoosh: AudioStream = null
	var _rock_mesh: ArrayMesh = null

	var _ai_started: bool = false

	func _ready() -> void:
		add_to_group("titan_boss")
		_sfx_hit = load("res://assets/audio/HeavyHit.mp3") as AudioStream if ResourceLoader.exists("res://assets/audio/HeavyHit.mp3") else null
		_sfx_roar = load("res://assets/audio/CursedOn1.mp3") as AudioStream if ResourceLoader.exists("res://assets/audio/CursedOn1.mp3") else _sfx_hit
		_sfx_whoosh = load("res://assets/audio/HeavySwing.mp3") as AudioStream if ResourceLoader.exists("res://assets/audio/HeavySwing.mp3") else null
		_rock_mesh = _make_jagged_rock_mesh(0.95)
		_build_visual()
		emit_signal("hp_changed", hp, max_hp)
		emit_signal("posture_changed", posture, max_posture)

	func _make_jagged_rock_mesh(base_radius: float) -> ArrayMesh:
		# Rocha low-poly facetada e irregular (zero bola lisa!)
		var sph := SphereMesh.new()
		sph.radius = base_radius
		sph.height = base_radius * 1.9
		sph.radial_segments = 7
		sph.rings = 5
		var st := SurfaceTool.new()
		st.create_from(sph, 0)
		var tmp := st.commit()
		var mdt := MeshDataTool.new()
		mdt.create_from_surface(tmp, 0)
		var noise := FastNoiseLite.new()
		noise.seed = 42
		noise.frequency = 1.65
		for i in range(mdt.get_vertex_count()):
			var v := mdt.get_vertex(i)
			var n_val: float = noise.get_noise_3dv(v * 1.4)
			var disp: float = 0.78 + abs(n_val) * 0.52
			mdt.set_vertex(i, v * disp)
		var flat_st := SurfaceTool.new()
		flat_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		flat_st.set_smooth_group(-1)
		for f in range(mdt.get_face_count()):
			for k in range(3):
				var vi: int = mdt.get_face_vertex(f, k)
				flat_st.add_vertex(mdt.get_vertex(vi))
		flat_st.generate_normals()
		return flat_st.commit()

	func start_ai() -> void:
		if _ai_started:
			return
		_ai_started = true
		_ai_loop()

	func _build_visual() -> void:
		_body_root = Node3D.new()
		add_child(_body_root)

		_core_mat = StandardMaterial3D.new()
		_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_core_mat.albedo_color = Color(1.0, 0.72, 0.20)
		_core_mat.emission_enabled = true
		_core_mat.emission = Color(1.0, 0.58, 0.10)
		_core_mat.emission_energy_multiplier = 3.6

		if model_path != "" and ResourceLoader.exists(model_path):
			var packed := load(model_path) as PackedScene
			if packed != null:
				var inst := packed.instantiate() as Node3D
				if inst != null:
					inst.scale = Vector3(3.1, 3.1, 3.1)
					inst.rotation_degrees = Vector3(0.0, 180.0, 0.0)
					_body_root.add_child(inst)
					_use_custom_model = true
					_anim = inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
					if _anim != null:
						_sanitize_animations()
						if _anim.has_animation(ANIM_IDLE):
							_anim.get_animation(ANIM_IDLE).loop_mode = Animation.LOOP_LINEAR
							_anim.play(ANIM_IDLE)

		_core_light = OmniLight3D.new()
		_core_light.position = Vector3(0.0, 2.8, -1.2)
		_core_light.light_color = Color(1.0, 0.68, 0.22)
		_core_light.light_energy = 2.8
		_core_light.omni_range = 11.0
		_body_root.add_child(_core_light)

		_phase2_aura = CPUParticles3D.new()
		_phase2_aura.amount = 28
		_phase2_aura.lifetime = 1.4
		_phase2_aura.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_phase2_aura.emission_box_extents = Vector3(1.6, 2.2, 1.4)
		_phase2_aura.position = Vector3(0.0, 2.2, 0.0)
		_phase2_aura.direction = Vector3(0.0, 1.0, 0.0)
		_phase2_aura.spread = 35.0
		_phase2_aura.initial_velocity_min = 1.8
		_phase2_aura.initial_velocity_max = 3.6
		_phase2_aura.gravity = Vector3(0.0, 0.4, 0.0)
		var am := SphereMesh.new()
		am.radius = 0.14
		am.height = 0.28
		var amat := StandardMaterial3D.new()
		amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		amat.albedo_color = Color(1.0, 0.22, 0.20, 0.9)
		amat.emission_enabled = true
		amat.emission = Color(1.0, 0.16, 0.12)
		amat.emission_energy_multiplier = 3.4
		am.material = amat
		_phase2_aura.mesh = am
		_phase2_aura.emitting = false
		_body_root.add_child(_phase2_aura)

		_dizzy_pivot = Node3D.new()
		_dizzy_pivot.position = Vector3(0.0, 8.2, 0.0)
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

	func _sanitize_animations() -> void:
		for n in _anim.get_animation_list():
			var a := _anim.get_animation(n)
			if a == null:
				continue
			for t in range(a.get_track_count()):
				# Desativa scale tracks escondidas
				if a.track_get_type(t) == Animation.TYPE_SCALE_3D:
					a.track_set_enabled(t, false)
				# Trava root motion X/Z no quadril para não voar longe ao morrer/correr!
				elif a.track_get_type(t) == Animation.TYPE_POSITION_3D:
					var tp := String(a.track_get_path(t))
					if a.track_get_key_count(t) > 0 and ("Hips" in tp or "Root" in tp or "Pelvis" in tp or "Armature" in tp or "mixamorig" in tp):
						var p0: Vector3 = a.track_get_key_value(t, 0)
						for k in range(a.track_get_key_count(t)):
							var pk: Vector3 = a.track_get_key_value(t, k)
							a.track_set_key_value(t, k, Vector3(0.0, pk.y, 0.0) if ("Root" in tp or "Armature" in tp) else Vector3(p0.x, pk.y, p0.z))

	func _play(anim_name: String, speed: float = 1.0, blend: float = 0.14) -> void:
		if _anim == null or not _anim.has_animation(anim_name):
			return
		_anim.speed_scale = speed
		_anim.play(anim_name, blend)

	func _play_fitted(anim_name: String, target_duration: float, blend: float = 0.10) -> void:
		if _anim == null or not _anim.has_animation(anim_name):
			return
		var raw_len: float = _anim.get_animation(anim_name).length
		var spd: float = clamp(raw_len / max(target_duration, 0.2), 0.75, 2.2)
		_anim.speed_scale = spd
		_anim.play(anim_name, blend)

	func _play_idle() -> void:
		if not is_dead and not _is_stunned:
			_play(ANIM_IDLE, 1.0, 0.24)

	func _process(delta: float) -> void:
		if is_dead:
			return
		# Postura decai devagar se o jogador não mantiver pressão (exige ritmo real!)
		if not _is_stunned and posture > 0.0:
			if _posture_decay_delay > 0.0:
				_posture_decay_delay -= delta
			else:
				posture = max(0.0, posture - 4.5 * delta)
				emit_signal("posture_changed", posture, max_posture)

		if _is_stunned:
			_stun_timer -= delta
			_dizzy_pivot.rotate_y(4.8 * delta)
			if _stun_timer <= 0.0:
				_end_stagger()
		elif not _is_transitioning and not _is_spinning and player != null and not player.is_dead:
			var d := player.global_position - global_position
			d.y = 0.0
			var dist: float = d.length()
			if dist < 8.5:
				_close_time += delta
			elif dist > 14.0:
				_far_time += delta
			if d.length_squared() > 0.1:
				rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 4.5 * delta)

	func _add_posture(amount: float) -> void:
		if _is_stunned or _is_transitioning or is_dead:
			return
		_posture_decay_delay = 3.2
		posture = clamp(posture + amount, 0.0, max_posture)
		emit_signal("posture_changed", posture, max_posture)
		if posture >= max_posture:
			_trigger_stagger()

	func _trigger_stagger() -> void:
		_is_stunned = true
		_stagger_count += 1
		# Cada quebra fica um pouquinho mais curta (chefe resistente!)
		_stun_timer = max(2.2, 3.0 - _stagger_count * 0.15)
		posture = 0.0
		emit_signal("posture_changed", posture, max_posture)
		_dizzy_pivot.visible = true
		_play_fitted(ANIM_STAGGER, _stun_timer, 0.12)
		if _core_light != null:
			_core_light.light_color = Color(0.25, 0.92, 1.0)
		_shake(0.55)
		_spawn_sparks(global_position + Vector3(0.0, 2.5, 0.0), Color(0.35, 0.95, 1.0), 12)

	func _end_stagger() -> void:
		_is_stunned = false
		_dizzy_pivot.visible = false
		_refresh_core_color()
		if _stagger_count >= 2 and not _judgment_a_done:
			_judgment_a_done = true
			_judgment_queue += 1
		_play_idle()

	func _trigger_phase_transition(new_phase: int) -> void:
		phase = new_phase
		_is_transitioning = true
		_is_stunned = false
		if _dizzy_pivot != null:
			_dizzy_pivot.visible = false
		if _phase2_aura != null:
			_phase2_aura.emitting = true
		emit_signal("phase_changed", new_phase)
		_refresh_core_color()
		_play_fitted(ANIM_PHASE2, 1.8, 0.10)
		_shake(0.85)
		_play_sfx(_sfx_hit, 2.5)
		var ring_col: Color = Color(1.0, 0.35, 0.18) if new_phase == 2 else Color(1.0, 0.12, 0.18)
		# Telegraph justo de 1.05s pra você conseguir sair ou dar Parry na transição!
		var blast_radius: float = 10.5
		var tele := _spawn_circle_telegraph(global_position, blast_radius, 1.05)
		await get_tree().create_timer(1.05).timeout
		if is_instance_valid(tele):
			tele.queue_free()
		if is_dead:
			return
		_shake(0.85)
		_play_sfx_pitched(_sfx_roar, 3.2, 0.56)
		_spawn_shockwave_ring(global_position, blast_radius, ring_col)
		_spawn_sparks(global_position + Vector3(0.0, 3.5, 0.0), ring_col, 24)
		if player != null and not player.is_dead:
			var flat_d: float = Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
			if flat_d <= blast_radius:
				player.receive_boss_attack(1.0, self)
		await get_tree().create_timer(0.80).timeout
		if not is_dead:
			_is_transitioning = false
			_play_idle()

	func set_tester_phase(p_num: int) -> void:
		phase = p_num
		if _phase2_aura != null:
			_phase2_aura.emitting = (p_num >= 2)
		_refresh_core_color()

	func trigger_tester_attack(key: String) -> void:
		if _tester_busy or is_dead:
			return
		_tester_busy = true
		global_position = Vector3(0.0, 0.5, 0.0)
		var spd: float = 0.78 if phase >= 3 else (0.80 if phase == 2 else 0.92)
		match key:
			"slam": await _attack_slam(spd)
			"beam": await _attack_beam(spd)
			"meteors": await _attack_meteors(spd)
			"cross": await _attack_cross_beams(spd)
			"spiral": await _attack_spiral_volleys(spd)
			"charge":
				await _attack_charge(spd)
				global_position = Vector3(0.0, 0.5, 0.0)
			"cataclysm": await _attack_cataclysm(spd)
			"judgment": await _attack_judgment(spd, phase >= 3)
		_play_idle()
		_tester_busy = false

	func take_hit(damage: float, is_crit: bool = false) -> void:
		if is_dead or _is_transitioning or tester_mode:
			return
		# Regra Shadow of the Colossus: armadura pesada de pé, VULNERÁVEL no stagger ou recovery!
		var mult: float = 2.4 if _is_stunned else (0.95 if _is_recovering else (0.35 if phase == 1 else 0.38))
		var final_dmg: float = damage * mult
		hp = max(0.0, hp - final_dmg)
		emit_signal("hp_changed", hp, max_hp)
		_spawn_damage_popup(final_dmg, _is_stunned or (is_crit and _is_recovering))
		_add_posture(damage * 0.34)

		# Gatilho B: jogador com Maldição (M) ativa e boss abaixo de 50% HP!
		if not _judgment_b_done and player != null and "curse_active" in player and player.curse_active and hp <= max_hp * 0.50 and hp > 0.0:
			_judgment_b_done = true
			_judgment_queue += 1

		# Travas de fase (não deixa pular Fase 2/3 com 1 burst!)
		if phase == 1 and hp <= max_hp * 0.65 and hp > 0.0:
			hp = max_hp * 0.65
			emit_signal("hp_changed", hp, max_hp)
			_trigger_phase_transition(2)
			return
		elif phase == 2 and hp <= max_hp * 0.30 and hp > 0.0:
			hp = max_hp * 0.30
			emit_signal("hp_changed", hp, max_hp)
			_trigger_phase_transition(3)
			return

		if hp <= 0.0:
			is_dead = true
			_is_stunned = false
			_is_transitioning = false
			if _dizzy_pivot != null:
				_dizzy_pivot.visible = false
			if _phase2_aura != null:
				_phase2_aura.emitting = false
			posture = 0.0
			emit_signal("posture_changed", posture, max_posture)
			_play(ANIM_DEATH, 1.0, 0.10)
			emit_signal("boss_died")
			_shake(0.95)
			_spawn_shockwave_ring(global_position, 22.0, Color(1.0, 0.85, 0.30))
			_spawn_sparks(global_position + Vector3(0.0, 3.0, 0.0), Color(1.0, 0.82, 0.25), 30)
			Engine.time_scale = 0.25
			get_tree().create_timer(0.45, true, false, true).timeout.connect(func():
				Engine.time_scale = 1.0
			)

	func on_parried() -> void:
		_parry_hits_taken += 1
		_spawn_sparks(global_position + Vector3(0.0, 2.2, 0.0), Color(1.0, 0.85, 0.25), 10)
		_add_posture(45.0)
		if _parry_hits_taken >= 2:
			_feint_unlocked = true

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

	func _pick_adaptive_attack() -> String:
		# IA adaptativa silenciosa estilo Lycaon + escala de Colosso!
		var w_slam: float = 1.0
		var w_beam: float = 1.1
		var w_meteors: float = 1.0
		var w_charge: float = 1.0
		var w_spiral: float = 1.15 if phase >= 2 else 0.75

		var dist: float = 12.0
		if player != null:
			dist = Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()

		if dist < 8.5 or _close_time > 3.0:
			w_slam += 2.2
			w_spiral += 1.0
		if dist > 14.0 or _far_time > 3.0:
			w_charge += 2.0
			w_beam += 1.8
		if _parry_hits_taken >= 2:
			w_meteors += 2.0
			w_spiral += 1.2
			w_charge -= 0.4

		if _last_attack == "slam": w_slam *= 0.2
		elif _last_attack == "beam": w_beam *= 0.2
		elif _last_attack == "meteors": w_meteors *= 0.2
		elif _last_attack == "charge": w_charge *= 0.2
		elif _last_attack == "spiral": w_spiral *= 0.2

		_close_time *= 0.55
		_far_time *= 0.55

		var total: float = w_slam + w_beam + w_meteors + w_charge + w_spiral
		var roll: float = randf() * total
		if roll < w_slam: return "slam"
		roll -= w_slam
		if roll < w_beam: return "beam"
		roll -= w_beam
		if roll < w_meteors: return "meteors"
		roll -= w_meteors
		if roll < w_spiral: return "spiral"
		return "charge"

	func _ai_loop() -> void:
		await get_tree().create_timer(1.2).timeout
		while is_inside_tree() and not is_dead:
			if _is_stunned or _is_transitioning or player == null or player.is_dead:
				await get_tree().create_timer(0.20).timeout
				continue
			var spd: float = 0.78 if phase >= 3 else (0.80 if phase == 2 else 0.92)
			# Prioridade absoluta: Especial condicional JULGAMENTO DO COLOSSO!
			if _judgment_queue > 0:
				_judgment_queue -= 1
				var empowered: bool = (_judgment_a_done and _judgment_b_done and _judgment_queue == 0)
				_is_recovering = false
				await _attack_judgment(spd, empowered)
				_is_recovering = true
				_play_idle()
				await get_tree().create_timer(2.2 if empowered else 1.8).timeout
				_is_recovering = false
				continue
			var feint_mult: float = randf_range(1.12, 1.38) if _feint_unlocked and randf() < 0.45 else 1.0
			var chosen: String = _pick_adaptive_attack()
			_last_attack = chosen
			_is_recovering = false
			match chosen:
				"slam": await _attack_slam(spd * feint_mult)
				"beam":
					if phase >= 2 and randf() < (0.65 if phase >= 3 else 0.55):
						await _attack_cross_beams(spd)
					else:
						await _attack_beam(spd * feint_mult)
				"meteors":
					if phase >= 2 and randf() < (0.55 if phase >= 3 else 0.35):
						await _attack_cataclysm(spd)
					else:
						await _attack_meteors(spd)
				"spiral": await _attack_spiral_volleys(spd)
				"charge":
					var dashes: int = 3 if (phase >= 3 and randf() < 0.55) else (2 if phase >= 3 else 1)
					for d_idx in range(dashes):
						if is_dead or _is_stunned or _is_transitioning:
							break
						await _attack_charge(spd * (0.88 if d_idx > 0 else feint_mult))

			# Janela justa de contra-ataque (punir o Colosso após cada golpe!)
			_is_recovering = true
			_play_idle()
			await get_tree().create_timer(randf_range(0.55, 0.80) if phase >= 3 else randf_range(0.75, 1.10)).timeout
			_is_recovering = false

	func _attack_spiral_volleys(spd: float) -> void:
		_play_fitted(ANIM_PHASE2, 1.0 * spd)
		await get_tree().create_timer(0.45 * spd).timeout
		if is_dead or _is_stunned or _is_transitioning:
			return

		# Anéis de pedras fazendo CURVA EM ESPIRAL (galáxia girando pela arena!)
		var rounds: int = 6 if phase >= 3 else (4 if phase == 2 else 2)
		var count: int = 10 if phase >= 3 else 8
		for w in range(rounds):
			if is_dead or _is_stunned or _is_transitioning:
				break
			_shake(0.28)
			_play_sfx(_sfx_hit, 1.2)
			var offset_ang: float = w * (PI / float(count))
			var round_twist_dir: float = 1.0 if randf() < 0.5 else -1.0
			for i in range(count):
				var ang: float = (TAU / float(count)) * i + offset_ang
				var d := Vector3(cos(ang), 0.0, sin(ang))
				# Todas as fases: cada rodada inteira sorteia esquerda/direita!
				var curve_amt: float = randf_range(1.10, 1.45) * round_twist_dir
				_fire_curved_boulder(global_position + d * 2.2 + Vector3(0.0, 1.8, 0.0), ang, 46.0, 14.0, curve_amt)
			var wave_gap: float = 0.70 if phase >= 3 else (0.55 if phase == 2 else 0.40)
			await get_tree().create_timer(wave_gap).timeout

		# Espera quase acabar as ondas antes do próximo ataque!
		await get_tree().create_timer(1.05).timeout

	func _fire_curved_boulder(origin: Vector3, start_angle: float, max_radius: float, radial_speed: float, curve_rate: float) -> void:
		var rock := MeshInstance3D.new()
		rock.mesh = _rock_mesh
		rock.scale = Vector3(0.92, 0.84, 1.04)
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(0.44, 0.43, 0.42)
		rm.roughness = 0.96
		rm.metallic = 0.04
		rock.material_override = rm
		get_parent().add_child(rock)
		rock.global_position = origin

		var center_xz := Vector2(origin.x, origin.z)
		var r: float = 0.0
		var ang: float = start_angle
		var hit_done: bool = false
		while r < max_radius and is_instance_valid(rock) and is_inside_tree():
			var dt: float = get_process_delta_time()
			r += radial_speed * dt
			ang += curve_rate * dt
			rock.global_position = Vector3(center_xz.x + cos(ang) * r, origin.y, center_xz.y + sin(ang) * r)
			rock.rotate_x(9.0 * dt)
			rock.rotate_z(5.5 * dt)
			if not hit_done and player != null and not player.is_dead:
				var d: float = Vector2(player.global_position.x - rock.global_position.x, player.global_position.z - rock.global_position.z).length()
				if d <= 1.55:
					hit_done = true
					_spawn_sparks(rock.global_position, Color(0.62, 0.61, 0.59), 10)
					player.receive_boss_attack(1.0, self)
					break
			await get_tree().process_frame
		if is_instance_valid(rock):
			_spawn_sparks(rock.global_position, Color(0.52, 0.51, 0.49), 5)
			rock.queue_free()

	func _attack_cataclysm(spd: float) -> void:
		_play_fitted(ANIM_PHASE2, 1.3 * spd)
		_shake(0.60)
		await _attack_cross_beams(spd)
		if is_dead or _is_stunned:
			return
		await _attack_meteors(spd * 0.92)

	func _attack_judgment(spd: float, empowered: bool = false) -> void:
		_is_transitioning = true
		_play_fitted(ANIM_PHASE2, 1.4, 0.08)
		var ring_col: Color = Color(1.0, 0.12, 0.24) if empowered else Color(1.0, 0.45, 0.18)
		var tele := _spawn_circle_telegraph(global_position, 9.5, 1.0)
		await get_tree().create_timer(1.0).timeout
		if is_instance_valid(tele):
			tele.queue_free()
		_is_transitioning = false
		if is_dead or _is_stunned:
			return

		# Anéis sísmicos expansivos reais — dá pra dar PARRY no timing exato!
		var rings: int = 4 if empowered else 3
		for r_i in range(rings):
			if is_dead:
				return
			var rad: float = 9.5 + r_i * 5.2
			_shake(0.65 if empowered else 0.50)
			_play_sfx(_sfx_hit, 2.5)
			_fire_expanding_shockwave(global_position, max(0.5, rad - 5.5), rad, 0.50, ring_col)
			await get_tree().create_timer(0.42).timeout

		# Onda de pedras em espiral (12 normal / 16 empoderado!)
		var spiral_count: int = 16 if empowered else 12
		var twist_dir: float = 1.0 if randf() < 0.5 else -1.0
		var b_spd: float = 18.0 if empowered else 15.0
		for i in range(spiral_count):
			var ang: float = (TAU / float(spiral_count)) * i
			var d := Vector3(cos(ang), 0.0, sin(ang))
			_fire_curved_boulder(global_position + d * 2.2 + Vector3(0.0, 1.8, 0.0), ang, 52.0, b_spd, 1.25 * twist_dir)

		# Chuva de meteoros simultânea (6 normal / 9 empoderado!)
		var m_count: int = 9 if empowered else 6
		var m_spots: Array[Vector3] = []
		var m_teles: Array[MeshInstance3D] = []
		var m_dur: float = 0.92 * spd
		for i in range(m_count):
			var p: Vector3 = player.global_position if (i == 0 and player != null) else Vector3(randf_range(-16.0, 16.0), 0.5, randf_range(-16.0, 16.0))
			m_spots.append(p)
			m_teles.append(_spawn_circle_telegraph(p, 2.8, m_dur))
			_spawn_falling_meteor(p, m_dur)
		await get_tree().create_timer(m_dur).timeout
		for t in m_teles:
			if is_instance_valid(t):
				t.queue_free()
		if is_dead:
			return
		_shake(0.55)
		_play_sfx(_sfx_hit, 2.0)
		for p in m_spots:
			_spawn_shockwave_ring(p, 2.8, ring_col)
			_spawn_sparks(p + Vector3(0.0, 0.9, 0.0), ring_col, 6)
			if player != null and not player.is_dead:
				var dm: float = Vector2(player.global_position.x - p.x, player.global_position.z - p.z).length()
				if dm <= 2.7:
					player.receive_boss_attack(1.0, self)

	func _attack_cross_beams(spd: float) -> void:
		var dur: float = 0.76 * spd
		var base_ang: float = randf_range(0.0, PI * 0.5)
		var length: float = 52.0
		var width: float = 2.4
		# 3 pisadas reais (+ → × → + na F2 | estrela 8 girando 0° → 22.5° → 45° na F3!)
		var waves: int = 3
		var rock_speed: float = 32.0 if phase >= 3 else 30.0
		for w in range(waves):
			if is_dead or _is_stunned or _is_transitioning:
				return
			_play_fitted(ANIM_CROSS, dur * 0.85 + 0.22, 0.06)
			if _anim != null:
				_anim.seek(0.0, true)
			var dirs: Array[Vector3] = []
			var rays: int = 8 if phase >= 3 else 4
			var w_offset: float = base_ang + (w * (PI / float(rays)))
			for i in range(rays):
				var a: float = w_offset + (TAU / float(rays)) * i
				dirs.append(Vector3(cos(a), 0.0, sin(a)))
			var bars: Array[MeshInstance3D] = []
			for d in dirs:
				bars.append(_spawn_line_telegraph(global_position + d * (length * 0.5), d, width, length, dur * 0.82))
			await get_tree().create_timer(dur * 0.82).timeout
			for b in bars:
				if is_instance_valid(b):
					b.queue_free()
			if is_dead or _is_stunned or _is_transitioning:
				return
			_shake(0.52)
			_play_sfx(_sfx_hit, 2.0)
			for d in dirs:
				_fire_boulder_projectile(global_position + Vector3(0.0, 1.5, 0.0), d, 52.0, rock_speed)
			await get_tree().create_timer(0.32 * spd).timeout

	func _attack_slam(spd: float) -> void:
		var dur: float = 0.95 * spd
		_play_fitted(ANIM_SLAM, dur + 0.35)
		var radius: float = 8.2
		var telegraph := _spawn_circle_telegraph(global_position, radius, dur)
		await get_tree().create_timer(dur).timeout
		if is_instance_valid(telegraph):
			telegraph.queue_free()
		if is_dead or _is_stunned:
			return
		_shake(0.48)
		_play_sfx(_sfx_hit, 2.0)
		_spawn_sparks(global_position + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.55, 0.18), 8)
		_fire_expanding_shockwave(global_position, 0.6, radius, 0.44, Color(1.0, 0.68, 0.22))

		var do_outer: bool = (phase >= 2) or (_far_time > 2.2 and randf() < 0.65)
		if do_outer and not is_dead and not _is_stunned and not _is_transitioning:
			await get_tree().create_timer(0.48 if phase >= 2 else 0.56).timeout
			if is_dead or _is_stunned or _is_transitioning:
				return
			_shake(0.42)
			_play_sfx(_sfx_hit, 1.4)
			_fire_expanding_shockwave(global_position, 7.2, 15.8, 0.58, Color(1.0, 0.34, 0.22))
		# Fase 3: TRIPLO ANEL — todos os anéis são 100% visíveis e defensáveis com PARRY!
		if phase >= 3 and not is_dead and not _is_stunned and not _is_transitioning:
			await get_tree().create_timer(0.50).timeout
			if is_dead or _is_stunned or _is_transitioning:
				return
			_shake(0.46)
			_play_sfx(_sfx_hit, 1.8)
			_fire_expanding_shockwave(global_position, 14.0, 23.2, 0.62, Color(1.0, 0.18, 0.28))
		else:
			await get_tree().create_timer(0.32).timeout

	func _fire_expanding_shockwave(pos: Vector3, start_r: float, end_r: float, dur: float, color: Color) -> void:
		var m := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.88
		torus.outer_radius = 1.0
		torus.rings = 48
		torus.ring_segments = 10
		m.mesh = torus
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(color.r, color.g, color.b, 0.96)
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 2.8
		m.material_override = mat
		get_parent().add_child(m)
		m.global_position = Vector3(pos.x, 0.85, pos.z)

		var elapsed: float = 0.0
		var hit_done: bool = false
		while elapsed < dur and is_instance_valid(m) and is_inside_tree():
			elapsed += get_process_delta_time()
			var t: float = clamp(elapsed / dur, 0.0, 1.0)
			var cur_r: float = lerpf(start_r, end_r, t)
			m.scale = Vector3(cur_r, 0.35, cur_r)
			mat.albedo_color.a = 0.96 * (1.0 - t * 0.35)
			if not hit_done and player != null and not player.is_dead:
				var d: float = Vector2(player.global_position.x - pos.x, player.global_position.z - pos.z).length()
				if abs(d - cur_r) <= 1.15:
					hit_done = true
					player.receive_boss_attack(1.0, self)
			await get_tree().process_frame
		if is_instance_valid(m):
			m.queue_free()

	func _attack_meteors(spd: float) -> void:
		if player == null:
			return
		var dur: float = 0.92 * spd
		_play_fitted(ANIM_METEORS, dur + 0.35)
		var count: int = 10 if phase >= 3 else (8 if phase == 2 else 5)
		# 3 padrões silenciosos: 0 = aberto, 1 = fechado (cerca você!), 2 = muralha em linha!
		var pattern: int = randi() % 3
		if _close_time > 2.5 and randf() < 0.65:
			pattern = 1
		var spots: Array[Vector3] = []
		var telegraphs: Array[MeshInstance3D] = []
		var side_dir := Vector3(player.velocity.z, 0.0, -player.velocity.x)
		if side_dir.length_squared() < 0.01:
			side_dir = Vector3.RIGHT
		side_dir = side_dir.normalized()

		for i in range(count):
			var p: Vector3 = player.global_position
			if pattern == 0 and i > 0:
				var ang: float = randf() * TAU
				var dist: float = randf_range(3.6, 8.8)
				p = player.global_position + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
			elif pattern == 1 and i > 0:
				var ang2: float = (TAU / float(max(count - 1, 1))) * i
				p = player.global_position + Vector3(cos(ang2) * randf_range(2.2, 3.8), 0.0, sin(ang2) * randf_range(2.2, 3.8))
			elif pattern == 2:
				var offset_idx: float = float(i) - float(count - 1) * 0.5
				p = player.global_position + side_dir * (offset_idx * 2.6)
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
		_play_sfx(_sfx_hit, 1.8)
		for p in spots:
			_spawn_shockwave_ring(p, 2.7, Color(0.68, 0.66, 0.63))
			_spawn_sparks(p + Vector3(0.0, 0.9, 0.0), Color(0.58, 0.57, 0.55), 5)
			if player != null and not player.is_dead:
				var d: float = Vector2(player.global_position.x - p.x, player.global_position.z - p.z).length()
				if d <= 2.6:
					player.receive_boss_attack(1.0, self)
		await get_tree().create_timer(0.30).timeout

	func _spawn_falling_meteor(target_pos: Vector3, dur: float) -> void:
		_play_sfx_pitched(_sfx_whoosh, -1.0, randf_range(0.48, 0.60))
		var rock := MeshInstance3D.new()
		rock.mesh = _rock_mesh
		rock.scale = Vector3(0.95, 1.15, 0.88)
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(0.38, 0.37, 0.36)
		rm.roughness = 0.96
		rm.metallic = 0.05
		rock.material_override = rm
		get_parent().add_child(rock)
		rock.global_position = Vector3(target_pos.x, 20.0, target_pos.z)
		var tw := get_tree().create_tween()
		tw.set_parallel(true)
		tw.tween_property(rock, "global_position:y", 0.9, dur)
		tw.tween_property(rock, "rotation", Vector3(randf() * 6.0, randf() * 6.0, randf() * 6.0), dur)
		tw.chain().tween_callback(rock.queue_free)

	func _attack_beam(spd: float) -> void:
		if player == null:
			return
		var dur: float = 0.72 * spd
		_play_fitted(ANIM_BEAM, dur + 0.35)
		var length: float = 52.0
		var width: float = 2.4
		# Fase 1: 1 pedra veloz (ou 3 após parry) | Fase 2: sempre 5 em leque | Fase 3: RAJADA DUPLA de 5!
		var volleys: int = 2 if phase >= 3 else 1
		for v in range(volleys):
			if is_dead or _is_stunned or _is_transitioning or player == null:
				return
			var dir := player.global_position - global_position
			dir.y = 0.0
			dir = dir.normalized() if dir.length_squared() > 0.01 else Vector3.BACK
			var dirs: Array[Vector3] = [dir]
			if phase >= 2:
				var shift: float = 7.0 if v == 1 else 0.0
				dirs = [
					dir.rotated(Vector3.UP, deg_to_rad(-28.0 + shift)),
					dir.rotated(Vector3.UP, deg_to_rad(-14.0 + shift)),
					dir.rotated(Vector3.UP, deg_to_rad(shift)),
					dir.rotated(Vector3.UP, deg_to_rad(14.0 + shift)),
					dir.rotated(Vector3.UP, deg_to_rad(28.0 + shift)),
				]
			elif _parry_hits_taken >= 2:
				dirs = [
					dir.rotated(Vector3.UP, deg_to_rad(-18.0)),
					dir,
					dir.rotated(Vector3.UP, deg_to_rad(18.0)),
				]
			var bars: Array[MeshInstance3D] = []
			for d in dirs:
				bars.append(_spawn_line_telegraph(global_position + d * (length * 0.5), d, width, length, dur * 0.78))
			await get_tree().create_timer(dur * 0.78).timeout
			for b in bars:
				if is_instance_valid(b):
					b.queue_free()
			if is_dead or _is_stunned or _is_transitioning:
				return
			_shake(0.42)
			_play_sfx(_sfx_hit, 1.8)
			var spawn_pos := global_position + dir * 1.4 + Vector3(0.0, 1.6, 0.0)
			_spawn_sparks(spawn_pos, Color(0.60, 0.59, 0.57), 8)
			for i in range(dirs.size()):
				var d: Vector3 = dirs[i]
				if i == dirs.size() - 1 and v == volleys - 1:
					await _fire_boulder_projectile(spawn_pos, d, length, 31.0 if phase >= 2 else 34.0)
				else:
					_fire_boulder_projectile(spawn_pos, d, length, 31.0 if phase >= 2 else 34.0)
			if v < volleys - 1:
				await get_tree().create_timer(0.32).timeout
		await get_tree().create_timer(0.18).timeout

	func _fire_boulder_projectile(origin: Vector3, dir: Vector3, max_dist: float, speed: float) -> void:
		_play_sfx_pitched(_sfx_whoosh, -2.5, randf_range(0.62, 0.78))
		var rock := MeshInstance3D.new()
		rock.mesh = _rock_mesh
		rock.scale = Vector3(1.08, 0.94, 1.02)
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(0.42, 0.41, 0.40)
		rm.roughness = 0.96
		rm.metallic = 0.04
		rock.material_override = rm
		get_parent().add_child(rock)
		rock.global_position = origin

		var traveled: float = 0.0
		var hit_done: bool = false
		while traveled < max_dist and is_instance_valid(rock) and is_inside_tree():
			var dt: float = get_process_delta_time()
			var step: float = speed * dt
			rock.global_position += dir * step
			rock.rotate_x(9.0 * dt)
			rock.rotate_z(5.5 * dt)
			traveled += step
			if not hit_done and player != null and not player.is_dead:
				var d: float = Vector2(player.global_position.x - rock.global_position.x, player.global_position.z - rock.global_position.z).length()
				if d <= 1.65:
					hit_done = true
					_spawn_sparks(rock.global_position, Color(0.62, 0.61, 0.59), 10)
					player.receive_boss_attack(1.0, self)
					break
			await get_tree().process_frame
		if is_instance_valid(rock):
			_spawn_sparks(rock.global_position, Color(0.52, 0.51, 0.49), 6)
			rock.queue_free()

	func _attack_charge(spd: float) -> void:
		if player == null:
			return
		_play(ANIM_ALERT, 1.15, 0.12)
		# Prediz levemente a direção da corrida do jogador se ele estiver se movendo rápido!
		var aim_pos: Vector3 = player.global_position
		if Vector2(player.velocity.x, player.velocity.z).length() > 3.0 and (phase >= 2 or randf() < 0.5):
			aim_pos += Vector3(player.velocity.x, 0.0, player.velocity.z) * 0.32
		var dir := aim_pos - global_position
		dir.y = 0.0
		dir = dir.normalized() if dir.length_squared() > 0.01 else Vector3.BACK
		var dist: float = 22.0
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

		# AGORA SIM: toca a animação de corrida JUNTO com o dash real!
		var start := global_position
		var elapsed: float = 0.0
		var dur: float = 0.36
		_play_fitted(ANIM_CHARGE, dur + 0.15, 0.06)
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
		_body_root.position = Vector3.ZERO
		_play_fitted(ANIM_CHARGE_STOP, 0.40, 0.16)
		_spawn_sparks(global_position + Vector3(0.0, 0.7, 0.0), Color(0.85, 0.75, 0.55), 10)
		await get_tree().create_timer(0.40).timeout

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

	func _play_sfx(stream: AudioStream, vol_offset_db: float) -> void:
		_play_sfx_pitched(stream, vol_offset_db, randf_range(0.92, 1.06))

	func _play_sfx_pitched(stream: AudioStream, vol_offset_db: float, pitch: float) -> void:
		if stream == null:
			return
		var base_db: float = player.master_volume_db if (player != null and "master_volume_db" in player) else -15.0
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.volume_db = base_db + vol_offset_db
		p.pitch_scale = pitch
		add_child(p)
		p.play()
		p.finished.connect(p.queue_free)
