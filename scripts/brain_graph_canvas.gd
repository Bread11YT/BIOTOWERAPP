extends Control

signal slot_clicked(slot: Dictionary)
signal organ_hovered(organ_id: String)
signal cap_upgrade_clicked
signal next_brain_clicked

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
var _hov_cap_btn: bool = false
var _hov_next_btn: bool = false
var _cached_r: float = 20.0
var _cached_rh: float = 60.0
var _font: Font

var _bg_veins: Array[Array] = []
var _bg_cells: Array[Dictionary] = []

const LEFT_SAFE := 274.0
const RIGHT_SAFE := 326.0
const TOP_SAFE := 68.0
const BOT_SAFE := 68.0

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
	for i in range(18):
		var pts: Array[Vector2] = []
		var px: float = float(rn.call()) * 1280.0
		var py: float = 60.0 + float(rn.call()) * 640.0
		pts.append(Vector2(px, py))
		for k in range(3):
			var nx: float = px + (float(rn.call()) - 0.5) * 180.0
			var ny: float = py + (float(rn.call()) - 0.5) * 120.0
			pts.append(Vector2(nx, ny))
			px = nx
			py = ny
		_bg_veins.append(pts)
	for i in range(32):
		_bg_cells.append({
			"x": float(rn.call()) * 1280.0,
			"y": 60.0 + float(rn.call()) * 640.0,
			"r": 14.0 + float(rn.call()) * 28.0
		})

func _get_graph_rect() -> Rect2:
	var w := maxf(240.0, size.x - LEFT_SAFE - RIGHT_SAFE)
	var h := maxf(200.0, size.y - TOP_SAFE - BOT_SAFE)
	return Rect2(LEFT_SAFE, TOP_SAFE, w, h)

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
	var gr := _get_graph_rect()
	var asp := gr.size.y / maxf(1.0, gr.size.x)
	return (640.0 / zoom) * asp

func _clamp_pan() -> void:
	zoom = clampf(zoom, 1.0, 3.5)
	var vw := 640.0 / zoom
	var vh := _logical_h()
	pan.x = clampf(pan.x, 0.0, maxf(0.0, 640.0 - vw))
	pan.y = clampf(pan.y, minf(0.0, 360.0 - vh), maxf(0.0, 360.0 - vh))

func _screen_to_graph(lp: Vector2) -> Vector2:
	var gr := _get_graph_rect()
	var vw := 640.0 / zoom
	var vh := _logical_h()
	var rel := lp - gr.position
	return Vector2(pan.x + (rel.x / maxf(1.0, gr.size.x)) * vw, pan.y + (rel.y / maxf(1.0, gr.size.y)) * vh)

func _process(delta: float) -> void:
	if _pulse_active:
		_pulse_timer -= delta
		if _pulse_timer <= 0.0:
			_pulse_active = false
	if GameState.ts >= 0 and visible:
		queue_redraw()

func _cap_btn_graph_rect() -> Rect2:
	return Rect2(Vector2(56, 168), Vector2(46, 44))

func _next_btn_screen_rect() -> Rect2:
	var gr := _get_graph_rect()
	return Rect2(Vector2(gr.end.x - 42, gr.position.y + gr.size.y * 0.52), Vector2(36, 56))

func _hit_slot(gp: Vector2) -> Dictionary:
	if GameState.ts < 0 or GameState.ts >= GameState.tw.size():
		return {}
	var t := GameState.tw[GameState.ts]
	if gp.distance_to(Vector2(158, 185)) <= 28.0:
		return {"k": "sp"}
	if gp.distance_to(Vector2(246, 185)) <= 32.0:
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
	var gr := _get_graph_rect()
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var gp := _screen_to_graph(mm.position)
		_hov_cap_btn = _cap_btn_graph_rect().has_point(gp)
		_hov_next_btn = GameState.tw.size() > 1 and _next_btn_screen_rect().has_point(mm.position)
		var hs := _hit_slot(gp)
		if hs != _hover_slot:
			_hover_slot = hs
			var oid := _slot_organ_id(hs)
			organ_hovered.emit(oid)
		if _dragging_pan and zoom > 1.0:
			if _moved_pan or mm.position.distance_to(_drag_start) > 6.0:
				_moved_pan = true
				var d := mm.position - _drag_last
				pan.x -= d.x / maxf(1.0, gr.size.x) * (640.0 / zoom)
				pan.y -= d.y / maxf(1.0, gr.size.y) * _logical_h()
				_clamp_pan()
		_drag_last = mm.position
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var fx := clampf((mb.position.x - gr.position.x) / maxf(1.0, gr.size.x), 0.0, 1.0)
		var fy := clampf((mb.position.y - gr.position.y) / maxf(1.0, gr.size.y), 0.0, 1.0)
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_at(1.2, fx, fy)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_at(1.0 / 1.2, fx, fy)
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
					if GameState.tw.size() > 1 and _next_btn_screen_rect().has_point(mb.position):
						next_brain_clicked.emit()
						_moved_pan = false
						return
					var gp := _screen_to_graph(mb.position)
					if _cap_btn_graph_rect().has_point(gp):
						cap_upgrade_clicked.emit()
						_moved_pan = false
						return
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
		_hov_cap_btn = false
		_hov_next_btn = false
		organ_hovered.emit("")

func _draw_bioweaver_backdrop(T: float) -> void:
	# Deep crimson tissue interior
	draw_rect(Rect2(Vector2.ZERO, size), Color("#2d0712"))
	draw_circle(Vector2(size.x * 0.5, size.y * 0.55), size.x * 0.45, Color(0.38, 0.08, 0.17, 0.48))
	draw_circle(Vector2(size.x * 0.5, size.y * 0.55), size.x * 0.28, Color(0.50, 0.12, 0.24, 0.26))

	# Tissue striations & veins
	var sx := size.x / 1280.0
	var sy := size.y / 760.0
	for v in _bg_veins:
		for i in range(1, v.size()):
			draw_line((v[i - 1] as Vector2) * Vector2(sx, sy), (v[i] as Vector2) * Vector2(sx, sy), Color(0.62, 0.16, 0.29, 0.22), 2.0, true)
	for c in _bg_cells:
		var cp := Vector2(float(c["x"]) * sx, float(c["y"]) * sy)
		var cr := float(c["r"]) * sx
		draw_circle(cp, cr, Color(0.45, 0.10, 0.21, 0.16))
		draw_circle(cp, cr * 0.28, Color(0.20, 0.03, 0.08, 0.28))

	# Giant Detailed Pink Brain Cortex on the Left (like BioWeaver screenshot!)
	var bx := size.x * 0.21
	var by := size.y * 0.53
	var brx := size.x * 0.21
	var bry := size.y * 0.43
	# Outer dark rim
	var rim_pts := PackedVector2Array()
	var lobe_pts := PackedVector2Array()
	var segs := 44
	for i in range(segs):
		var a := float(i) * TAU / float(segs)
		var bump := 1.0 + 0.045 * sin(a * 9.0) + 0.025 * cos(a * 15.0)
		var p := Vector2(bx + cos(a) * brx * bump, by + sin(a) * bry * bump)
		rim_pts.append(p)
		lobe_pts.append(Vector2(bx + cos(a) * (brx * bump - 5.0), by + sin(a) * (bry * bump - 5.0)))
	draw_colored_polygon(rim_pts, Color("#2b0613"))
	draw_colored_polygon(lobe_pts, Color("#cf5d7d"))

	# Inner bright pink gyri folds
	var inner_pts := PackedVector2Array()
	for i in range(segs):
		var a := float(i) * TAU / float(segs)
		var bump := 0.88 + 0.04 * sin(a * 9.0 + 0.5)
		inner_pts.append(Vector2(bx - 10.0 + cos(a) * brx * bump, by - 8.0 + sin(a) * bry * bump))
	draw_colored_polygon(inner_pts, Color("#e47b99"))

	# Sulci folds (brain wrinkles)
	var fold_col := Color("#8a2344")
	var hi_col := Color(1.0, 0.82, 0.88, 0.35)
	var folds := [
		[Vector2(0.24, 0.20), Vector2(0.32, 0.24), Vector2(0.29, 0.33), Vector2(0.36, 0.36)],
		[Vector2(0.26, 0.36), Vector2(0.34, 0.39), Vector2(0.31, 0.47), Vector2(0.37, 0.49)],
		[Vector2(0.24, 0.56), Vector2(0.33, 0.54), Vector2(0.36, 0.62), Vector2(0.30, 0.69)],
		[Vector2(0.25, 0.72), Vector2(0.34, 0.71), Vector2(0.33, 0.80), Vector2(0.26, 0.86)],
		[Vector2(0.22, 0.14), Vector2(0.28, 0.18), Vector2(0.25, 0.26)],
		[Vector2(0.28, 0.44), Vector2(0.35, 0.42), Vector2(0.39, 0.46)]
	]
	for fl_pts in folds:
		var poly := PackedVector2Array()
		var hpoly := PackedVector2Array()
		for pt in fl_pts:
			var pt_v: Vector2 = pt
			var sp := Vector2(pt_v.x * size.x, pt_v.y * size.y)
			poly.append(sp)
			hpoly.append(sp + Vector2(0, -3))
		draw_polyline(hpoly, hi_col, 3.0, true)
		draw_polyline(poly, fold_col, 4.5, true)

	# Purple sculpted membrane canopy across top
	var can_pts := PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0)])
	var ridge1 := PackedVector2Array()
	var ridge2 := PackedVector2Array()
	var steps := 24
	for i in range(steps, -1, -1):
		var x := float(i) / float(steps) * size.x
		var wave_y := 56.0 + sin(float(i) * 0.95) * 10.0 + cos(float(i) * 0.45) * 5.0
		can_pts.append(Vector2(x, wave_y))
		ridge1.append(Vector2(x, wave_y - 12.0))
		ridge2.append(Vector2(x, wave_y))
	draw_colored_polygon(can_pts, Color("#3d1b69"))
	draw_rect(Rect2(0, 0, size.x, 26), Color("#230d45"))
	draw_polyline(ridge1, Color(0.65, 0.46, 0.91, 0.45), 2.5, true)
	draw_polyline(ridge2, Color("#150529"), 3.5, true)
	var _t_unused := T

func _draw_conduit(a: Vector2, b: Vector2, is_hot: bool, pulse_delay: float, T: float) -> void:
	draw_line(a, b, Color("#3d0516"), 10.5, true)
	draw_line(a, b, Color("#ffe580") if is_hot else Color("#f03568"), 6.2 if is_hot else 5.2, true)
	draw_line(a, b, Color(1.0, 0.68, 0.80, 0.65), 1.8, true)
	var pu := fmod(T * 0.85 + pulse_delay, 1.0)
	if pu < 0.0:
		pu += 1.0
	draw_circle(a.lerp(b, pu), 2.4, Color.WHITE if is_hot else Color("#ffe580"))

func _draw_fleshy_tuft(center: Vector2, rad: float) -> void:
	for k in range(8):
		var a := float(k) * TAU / 8.0
		draw_circle(center + Vector2(cos(a), sin(a)) * (rad * 0.62), rad * 0.62, Color("#5a1026"))
	draw_circle(center, rad * 1.05, Color("#731632"))

func _draw_diamond(center: Vector2, r: float, fill: Color, stroke: Color, sw: float = 3.0, dashed: bool = false) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0, -r * 1.32),
		center + Vector2(r * 1.32, 0),
		center + Vector2(0, r * 1.32),
		center + Vector2(-r * 1.32, 0)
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
	_draw_bioweaver_backdrop(T)

	if GameState.ts < 0 or GameState.ts >= GameState.tw.size():
		return

	var gr := _get_graph_rect()
	var vw := 640.0 / zoom
	var vh := _logical_h()
	var sx := gr.size.x / vw
	var sy := gr.size.y / vh

	# Transform into center workspace graph coordinates
	draw_set_transform(gr.position - pan * Vector2(sx, sy), 0.0, Vector2(sx, sy))

	var t := GameState.tw[GameState.ts]
	var lay_info := GameState.lay(t, false)
	var rh := float(lay_info["rh"])
	_cached_rh = rh
	var flat := GameState.fl(t)
	var r := clampf(minf(rh * 0.4, float(t.get("dx", 95.0)) * 0.42), 8.0, 25.0)
	_cached_r = r

	# Shift graph nodes slightly right to leave room for the Объём мозга plaque -> SP -> WP -> Branches
	var VOL_P := Vector2(62, 185)
	var SP := Vector2(158, 185)
	var WP := Vector2(246, 185)
	# Remap branch node x slightly rightward so WP=246 connects cleanly to root nodes
	for q in flat:
		var n: Dictionary = q["n"]
		n["x"] = 335.0 + float(n["d"]) * minf(84.0, float(t.get("dx", 84.0)))

	var ok_arr: Array = t.get("ok", [])
	var ft_arr: Array = t.get("ft", [])

	# Conduits (BioWeaver glowing red-pink nerve vessels)
	_draw_conduit(VOL_P + Vector2(40, 0), SP, _pulse_active and t.get("sp") != null, 0.0, T)
	_draw_conduit(SP, WP, _pulse_active and t.get("sp") != null and t.get("wp") != null, 0.15, T)
	for i in range(flat.size()):
		var d: Dictionary = flat[i]
		var p_idx := int(d["p"])
		var pn := WP if p_idx < 0 else Vector2(float(flat[p_idx]["n"]["x"]), float(flat[p_idx]["n"]["py"]))
		var np := Vector2(float(d["n"]["x"]), float(d["n"]["py"]))
		var is_hot: bool = _pulse_active and i < ok_arr.size() and bool(ok_arr[i])
		_draw_conduit(pn, np, is_hot, float(i + 1) * 0.25, T)

	# Synergy curves
	for i in range(flat.size()):
		var d: Dictionary = flat[i]
		if d["o"] != null and t.get("wp") != null and GameData.SYN.has(str(t["wp"]) + str(d["o"])):
			var np := Vector2(float(d["n"]["x"]), float(d["n"]["py"]))
			var mid := Vector2(288.0, (np.y + 185.0) * 0.5 + (32.0 if i % 2 == 1 else -32.0))
			var is_hot: bool = _pulse_active and i < ft_arr.size() and bool(ft_arr[i])
			var scol := Color.WHITE if is_hot else Color("#ffd34d")
			draw_line(np, mid, scol, 3.6 if is_hot else 2.0, true)
			draw_line(mid, WP, scol, 3.6 if is_hot else 2.0, true)

	# "Объём мозга" Fleshy Plaque (attached to the pink brain edge!)
	var us := 0
	for d in flat:
		if d["o"] != null:
			us += 1
	var cap_i := int(t["cap"])
	var cc_cost: int = GameData.cap_cost(cap_i)
	var can_cap: bool = GameState.gold >= cc_cost

	var plaque := Rect2(Vector2(2, 138), Vector2(106, 86))
	draw_rect(Rect2(plaque.position - Vector2(2, 2), plaque.size + Vector2(4, 4)), Color("#2b0613"))
	draw_rect(plaque, Color("#c95a7a"))
	draw_rect(Rect2(plaque.position + Vector2(3, 3), plaque.size - Vector2(6, 6)), Color("#d96c8c"), false, 1.5)
	draw_string(_font, Vector2(6, 155), "Объём мозга", HORIZONTAL_ALIGNMENT_CENTER, 98, 11, Color("#fff0f5"))

	# Current capacity box on left of plaque
	var cap_box := Rect2(Vector2(10, 168), Vector2(40, 44))
	draw_rect(cap_box, Color("#6e1a36"))
	draw_rect(cap_box, Color("#380818"), false, 2.0)
	draw_string(_font, Vector2(10, 198), "%d" % cap_i, HORIZONTAL_ALIGNMENT_CENTER, 40, 22, Color.WHITE)

	# Capacity upgrade button on right of plaque
	var up_box := _cap_btn_graph_rect()
	var up_bg := Color("#b895f5") if (_hov_cap_btn and can_cap) else (Color("#9b77e0") if can_cap else Color("#4a336e"))
	draw_rect(up_box, up_bg)
	draw_rect(up_box, Color("#240d4a"), false, 2.0)
	draw_string(_font, Vector2(up_box.position.x, up_box.position.y + 20), "⬆", HORIZONTAL_ALIGNMENT_CENTER, up_box.size.x, 16, Color("#ffd34d") if can_cap else Color(1, 1, 1, 0.45))
	draw_string(_font, Vector2(up_box.position.x, up_box.position.y + 37), "%d🩸" % cc_cost, HORIZONTAL_ALIGNMENT_CENTER, up_box.size.x, 10, Color.WHITE if can_cap else Color(1, 1, 1, 0.5))

	# Circular Spinal Cord Slot (SP)
	var q_sp = t.get("sp")
	var sp_sel: bool = GameState.pk != null and str(GameState.pk.get("k", "")) == "sp"
	var sp_hov: bool = str(_hover_slot.get("k", "")) == "sp"
	_draw_fleshy_tuft(SP, 24.0)
	draw_circle(SP, 23.0, Color("#fff3b0") if sp_hov else (Color("#4a1b5c") if q_sp != null else Color("#360d1f")))
	draw_arc(SP, 23.0, 0.0, TAU, 24, Color("#6eff9a") if sp_sel else (Color("#ffd34d") if q_sp != null else Color("#b84a72")), 3.2 if sp_sel else 2.5, true)
	if q_sp != null:
		var sp_lv := int(q_sp.get("lv", 0))
		draw_string(_font, Vector2(SP.x - 18, SP.y - 2), "🧵%s" % (("+%d" % sp_lv) if sp_lv > 0 else ""), HORIZONTAL_ALIGNMENT_CENTER, 36, 12, Color("#ffe08a"))
		draw_string(_font, Vector2(SP.x - 22, SP.y + 12), "Ур %d" % int(q_sp["dmg"]), HORIZONTAL_ALIGNMENT_CENTER, 44, 9, Color.WHITE)
		draw_string(_font, Vector2(SP.x - 42, SP.y + 37), "спинной (%sс)" % str(q_sp["rate"]), HORIZONTAL_ALIGNMENT_CENTER, 84, 9, Color("#ffe0eb"))
	else:
		draw_string(_font, Vector2(SP.x - 12, SP.y + 7), "+", HORIZONTAL_ALIGNMENT_CENTER, 24, 20, Color("#ffc2d8"))
		draw_string(_font, Vector2(SP.x - 40, SP.y + 37), "спинной мозг", HORIZONTAL_ALIGNMENT_CENTER, 80, 9, Color("#ffc2d8"))

	# Circular Weapon Core Socket (WP)
	var wp_id = t.get("wp")
	var wp_o: Dictionary = GameData.O[str(wp_id)] if wp_id != null else {}
	var wp_hov: bool = (str(_hover_slot.get("k", "")) == "w") or (str(_drag_hover_slot.get("k", "")) == "w")
	var wp_hot: bool = _pulse_active and wp_id != null
	var wp_sel: bool = GameState.pk != null and str(GameState.pk.get("k", "")) == "w"
	_draw_fleshy_tuft(WP, 27.0)
	draw_arc(WP, 29.0, 0.0, TAU, 24, Color("#5cff7a") if wp_sel else (Color("#ffd34d") if (wp_hov or wp_hot) else (Color("#6eff9a") if wp_id != null else Color("#d9628d"))), 2.8, true)
	var wp_fill := Color("#fff3b0") if (wp_hov or wp_hot) else (Color("#2c1222") if wp_id != null else Color("#380d20"))
	var wp_stroke := GameData.rarity_color(str(wp_id)) if wp_id != null else Color("#a64268")
	draw_circle(WP, 25.0, wp_fill)
	draw_arc(WP, 25.0, 0.0, TAU, 24, wp_stroke, 3.0, true)
	if wp_id != null:
		var wtex := GameData.get_organ_texture(str(wp_id))
		if wtex != null:
			draw_texture_rect(wtex, Rect2(WP - Vector2(20, 20), Vector2(40, 40)), false)
	else:
		draw_string(_font, WP + Vector2(-7, 7), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#f0b3cc"))
	draw_string(_font, Vector2(WP.x - 45, WP.y + 42), str(wp_o["n"]) if wp_id != null else "оружие", HORIZONTAL_ALIGNMENT_CENTER, 90, 10, Color("#ffe0eb"))

	# Chain probabilities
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

	# Diamond Organ Nodes
	var t_dis: Dictionary = t.get("dis", {})
	for i in range(flat.size()):
		var d: Dictionary = flat[i]
		var oid = d["o"]
		var pos := Vector2(float(d["n"]["x"]), float(d["n"]["py"]))
		var dis := float(t_dis.get(i, 0.0)) > 0.0
		var par: bool = int(d["p"]) < 0 or flat[int(d["p"])]["o"] != null
		var rc := GameData.rarity_color(str(oid)) if oid != null else Color("#9c3e62")
		var is_hov: bool = (str(_hover_slot.get("k", "")) == "i" and int(_hover_slot.get("i", -1)) == i) or (str(_drag_hover_slot.get("k", "")) == "i" and int(_drag_hover_slot.get("i", -1)) == i)
		var is_hot: bool = _pulse_active and i < ft_arr.size() and bool(ft_arr[i])
		var is_sel: bool = GameState.pk != null and str(GameState.pk.get("k", "")) == "i" and int(GameState.pk.get("i", -1)) == i

		_draw_fleshy_tuft(pos, r * 1.1)
		var nfill := Color("#fff3b0") if (is_hov or is_hot) else (Color("#381c36") if oid != null else Color("#3d0f24"))
		var nstroke := Color("#ff3355") if dis else (Color("#5cff7a") if is_sel else (Color("#ffd34d") if (is_hov or is_hot) else rc))
		_draw_diamond(pos, r * 0.82, nfill, nstroke, 4.0 if (is_sel or is_hov or is_hot) else 2.8, not par)

		if oid != null:
			var otex := GameData.get_organ_texture(str(oid))
			if otex != null:
				var osc := 1.0 + sin(T * 3.7 + float(i) * 0.7) * 0.04
				var osz := r * 1.65 * osc
				var mod_c := Color(1, 1, 1, 0.5) if dis else Color.WHITE
				draw_texture_rect(otex, Rect2(pos - Vector2(osz * 0.5, osz * 0.5), Vector2(osz, osz)), false, mod_c)
			if dis:
				draw_string(_font, pos + Vector2(-7, 5), "🚫", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#ff4d6d"))
			if zoom >= 1.5 or (rh >= 52.0 and float(t.get("dx", 95.0)) >= 78.0):
				var o_d: Dictionary = GameData.O[str(oid)]
				var prob_txt := "аура" if GameData.SU.has(str(oid)) else ("%d%%" % mini(100, int(round((float(o_d["p"]) + float(t.get("ab", 0.0)) + GameState.pk_v("prb")) * 100.0))))
				var ch_txt := (" · %d%%" % int(round(cp[i] * 100.0))) if int(d["p"]) >= 0 else ""
				draw_string(_font, Vector2(pos.x - 60, pos.y + r + 15), "%s %s%s" % [str(o_d["n"]), prob_txt, ch_txt], HORIZONTAL_ALIGNMENT_CENTER, 120, 9, Color("#ffe0eb"))
			if wp_id != null and GameData.SYN.has(str(wp_id) + str(oid)):
				draw_string(_font, pos + Vector2(r * 0.65, -r * 0.52), "✦", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ffd34d"))
		else:
			_draw_diamond(pos, r * 0.44, Color("#220612"), Color("#782a48"), 1.2)
			draw_string(_font, pos + Vector2(-4, r * 0.25), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, int(clampf(r * 0.72, 10.0, 18.0)), Color("#e8a8c4"))

	# Reset transform for screen-space floating Next Brain ▶ Z arrow
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if GameState.tw.size() > 1:
		var nr := _next_btn_screen_rect()
		draw_rect(nr, Color("#4e2a8c") if _hov_next_btn else Color("#351b66"))
		draw_rect(nr, Color("#fff2a8") if _hov_next_btn else Color("#9672eb"), false, 2.0)
		draw_string(_font, nr.position + Vector2(0, 26), "▶", HORIZONTAL_ALIGNMENT_CENTER, nr.size.x, 18, Color("#ffd0e8"))
		draw_string(_font, nr.position + Vector2(0, 48), "Z", HORIZONTAL_ALIGNMENT_CENTER, nr.size.x, 12, Color("#cfe0ff"))
