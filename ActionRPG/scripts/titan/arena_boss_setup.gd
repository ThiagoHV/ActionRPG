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
var _fallback_blade: MeshInstance3D = null
var _fight_started: bool = false
var _fight_finished: bool = false
var _fight_time: float = 0.0
var _took_damage: bool = false
var _best_time: float = -1.0
var _best_no_hit: bool = false


func _ready() -> void:
	Engine.time_scale = 1.0
	if cam != null and "offset" in cam:
		cam.offset = Vector3(0.0, 12.2, 11.8)
	_load_records()
	_setup_atmosphere()
	_setup_arena_visuals()
	_setup_player_visual()
	_spawn_boss()
	_setup_hud()
	if player != null and "victory_locked" in player:
		player.victory_locked = true


func _process(delta: float) -> void:
	if _fight_started and not _fight_finished:
		_fight_time += delta
		if _hud != null:
			_hud.fight_time = _fight_time


func _unhandled_input(event: InputEvent) -> void:
	if not _fight_started:
		var start_pressed: bool = (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE)) or (event is InputEventMouseButton and event.pressed)
		if start_pressed:
			_start_fight()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		Engine.time_scale = 1.0
		get_tree().reload_current_scene()


func _start_fight() -> void:
	_fight_started = true
	_fight_time = 0.0
	_took_damage = false
	if _hud != null:
		_hud.show_title = false
		_hud.fight_time = 0.0
	if player != null and "victory_locked" in player:
		player.victory_locked = false
	if _boss != null and _boss.has_method("start_ai"):
		_boss.start_ai()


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
		sky_mat.sky_top_color = Color(0.05, 0.07, 0.16)
		sky_mat.sky_horizon_color = Color(0.46, 0.24, 0.22)
		sky_mat.ground_bottom_color = Color(0.02, 0.03, 0.06)
		sky_mat.ground_horizon_color = Color(0.18, 0.10, 0.14)
		sky.sky_material = sky_mat
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.82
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
		if phase >= 2:
			_hud.boss_name = "COLOSSO DA RUINA — DESPERTAR"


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
	var max_hp: float = 620.0
	var hp: float = 620.0
	var max_posture: float = 160.0
	var posture: float = 0.0
	var hit_radius: float = 1.95
	var is_dead: bool = false
	var phase: int = 1

	var _is_stunned: bool = false
	var _stun_timer: float = 0.0
	var _last_attack: String = ""
	var _close_time: float = 0.0
	var _far_time: float = 0.0
	var _parry_hits_taken: int = 0
	var _feint_unlocked: bool = false
	var _body_root: Node3D = null
	var _anim: AnimationPlayer = null
	var _phase2_aura: CPUParticles3D = null
	var _core_light: OmniLight3D = null
	var _dizzy_pivot: Node3D = null
	var _core_mat: StandardMaterial3D = null
	var _use_custom_model: bool = false
	var _arena_radius: float = 13.5
	var _sfx_hit: AudioStream = null

	var _ai_started: bool = false

	func _ready() -> void:
		add_to_group("titan_boss")
		_sfx_hit = load("res://assets/audio/HeavyHit.mp3") as AudioStream if ResourceLoader.exists("res://assets/audio/HeavyHit.mp3") else null
		_build_visual()
		emit_signal("hp_changed", hp, max_hp)
		emit_signal("posture_changed", posture, max_posture)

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
					inst.scale = Vector3(1.85, 1.85, 1.85)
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
		if _is_stunned:
			_stun_timer -= delta
			_dizzy_pivot.rotate_y(4.8 * delta)
			if _stun_timer <= 0.0:
				_end_stagger()
		elif player != null and not player.is_dead:
			var d := player.global_position - global_position
			d.y = 0.0
			var dist: float = d.length()
			if dist < 5.5:
				_close_time += delta
			elif dist > 9.5:
				_far_time += delta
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
		_play_fitted(ANIM_STAGGER, 2.8, 0.12)
		if _core_light != null:
			_core_light.light_color = Color(0.25, 0.92, 1.0)
		_shake(0.55)
		_spawn_sparks(global_position + Vector3(0.0, 2.5, 0.0), Color(0.35, 0.95, 1.0), 10)

	func _end_stagger() -> void:
		_is_stunned = false
		_dizzy_pivot.visible = false
		_refresh_core_color()
		_play_idle()

	func take_hit(damage: float, is_crit: bool = false) -> void:
		if is_dead:
			return
		var mult: float = 2.0 if _is_stunned else 1.0
		var final_dmg: float = damage * mult
		hp = max(0.0, hp - final_dmg)
		emit_signal("hp_changed", hp, max_hp)
		_spawn_damage_popup(final_dmg, is_crit or _is_stunned)
		_add_posture(damage * 0.48)

		if phase == 1 and hp <= max_hp * 0.5 and hp > 0.0:
			phase = 2
			if _phase2_aura != null:
				_phase2_aura.emitting = true
			emit_signal("phase_changed", 2)
			_refresh_core_color()
			_play(ANIM_PHASE2, 1.15, 0.12)
			_shake(0.65)
			_spawn_sparks(global_position + Vector3(0.0, 2.5, 0.0), Color(1.0, 0.25, 0.28), 16)

		if hp <= 0.0:
			is_dead = true
			_is_stunned = false
			if _dizzy_pivot != null:
				_dizzy_pivot.visible = false
			if _phase2_aura != null:
				_phase2_aura.emitting = false
			posture = 0.0
			emit_signal("posture_changed", posture, max_posture)
			_play(ANIM_DEATH, 1.0, 0.10)
			emit_signal("boss_died")
			_shake(0.85)
			_spawn_shockwave_ring(global_position, 14.0, Color(1.0, 0.85, 0.30))
			_spawn_sparks(global_position + Vector3(0.0, 2.5, 0.0), Color(1.0, 0.82, 0.25), 26)
			Engine.time_scale = 0.28
			get_tree().create_timer(0.35, true, false, true).timeout.connect(func():
				Engine.time_scale = 1.0
			)

	func on_parried() -> void:
		_parry_hits_taken += 1
		_spawn_sparks(global_position + Vector3(0.0, 2.2, 0.0), Color(1.0, 0.85, 0.25), 10)
		_add_posture(55.0)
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
		# IA adaptativa estilo Lycaon (Shangri-La Frontier)
		var w_slam: float = 1.0
		var w_beam: float = 1.0
		var w_meteors: float = 1.0
		var w_charge: float = 1.0

		var dist: float = 8.0
		if player != null:
			dist = Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()

		if dist < 5.5 or _close_time > 3.0:
			w_slam += 2.2
		if dist > 9.5 or _far_time > 3.0:
			w_charge += 1.8
			w_beam += 1.5
		if _parry_hits_taken >= 2:
			w_meteors += 2.0
			w_charge -= 0.4

		if _last_attack == "slam": w_slam *= 0.2
		elif _last_attack == "beam": w_beam *= 0.2
		elif _last_attack == "meteors": w_meteors *= 0.2
		elif _last_attack == "charge": w_charge *= 0.2

		_close_time *= 0.55
		_far_time *= 0.55

		var total: float = w_slam + w_beam + w_meteors + w_charge
		var roll: float = randf() * total
		if roll < w_slam:
			return "slam"
		roll -= w_slam
		if roll < w_beam:
			return "beam"
		roll -= w_beam
		if roll < w_meteors:
			return "meteors"
		return "charge"

	func _ai_loop() -> void:
		await get_tree().create_timer(1.4).timeout
		while is_inside_tree() and not is_dead:
			if _is_stunned or player == null or player.is_dead:
				await get_tree().create_timer(0.20).timeout
				continue
			var spd: float = 0.76 if phase >= 2 else 0.94
			var feint_mult: float = randf_range(1.12, 1.38) if _feint_unlocked and randf() < 0.45 else 1.0
			var chosen: String = _pick_adaptive_attack()
			_last_attack = chosen
			match chosen:
				"slam": await _attack_slam(spd * feint_mult)
				"beam":
					if phase >= 2 and randf() < 0.6:
						await _attack_cross_beams(spd)
					else:
						await _attack_beam(spd * feint_mult)
				"meteors": await _attack_meteors(spd)
				"charge": await _attack_charge(spd * feint_mult)
			_play_idle()
			await get_tree().create_timer(randf_range(0.38, 0.62) if phase >= 2 else randf_range(0.55, 0.85)).timeout

	func _attack_cross_beams(spd: float) -> void:
		var dur: float = 0.95 * spd
		_play_fitted(ANIM_CROSS, dur + 0.35)
		var base_ang: float = randf_range(0.0, PI * 0.5)
		var dirs: Array[Vector3] = [
			Vector3(cos(base_ang), 0.0, sin(base_ang)),
			Vector3(-sin(base_ang), 0.0, cos(base_ang)),
		]
		var length: float = 30.0
		var width: float = 2.4
		var bars: Array[MeshInstance3D] = []
		for d in dirs:
			bars.append(_spawn_line_telegraph(global_position, d, width, length, dur))
		await get_tree().create_timer(dur).timeout
		for b in bars:
			if is_instance_valid(b):
				b.queue_free()
		if is_dead or _is_stunned:
			return
		_shake(0.48)
		_play_sfx(_sfx_hit, 2.0)
		for d in dirs:
			_fire_boulder_projectile(global_position + Vector3(0.0, 1.4, 0.0), d, 18.0, 24.0)
			_fire_boulder_projectile(global_position + Vector3(0.0, 1.4, 0.0), -d, 18.0, 24.0)
		await get_tree().create_timer(0.42).timeout

	func _attack_slam(spd: float) -> void:
		var dur: float = 0.95 * spd
		_play_fitted(ANIM_SLAM, dur + 0.35)
		var radius: float = 6.2
		var telegraph := _spawn_circle_telegraph(global_position, radius, dur)
		await get_tree().create_timer(dur).timeout
		if is_instance_valid(telegraph):
			telegraph.queue_free()
		if is_dead or _is_stunned:
			return
		_shake(0.48)
		_play_sfx(_sfx_hit, 2.0)
		_spawn_shockwave_ring(global_position, radius, Color(1.0, 0.42, 0.18))
		_spawn_sparks(global_position + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.55, 0.18), 8)
		if player != null and not player.is_dead:
			var flat_d: float = Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
			if flat_d <= radius:
				player.receive_boss_attack(1.0, self)

		var do_outer: bool = (phase >= 2) or (_far_time > 2.2 and randf() < 0.65)
		if do_outer and not is_dead and not _is_stunned:
			await get_tree().create_timer(0.38 if phase >= 2 else 0.48).timeout
			if is_dead or _is_stunned:
				return
			_shake(0.38)
			_play_sfx(_sfx_hit, 1.0)
			_spawn_shockwave_ring(global_position, 11.0, Color(1.0, 0.18, 0.28))
			if player != null and not player.is_dead:
				var d2: float = Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
				if d2 >= 5.5 and d2 <= 11.0:
					player.receive_boss_attack(1.0, self)
		else:
			await get_tree().create_timer(0.30).timeout

	func _attack_meteors(spd: float) -> void:
		if player == null:
			return
		var dur: float = 0.98 * spd
		_play_fitted(ANIM_METEORS, dur + 0.35)
		var count: int = 7 if phase >= 2 else 5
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
			_spawn_shockwave_ring(p, 2.7, Color(1.0, 0.30, 0.20))
			_spawn_sparks(p + Vector3(0.0, 0.9, 0.0), Color(1.0, 0.55, 0.20), 5)
			if player != null and not player.is_dead:
				var d: float = Vector2(player.global_position.x - p.x, player.global_position.z - p.z).length()
				if d <= 2.6:
					player.receive_boss_attack(1.0, self)
		await get_tree().create_timer(0.30).timeout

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
		var dur: float = 0.78 * spd
		_play_fitted(ANIM_BEAM, dur + 0.35)
		var dir := player.global_position - global_position
		dir.y = 0.0
		dir = dir.normalized() if dir.length_squared() > 0.01 else Vector3.BACK
		var length: float = 20.0
		var width: float = 2.4
		# Às vezes (ou na Fase 2 / após parries) dispara leque de 3 pedras em silêncio!
		var spread_fan: bool = (phase >= 2 and randf() < 0.6) or (_parry_hits_taken >= 2 and randf() < 0.45)
		var dirs: Array[Vector3] = [dir]
		if spread_fan:
			dirs = [
				dir.rotated(Vector3.UP, deg_to_rad(-22.0)),
				dir,
				dir.rotated(Vector3.UP, deg_to_rad(22.0)),
			]
		var bars: Array[MeshInstance3D] = []
		for d in dirs:
			bars.append(_spawn_line_telegraph(global_position + d * (length * 0.5), d, width, length, dur))
		await get_tree().create_timer(dur).timeout
		for b in bars:
			if is_instance_valid(b):
				b.queue_free()
		if is_dead or _is_stunned:
			return
		_shake(0.42 if spread_fan else 0.38)
		_play_sfx(_sfx_hit, 1.5)
		var spawn_pos := global_position + dir * 1.4 + Vector3(0.0, 1.6, 0.0)
		_spawn_sparks(spawn_pos, Color(1.0, 0.62, 0.25), 8)
		for i in range(dirs.size()):
			var d: Vector3 = dirs[i]
			if i == dirs.size() - 1:
				await _fire_boulder_projectile(spawn_pos, d, length, 28.0)
			else:
				_fire_boulder_projectile(spawn_pos, d, length, 28.0)
		await get_tree().create_timer(0.18).timeout

	func _fire_boulder_projectile(origin: Vector3, dir: Vector3, max_dist: float, speed: float) -> void:
		var rock := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.95
		sm.height = 1.9
		sm.radial_segments = 8
		sm.rings = 6
		rock.mesh = sm
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(0.36, 0.30, 0.26)
		rm.roughness = 0.85
		rm.emission_enabled = true
		rm.emission = Color(1.0, 0.42, 0.14)
		rm.emission_energy_multiplier = 1.8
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
					_spawn_sparks(rock.global_position, Color(1.0, 0.52, 0.18), 10)
					player.receive_boss_attack(1.0, self)
					break
			await get_tree().process_frame
		if is_instance_valid(rock):
			_spawn_sparks(rock.global_position, Color(1.0, 0.45, 0.16), 6)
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
		if stream == null:
			return
		var base_db: float = player.master_volume_db if (player != null and "master_volume_db" in player) else -15.0
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.volume_db = base_db + vol_offset_db
		add_child(p)
		p.play()
		p.finished.connect(p.queue_free)
