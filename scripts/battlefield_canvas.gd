extends Control

signal tower_or_field_clicked(pos: Vector2)

var cam_s: float = 1.0
var cam_pos: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _moved: bool = false
var _drag_start: Vector2 = Vector2.ZERO
var _drag_last: Vector2 = Vector2.ZERO
var _hov_on: bool = false
var _hov_pos: Vector2 = Vector2.ZERO

var _bg_cells: Array[Dictionary] = []
var _bg_fibers: Array[Array] = []
var _bg_caps: Array[Array] = []
var _font: Font

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_font = UITheme.get_app_font()
	_generate_static_bg()

func _generate_static_bg() -> void:
	var sd: int = 7
	var rn := func() -> float:
		sd = (sd * 16807) % 2147483647
		return float(sd) / 2147483647.0
	for i in range(24):
		var px: float = float(rn.call()) * 640.0
		var py: float = float(rn.call()) * 360.0
		var c1 := Vector2(px + (float(rn.call()) - 0.5) * 140.0, py + (float(rn.call()) - 0.5) * 140.0)
		var c2 := Vector2(px + (float(rn.call()) - 0.5) * 140.0, py + (float(rn.call()) - 0.5) * 140.0)
		var p2 := Vector2(px + (float(rn.call()) - 0.5) * 180.0, py + (float(rn.call()) - 0.5) * 180.0)
		_bg_fibers.append([Vector2(px, py), c1, c2, p2])
	for i in range(54):
		var px: float = float(rn.call()) * 640.0
		var py: float = float(rn.call()) * 360.0
		var rr: float = 12.0 + float(rn.call()) * 32.0
		var nx: float = px + (float(rn.call()) - 0.5) * rr * 0.35
		var ny: float = py + (float(rn.call()) - 0.5) * rr * 0.35
		_bg_cells.append({"x": px, "y": py, "r": rr, "nx": nx, "ny": ny})
	for i in range(20):
		var pts: Array[Vector2] = []
		var branches: Array[Array] = []
		var px: float = float(rn.call()) * 640.0
		var py: float = float(rn.call()) * 360.0
		pts.append(Vector2(px, py))
		for k in range(4):
			var nx: float = px + (float(rn.call()) - 0.5) * 85.0
			var ny: float = py + (float(rn.call()) - 0.5) * 85.0
			pts.append(Vector2(nx, ny))
			if k % 2 == 1:
				branches.append([Vector2(nx, ny), Vector2(nx + (float(rn.call()) - 0.5) * 38.0, ny + (float(rn.call()) - 0.5) * 38.0)])
			px = nx
			py = ny
		_bg_caps.append([pts, branches])

func _process(_delta: float) -> void:
	queue_redraw()

func _screen_to_world(lp: Vector2) -> Vector2:
	var scale_x := size.x / GameData.LOGICAL_W
	var scale_y := size.y / GameData.LOGICAL_H
	return Vector2(cam_pos.x + lp.x / maxf(0.001, scale_x) / cam_s, cam_pos.y + lp.y / maxf(0.001, scale_y) / cam_s)

func _clamp_cam() -> void:
	cam_s = clampf(cam_s, 1.0, 3.0)
	var w := GameData.LOGICAL_W / cam_s
	var h := GameData.LOGICAL_H / cam_s
	cam_pos.x = clampf(cam_pos.x, 0.0, GameData.LOGICAL_W - w)
	cam_pos.y = clampf(cam_pos.y, 0.0, GameData.LOGICAL_H - h)

func zoom_at(factor: float, fx: float = 0.5, fy: float = 0.5) -> void:
	var w := GameData.LOGICAL_W / cam_s
	var h := GameData.LOGICAL_H / cam_s
	var px := cam_pos.x + fx * w
	var py := cam_pos.y + fy * h
	cam_s = clampf(cam_s * factor, 1.0, 3.0)
	cam_pos.x = px - fx * GameData.LOGICAL_W / cam_s
	cam_pos.y = py - fy * GameData.LOGICAL_H / cam_s
	_clamp_cam()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_hov_on = true
		_hov_pos = _screen_to_world(mm.position)
		if _dragging and cam_s > 1.0:
			if _moved or mm.position.distance_to(_drag_start) > 6.0:
				_moved = true
				var delta_px := mm.position - _drag_last
				cam_pos.x -= delta_px.x / maxf(1.0, size.x) * GameData.LOGICAL_W / cam_s
				cam_pos.y -= delta_px.y / maxf(1.0, size.y) * GameData.LOGICAL_H / cam_s
				_clamp_cam()
		_drag_last = mm.position
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_at(1.18, mb.position.x / maxf(1.0, size.x), mb.position.y / maxf(1.0, size.y))
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_at(1.0 / 1.18, mb.position.x / maxf(1.0, size.x), mb.position.y / maxf(1.0, size.y))
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_moved = false
				_drag_start = mb.position
				_drag_last = mb.position
			else:
				_dragging = false
				if not _moved:
					var wp := _screen_to_world(mb.position)
					tower_or_field_clicked.emit(wp)
				_moved = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hov_on = false
		_dragging = false

func _draw_dashed_circle(center: Vector2, radius: float, col: Color, width: float, dash_cnt: int = 24, offset: float = 0.0) -> void:
	var step := TAU / float(dash_cnt)
	for i in range(dash_cnt):
		var a0 := float(i) * step + offset
		var a1 := a0 + step * 0.55
		draw_arc(center, radius, a0, a1, 4, col, width, true)

func _draw_dashed_line(a: Vector2, b: Vector2, col: Color, width: float, dash_len: float = 6.0, gap_len: float = 5.0, offset: float = 0.0) -> void:
	var diff := b - a
	var total := diff.length()
	if total < 0.01:
		return
	var dir := diff / total
	var period := dash_len + gap_len
	var pos := fmod(offset, period)
	if pos < 0.0:
		pos += period
	var cur := pos - period
	while cur < total:
		var s := maxf(0.0, cur)
		var e := minf(total, cur + dash_len)
		if e > s:
			draw_line(a + dir * s, a + dir * e, col, width, true)
		cur += period

func _draw_dashed_polyline(pts: Array[Vector2], col: Color, width: float, dash_len: float = 6.0, gap_len: float = 24.0, offset: float = 0.0) -> void:
	var acc := 0.0
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		_draw_dashed_line(a, b, col, width, dash_len, gap_len, offset - acc)
		acc += a.distance_to(b)

func _draw_ellipse_fill(center: Vector2, rx: float, ry: float, rot: float, col: Color, segs: int = 18) -> void:
	var poly := PackedVector2Array()
	var c := cos(rot)
	var s := sin(rot)
	for i in range(segs):
		var a := float(i) * TAU / float(segs)
		var lx := cos(a) * rx
		var ly := sin(a) * ry
		poly.append(center + Vector2(lx * c - ly * s, lx * s + ly * c))
	draw_colored_polygon(poly, col)

func _draw_ellipse_outline(center: Vector2, rx: float, ry: float, rot: float, col: Color, width: float, segs: int = 20) -> void:
	var poly := PackedVector2Array()
	var c := cos(rot)
	var s := sin(rot)
	for i in range(segs + 1):
		var a := float(i) * TAU / float(segs)
		var lx := cos(a) * rx
		var ly := sin(a) * ry
		poly.append(center + Vector2(lx * c - ly * s, lx * s + ly * c))
	draw_polyline(poly, col, width, true)

func _draw_radial_glow(center: Vector2, radius: float, inner_col: Color, outer_col: Color) -> void:
	var steps := 5
	for i in range(steps, 0, -1):
		var u := float(i) / float(steps)
		var c := inner_col.lerp(outer_col, u)
		c.a *= (1.0 - u * 0.72) / float(steps) * 2.2
		draw_circle(center, radius * u, c)

func _draw() -> void:
	var T := Time.get_ticks_msec() / 1000.0
	var sx := size.x / GameData.LOGICAL_W
	var sy := size.y / GameData.LOGICAL_H

	# Base background fill
	draw_rect(Rect2(Vector2.ZERO, size), Color("#14040c"))

	var shake := Vector2.ZERO
	if GameState.shk > 0.0:
		shake = Vector2((randf() - 0.5) * GameState.shk * 18.0, (randf() - 0.5) * GameState.shk * 18.0)

	# World transform
	draw_set_transform((shake - cam_pos * cam_s) * Vector2(sx, sy), 0.0, Vector2(sx * cam_s, sy * cam_s))

	# Organic radial backdrop
	_draw_radial_glow(Vector2(320, 180), 430.0, Color("#521b31"), Color("#14040c"))

	# Connective tissue fibers
	for f in _bg_fibers:
		draw_line(f[0], f[3], Color(1.0, 0.55, 0.69, 0.045), 1.0, true)

	# Stromal cells
	for c in _bg_cells:
		var pos := Vector2(c["x"], c["y"])
		var rr: float = c["r"]
		draw_circle(pos, rr, Color(0.75, 0.25, 0.42, 0.11))
		draw_arc(pos, rr, 0.0, TAU, 16, Color(1.0, 0.69, 0.78, 0.08), 1.0, true)
		draw_circle(Vector2(c["nx"], c["ny"]), rr * 0.26, Color(0.37, 0.07, 0.18, 0.32))

	# Capillaries
	for cap in _bg_caps:
		var pts: Array = cap[0]
		for i in range(1, pts.size()):
			draw_line(pts[i - 1], pts[i], Color(0.69, 0.16, 0.31, 0.25), 1.8, true)
		for br in cap[1]:
			draw_line(br[0], br[1], Color(0.86, 0.29, 0.43, 0.15), 1.0, true)

	# Drifting plasma motes
	for i in range(18):
		var px := fmod(float(i * 83) + T * (5.0 + float(i % 5) * 2.4), 700.0) - 30.0
		var py := float((i * 47) % 360) + sin(T * 0.6 + float(i)) * 14.0
		var rr := 5.0 + float(i % 5) * 3.2
		draw_circle(Vector2(px, py), rr, Color(1.0, 0.65, 0.76, 0.07 + float(i % 3) * 0.025))

	# Blood Vessel Path (PC)
	var pts_packed := PackedVector2Array(GameData.PT)
	var pts_shadow := PackedVector2Array()
	var pts_hi := PackedVector2Array()
	var pts_lo := PackedVector2Array()
	for p in GameData.PT:
		pts_shadow.append(p + Vector2(0, 4))
		pts_hi.append(p + Vector2(0, -9))
		pts_lo.append(p + Vector2(0, 9))
	draw_polyline(pts_shadow, Color(0.03, 0.0, 0.015, 0.58), 46.0, true)
	draw_polyline(pts_packed, Color("#2a0710"), 43.0, true)
	draw_polyline(pts_packed, Color("#63162a"), 37.0, true)
	draw_polyline(pts_packed, Color("#922440"), 29.0, true)
	draw_polyline(pts_packed, Color("#b53253"), 19.0, true)
	draw_polyline(pts_hi, Color(1.0, 0.76, 0.84, 0.26), 3.8, true)
	draw_polyline(pts_lo, Color(0.14, 0.01, 0.05, 0.38), 4.5, true)
	for p in GameData.PT:
		draw_circle(p, 21.5, Color("#2a0710"))
		draw_circle(p, 18.5, Color("#63162a"))
		draw_circle(p, 14.5, Color("#922440"))
		draw_circle(p, 9.5, Color("#b53253"))

	# Persistent decals
	for d in GameState.dc:
		var al := minf(1.0, float(d["t"]) / float(d["m"]) * 1.4) * 0.42
		var c: Color = d["col"]
		c.a = al
		_draw_ellipse_fill(Vector2(float(d["x"]), float(d["y"])), float(d["r"]), float(d["r"]) * 0.78, float(d["a"]), c)

	# Arterial pulse flow
	_draw_dashed_polyline(GameData.PT, Color(1.0, 0.82, 0.88, 0.32), 2.5, 4.0, 26.0, T * 48.0)
	_draw_dashed_polyline(GameData.PT, Color(1.0, 0.51, 0.65, 0.22), 14.0, 14.0, 90.0, T * 85.0)

	# Erythrocytes (red blood cells)
	for i in range(18):
		var dist := fmod(T * 38.0 + float(i) * GameData.TOT / 18.0, GameData.TOT)
		var q := GameData.path_at(dist)
		var q2 := GameData.path_at(minf(GameData.TOT, dist + 4.0))
		var ang := (q2 - q).angle() + sin(T * 2.0 + float(i)) * 0.4
		var oy := float((i * 7) % 13 - 6)
		var rx := 5.2
		var ry := 3.0 + absf(sin(T * 1.6 + float(i))) * 1.4
		var c_pos := Vector2(q.x, q.y + oy)
		_draw_ellipse_fill(c_pos, rx, ry, ang, Color(0.88, 0.15, 0.27, 0.72), 12)
		_draw_ellipse_outline(c_pos, rx, ry, ang, Color(1.0, 0.63, 0.71, 0.35), 0.8, 12)
		_draw_ellipse_fill(c_pos, rx * 0.46, ry * 0.46, ang, Color(0.45, 0.03, 0.11, 0.65), 10)

	# Entry vortex & Heart valve core
	var r1 := 24.0 + sin(T * 4.0) * 3.5
	_draw_radial_glow(Vector2(4, 60), r1, Color(0.55, 0.96, 1.0, 0.9), Color(0.35, 0.67, 1.0, 0.0))
	_draw_dashed_circle(Vector2(4, 60), 15.0, Color(0.63, 0.96, 1.0, 0.6), 1.8, 8, T * 2.2)

	var hb0 := pow(maxf(0.0, sin(T * 3.2)), 8.0)
	var r2 := 24.0 + hb0 * 8.0
	_draw_radial_glow(Vector2(636, 290), r2, Color(1.0, 0.35, 0.49, 0.95), Color(0.84, 0.1, 0.25, 0.0))
	draw_arc(Vector2(636, 290), 14.0 + hb0 * 9.0, 0.0, TAU, 24, Color(1.0, 0.63, 0.73, 0.4 + hb0 * 0.5), 2.0, true)

	# Support aura filaments
	for idx in range(GameState.lk.size()):
		var link: Dictionary = GameState.lk[idx]
		var a := Vector2(float(link["a"]["x"]), float(link["a"]["y"]))
		var b := Vector2(float(link["b"]["x"]), float(link["b"]["y"]))
		var mid := (a + b) * 0.5 + Vector2(b.y - a.y, -(b.x - a.x)) * 0.12
		var col: Color = link["col"]
		var c_glow := col
		c_glow.a = 0.25
		draw_line(a, mid, c_glow, 4.0, true)
		draw_line(mid, b, c_glow, 4.0, true)
		var c_dash := col
		c_dash.a = 0.75
		_draw_dashed_line(a, mid, c_dash, 1.5, 4.0, 10.0, T * 26.0 + float(idx * 7))
		_draw_dashed_line(mid, b, c_dash, 1.5, 4.0, 10.0, T * 26.0 + float(idx * 7))

	# Hover preview
	var hov_t := -1
	if _hov_on and not GameState.over:
		for i in range(GameState.tw.size()):
			var tw_i := GameState.tw[i]
			if _hov_pos.distance_to(Vector2(float(tw_i["x"]), float(tw_i["y"]))) < 22.0:
				hov_t = i
				break
		if hov_t < 0:
			var bad := false
			for j in range(GameData.PT.size() - 1):
				if GameData.seg_dist(_hov_pos, GameData.PT[j], GameData.PT[j + 1]) < 30.0:
					bad = true
					break
			var ok := (not bad) and GameState.gold >= 50
			var hcol := Color("#ff4d6d") if bad else (Color("#7ee8ff") if ok else Color("#ffd34d"))
			var hfill := hcol
			hfill.a = 0.14
			draw_circle(_hov_pos, 18.0, hfill)
			_draw_dashed_circle(_hov_pos, 18.0, hcol, 1.8, 12, T * 0.8)
			if not bad:
				_draw_brain_sprite(_hov_pos, 14.0, ok, 0.45)
				draw_string(_font, _hov_pos + Vector2(-14, 30), "50 🩸", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, hcol)
			else:
				draw_line(_hov_pos + Vector2(-6, -6), _hov_pos + Vector2(6, 6), Color("#ff4d6d"), 2.5, true)
				draw_line(_hov_pos + Vector2(6, -6), _hov_pos + Vector2(-6, 6), Color("#ff4d6d"), 2.5, true)

	# Brain Towers
	for i in range(GameState.tw.size()):
		var t: Dictionary = GameState.tw[i]
		var tpos := Vector2(float(t["x"]), float(t["y"]))
		var sel := (i == GameState.ts) or (i == hov_t)
		var rdy: bool = t.get("sp") != null and t.get("wp") != null
		var br_cnt: int = (t["br"] as Array).size()
		var a1 := (T - float(t.get("lt", -9999.0))) / 0.28
		var a2 := (T - float(t.get("st", -9999.0))) / 0.70
		var rec := sin(a1 * PI) * 0.14 if a1 >= 0.0 and a1 < 1.0 else 0.0
		var pl := 1.0 + sin(T * 3.1 + float(i)) * 0.055 + rec
		var nd := br_cnt * 2 + 3

		# Range ring
		if sel and rdy:
			var rg := float(t["sp"]["range"]) * float(GameData.O[str(t["wp"])]["rg"]) * float(t.get("ag", 1.0)) * (1.0 + GameState.pk_v("rng"))
			draw_circle(tpos, rg, Color(1.0, 0.75, 0.86, 0.08))
			_draw_dashed_circle(tpos, rg, Color(1.0, 0.84, 0.9, 0.55), 1.4, 36, -T * 0.35)

		# Aura ring on tower
		var sa := float(t.get("sa", 0.0))
		if sa > 0.0:
			var sk: Color = t.get("sk", Color("#ff9ecb"))
			var s_fill := sk
			s_fill.a = 0.09
			draw_circle(tpos, sa, s_fill)
			var s_line := sk
			s_line.a = 0.35 + 0.12 * sin(T * 3.0)
			_draw_dashed_circle(tpos, sa, s_line, 1.8, 30, -T * 0.3)

		# Neural tendrils
		for k in range(nd):
			var a := float(k) * TAU / float(nd) + T * 0.22
			var w_off := sin(T * 2.5 + float(k) * 1.3) * 0.24
			var L := 24.0 + float(br_cnt) * 2.2
			var ep := tpos + Vector2(cos(a), sin(a)) * L
			var cp := tpos + Vector2(cos(a + w_off), sin(a + w_off)) * 15.0
			var tend_col := Color(0.95, 0.59, 0.73, 0.78) if rdy else Color(0.54, 0.42, 0.45, 0.65)
			draw_line(tpos, cp, tend_col, 2.4, true)
			draw_line(cp, ep, tend_col, 2.0, true)
			draw_circle(ep, 2.3, Color("#ffd0e2") if rdy else Color("#9e7e88"))
			if rdy and (k % 2 == 0 or GameState.adr > 0.0):
				var u := fmod(T * (2.4 if GameState.adr > 0.0 else 1.0) + float(k) * 0.31, 1.0)
				var spk := (1.0 - u) * (1.0 - u) * tpos + 2.0 * (1.0 - u) * u * cp + u * u * ep
				draw_circle(spk, 1.6, Color("#ffe566") if GameState.adr > 0.0 else Color.WHITE)

		# Shadow
		_draw_ellipse_fill(tpos + Vector2(2, 14), 18.0, 7.5, 0.0, Color(0, 0, 0, 0.42), 14)

		# Adrenaline ring
		if GameState.adr > 0.0 and rdy:
			_draw_dashed_circle(tpos, 22.0 + sin(T * 14.0) * 2.0, Color(1.0, 0.84, 0.31, 0.9), 2.2, 16, -T * 1.8)

		# Brain sprite
		_draw_brain_sprite(tpos, 16.5 * pl, rdy, 1.0)
		draw_arc(tpos, 16.5 * pl, 0.0, TAU, 24, Color.WHITE if sel else Color("#5c132d"), 2.6 if sel else 1.8, true)

		# Reload arc
		if rdy and float(t.get("cd", 0.0)) > 0.0:
			var mx_cd := float(t["sp"]["rate"]) * float(GameData.O[str(t["wp"])]["rt"])
			var pr := clampf(1.0 - float(t["cd"]) / maxf(0.01, mx_cd), 0.0, 1.0)
			draw_arc(tpos, 19.0 * pl, -PI * 0.5, -PI * 0.5 + pr * TAU, 20, Color(1.0, 0.86, 0.92, 0.55), 2.0, true)

		# Buff badge
		var bf := int(t.get("bf", 0))
		if bf > 0:
			draw_rect(Rect2(tpos + Vector2(12, -26), Vector2(22, 13)), Color("#102436"))
			draw_rect(Rect2(tpos + Vector2(12, -26), Vector2(22, 13)), Color("#7ee8ff"), false, 1.2)
			draw_string(_font, tpos + Vector2(14, -16), "▲" + str(bf), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#9ff3ff"))

		# Weapon & Orbiting Organs
		var flat := GameState.fl(t)
		var occ_indices: Array[int] = []
		for idx in range(flat.size()):
			if flat[idx]["o"] != null:
				occ_indices.append(idx)
				if occ_indices.size() >= 10:
					break
		var A_pulse := (T - float(t.get("lt", -9999.0))) / 0.32
		if not occ_indices.is_empty():
			_draw_ellipse_outline(tpos, 31.0, 25.0, 0.0, Color(1.0, 0.67, 0.78, 0.22), 1.0, 24)
		if t.get("wp") != null:
			var wtex := GameData.get_organ_texture(str(t["wp"]))
			if wtex != null:
				var ws := 23.0 + 4.0 * (1.0 - A_pulse) if (A_pulse >= 0.0 and A_pulse < 1.0) else 22.0
				draw_texture_rect(wtex, Rect2(tpos - Vector2(ws * 0.5, ws * 0.5), Vector2(ws, ws)), false)
		var ft_arr: Array = t.get("ft", [])
		for j in range(occ_indices.size()):
			var idx := occ_indices[j]
			var a := T * 0.72 + float(j) * TAU / float(occ_indices.size())
			var R := 31.0 + float(j % 2) * 4.5
			var fired: bool = idx < ft_arr.size() and bool(ft_arr[idx]) and (A_pulse >= 0.0 and A_pulse < 1.0)
			var sz_o := 16.0 + 7.0 * (1.0 - A_pulse) if fired else 12.5
			var o_pos := tpos + Vector2(cos(a) * R, sin(a) * R * 0.8)
			if fired:
				draw_circle(o_pos, sz_o * 0.75, Color(1.0, 0.84, 0.35, 0.55 * (1.0 - A_pulse)))
			var otex := GameData.get_organ_texture(str(flat[idx]["o"]))
			if otex != null:
				draw_texture_rect(otex, Rect2(o_pos - Vector2(sz_o * 0.5, sz_o * 0.5), Vector2(sz_o, sz_o)), false)

		# Synergy star & Disabled indicator
		if t.get("wp") != null:
			var has_syn := false
			for q in flat:
				if q["o"] != null and GameData.SYN.has(str(t["wp"]) + str(q["o"])):
					has_syn = true
					break
			if has_syn:
				draw_string(_font, tpos + Vector2(14, -10), "✦", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#ffd34d"))
		if not (t.get("dis", {}) as Dictionary).is_empty():
			draw_arc(tpos, 21.0 * pl, 0.0, TAU, 24, Color(1.0, 0.24, 0.43, 0.55 + 0.35 * sin(T * 12.0)), 2.4, true)
			draw_string(_font, tpos + Vector2(-21, -11), "🚫", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ff4d6d"))

		# Capacity label
		var us := 0
		for q in flat:
			if q["o"] != null:
				us += 1
		var cap_i := int(t["cap"])
		var ct_str := "%d/%d" % [us, cap_i]
		draw_string(_font, tpos + Vector2(-10, 32), ct_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#ff7b93") if us >= cap_i else Color("#ffd8e5"))

		if a1 >= 0.0 and a1 < 1.0:
			draw_arc(tpos, 16.0 + a1 * 16.0, 0.0, TAU, 20, Color(1.0, 0.9, 0.57, 1.0 - a1), 3.0 * (1.0 - a1), true)
		if a2 >= 0.0 and a2 < 1.0:
			draw_arc(tpos, 18.0 + a2 * 32.0, 0.0, TAU, 24, Color(1.0, 0.73, 0.12, 1.0 - a2), 4.0 * (1.0 - a2), true)

	# Bio-Mites
	for m in GameState.mites:
		var mp := Vector2(float(m["x"]), float(m["y"]))
		var ang := float(m.get("ang", 0.0))
		draw_circle(mp, 7.0, Color(1.0, 0.96, 0.75, 0.35))
		var fwd := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-fwd.y, fwd.x)
		_draw_ellipse_fill(mp - fwd * 4.5 + perp * sin(T * 22.0) * 1.2, 2.8, 1.8, ang, Color("#fff6d6"), 10)
		_draw_ellipse_fill(mp, 4.2, 2.8, ang, Color("#fff6d6"), 10)
		_draw_ellipse_outline(mp, 4.2, 2.8, ang, Color("#5a3a10"), 0.8, 10)
		draw_line(mp + fwd * 3.5 - perp, mp + fwd * 6.5 - perp * 2.5, Color("#ffd34d"), 1.1, true)
		draw_line(mp + fwd * 3.5 + perp, mp + fwd * 6.5 + perp * 2.5, Color("#ffd34d"), 1.1, true)
		draw_circle(mp + fwd * 2.0 - perp, 0.8, Color("#1c0810"))
		draw_circle(mp + fwd * 2.0 + perp, 0.8, Color("#1c0810"))

	# Enemies
	var boss_ref: Variant = null
	for e in GameState.en:
		if int(e["ty"]) == 3:
			boss_ref = e
		_draw_enemy(e, T)

	# Special Ability Vector VFX
	_draw_vfx(T)

	# Beams & Lightning
	for f in GameState.fl_fx:
		var dm := float(f.get("m", 0.14))
		var al := minf(1.0, float(f["t"]) / dm * 1.3)
		var pts: Array[Vector2] = [Vector2(float(f["a"]), float(f["b"]))]
		if f.get("z", false):
			for k in range(1, 5):
				var u := float(k) / 5.0
				var px := lerpf(float(f["a"]), float(f["c"]), u) + (randf() - 0.5) * 16.0
				var py := lerpf(float(f["b"]), float(f["d"]), u) + (randf() - 0.5) * 16.0
				pts.append(Vector2(px, py))
		pts.append(Vector2(float(f["c"]), float(f["d"])))
		var lw := float(f.get("w", 4.5 if f.get("z", false) else 3.8))
		var col: Color = f["col"]
		var c1 := col; c1.a = al * 0.28
		var c2 := col; c2.a = al * 0.9
		var c3 := Color.WHITE; c3.a = al
		var packed := PackedVector2Array(pts)
		draw_polyline(packed, c1, lw * 2.4, true)
		draw_polyline(packed, c2, lw, true)
		draw_polyline(packed, c3, maxf(1.2, lw * 0.38), true)
		draw_circle(pts[-1], lw * 1.3, Color(1, 1, 1, al * 0.7))

	# Particles
	for p in GameState.pt:
		var al := maxf(0.0, float(p["t"]) / float(p["m"]))
		var col: Color = p["col"]
		col.a = al
		var pos := Vector2(float(p["x"]), float(p["y"]))
		var pk_type := str(p["k"])
		var sz := float(p["sz"])
		if pk_type == "spark":
			draw_line(pos, pos - Vector2(float(p["vx"]), float(p["vy"])) * 0.045, col, sz * al, true)
		elif pk_type == "blood":
			draw_circle(pos, sz * (0.4 + al * 0.6), col)
		else:
			draw_circle(pos, sz * al, col)

	# Floating text
	for a in GameState.tx:
		var al := minf(1.0, float(a["t"]) * 2.2)
		var col: Color = a["col"]
		col.a = al
		var fsz: int = 14 if bool(a.get("big", false)) else 10
		var pos := Vector2(float(a["x"]), float(a["y"]))
		var s := str(a["s"])
		draw_string(_font, pos + Vector2(-float(s.length()) * float(fsz) * 0.25 + 1.0, 1.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(0.09, 0.02, 0.05, al))
		draw_string(_font, pos + Vector2(-float(s.length()) * float(fsz) * 0.25, 0.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, col)

	# Reset transform to screen-space 640x360 overlays
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(sx, sy))

	# Heartbeat vignette + damage & adrenaline overlays
	var hb := pow(maxf(0.0, sin(T * (2.2 + (0.85 if GameState.run else 0.0)))), 12.0)
	var vig_a := 0.28 + hb * 0.14
	draw_rect(Rect2(0, 0, 640, 16), Color(0.12, 0.0, 0.05, vig_a))
	draw_rect(Rect2(0, 344, 640, 16), Color(0.12, 0.0, 0.05, vig_a))
	if GameState.fla > 0.0:
		draw_rect(Rect2(0, 0, 640, 360), Color(1.0, 0.1, 0.24, GameState.fla * 0.38))
	if GameState.adr > 0.0:
		draw_rect(Rect2(0, 0, 640, 360), Color(1.0, 0.8, 0.24, 0.06 + 0.045 * sin(T * 14.0)))
		draw_rect(Rect2(2, 2, 636, 356), Color(1.0, 0.86, 0.35, 0.35 + 0.2 * sin(T * 14.0)), false, 4.0)

	# Boss Health Bar
	if boss_ref != null:
		var bp := maxf(0.0, float(boss_ref["hp"]) / float(boss_ref["mx"]))
		draw_rect(Rect2(190, 10, 260, 14), Color(0.08, 0.02, 0.05, 0.85))
		draw_rect(Rect2(190, 10, 260, 14), Color("#ff4d6d"), false, 1.5)
		draw_rect(Rect2(192, 12, 256.0 * bp, 10), Color("#ff4d7d").lerp(Color("#ffd34d"), 0.35))
		var btxt := "👑 %s%s · %d / %d" % [
			str(boss_ref.get("bn", "БОСС")),
			" [🛡 ИММУН]" if float(boss_ref.get("imm", 0.0)) > 0.0 else "",
			int(ceil(float(boss_ref["hp"]))),
			int(ceil(float(boss_ref["mx"])))
		]
		draw_string(_font, Vector2(195, 20), btxt, HORIZONTAL_ALIGNMENT_CENTER, 250, 9, Color.WHITE)

	# Wave Progress Bar
	if GameState.run:
		var tt := maxf(1.0, float(GameState.wtot))
		var pr := clampf(1.0 - float(GameState.sq.size() + GameState.en.size()) / tt, 0.0, 1.0)
		draw_rect(Rect2(198, 346, 244, 7), Color(0.05, 0.02, 0.04, 0.7))
		draw_rect(Rect2(198, 346, 244, 7), Color(1.0, 0.67, 0.78, 0.35), false, 1.0)
		var bar_col := Color("#ffd34d") if GameState.wave % 5 == 0 else Color("#ff7aa2")
		draw_rect(Rect2(200, 348, 240.0 * pr, 3), bar_col)

	# Animated Wave / Event Banner
	if GameState.bn != null:
		var bn: Dictionary = GameState.bn
		var u := 1.0 - float(bn["t"]) / float(bn["m"])
		var al := clampf((u / 0.15) if u < 0.15 else (((1.0 - u) / 0.22) if u > 0.78 else 1.0), 0.0, 1.0)
		var dy := (1.0 - u / 0.15) * 10.0 if u < 0.15 else 0.0
		var b_y := 62.0 - dy
		var b_col: Color = bn["col"]
		var has_sub := not str(bn["sub"]).is_empty()
		draw_rect(Rect2(160, b_y - 20, 320, 42 if has_sub else 28), Color(0.12, 0.03, 0.08, 0.85 * al))
		var lcol := b_col; lcol.a = 0.75 * al
		draw_line(Vector2(205, b_y - 20), Vector2(435, b_y - 20), lcol, 1.5)
		draw_line(Vector2(205, b_y + (22 if has_sub else 8)), Vector2(435, b_y + (22 if has_sub else 8)), lcol, 1.5)
		var tcol := b_col; tcol.a = al
		draw_string(_font, Vector2(160, b_y - 1), str(bn["s"]), HORIZONTAL_ALIGNMENT_CENTER, 320, 15, tcol)
		if has_sub:
			draw_string(_font, Vector2(160, b_y + 14), str(bn["sub"]), HORIZONTAL_ALIGNMENT_CENTER, 320, 10, Color(1.0, 0.91, 0.94, al))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_brain_sprite(pos: Vector2, rad: float, rdy: bool, alpha: float) -> void:
	if rdy:
		var glow := Color(1.0, 0.37, 0.55, 0.38 * alpha)
		draw_circle(pos, rad * 1.45, glow)
	var c_dark := Color("#7a1738") if rdy else Color("#4c363d")
	var c_mid := Color("#e86488") if rdy else Color("#8e6f79")
	var c_hi := Color("#ffe3ec") if rdy else Color("#dcd0d4")
	c_dark.a *= alpha; c_mid.a *= alpha; c_hi.a *= alpha
	draw_circle(pos, rad, c_dark)
	draw_circle(pos - Vector2(rad * 0.12, rad * 0.12), rad * 0.82, c_mid)
	draw_circle(pos - Vector2(rad * 0.25, rad * 0.28), rad * 0.45, c_hi)
	var sulc := Color(0.41, 0.06, 0.18, 0.55 * alpha) if rdy else Color(0.19, 0.12, 0.15, 0.5 * alpha)
	draw_line(pos + Vector2(0, -rad * 0.82), pos + Vector2(0, rad * 0.82), sulc, 1.3, true)
	draw_line(pos + Vector2(0, -rad * 0.45), pos + Vector2(-rad * 0.62, -rad * 0.25), sulc, 1.1, true)
	draw_line(pos + Vector2(0, 0), pos + Vector2(-rad * 0.72, rad * 0.15), sulc, 1.1, true)
	draw_line(pos + Vector2(0, -rad * 0.45), pos + Vector2(rad * 0.62, -rad * 0.25), sulc, 1.1, true)
	draw_line(pos + Vector2(0, 0), pos + Vector2(rad * 0.72, rad * 0.15), sulc, 1.1, true)

func _draw_enemy(e: Dictionary, T: float) -> void:
	var ty := int(e["ty"])
	var sc_arr: Array[float] = [1.0, 0.82, 1.34, 2.35 if int(e.get("fin", 0)) == 1 else 2.05, 1.16, 1.06, 1.1, 1.12, 0.68, 1.08]
	var sc: float = sc_arr[ty] if ty < sc_arr.size() else 1.0
	var sq_f := 1.12 if float(e.get("hf", 0.0)) > 0.0 else 1.0
	var pos := Vector2(float(e["x"]), float(e["y"]))
	var base_col := GameData.ENEMY_COLORS[ty] if ty < GameData.ENEMY_COLORS.size() else Color("#d8d35a")
	var col := Color("#b84dff") if float(e.get("vn", 0.0)) > 0.0 else (Color("#8be04a") if float(e.get("pois", 0.0)) > 0.0 else (Color("#7ec8ff") if float(e.get("slow", 0.0)) > 0.0 else (Color("#e6f9ff") if float(e.get("stun", 0.0)) > 0.0 else (Color("#ff9a3c") if float(e.get("vuln", 0.0)) > 0.0 else base_col))))
	var ang := float(e.get("ang", 0.0))
	var w := sin(T * 9.0 + float(e["d"]) * 0.05) * 1.4
	var r_base := 9.5 * sc

	_draw_ellipse_fill(pos + Vector2(2 * sc, 10 * sc), 9.5 * sc, 4.2 * sc, 0.0, Color(0, 0, 0, 0.36), 12)

	if ty == 1: # Runner
		var fwd := Vector2(cos(ang), sin(ang)) * sc
		var perp := Vector2(-fwd.y, fwd.x)
		draw_line(pos - fwd * 8.0, pos - fwd * 18.0 + perp * sin(T * 24.0 + float(e["d"])) * 4.5, col, 2.0 * sc, true)
		_draw_ellipse_fill(pos, 10.5 * sc * sq_f, 6.2 * sc / sq_f, ang, col, 14)
		_draw_ellipse_outline(pos, 10.5 * sc * sq_f, 6.2 * sc / sq_f, ang, Color("#240812"), 1.2, 14)
		draw_circle(pos + fwd * 4.5 - perp * 2.2, 2.2 * sc, Color.WHITE)
		draw_circle(pos + fwd * 4.5 + perp * 2.2, 2.2 * sc, Color.WHITE)
		draw_circle(pos + fwd * 5.3 - perp * 2.2, 1.0 * sc, Color("#14040a"))
		draw_circle(pos + fwd * 5.3 + perp * 2.2, 1.0 * sc, Color("#14040a"))
	elif ty == 2: # Brute
		for k in range(6):
			var a := float(k) * 1.047 + (0.0 if float(e.get("stun", 0.0)) > 0.0 else T * 0.9)
			draw_line(pos + Vector2(cos(a), sin(a)) * 9.0 * sc, pos + Vector2(cos(a), sin(a)) * (13.5 + w * 0.7) * sc, col, 2.4 * sc, true)
		draw_circle(pos, r_base, col)
		draw_circle(pos - Vector2(2, 2) * sc, r_base * 0.55, col.lightened(0.25))
		draw_circle(pos + Vector2(-3.5, -2.0) * sc, 2.6 * sc, Color.WHITE)
		draw_circle(pos + Vector2(3.5, -2.0) * sc, 2.6 * sc, Color.WHITE)
		draw_circle(pos + Vector2(-3.0, -1.6) * sc, 1.3 * sc, Color("#18050b"))
		draw_circle(pos + Vector2(4.0, -1.6) * sc, 1.3 * sc, Color("#18050b"))
		draw_line(pos + Vector2(-6, -5.2) * sc, pos + Vector2(-1, -3.8) * sc, Color("#18050b"), 1.4 * sc)
		draw_line(pos + Vector2(6, -5.2) * sc, pos + Vector2(1, -3.8) * sc, Color("#18050b"), 1.4 * sc)
	elif ty == 3: # Boss
		var is_fin := int(e.get("fin", 0)) == 1
		_draw_radial_glow(pos, 19.0 * sc, Color("#ffcd3c") if is_fin else Color("#ff2850"), Color(1, 0.1, 0.2, 0))
		for k in range(12):
			var a := float(k) * 0.5236 + (0.0 if float(e.get("stun", 0.0)) > 0.0 else T * 1.1)
			var L := (14.0 + sin(T * 6.0 + float(k)) * 1.8) * sc
			var tip := pos + Vector2(cos(a), sin(a)) * L
			draw_line(pos + Vector2(cos(a), sin(a)) * 8.0 * sc, tip, Color("#ffd34d") if is_fin else Color("#ff5c7a"), 2.0 * sc, true)
			draw_circle(tip, 1.8 * sc, Color("#ffd34d"))
		draw_circle(pos, 10.0 * sc, col)
		draw_arc(pos, 10.0 * sc, 0.0, TAU, 20, Color("#ffd34d"), 1.5, true)
		_draw_ellipse_fill(pos + Vector2(-3.5, -1.5) * sc, 2.8 * sc, 1.8 * sc, 0.25, Color("#ffe566"), 10)
		_draw_ellipse_fill(pos + Vector2(3.5, -1.5) * sc, 2.8 * sc, 1.8 * sc, -0.25, Color("#ffe566"), 10)
		draw_circle(pos + Vector2(-3.2, -1.5) * sc, 1.1 * sc, Color("#24020a"))
		draw_circle(pos + Vector2(3.8, -1.5) * sc, 1.1 * sc, Color("#24020a"))
	elif ty == 4: # Armored
		var hex := PackedVector2Array()
		for k in range(6):
			var a := float(k) * 1.047 + 0.52
			hex.append(pos + Vector2(cos(a), sin(a)) * 11.5 * sc)
		draw_colored_polygon(hex, Color("#3d4b5e"))
		hex.append(hex[0])
		draw_polyline(hex, Color("#cfdbe8"), 2.0, true)
		draw_circle(pos, 7.2 * sc, col)
		draw_circle(pos + Vector2(-3.0, -1.5) * sc, 2.0 * sc, Color("#ffe566"))
		draw_circle(pos + Vector2(3.0, -1.5) * sc, 2.0 * sc, Color("#ffe566"))
		draw_circle(pos + Vector2(-2.6, -1.5) * sc, 0.9 * sc, Color("#14040a"))
		draw_circle(pos + Vector2(3.4, -1.5) * sc, 0.9 * sc, Color("#14040a"))
	elif ty == 5: # Shielder
		draw_circle(pos, 9.2 * sc, col)
		draw_circle(pos + Vector2(-3, -2) * sc, 2.4 * sc, Color.WHITE)
		draw_circle(pos + Vector2(3, -2) * sc, 2.4 * sc, Color.WHITE)
		draw_circle(pos + Vector2(-2.4, -1.8) * sc, 1.1 * sc, Color("#082038"))
		draw_circle(pos + Vector2(3.6, -1.8) * sc, 1.1 * sc, Color("#082038"))
	elif ty == 6: # Slime
		draw_circle(pos, (14.0 + sin(T * 5.0) * 1.2) * sc, Color(0.65, 0.31, 1.0, 0.26))
		draw_circle(pos, 9.6 * sc, col)
		_draw_dashed_circle(pos, 11.5 * sc, Color("#7cffcb"), 1.5, 10)
		draw_circle(pos + Vector2(-3.2, -1.5) * sc, 2.4 * sc, Color("#7cffcb"))
		draw_circle(pos + Vector2(3.2, -1.5) * sc, 2.4 * sc, Color("#7cffcb"))
		draw_circle(pos + Vector2(-2.8, -1.5) * sc, 1.0 * sc, Color("#1a0526"))
		draw_circle(pos + Vector2(3.6, -1.5) * sc, 1.0 * sc, Color("#1a0526"))
	elif ty == 7: # Mitosis
		var pn := sin(T * 6.0) * 1.1 * sc
		draw_circle(pos + Vector2(-4.0 * sc - pn, 0), 7.8 * sc, col)
		draw_circle(pos + Vector2(4.0 * sc + pn, 0), 7.8 * sc, col)
		draw_circle(pos + Vector2(-4.5 * sc - pn, 0), 2.6 * sc, Color("#5c0a36"))
		draw_circle(pos + Vector2(4.5 * sc + pn, 0), 2.6 * sc, Color("#5c0a36"))
		draw_circle(pos + Vector2(-5.2 * sc - pn, -0.8 * sc), 1.0 * sc, Color.WHITE)
		draw_circle(pos + Vector2(3.8 * sc + pn, -0.8 * sc), 1.0 * sc, Color.WHITE)
	elif ty == 9: # Antibody
		var rot := T * 1.6
		draw_circle(pos, 14.0 * sc, Color(0.84, 0.51, 1.0, 0.25 + 0.2 * sin(T * 6.0)))
		var p_bot := pos + Vector2(0, 11 * sc).rotated(rot)
		var p_mid := pos + Vector2(0, -1 * sc).rotated(rot)
		var p_l := pos + Vector2(-9 * sc, -9 * sc).rotated(rot)
		var p_r := pos + Vector2(9 * sc, -9 * sc).rotated(rot)
		draw_line(p_bot, p_mid, Color("#1c0626"), 6.2 * sc, true)
		draw_line(p_mid, p_l, Color("#1c0626"), 6.2 * sc, true)
		draw_line(p_mid, p_r, Color("#1c0626"), 6.2 * sc, true)
		draw_line(p_bot, p_mid, Color("#e8b8ff"), 3.4 * sc, true)
		draw_line(p_mid, p_l, Color("#e8b8ff"), 3.4 * sc, true)
		draw_line(p_mid, p_r, Color("#e8b8ff"), 3.4 * sc, true)
		draw_line(pos + Vector2(-6.5, -6.5).rotated(rot) * sc, pos + Vector2(-10, -10).rotated(rot) * sc, Color("#ff6ba8"), 2.8 * sc, true)
		draw_line(pos + Vector2(6.5, -6.5).rotated(rot) * sc, pos + Vector2(10, -10).rotated(rot) * sc, Color("#ff6ba8"), 2.8 * sc, true)
		draw_circle(p_mid, 2.4 * sc, Color.WHITE)
	else: # Coccus (0) & Microcell (8)
		for k in range(9):
			var a := float(k) * TAU / 9.0 + (0.0 if float(e.get("stun", 0.0)) > 0.0 else T * 1.6)
			var L := (12.5 + sin(T * 9.0 + float(k)) * 1.5) * sc
			var tip := pos + Vector2(cos(a), sin(a)) * L
			draw_line(pos + Vector2(cos(a), sin(a)) * 8.5 * sc, tip, col, 1.9 * sc, true)
			draw_circle(tip, 1.3 * sc, col)
		draw_circle(pos + Vector2(w * 0.15, -w * 0.15), r_base, col)
		draw_circle(pos + Vector2(-2.0, -2.0) * sc, r_base * 0.4, col.lightened(0.35))
		var lx := cos(ang) * 1.1 * sc
		var ly := sin(ang) * 1.1 * sc
		draw_circle(pos + Vector2(-3.0, -2.0) * sc, 2.6 * sc, Color.WHITE)
		draw_circle(pos + Vector2(3.5, -2.0) * sc, 2.6 * sc, Color.WHITE)
		draw_circle(pos + Vector2(-3.0 * sc + lx, -2.0 * sc + ly), 1.2 * sc, Color("#14040a"))
		draw_circle(pos + Vector2(3.5 * sc + lx, -2.0 * sc + ly), 1.2 * sc, Color("#14040a"))

	# Status overlays
	if float(e.get("sh", 0.0)) > 0.0:
		draw_circle(pos, 14.5 * sc, Color(0.35, 0.88, 1.0, 0.22))
		draw_arc(pos, 14.5 * sc, 0.0, TAU, 20, Color("#7ee8ff"), 1.8, true)
	if float(e.get("imm", 0.0)) > 0.0:
		var ir := (15.5 + sin(T * 18.0) * 1.2) * sc
		draw_circle(pos, ir, Color(1.0, 0.86, 0.31, 0.28))
		draw_arc(pos, ir, 0.0, TAU, 20, Color("#fff280"), 2.2, true)
	if float(e.get("hf", 0.0)) > 0.0:
		draw_circle(pos, 10.5 * sc, Color(1, 1, 1, minf(0.85, float(e["hf"]) * 6.0)))
	if float(e.get("pois", 0.0)) > 0.0 or float(e.get("vn", 0.0)) > 0.0:
		var pcol := Color("#c77dff") if float(e.get("vn", 0.0)) > 0.0 else Color("#9be84a")
		for k in range(3):
			var by := (-6.0 - fmod(T * 16.0 + float(k) * 5.5, 13.0)) * sc
			draw_circle(pos + Vector2((-5.5 + float(k) * 5.5) * sc, by), (1.8 + float(k % 2) * 0.5) * sc, pcol)
	if float(e.get("bld", 0.0)) > 0.0:
		for k in range(2):
			draw_circle(pos + Vector2((-4.0 + float(k) * 8.0) * sc, (5.0 + fmod(T * 20.0 + float(k) * 6.0, 11.0)) * sc), 2.0 * sc, Color("#ff2442"))
	if float(e.get("slow", 0.0)) > 0.0:
		var spoly := PackedVector2Array()
		for k in range(7):
			var a := float(k % 6) * 1.047 + T * 0.8
			spoly.append(pos + Vector2(cos(a), sin(a)) * 15.0 * sc)
		draw_polyline(spoly, Color("#7ee8ff"), 1.8, true)
	if float(e.get("vuln", 0.0)) > 0.0:
		_draw_dashed_circle(pos, 16.5 * sc, Color("#ff9a3c"), 1.8, 12, -T * 0.9)
	if float(e.get("stun", 0.0)) > 0.0:
		draw_string(_font, pos + Vector2(-6 * sc, -20 * sc), "💫", HORIZONTAL_ALIGNMENT_LEFT, -1, int(10 * sc), Color.WHITE)

	# HP bar
	var hp_r := clampf(float(e["hp"]) / maxf(1.0, float(e["mx"])), 0.0, 1.0)
	var bar_y := pos.y - 18.0 * sc
	draw_rect(Rect2(pos.x - 12.0 * sc, bar_y, 24.0 * sc, 4.8 * sc), Color(0.05, 0.01, 0.03, 0.82))
	var hp_col := Color("#4fd36b") if hp_r > 0.5 else (Color("#ffd34d") if hp_r > 0.25 else Color("#ff3855"))
	draw_rect(Rect2(pos.x - 11.0 * sc, bar_y + 1.0 * sc, 22.0 * sc * hp_r, 2.8 * sc), hp_col)
	if float(e.get("sh", 0.0)) > 0.0 and float(e.get("msh", 0.0)) > 0.0:
		var sh_r := clampf(float(e["sh"]) / float(e["msh"]), 0.0, 1.0)
		draw_rect(Rect2(pos.x - 11.0 * sc, bar_y - 2.2 * sc, 22.0 * sc * sh_r, 2.2 * sc), Color("#5ce1ff"))
	if ty == 3:
		draw_string(_font, pos + Vector2(-6 * sc, -22 * sc), "👑", HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * sc), Color.WHITE)

func _draw_vfx(T: float) -> void:
	for v in GameState.vx:
		var u := 1.0 - maxf(0.0, float(v["t"]) / float(v["m"]))
		var al := 1.0 - u
		var pos := Vector2(float(v["x"]), float(v["y"]))
		var ty := str(v["ty"])
		var col: Color = v.get("col", Color.WHITE)
		var r_max := float(v.get("r", 30.0))
		if ty == "ring":
			var R := 8.0 + u * (r_max - 8.0)
			var w := float(v.get("w", 3.0))
			var c := col; c.a = al * 0.9
			draw_arc(pos, R, 0.0, TAU, 28, c, w * al, true)
			c.a = al * 0.22
			draw_arc(pos, R, 0.0, TAU, 28, c, w * 2.6 * al, true)
		elif ty == "crit":
			var R := 6.0 + u * r_max
			var c := col; c.a = al
			draw_arc(pos, R, 0.0, TAU, 24, c, 2.5 * al, true)
			for k in range(6):
				var a := float(k) * 1.047 + u * 0.5
				draw_line(pos + Vector2(cos(a), sin(a)) * 4.0, pos + Vector2(cos(a), sin(a)) * (R + 6.0), c, 2.0 * al, true)
		elif ty == "cloud":
			var R := 10.0 + pow(u, 0.55) * (r_max - 10.0)
			var c := col; c.a = al * 0.25
			draw_circle(pos, R, c)
			c.a = al * 0.85
			_draw_dashed_circle(pos, R, c, 2.0 * al, 18)
		elif ty == "exec":
			var s := 10.0 + u * r_max
			var c := col; c.a = al
			draw_line(pos + Vector2(-s, -s), pos + Vector2(s, s), c, 5.0 * al, true)
			draw_line(pos + Vector2(s, -s), pos + Vector2(-s, s), c, 5.0 * al, true)
			draw_line(pos + Vector2(-s, -s), pos + Vector2(s, s), Color(1, 1, 1, al), 2.0 * al, true)
			draw_line(pos + Vector2(s, -s), pos + Vector2(-s, s), Color(1, 1, 1, al), 2.0 * al, true)
		elif ty == "tentacle":
			var R := u * r_max
			var c := col; c.a = al * 0.85
			for k in range(6):
				var a := float(k) * 1.047 + u * 2.4
				var ep := pos + Vector2(cos(a), sin(a)) * R
				var cp := pos + Vector2(cos(a + 0.45), sin(a + 0.45)) * (R * 0.6)
				draw_line(pos, cp, c, 4.5 * al, true)
				draw_line(cp, ep, c, 4.0 * al, true)
				draw_circle(ep, 2.5 * al, Color(1, 0.84, 0.92, al))
			draw_arc(pos, R, 0.0, TAU, 24, c, 2.0 * al, true)
		elif ty == "meteor":
			if u < 0.25:
				var p := u / 0.25
				var mpos := pos + Vector2(90.0 * (1.0 - p), -160.0 * (1.0 - p))
				draw_line(mpos + Vector2(35, -62), mpos, Color(1.0, 0.54, 0.24, 0.8), 10.0, true)
				draw_circle(mpos, 10.0, Color("#fff4b0"))
			var eu := maxf(0.0, (u - 0.12) / 0.88)
			var ea := 1.0 - eu
			var R := 12.0 + pow(eu, 0.5) * (r_max - 12.0)
			_draw_radial_glow(pos, R, Color(1.0, 0.96, 0.7, ea * 0.85), Color(1.0, 0.43, 0.12, 0.0))
			draw_arc(pos, R, 0.0, TAU, 28, Color(1.0, 0.88, 0.4, ea), 4.0 * ea, true)
			draw_arc(pos, R * 0.65, 0.0, TAU, 24, Color(1.0, 0.42, 0.16, ea), 2.5 * ea, true)
		elif ty == "phoenix":
			var R := 12.0 + pow(u, 0.5) * (r_max - 12.0)
			_draw_radial_glow(pos, R, Color(1.0, 0.97, 0.75, al * 0.8), Color(1.0, 0.2, 0.08, 0.0))
			draw_arc(pos, R, 0.0, TAU, 28, Color(1.0, 0.83, 0.3, al), 3.5 * al, true)
			var ws := 16.0 + u * 44.0
			var wings := PackedVector2Array([
				pos + Vector2(0, 6), pos + Vector2(-ws * 0.6, -ws * 0.55), pos + Vector2(-ws, -ws * 0.15),
				pos + Vector2(-ws * 0.45, ws * 0.2), pos + Vector2(0, -6), pos + Vector2(ws * 0.45, ws * 0.2),
				pos + Vector2(ws, -ws * 0.15), pos + Vector2(ws * 0.6, -ws * 0.55)
			])
			draw_colored_polygon(wings, Color(1.0, 0.82, 0.31, al * 0.7))
		elif ty == "moon":
			var ea := sin(u * PI)
			var R := u * 440.0
			draw_arc(Vector2(320, 180), R, 0.0, TAU, 42, Color(1.0, 0.18, 0.35, al * 0.85), 8.0 * al, true)
			var mr := 46.0 + sin(u * 3.0) * 4.0
			_draw_radial_glow(Vector2(320, 115), mr * 1.7, Color(1.0, 0.16, 0.31, ea * 0.7), Color(1, 0, 0, 0))
			draw_circle(Vector2(320, 115), mr, Color(0.79, 0.07, 0.23, ea * 0.88))
			draw_circle(Vector2(332, 109), mr * 0.82, Color(0.16, 0.01, 0.05, ea * 0.88))
			draw_arc(Vector2(320, 115), mr, 0.0, TAU, 28, Color(1.0, 0.52, 0.64, ea * 0.88), 2.0, true)
