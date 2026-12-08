extends Control

signal slot_clicked(slot: Dictionary)
signal organ_hovered(organ_id: String)

var zoom: float = 1.0
var pan: Vector2 = Vector2.ZERO
var _dragging_pan: bool = false
var _moved_pan: bool = false
var _drag_start: Vector2 = Vector2.ZERO
var _drag_last: Vector2 = Vector2.ZERO

var _pulse_active: bool = false
var _pulse_timer: float = 0.0
var _hover_slot: Dictionary = {}
var _drag_hover_slot: Dictionary = {}
var _cached_r: float = 20.0
var _cached_rh: float = 60.0
var _font: Font

var _bg_veins: Array[Array] = []
var _bg_cells: Array[Dictionary] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_font = UITheme.get_app_font()
	_gen_bg()

func _gen_bg() -> void:
	var sd := 11
	var rn := func() -> float:
		sd = (sd * 16807) % 2147483647
		return float(sd) / 2147483647.0
	for i in range(14):
		var pts: Array[Vector2] = []
		var px: float = float(rn.call()) * 640.0
		var py: float = 48.0 + float(rn.call()) * 300.0
		pts.append(Vector2(px, py))
		for k in range(3):
			var nx: float = px + (float(rn.call()) - 0.5) * 110.0
			var ny: float = py + (float(rn.call()) - 0.5) * 70.0
			pts.append(Vector2(nx, ny))
			px = nx
			py = ny
		_bg_veins.append(pts)
	for i in range(24):
		_bg_cells.append({
			"x": float(rn.call()) * 640.0,
			"y": 45.0 + float(rn.call()) * 305.0,
			"r": 8.0 + float(rn.call()) * 16.0
		})

func reset_view() -> void:
	zoom = 1.0
	pan = Vector2.ZERO
	queue_redraw()

func zoom_at(factor: float, fx: float = 0.5, fy: float = 0.5) -> void:
	var vw := 640.0 / zoom
	var vh := _logical_h()
	var px := pan.x + fx * vw
	var py := pan.y + fy * vh
	zoom = clampf(zoom * factor, 1.0, 3.5)
	pan.x = px - fx * (640.0 / zoom)
	pan.y = py - fy * _logical_h()
	_clamp_pan()
	queue_redraw()

func trigger_pulse() -> void:
	_pulse_active = true
	_pulse_timer = 0.24
	queue_redraw()

func _logical_h() -> float:
	var asp := size.y / maxf(1.0, size.x)
	return (640.0 / zoom) * asp

func _clamp_pan() -> void:
	zoom = clampf(zoom, 1.0, 3.5)
	var vw := 640.0 / zoom
	var vh := _logical_h()
	pan.x = clampf(pan.x, 0.0, maxf(0.0, 640.0 - vw))
	pan.y = clampf(pan.y, minf(0.0, 360.0 - vh), maxf(0.0, 360.0 - vh))

func _screen_to_graph(lp: Vector2) -> Vector2:
	var vw := 640.0 / zoom
	var vh := _logical_h()
	return Vector2(pan.x + (lp.x / maxf(1.0, size.x)) * vw, pan.y + (lp.y / maxf(1.0, size.y)) * vh)

func _process(delta: float) -> void:
	if _pulse_active:
		_pulse_timer -= delta
		if _pulse_timer <= 0.0:
			_pulse_active = false
	if GameState.ts >= 0 and visible:
		queue_redraw()

func _hit_slot(gp: Vector2) -> Dictionary:
	if GameState.ts < 0 or GameState.ts >= GameState.tw.size():
		return {}
	var t := GameState.tw[GameState.ts]
	var sp_rect := Rect2(Vector2(0, 143), Vector2(96, 84))
	if sp_rect.has_point(gp):
		return {"k": "sp"}
	if gp.distance_to(Vector2(170, 185)) <= 36.0:
		return {"k": "w"}
	var flat := GameState.fl(t)
	for i in range(flat.size()):
		var n: Dictionary = flat[i]["n"]
		var npos := Vector2(float(n.get("x", -99)), float(n.get("py", -99)))
		if gp.distance_to(npos) <= _cached_r * 1.15:
			return {"k": "i", "i": i}
	return {}

func _slot_organ_id(slot: Dictionary) -> String:
	if slot.is_empty() or GameState.ts < 0 or GameState.ts >= GameState.tw.size():
		return ""
	var t := GameState.tw[GameState.ts]
	if slot["k"] == "w":
		return str(t["wp"]) if t.get("wp") != null else ""
	if slot["k"] == "i":
		var flat := GameState.fl(t)
		var idx := int(slot["i"])
		if idx >= 0 and idx < flat.size() and flat[idx]["o"] != null:
			return str(flat[idx]["o"])
	return ""

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var gp := _screen_to_graph(mm.position)
		var hs := _hit_slot(gp)
		if hs != _hover_slot:
			_hover_slot = hs
			var oid := _slot_organ_id(hs)
			organ_hovered.emit(oid)
		if _dragging_pan and zoom > 1.0:
			if _moved_pan or mm.position.distance_to(_drag_start) > 6.0:
				_moved_pan = true
				var d := mm.position - _drag_last
				pan.x -= d.x / maxf(1.0, size.x) * (640.0 / zoom)
				pan.y -= d.y / maxf(1.0, size.y) * _logical_h()
				_clamp_pan()
		_drag_last = mm.position
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_at(1.2, mb.position.x / maxf(1.0, size.x), mb.position.y / maxf(1.0, size.y))
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_at(1.0 / 1.2, mb.position.x / maxf(1.0, size.x), mb.position.y / maxf(1.0, size.y))
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging_pan = true
				_moved_pan = false
				_drag_start = mb.position
				_drag_last = mb.position
			else:
				_dragging_pan = false
				if not _moved_pan:
					var gp := _screen_to_graph(mb.position)
					var hs := _hit_slot(gp)
					if not hs.is_empty():
						slot_clicked.emit(hs)
				_moved_pan = false

func _get_drag_data(at_position: Vector2) -> Variant:
	var gp := _screen_to_graph(at_position)
	var hs := _hit_slot(gp)
	if hs.is_empty() or hs["k"] == "sp":
		return null
	var oid := _slot_organ_id(hs)
	if oid.is_empty():
		return null
	SoundFX.pick()
	var prev := TextureRect.new()
	prev.texture = GameData.get_organ_texture(oid)
	prev.custom_minimum_size = Vector2(48, 48)
	prev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	set_drag_preview(prev)
	return {"src": "node", "k": hs["k"], "i": int(hs.get("i", -1)), "id": oid}

func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		_drag_hover_slot = {}
		return false
	var gp := _screen_to_graph(at_position)
	var hs := _hit_slot(gp)
	if hs.is_empty() or hs["k"] == "sp":
		_drag_hover_slot = {}
		return false
	_drag_hover_slot = hs
	return true

func _drop_data(at_position: Vector2, data: Variant) -> void:
	_drag_hover_slot = {}
	if typeof(data) != TYPE_DICTIONARY or GameState.ts < 0:
		return
	var gp := _screen_to_graph(at_position)
	var hs := _hit_slot(gp)
	if hs.is_empty() or hs["k"] == "sp":
		return
	var d: Dictionary = data
	if d.get("src") == "inv":
		var id := str(d["id"])
		if hs["k"] == "w" and int(GameData.O[id].get("w", 0)) != 1:
			GameState.say("В слот оружия — только оружие.")
			return
		GameState.put_in_slot(GameState.ts, hs, id)
	elif d.get("src") == "node":
		GameState.move_slot(GameState.ts, {"k": d["k"], "i": int(d.get("i", -1))}, hs)

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover_slot = {}
		_drag_hover_slot = {}
		organ_hovered.emit("")

func _draw_bezier_vessel(a: Vector2, b: Vector2, col: Color, width: float, pulse_delay: float, is_hot: bool, T: float) -> void:
	var c1 := Vector2((a.x + b.x) * 0.5, a.y)
	var c2 := Vector2((a.x + b.x) * 0.5, b.y)
	var pts := PackedVector2Array()
	var steps := 16
	for i in range(steps + 1):
		var u := float(i) / float(steps)
		var p := (1.0 - u) * (1.0 - u) * (1.0 - u) * a + 3.0 * (1.0 - u) * (1.0 - u) * u * c1 + 3.0 * (1.0 - u) * u * u * c2 + u * u * u * b
		pts.append(p)
	draw_polyline(pts, Color(0.15, 0.02, 0.06, 0.9), 11.5, true)
	draw_polyline(pts, Color("#ffe580") if is_hot else col, 7.2 if is_hot else width, true)
	draw_polyline(pts, Color(1.0, 0.61, 0.75, 0.55), 1.8, true)
	# Animated flowing impulse dot
	var pu := fmod(T * 0.85 + pulse_delay, 1.0)
	if pu < 0.0:
		pu += 1.0
	var ppos := (1.0 - pu) * (1.0 - pu) * (1.0 - pu) * a + 3.0 * (1.0 - pu) * (1.0 - pu) * pu * c1 + 3.0 * (1.0 - pu) * pu * pu * c2 + pu * pu * pu * b
	draw_circle(ppos, 2.5, Color.WHITE if is_hot else Color("#ffe580"))

func _draw_diamond(center: Vector2, r: float, fill: Color, stroke: Color, sw: float = 3.0, dashed: bool = false) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0, -r * 1.35),
		center + Vector2(r * 1.35, 0),
		center + Vector2(0, r * 1.35),
		center + Vector2(-r * 1.35, 0)
	])
	draw_colored_polygon(pts, fill)
	var ring := PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
	if dashed:
		for i in range(4):
			var p0 := ring[i]
			var p1 := ring[i + 1]
			draw_line(p0, p0.lerp(p1, 0.42), stroke, sw, true)
			draw_line(p0.lerp(p1, 0.58), p1, stroke, sw, true)
	else:
		draw_polyline(ring, stroke, sw, true)

func _draw() -> void:
	var T := Time.get_ticks_msec() / 1000.0
	var vw := 640.0 / zoom
	var vh := _logical_h()
	var sx := size.x / vw
	var sy := size.y / vh

	# Fleshy BioWeaver background
	draw_rect(Rect2(Vector2.ZERO, size), Color("#260610"))
	draw_set_transform(-pan * Vector2(sx, sy), 0.0, Vector2(sx, sy))

	draw_circle(Vector2(320, 180), 280.0, Color(0.32, 0.08, 0.15, 0.5))
	draw_circle(Vector2(320, 180), 170.0, Color(0.55, 0.13, 0.25, 0.28))

	for v in _bg_veins:
		for i in range(1, v.size()):
			draw_line(v[i - 1], v[i], Color(0.62, 0.16, 0.29, 0.24), 1.6, true)
	for c in _bg_cells:
		var cp := Vector2(c["x"], c["y"])
		var cr: float = c["r"]
		draw_circle(cp, cr, Color(0.48, 0.11, 0.22, 0.16))
		draw_circle(cp, cr * 0.28, Color(0.22, 0.04, 0.09, 0.28))

	# Top purple canopy
	draw_rect(Rect2(-40, -40, 720, 82), Color("#2d1154"))
	draw_line(Vector2(-40, 42), Vector2(680, 42), Color("#a675e8"), 2.0)

	if GameState.ts < 0 or GameState.ts >= GameState.tw.size():
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	var t := GameState.tw[GameState.ts]
	var lay_info := GameState.lay(t, false)
	var rh := float(lay_info["rh"])
	_cached_rh = rh
	var flat := GameState.fl(t)
	var r := clampf(minf(rh * 0.4, float(t.get("dx", 95.0)) * 0.42), 8.0, 26.0)
	_cached_r = r

	var SP := Vector2(45, 185)
	var WP := Vector2(170, 185)

	# Core halo
	var halo_s := 1.0 + sin(T * 1.6) * 0.08
	draw_circle(WP, 115.0 * halo_s, Color(1.0, 0.31, 0.55, 0.14))
	draw_circle(WP, 68.0 * halo_s, Color(0.54, 0.24, 1.0, 0.12))

	var ok_arr: Array = t.get("ok", [])
	var ft_arr: Array = t.get("ft", [])

	# Nerve vessels
	_draw_bezier_vessel(SP, WP, Color("#de3b75"), 5.6, 0.0, _pulse_active and t.get("sp") != null, T)
	for i in range(flat.size()):
		var d: Dictionary = flat[i]
		var p_idx := int(d["p"])
		var pn := WP if p_idx < 0 else Vector2(float(flat[p_idx]["n"]["x"]), float(flat[p_idx]["n"]["py"]))
		var np := Vector2(float(d["n"]["x"]), float(d["n"]["py"]))
		var is_hot: bool = _pulse_active and i < ok_arr.size() and bool(ok_arr[i])
		_draw_bezier_vessel(pn, np, Color("#de3b75"), 5.6, float(i + 1) * 0.29, is_hot, T)

	# Synergy dashed curves
	for i in range(flat.size()):
		var d: Dictionary = flat[i]
		if d["o"] != null and t.get("wp") != null and GameData.SYN.has(str(t["wp"]) + str(d["o"])):
			var np := Vector2(float(d["n"]["x"]), float(d["n"]["py"]))
			var mid := Vector2(230.0, (np.y + 185.0) * 0.5 + (35.0 if i % 2 == 1 else -35.0))
			var is_hot: bool = _pulse_active and i < ft_arr.size() and bool(ft_arr[i])
			var scol := Color.WHITE if is_hot else Color("#ffd34d")
			draw_line(np, mid, scol, 3.8 if is_hot else 2.2, true)
			draw_line(mid, WP, scol, 3.8 if is_hot else 2.2, true)

	# Spinal Cord Pad
	var q_sp = t.get("sp")
	var sp_breath := 1.0 + sin(T * 2.0) * 0.03
	var sp_rect := Rect2(Vector2(6, 149), Vector2(84, 72))
	draw_rect(Rect2(Vector2(2, 145), Vector2(92, 80)), Color("#4f1227"))
	draw_rect(sp_rect, Color("#cba064") if q_sp != null else Color("#360d1f"))
	draw_rect(sp_rect, Color("#ffe08a") if q_sp != null else Color("#b84a72"), false, 2.5)
	if q_sp != null:
		for ly in [169.0, 184.0, 199.0]:
			draw_line(Vector2(12, ly), Vector2(84, ly), Color(0.48, 0.3, 0.11, 0.32), 1.0)
		var lv_s := (" +%d" % int(q_sp["lv"])) if int(q_sp.get("lv", 0)) > 0 else ""
		draw_string(_font, Vector2(10, 164), "Спинной" + lv_s, HORIZONTAL_ALIGNMENT_CENTER, 76, 9, Color("#2b1605"))
		draw_string(_font, Vector2(10, 179), "Урон " + str(q_sp["dmg"]), HORIZONTAL_ALIGNMENT_CENTER, 76, 9, Color("#2b1605"))
		draw_string(_font, Vector2(10, 194), "Темп %s с" % str(q_sp["rate"]), HORIZONTAL_ALIGNMENT_CENTER, 76, 9, Color("#2b1605"))
		draw_string(_font, Vector2(10, 209), "Дальн. " + str(q_sp["range"]), HORIZONTAL_ALIGNMENT_CENTER, 76, 9, Color("#2b1605"))
	else:
		draw_string(_font, Vector2(8, 182), "＋ вставь", HORIZONTAL_ALIGNMENT_CENTER, 80, 10, Color("#ffc2d8"))
		draw_string(_font, Vector2(8, 197), "спинной мозг", HORIZONTAL_ALIGNMENT_CENTER, 80, 9, Color("#ffc2d8"))

	# Weapon Core Socket
	var wp_id = t.get("wp")
	var wp_o: Dictionary = GameData.O[str(wp_id)] if wp_id != null else {}
	var wp_hov: bool = (_hover_slot.get("k") == "w") or (_drag_hover_slot.get("k") == "w")
	var wp_hot: bool = _pulse_active and wp_id != null
	draw_circle(WP, 38.0, Color("#541126"))
	draw_arc(WP, 38.0, 0.0, TAU, 24, Color("#22040e"), 2.2, true)
	draw_arc(WP, 35.0, 0.0, TAU, 24, Color("#ffd34d") if (wp_hov or wp_hot) else (Color("#6eff9a") if wp_id != null else Color("#d9628d")), 2.2, true)
	var wp_fill := Color("#fff3b0") if (wp_hov or wp_hot) else (Color("#2c1222") if wp_id != null else Color("#380d20"))
	var wp_stroke := Color("#ffd34d") if (wp_hov or wp_hot) else (GameData.rarity_color(str(wp_id)) if wp_id != null else Color("#a64268"))
	draw_circle(WP, 29.0, wp_fill)
	draw_arc(WP, 29.0, 0.0, TAU, 24, wp_stroke, 3.2, true)
	if wp_id != null:
		var wtex := GameData.get_organ_texture(str(wp_id))
		if wtex != null:
			draw_texture_rect(wtex, Rect2(WP - Vector2(24, 24), Vector2(48, 48)), false)
	else:
		draw_string(_font, WP + Vector2(-8, 8), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#f0b3cc"))
	draw_string(_font, Vector2(WP.x - 45, WP.y + 48), str(wp_o["n"]) if wp_id != null else "оружие", HORIZONTAL_ALIGNMENT_CENTER, 90, 10, Color("#ffe0eb"))

	# Chain probability calculation
	var cp: Array[float] = []
	for i in range(flat.size()):
		var d: Dictionary = flat[i]
		var oid = d["o"]
		var p_idx := int(d["p"])
		var pr := minf(1.0, float(GameData.O[str(oid)]["p"]) + float(t.get("ab", 0.0)) + GameState.pk_v("prb")) if oid != null else 0.0
		var pp := 1.0 if p_idx < 0 else cp[p_idx]
		var gg := false
		if p_idx >= 0 and flat[p_idx]["o"] != null:
			var po := str(flat[p_idx]["o"])
			gg = (po == "N" or po == "d")
		cp.append((pp * (1.0 if gg else pr)) if oid != null else 0.0)

	# Organ Nodes
	var t_dis: Dictionary = t.get("dis", {})
	for i in range(flat.size()):
		var d: Dictionary = flat[i]
		var oid = d["o"]
		var pos := Vector2(float(d["n"]["x"]), float(d["n"]["py"]))
		var dis := float(t_dis.get(i, 0.0)) > 0.0
		var par: bool = int(d["p"]) < 0 or flat[int(d["p"])]["o"] != null
		var rc := GameData.rarity_color(str(oid)) if oid != null else Color("#9c3e62")
		var is_hov: bool = (_hover_slot.get("k") == "i" and int(_hover_slot.get("i", -1)) == i) or (_drag_hover_slot.get("k") == "i" and int(_drag_hover_slot.get("i", -1)) == i)
		var is_hot: bool = _pulse_active and i < ft_arr.size() and bool(ft_arr[i])

		# Fleshy tissue pad
		draw_circle(pos, r * 1.26, Color("#541126"))
		draw_arc(pos, r * 1.26, 0.0, TAU, 20, Color("#22040e"), 2.2, true)
		draw_arc(pos, r * 0.92, 0.0, TAU, 20, Color(0.65, 0.19, 0.34, 0.6), 1.4, true)

		var nfill := Color("#fff3b0") if (is_hov or is_hot) else (Color("#2c1222") if oid != null else Color("#3d0f24"))
		var nstroke := Color("#ff3355") if dis else (Color("#ffd34d") if (is_hov or is_hot) else rc)
		_draw_diamond(pos, r * 0.8, nfill, nstroke, 4.2 if (is_hov or is_hot) else 3.0, not par)

		if oid != null:
			var otex := GameData.get_organ_texture(str(oid))
			if otex != null:
				var osc := 1.0 + sin(T * 3.7 + float(i) * 0.7) * 0.04
				var osz := r * 1.65 * osc
				var mod_c := Color(1, 1, 1, 0.5) if dis else Color.WHITE
				draw_texture_rect(otex, Rect2(pos - Vector2(osz * 0.5, osz * 0.5), Vector2(osz, osz)), false, mod_c)
			if dis:
				draw_string(_font, pos + Vector2(-7, 5), "🚫", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#ff4d6d"))
			if zoom >= 1.6 or (rh >= 52.0 and float(t.get("dx", 95.0)) >= 80.0):
				var o_d: Dictionary = GameData.O[str(oid)]
				var prob_txt := "аура" if GameData.SU.has(str(oid)) else ("%d%%" % mini(100, int(round((float(o_d["p"]) + float(t.get("ab", 0.0)) + GameState.pk_v("prb")) * 100.0))))
				var ch_txt := (" · цепь %d%%" % int(round(cp[i] * 100.0))) if int(d["p"]) >= 0 else ""
				var lbl := ("%s%s %s%s%s" % ["⚔ " if int(o_d.get("w", 0)) == 1 else "", str(o_d["n"]), prob_txt, ch_txt, (" ×%d" % int(o_d["r"])) if int(o_d["r"]) > 1 else ""])
				draw_string(_font, Vector2(pos.x - 65, pos.y + r + 15), lbl, HORIZONTAL_ALIGNMENT_CENTER, 130, 9, Color("#ffe0eb"))
			if wp_id != null and GameData.SYN.has(str(wp_id) + str(oid)):
				draw_string(_font, pos + Vector2(r * 0.65, -r * 0.52), "✦", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ffd34d"))
		else:
			_draw_diamond(pos, r * 0.45, Color("#220612"), Color("#782a48"), 1.2)
			draw_string(_font, pos + Vector2(-4, r * 0.25), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, int(clampf(r * 0.72, 10.0, 18.0)), Color("#e8a8c4"))

	# Selection brackets
	if GameState.pk != null:
		var pk: Dictionary = GameState.pk
		if pk["k"] == "sp":
			draw_rect(Rect2(Vector2(0, 143), Vector2(96, 84)), Color.WHITE, false, 3.0)
		else:
			var cx := WP.x
			var cy := WP.y
			var R := 38.0 * 1.1
			if pk["k"] == "i":
				var idx := int(pk["i"])
				if idx >= 0 and idx < flat.size():
					cx = float(flat[idx]["n"]["x"])
					cy = float(flat[idx]["n"]["py"])
					R = (r + 9.0) * 1.1
			var L := R * 0.5
			for sg in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var corner := Vector2(cx + sg.x * R, cy + sg.y * R)
				draw_line(corner - Vector2(0, sg.y * L), corner, Color("#4de8ff"), 3.5)
				draw_line(corner, corner - Vector2(sg.x * L, 0), Color("#4de8ff"), 3.5)

	# Bottom info lines (active synergies & triggers)
	var seen_sy: Dictionary = {}
	var sy_lines: Array[String] = []
	for d in flat:
		if d["o"] != null and wp_id != null and GameData.SYN.has(str(wp_id) + str(d["o"])) and not seen_sy.has(d["o"]):
			seen_sy[d["o"]] = true
			var syn_id := str(wp_id) + str(d["o"])
			sy_lines.append("✦ %s: %s" % [GameData.SYN[syn_id][0], GameData.SYN[syn_id][1]])
	for idx in range(sy_lines.size()):
		draw_string(_font, Vector2(pan.x + 280, 348.0 - float(sy_lines.size() - 1 - idx) * 13.0), sy_lines[idx], HORIZONTAL_ALIGNMENT_RIGHT, 352, 10, Color("#ffd34d"))

	var seen_tr: Dictionary = {}
	var tr_idx := 0
	for d in flat:
		if d["o"] != null and GameData.TR.has(str(d["o"])) and not seen_tr.has(d["o"]):
			seen_tr[d["o"]] = true
			var oo := str(d["o"])
			var tr: Array = GameData.TR[oo]
			draw_string(_font, Vector2(pan.x + 8, 255.0 + float(tr_idx * 12)), "%s %s: %s → %s" % [GameData.O[oo]["i"], GameData.O[oo]["n"], GameData.RFT[tr[0]], GameData.RFA[tr[1]]], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#7ee8ff"))
			tr_idx += 1

	# Top hint
	draw_string(_font, Vector2(120, 17), "Орган работает, только если сработал предыдущий. Чем реже орган, тем больше веток · ✦ синергия", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#e8b8ff"))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
