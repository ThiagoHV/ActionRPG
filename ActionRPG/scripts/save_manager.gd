extends Node

const SAVE_PATH: String = "user://savegame.json"
const BACKUP_PATH: String = "user://savegame.json.bak"
const SAVE_VERSION: int = 1

@export var player: CharacterBody3D
@export var load_cooldown: float = 5.0

var _load_cooldown_timer: float = 0.0


func _process(delta: float) -> void:
	if _load_cooldown_timer > 0.0:
		_load_cooldown_timer -= delta


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("save_game"):
		save_game()
	elif event.is_action_pressed("load_game"):
		load_game()


func save_game() -> void:
	if player == null:
		push_warning("[SAVE] Player nao atribuido no Inspector!")
		return

	var fusion_curse := player.get_node_or_null("FusionCurseSystem")
	var health := player.get_node_or_null("HealthComponent")

	var weapon_id: String = "light"
	if player.current_weapon != null and player.current_weapon == player.weapon_heavy:
		weapon_id = "heavy"

	var data: Dictionary = {
		"save_version": SAVE_VERSION,
		"player_pos": {
			"x": player.global_position.x,
			"y": player.global_position.y,
			"z": player.global_position.z,
		},
		"player_hp": health.current_hp if health != null else 100.0,
		"weapon": weapon_id,
		"evolution": {
			"evolved": player._evolved,
			"name": player._evolution_name,
			"attack_uses": player._attack_uses,
			"parry_uses": player._parry_uses,
			"bonus_parry_window": player._bonus_parry_window,
			"posture_bonus_mult": player._posture_bonus_mult,
		},
		"curse_active": fusion_curse.curse_active if fusion_curse != null else false,
	}

	_backup_existing_save()

	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("[SAVE] Falha ao abrir arquivo para salvar!")
		return

	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	print("[SAVE] Jogo salvo com sucesso! (v", SAVE_VERSION, ") -> ", SAVE_PATH)


func load_game() -> void:
	if player == null:
		push_warning("[LOAD] Player nao atribuido no Inspector!")
		return

	if _load_cooldown_timer > 0.0:
		print("[LOAD] Aguarde %.1fs para carregar novamente!" % _load_cooldown_timer)
		return

	var data: Variant = _read_json(SAVE_PATH)
	if data == null:
		push_warning("[LOAD] Save principal ausente ou corrompido. Tentando backup .bak...")
		data = _read_json(BACKUP_PATH)

	if data == null or not (data is Dictionary):
		push_warning("[LOAD] Nenhum save valido encontrado.")
		return

	if int(data.get("save_version", 0)) != SAVE_VERSION:
		push_warning("[LOAD] Versao de save diferente — tentando aplicar campos compativeis.")

	_load_cooldown_timer = load_cooldown

	# 1. Posição do jogador
	if data.has("player_pos"):
		var pos: Dictionary = data["player_pos"]
		player.global_position = Vector3(float(pos["x"]), float(pos["y"]), float(pos["z"]))

	# 2. Vida
	var health := player.get_node_or_null("HealthComponent")
	if health != null and data.has("player_hp"):
		health.current_hp = clamp(float(data["player_hp"]), 0.0, health.max_hp)
		health.health_changed.emit(health.current_hp, health.max_hp)

	# 3. Anti-exploit: sempre zera Risco e Estamina ao dar load!
	var risk := player.get_node_or_null("RiskComponent")
	if risk != null:
		risk.reset_risk()

	var stamina := player.get_node_or_null("StaminaComponent")
	if stamina != null:
		stamina.current_stamina = 0.0
		stamina._regen_timer = stamina.regen_delay
		stamina.stamina_changed.emit(0.0, stamina.max_stamina)

	# 4. Evolução da arma
	if data.has("evolution"):
		var ev: Dictionary = data["evolution"]
		player._evolved = bool(ev.get("evolved", false))
		player._evolution_name = str(ev.get("name", ""))
		player._attack_uses = int(ev.get("attack_uses", 0))
		player._parry_uses = int(ev.get("parry_uses", 0))
		player._bonus_parry_window = float(ev.get("bonus_parry_window", 0.0))
		player._posture_bonus_mult = float(ev.get("posture_bonus_mult", 1.0))

	# 5. Arma equipada
	var weapon_id: String = str(data.get("weapon", "light"))
	if weapon_id == "heavy" and player.weapon_heavy != null:
		player.equip_weapon(player.weapon_heavy)
	elif player.weapon_light != null:
		player.equip_weapon(player.weapon_light)

	# 6. Maldição
	var fusion_curse := player.get_node_or_null("FusionCurseSystem")
	if fusion_curse != null and data.has("curse_active"):
		fusion_curse.curse_active = bool(data["curse_active"])
		fusion_curse._update_curse_visual()

	print("[LOAD] Carregado! Risk e Stamina zerados (anti-exploit).")


func _backup_existing_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var old_file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if old_file == null:
		return
	var old_content: String = old_file.get_as_text()
	old_file.close()

	var bak_file := FileAccess.open(BACKUP_PATH, FileAccess.WRITE)
	if bak_file != null:
		bak_file.store_string(old_content)
		bak_file.close()


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text: String = file.get_as_text()
	file.close()
	return JSON.parse_string(text)
