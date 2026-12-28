extends Control

var show_title: bool = true
var best_time: float = -1.0
var best_no_hit: bool = false
var fight_time: float = 0.0
var is_new_record: bool = false
var last_was_no_hit: bool = false

var player_hp: float = 5.0
var player_max_hp: float = 5.0
var stamina: float = 100.0
var max_stamina: float = 100.0
var risk: float = 0.0
var risk_mult: float = 1.0
var weapon_idx: int = 0
var curse_active: bool = false
var fusion_cd: float = 0.0
var fusion_max: float = 7.5

var boss_name: String = "COLOSSO DA RUINA"
var boss_phase: int = 1
var boss_hp: float = 620.0
var boss_max_hp: float = 620.0
var boss_posture: float = 0.0
var boss_max_posture: float = 160.0

var banner_title: String = ""
var banner_sub: String = ""
var banner_color: Color = Color(1.0, 0.88, 0.55)

var _display_boss_hp: float = 620.0
var _display_stamina: float = 100.0
var _pulse: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_pulse += delta * 3.4
	_display_boss_hp = lerpf(_display_boss_hp, boss_hp, clamp(6.0 * delta, 0.0, 1.0))
	_display_stamina = lerpf(_display_stamina, stamina, clamp(12.0 * delta, 0.0, 1.0))
	queue_redraw()


func _format_time(t: float) -> String:
	var mins: int = int(t) / 60
	var secs: float = fmod(t, 60.0)
	return "%02d:%04.1f" % [mins, secs]


func _draw() -> void:
	var vp: Vector2 = get_viewport_rect().size
	if vp.x < 10.0 or vp.y < 10.0:
		return

	var font := ThemeDB.fallback_font
	var ivory := Color(0.96, 0.94, 0.89, 0.96)
	var ivory_soft := Color(0.88, 0.86, 0.80, 0.42)
	var dark := Color(0.04, 0.04, 0.07, 0.92)

	# =========================================================
	# 0. TELA TÍTULO (Estilo Hollow Knight sobre a arena viva!)
	# =========================================================
	if show_title:
		draw_rect(Rect2(0.0, 0.0, vp.x, vp.y), Color(0.02, 0.02, 0.05, 0.58), true)
		var cy: float = vp.y * 0.42
		draw_line(Vector2(vp.x * 0.24, cy - 52.0), Vector2(vp.x * 0.76, cy - 52.0), ivory_soft, 1.4)
		_draw_diamond(Vector2(vp.x * 0.5, cy - 52.0), 5.0, ivory)
		draw_string(font, Vector2(0.0, cy), _spaced("CINZAS DO COLOSSO"), HORIZONTAL_ALIGNMENT_CENTER, vp.x, 40, ivory)
		draw_line(Vector2(vp.x * 0.24, cy + 26.0), Vector2(vp.x * 0.76, cy + 26.0), ivory_soft, 1.4)

		var prompt_a: float = 0.52 + 0.45 * abs(sin(_pulse * 0.8))
		draw_string(font, Vector2(0.0, cy + 78.0), "ENTER ou Clique para Iniciar", HORIZONTAL_ALIGNMENT_CENTER, vp.x, 16, Color(1.0, 0.88, 0.58, prompt_a))

		if best_time > 0.0:
			var rec_txt: String = "MELHOR TEMPO  %s" % _format_time(best_time)
			if best_no_hit:
				rec_txt += "   ✦  SEM DANO"
			draw_string(font, Vector2(0.0, cy + 124.0), rec_txt, HORIZONTAL_ALIGNMENT_CENTER, vp.x, 13, Color(0.95, 0.82, 0.42, 0.88))
		return

	var accent: Color = Color(1.0, 0.24, 0.30) if curse_active else (Color(0.30, 0.92, 1.0) if fusion_cd <= 0.05 else Color(0.40, 0.54, 0.72))

	# =========================================================
	# 1. ORBE DE ALMA (Soul Vessel estilo Hollow Knight)
	# =========================================================
	var orb_c := Vector2(66.0, 62.0)
	var orb_r: float = 33.0
	var fill_r: float = clamp(1.0 - (fusion_cd / max(fusion_max, 0.01)), 0.0, 1.0)

	draw_circle(orb_c + Vector2(0.0, 3.0), orb_r + 11.0, Color(0.0, 0.0, 0.0, 0.45))
	draw_circle(orb_c, orb_r + 2.0, dark)

	var steps: int = 24
	for i in range(steps):
		var frac: float = float(i) / float(steps)
		if frac > fill_r:
			break
		var y_off: float = orb_r - frac * (orb_r * 2.0)
		var hw: float = sqrt(max(0.0, orb_r * orb_r - y_off * y_off)) - 2.0
		if hw > 0.5:
			var lc := accent
			lc.a = 0.85 if fill_r >= 0.99 else 0.55
			draw_line(Vector2(orb_c.x - hw, orb_c.y + y_off), Vector2(orb_c.x + hw, orb_c.y + y_off), lc, 3.4)

	draw_arc(orb_c + Vector2(-4.0, -4.0), orb_r * 0.62, deg_to_rad(205), deg_to_rad(268), 14, Color(1, 1, 1, 0.36), 2.4, true)
	var ring_w: float = 2.6 + (sin(_pulse) * 0.5 if fill_r >= 0.99 else 0.0)
	draw_arc(orb_c, orb_r + 2.0, 0.0, TAU, 48, ivory, ring_w, true)
	draw_arc(orb_c, orb_r + 7.5, 0.0, TAU, 48, ivory_soft, 1.3, true)

	var fy: float = 36.0
	draw_line(Vector2(101.0, fy), Vector2(316.0, fy), ivory, 2.0, true)
	draw_line(Vector2(101.0, fy + 44.0), Vector2(288.0, fy + 44.0), ivory_soft, 1.2, true)
	_draw_diamond(Vector2(322.0, fy), 5.0, ivory)
	_draw_diamond(Vector2(292.0, fy + 44.0), 3.0, ivory_soft)

	if fill_r >= 0.99:
		draw_string(font, orb_c + Vector2(-6.0, 6.0), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.96))
	else:
		draw_string(font, orb_c + Vector2(-6.0, 6.0), "%.0f" % ceil(fusion_cd), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ivory)

	# =========================================================
	# 2. MÁSCARAS DE VIDA
	# =========================================================
	var mask_total: int = int(player_max_hp)
	var alive: int = int(ceil(player_hp))
	for i in range(mask_total):
		var mc := Vector2(128.0 + i * 38.0, 58.0)
		_draw_mask(mc, i < alive, ivory, ivory_soft, dark)

	# =========================================================
	# 3. ESTAMINA
	# =========================================================
	var sx: float = 112.0
	var sy: float = 92.0
	var sw: float = 186.0
	var sr: float = clamp(_display_stamina / max(max_stamina, 0.01), 0.0, 1.0)
	draw_line(Vector2(sx, sy), Vector2(sx + sw, sy), Color(1, 1, 1, 0.16), 4.0)
	draw_line(Vector2(sx, sy), Vector2(sx + sw * sr, sy), Color(0.86, 0.96, 0.92, 0.95), 4.0)
	_draw_diamond(Vector2(sx - 5.0, sy), 3.5, ivory)
	_draw_diamond(Vector2(sx + sw + 5.0, sy), 3.5, ivory)

	# =========================================================
	# 4. CRONÔMETRO DISCRETO (topo direito)
	# =========================================================
	draw_string(font, Vector2(vp.x - 160.0, 42.0), _format_time(fight_time), HORIZONTAL_ALIGNMENT_RIGHT, 132.0, 18, Color(0.95, 0.94, 0.89, 0.85))
	if best_time > 0.0:
		draw_string(font, Vector2(vp.x - 160.0, 62.0), "BEST %s" % _format_time(best_time), HORIZONTAL_ALIGNMENT_RIGHT, 132.0, 11, Color(1.0, 0.84, 0.42, 0.72))

	# =========================================================
	# 5. ARMA / RISCO / MALDIÇÃO
	# =========================================================
	var w_txt: String = "2  ESPADAO" if weapon_idx == 1 else "1  ADAGA"
	var w_col: Color = Color(1.0, 0.78, 0.34) if weapon_idx == 1 else Color(0.60, 0.92, 1.0)
	draw_string(font, Vector2(36.0, 122.0), w_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, w_col)

	if risk_mult > 1.0:
		var r_col: Color = Color(1.0, 0.30, 0.30) if risk_mult >= 2.0 else Color(1.0, 0.80, 0.32)
		var r_txt: String = "OVERDRIVE 2.5x" if risk_mult >= 2.5 else "%.2fx" % risk_mult
		draw_string(font, Vector2(126.0, 122.0), r_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, r_col)

	if curse_active:
		var cp := Vector2(36.0, 142.0)
		_draw_diamond(cp + Vector2(5.0, -4.0), 4.5, Color(1.0, 0.22, 0.28, 0.80 + 0.20 * sin(_pulse)))
		draw_string(font, cp + Vector2(15.0, 0.0), "MALDICAO", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.34, 0.38))

	# =========================================================
	# 6. BARRA DO CHEFE
	# =========================================================
	var bw: float = min(660.0, vp.x * 0.58)
	var bx: float = (vp.x - bw) * 0.5
	var by: float = vp.y - 54.0

	var title_txt: String = _spaced(boss_name)
	var title_col: Color = Color(1.0, 0.34, 0.36) if boss_phase >= 2 else ivory
	draw_string(font, Vector2(bx, by - 12.0), title_txt, HORIZONTAL_ALIGNMENT_CENTER, bw, 16, title_col)

	draw_rect(Rect2(bx, by, bw, 10.0), Color(0.03, 0.03, 0.06, 0.90), true)
	var trail_r: float = clamp(_display_boss_hp / max(boss_max_hp, 0.01), 0.0, 1.0)
	draw_rect(Rect2(bx + 1.0, by + 1.0, (bw - 2.0) * trail_r, 8.0), Color(1.0, 0.86, 0.62, 0.65), true)
	var hp_r: float = clamp(boss_hp / max(boss_max_hp, 0.01), 0.0, 1.0)
	draw_rect(Rect2(bx + 1.0, by + 1.0, (bw - 2.0) * hp_r, 8.0), Color(0.84, 0.18, 0.24, 0.97), true)
	draw_rect(Rect2(bx, by, bw, 10.0), Color(0.95, 0.94, 0.89, 0.72), false, 1.3)
	_draw_diamond(Vector2(bx - 7.0, by + 5.0), 5.5, ivory)
	_draw_diamond(Vector2(bx + bw + 7.0, by + 5.0), 5.5, ivory)

	var py: float = by + 16.0
	var p_r: float = clamp(boss_posture / max(boss_max_posture, 0.01), 0.0, 1.0)
	draw_line(Vector2(bx + 44.0, py), Vector2(bx + bw - 44.0, py), Color(1, 1, 1, 0.15), 2.5)
	if p_r > 0.01:
		var mid: float = bx + bw * 0.5
		var half_len: float = (bw * 0.5 - 44.0) * p_r
		draw_line(Vector2(mid - half_len, py), Vector2(mid + half_len, py), Color(1.0, 0.84, 0.28, 0.95), 3.0)

	# =========================================================
	# 7. BANNER VITÓRIA / DERROTA
	# =========================================================
	if banner_title != "":
		var bh: float = 152.0
		var top: float = vp.y * 0.5 - bh * 0.5
		draw_rect(Rect2(0.0, top, vp.x, bh), Color(0.02, 0.02, 0.04, 0.78), true)
		draw_line(Vector2(vp.x * 0.16, top), Vector2(vp.x * 0.84, top), Color(banner_color.r, banner_color.g, banner_color.b, 0.80), 1.6)
		draw_line(Vector2(vp.x * 0.16, top + bh), Vector2(vp.x * 0.84, top + bh), Color(banner_color.r, banner_color.g, banner_color.b, 0.80), 1.6)
		draw_string(font, Vector2(0.0, top + 66.0), _spaced(banner_title), HORIZONTAL_ALIGNMENT_CENTER, vp.x, 40, banner_color)
		if banner_sub != "":
			draw_string(font, Vector2(0.0, top + 104.0), banner_sub, HORIZONTAL_ALIGNMENT_CENTER, vp.x, 14, Color(0.95, 0.94, 0.89, 0.88))
		if is_new_record:
			draw_string(font, Vector2(0.0, top + 128.0), "✦ NOVO RECORDE ✦", HORIZONTAL_ALIGNMENT_CENTER, vp.x, 13, Color(1.0, 0.84, 0.30))


func _draw_mask(c: Vector2, filled: bool, ivory: Color, dim: Color, dark: Color) -> void:
	var pts := PackedVector2Array([
		c + Vector2(0.0, -14.0),
		c + Vector2(10.0, -7.0),
		c + Vector2(9.0, 8.0),
		c + Vector2(0.0, 14.0),
		c + Vector2(-9.0, 8.0),
		c + Vector2(-10.0, -7.0),
	])
	if filled:
		var sh_pts := PackedVector2Array()
		for p in pts:
			sh_pts.append(p + Vector2(0.0, 2.0))
		draw_colored_polygon(sh_pts, Color(0, 0, 0, 0.45))
		draw_colored_polygon(pts, ivory)
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.22, 0.21, 0.19, 0.75), 1.2, true)
		draw_circle(c + Vector2(-3.8, -1.0), 2.3, dark)
		draw_circle(c + Vector2(3.8, -1.0), 2.3, dark)
	else:
		draw_colored_polygon(pts, Color(0.05, 0.05, 0.09, 0.48))
		draw_polyline(pts + PackedVector2Array([pts[0]]), dim, 1.4, true)


func _draw_diamond(c: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0.0, -r),
		c + Vector2(r, 0.0),
		c + Vector2(0.0, r),
		c + Vector2(-r, 0.0),
	]), col)


func _spaced(s: String) -> String:
	var out: String = ""
	for i in range(s.length()):
		out += s[i]
		if i < s.length() - 1:
			out += " "
	return out
