extends PanelContainer

var hist: Array[String] = []
var cur: String = ""
var spinning: bool = false

var _spin_t: float = 0.0
var _spin_dur: float = 1.45
var _start_x: float = 0.0
var _target_x: float = 0.0
var _final_x: float = 0.0
var _tick_times: Array[float] = []
var _tick_idx: int = 0
var _tiles: Array[Control] = []

var _hist_box: HBoxContainer
var _viewport_ctrl: Control
var _track: HBoxContainer
var _status_lbl: Label
var _result_box: PanelContainer

func _ready() -> void:
	visible = false
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#1d0919"), Color("#7d3666"), 2, 12))
	_build_ui()
	GameState.gacha_opened.connect(open_gacha)
	GameState.ui_changed.connect(func(_f): _refresh_result())

func _build_ui() -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	add_child(vb)

	# Header
	var hd := HBoxContainer.new()
	hd.add_theme_constant_override("separation", 6)
	vb.add_child(hd)

	var ttl := Label.new()
	ttl.text = "🎲 ЛУДКА ОРГАНОВ"
	ttl.add_theme_font_size_override("font_size", 14)
	ttl.add_theme_color_override("font_color", Color("#ffd8e8"))
	hd.add_child(ttl)

	_hist_box = HBoxContainer.new()
	_hist_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hist_box.alignment = BoxContainer.ALIGNMENT_END
	_hist_box.add_theme_constant_override("separation", 4)
	hd.add_child(_hist_box)

	var close_b := Button.new()
	close_b.text = "✕"
	UITheme.apply_button_colors(close_b, Color("#431c31"), Color("#763354"))
	close_b.pressed.connect(func(): spinning = false; visible = false)
	hd.add_child(close_b)

	# Tape viewport
	_viewport_ctrl = _TapeViewport.new()
	_viewport_ctrl.custom_minimum_size = Vector2(0, 78)
	_viewport_ctrl.clip_contents = true
	_viewport_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	_viewport_ctrl.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if spinning:
				_finish_spin()
	)
	vb.add_child(_viewport_ctrl)

	var bg_tape := ColorRect.new()
	bg_tape.color = Color("#12050f")
	bg_tape.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport_ctrl.add_child(bg_tape)

	_track = HBoxContainer.new()
	_track.add_theme_constant_override("separation", 6)
	_track.position = Vector2(0, 8)
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport_ctrl.add_child(_track)

	var pin := ColorRect.new()
	pin.color = Color("#ffd34d")
	pin.set_anchors_preset(Control.PRESET_CENTER_TOP)
	pin.offset_left = -1
	pin.offset_top = 0
	pin.offset_right = 1
	pin.offset_bottom = 78
	pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport_ctrl.add_child(pin)

	_status_lbl = Label.new()
	_status_lbl.text = "Крутим биокапсулу... (нажми на ленту, чтобы пропустить)"
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", Color(0.95, 0.9, 1.0, 0.78))
	vb.add_child(_status_lbl)

	_result_box = PanelContainer.new()
	vb.add_child(_result_box)

func open_gacha(win_k: String) -> void:
	visible = true
	cur = win_k
	spinning = true
	hist.push_front(win_k)
	if hist.size() > 6:
		hist.resize(6)
	add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#1d0919"), Color("#7d3666"), 2, 12))
	_rebuild_history()

	for c in _track.get_children():
		c.queue_free()
	_tiles.clear()

	const N := 34
	const WIN := 27
	for i in range(N):
		var k := win_k if i == WIN else GameState.rnd_organ(0)
		var o: Dictionary = GameData.O[k]
		var rc := GameData.rarity_color(k)
		var is_lg := int(o.get("lg", 0)) == 1
		var tile := PanelContainer.new()
		tile.custom_minimum_size = Vector2(64, 62)
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#4a250a") if is_lg else Color("#241238"), rc, 2, 8))
		var tv := VBoxContainer.new()
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(tv)
		var tex := TextureRect.new()
		tex.texture = GameData.get_organ_texture(k)
		tex.custom_minimum_size = Vector2(32, 32)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(tex)
		var nl := Label.new()
		nl.text = str(o["n"])
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.clip_text = true
		nl.add_theme_font_size_override("font_size", 9)
		nl.add_theme_color_override("font_color", Color("#f6e8ff"))
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(nl)
		_track.add_child(tile)
		_tiles.append(tile)

	await get_tree().process_frame
	var view_w := maxf(300.0, _viewport_ctrl.size.x)
	var step := 70.0
	var jitter := (randf() - 0.5) * 26.0
	_final_x = view_w * 0.5 - (float(WIN) * step + 32.0)
	_target_x = _final_x + jitter
	_start_x = 0.0
	_track.position.x = 0.0
	_spin_t = 0.0

	_tick_times.clear()
	_tick_idx = 0
	for i in range(1, 19):
		_tick_times.append(1.42 * (1.0 - pow(1.0 - float(i) / 18.0, 2.2)))

	_status_lbl.visible = true
	_result_box.visible = false

func _process(delta: float) -> void:
	if not spinning:
		return
	_spin_t += delta
	while _tick_idx < _tick_times.size() and _spin_t >= _tick_times[_tick_idx]:
		_tick_idx += 1
		SoundFX.gtick(float(_tick_idx) / 18.0)
	var u := clampf(_spin_t / _spin_dur, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 3.2)
	_track.position.x = lerpf(_start_x, _target_x, ease_u)
	if _spin_t >= _spin_dur:
		_finish_spin()

func _finish_spin() -> void:
	if not spinning:
		return
	spinning = false
	_track.position.x = _final_x
	if _tiles.size() > 27:
		_tiles[27].add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#47311a"), Color("#fff2a8"), 3, 8))
	var o: Dictionary = GameData.O[cur]
	var rc := GameData.rarity_color(cur)
	add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#1d0919"), rc, 2, 12))
	SoundFX.drop(int(o["r"]), int(o.get("lg", 0)) == 1)
	GameState.say("Лудка выдала: %s %s (%s) — %s" % [str(o["i"]), str(o["n"]), "легендарный" if int(o.get("lg", 0)) == 1 else GameData.RN[int(o["r"])], str(o["t"])])
	_status_lbl.visible = false
	_refresh_result()

func _rebuild_history() -> void:
	for c in _hist_box.get_children():
		c.queue_free()
	for h in hist:
		var hb := Button.new()
		hb.text = str(GameData.O[h]["i"]) + " " + str(GameData.O[h]["n"])
		hb.add_theme_font_size_override("font_size", 11)
		var rc := GameData.rarity_color(h)
		UITheme.apply_button_colors(hb, Color("#3a1e4d") if h == cur else Color("#241133"), rc)
		var hk := h
		hb.pressed.connect(func():
			spinning = false
			cur = hk
			SoundFX.sel()
			_rebuild_history()
			_refresh_result()
		)
		_hist_box.add_child(hb)

func _refresh_result() -> void:
	if not visible or spinning or cur.is_empty() or not GameData.O.has(cur):
		return
	_result_box.visible = true
	for c in _result_box.get_children():
		c.queue_free()

	var o: Dictionary = GameData.O[cur]
	var rc := GameData.rarity_color(cur)
	var is_lg := int(o.get("lg", 0)) == 1
	var r := int(o["r"])
	var cnt := int(GameState.inv.get(cur, 0))
	_result_box.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#32140a") if is_lg else Color("#2a1236"), rc, 2, 9))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	_result_box.add_child(hb)

	var ic_bg := PanelContainer.new()
	ic_bg.custom_minimum_size = Vector2(52, 52)
	ic_bg.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#220c30"), rc, 2, 10))
	var ic_tex := TextureRect.new()
	ic_tex.texture = GameData.get_organ_texture(cur)
	ic_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic_bg.add_child(ic_tex)
	hb.add_child(ic_bg)

	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rtl.add_theme_font_size_override("normal_font_size", 12)
	var kids := GameData.kids_of(cur)
	var sy := GameData.syn_list(cur)
	var bb := "[b]%s[/b]  [color=#ffe485][%s · %s][/color]  [color=#e5ceff]×%d в сумке[/color]\n" % [str(o["n"]), "✦ ЛЕГЕНДАРНЫЙ" if is_lg else GameData.RN[r], GameData.CN[o["c"]], cnt]
	bb += "[color=#ffe485]%s[/color]  %s  [color=#e5ceff]Веток: %s[/color]\n" % [str(o["t"]), GameState.place_tag_text(cur, null), "●".repeat(r)]
	bb += str(o["d"])
	if not kids.is_empty():
		var kp: Array[String] = []
		for z in kids:
			kp.append("%s %s" % [GameData.O[z]["i"], GameData.O[z]["n"]])
		bb += "\n[color=#c9f7b8]🔓 Открывает: %s[/color]" % ", ".join(kp)
	if not sy.is_empty():
		bb += "\n[color=#ffd34d]✦ Синергии: %s[/color]" % " · ".join(sy)
	rtl.text = bb
	hb.add_child(rtl)

	var act_col := HBoxContainer.new()
	act_col.add_theme_constant_override("separation", 6)
	hb.add_child(act_col)

	var again_b := Button.new()
	again_b.text = "🎲 Ещё (30🩸)"
	again_b.disabled = GameState.gold < 30 or GameState.over
	UITheme.apply_button_colors(again_b, Color("#431c31"), Color("#763354"))
	again_b.pressed.connect(func(): GameState.roll_gacha())
	act_col.add_child(again_b)

	if cnt >= 3:
		var mg_b := Button.new()
		mg_b.text = "⚗ Слить ×3"
		UITheme.apply_button_colors(mg_b, Color("#6828c9"), Color("#d8b0ff"))
		mg_b.pressed.connect(func(): GameState.merge_org(cur))
		act_col.add_child(mg_b)
	if cnt > 0:
		var sl_b := Button.new()
		sl_b.text = "🩸 +%d" % GameData.SELLP[r]
		UITheme.apply_button_colors(sl_b, Color("#8c2228"), Color("#ff9aa2"))
		sl_b.pressed.connect(func(): GameState.sell_org(cur, 1))
		act_col.add_child(sl_b)

class _TapeViewport extends Control:
	pass
