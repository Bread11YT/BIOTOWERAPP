extends Control

const BrainGraphCanvasScript = preload("res://scripts/brain_graph_canvas.gd")

var pk_cat: String = "all"
var hovered_id: String = ""

var _top_switcher: HBoxContainer
var _title_lbl: Label
var _gold_lbl: Label
var _cap_lbl: Label
var _mute_btn: Button

var _inv_panel: PanelContainer
var _inv_title: Label
var _inv_rm_btn: Button
var _inv_close_btn: Button
var _inv_tabs: HBoxContainer
var _inv_hint: Label
var _inv_grid: GridContainer
var _inv_sp_list: VBoxContainer

var _graph: Control
var _inf_panel: PanelContainer
var _inf_header: PanelContainer
var _inf_header_cat: Label
var _inf_header_name: Label
var _inf_header_icon: TextureRect
var _inf_rtl: RichTextLabel
var _inf_actions: VBoxContainer

var _sell_btn: Button
var _target_btn: Button
var _branch_btn: Button
var _cap_btn: Button
var _back_btn: Button
var _sell_confirm_time: float = -999.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()
	GameState.ui_changed.connect(_on_ui_changed)
	GameState.brain_pulsed.connect(_on_brain_pulsed)
	GameState.brain_disabled_changed.connect(_on_brain_dis)

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#160610")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var main_vbox := VBoxContainer.new()
	main_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main_vbox.add_theme_constant_override("separation", 8)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)
	margin.add_child(main_vbox)

	# Top HUD
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	main_vbox.add_child(top_bar)

	_gold_lbl = UITheme.create_pill_label("🩸 0", Color("#2b1352"), Color("#926ce6"), Color.WHITE)
	top_bar.add_child(_gold_lbl)

	_mute_btn = Button.new()
	_mute_btn.custom_minimum_size = Vector2(40, 34)
	UITheme.apply_button_colors(_mute_btn, Color("#432280"), Color("#8c66e0"))
	_mute_btn.pressed.connect(func(): SoundFX.toggle(); _refresh_mute())
	top_bar.add_child(_mute_btn)

	_top_switcher = HBoxContainer.new()
	_top_switcher.add_theme_constant_override("separation", 5)
	top_bar.add_child(_top_switcher)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(spacer)

	_cap_lbl = UITheme.create_pill_label("🧠 0/6", Color("#2b1352"), Color("#ffd34d"), Color("#ffe68a"))
	top_bar.add_child(_cap_lbl)

	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(spacer2)

	_title_lbl = UITheme.create_pill_label("Мозг №1", Color("#18082c"), Color("#754ec7"), Color("#efd9ff"))
	top_bar.add_child(_title_lbl)

	# Center 3-column body
	var center_hbox := HBoxContainer.new()
	center_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_hbox.add_theme_constant_override("separation", 10)
	main_vbox.add_child(center_hbox)

	# Left Inventory Panel (drop target to remove organs!)
	_inv_panel = _DropInventoryPanel.new()
	_inv_panel.custom_minimum_size = Vector2(270, 0)
	_inv_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#180936"), Color("#9672eb"), 3, 8))
	center_hbox.add_child(_inv_panel)

	var inv_v := VBoxContainer.new()
	inv_v.add_theme_constant_override("separation", 6)
	_inv_panel.add_child(inv_v)

	var inv_head := HBoxContainer.new()
	inv_head.add_theme_constant_override("separation", 4)
	inv_v.add_child(inv_head)
	_inv_title = Label.new()
	_inv_title.text = "Инвентарь"
	_inv_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_title.add_theme_color_override("font_color", Color("#f1e8ff"))
	_inv_title.add_theme_font_size_override("font_size", 14)
	inv_head.add_child(_inv_title)

	_inv_rm_btn = Button.new()
	_inv_rm_btn.text = "Убрать"
	UITheme.apply_button_colors(_inv_rm_btn, Color("#5b8dff"), Color("#172a73"))
	_inv_rm_btn.pressed.connect(func():
		if GameState.pk != null:
			GameState.remove_slot(GameState.ts, GameState.pk)
	)
	inv_head.add_child(_inv_rm_btn)

	_inv_close_btn = Button.new()
	_inv_close_btn.text = "✕"
	UITheme.apply_button_colors(_inv_close_btn, Color("#5b8dff"), Color("#172a73"))
	_inv_close_btn.pressed.connect(func():
		GameState.pk = null
		GameState.arm = ""
		refresh()
	)
	inv_head.add_child(_inv_close_btn)

	var tabs_scroll := ScrollContainer.new()
	tabs_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs_scroll.custom_minimum_size = Vector2(0, 30)
	inv_v.add_child(tabs_scroll)
	_inv_tabs = HBoxContainer.new()
	_inv_tabs.add_theme_constant_override("separation", 4)
	tabs_scroll.add_child(_inv_tabs)

	_inv_hint = Label.new()
	_inv_hint.text = "Перетащи в ячейку · наведи для статов"
	_inv_hint.add_theme_font_size_override("font_size", 11)
	_inv_hint.add_theme_color_override("font_color", Color(0.95, 0.91, 1.0, 0.8))
	inv_v.add_child(_inv_hint)

	var inv_scroll := ScrollContainer.new()
	inv_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inv_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inv_v.add_child(inv_scroll)

	var list_holder := VBoxContainer.new()
	list_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_scroll.add_child(list_holder)

	_inv_grid = GridContainer.new()
	_inv_grid.columns = 3
	_inv_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_grid.add_theme_constant_override("h_separation", 5)
	_inv_grid.add_theme_constant_override("v_separation", 5)
	list_holder.add_child(_inv_grid)

	_inv_sp_list = VBoxContainer.new()
	_inv_sp_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_sp_list.add_theme_constant_override("separation", 6)
	list_holder.add_child(_inv_sp_list)

	# Center Brain Graph
	var graph_wrap := Control.new()
	graph_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	graph_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_hbox.add_child(graph_wrap)

	_graph = BrainGraphCanvasScript.new()
	_graph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_graph.slot_clicked.connect(_on_graph_slot_clicked)
	_graph.organ_hovered.connect(_on_organ_hovered)
	graph_wrap.add_child(_graph)

	# Zoom controls inside Brain Graph
	var bz_box := VBoxContainer.new()
	bz_box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	bz_box.offset_left = -42
	bz_box.offset_top = -56
	bz_box.offset_right = -8
	bz_box.offset_bottom = 56
	bz_box.add_theme_constant_override("separation", 4)
	graph_wrap.add_child(bz_box)
	for pair in [["＋", 1.4], ["−", 1.0 / 1.4], ["⌂", 0.0]]:
		var zb := Button.new()
		zb.text = pair[0]
		zb.custom_minimum_size = Vector2(34, 34)
		UITheme.apply_button_colors(zb, Color("#432280"), Color("#8c66e0"))
		var fac: float = pair[1]
		zb.pressed.connect(func():
			if fac == 0.0:
				_graph.reset_view()
			else:
				_graph.zoom_at(fac)
		)
		bz_box.add_child(zb)

	# Right Inspector Panel
	_inf_panel = PanelContainer.new()
	_inf_panel.custom_minimum_size = Vector2(290, 0)
	_inf_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#180936"), Color("#9672eb"), 3, 8))
	center_hbox.add_child(_inf_panel)

	var inf_v := VBoxContainer.new()
	inf_v.add_theme_constant_override("separation", 6)
	_inf_panel.add_child(inf_v)

	_inf_header = PanelContainer.new()
	inf_v.add_child(_inf_header)
	var ih_v := VBoxContainer.new()
	ih_v.add_theme_constant_override("separation", 2)
	_inf_header.add_child(ih_v)
	_inf_header_cat = Label.new()
	_inf_header_cat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inf_header_cat.add_theme_font_size_override("font_size", 11)
	ih_v.add_child(_inf_header_cat)
	var ih_row := HBoxContainer.new()
	ih_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ih_row.add_theme_constant_override("separation", 6)
	ih_v.add_child(ih_row)
	_inf_header_icon = TextureRect.new()
	_inf_header_icon.custom_minimum_size = Vector2(24, 24)
	_inf_header_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_inf_header_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ih_row.add_child(_inf_header_icon)
	_inf_header_name = Label.new()
	_inf_header_name.add_theme_font_size_override("font_size", 17)
	ih_row.add_child(_inf_header_name)

	_inf_rtl = RichTextLabel.new()
	_inf_rtl.bbcode_enabled = true
	_inf_rtl.fit_content = false
	_inf_rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inf_rtl.add_theme_font_size_override("normal_font_size", 13)
	_inf_rtl.add_theme_color_override("default_color", Color("#f1e8ff"))
	inf_v.add_child(_inf_rtl)

	_inf_actions = VBoxContainer.new()
	_inf_actions.add_theme_constant_override("separation", 5)
	inf_v.add_child(_inf_actions)

	# Bottom Action Bar
	var bot_bar := HBoxContainer.new()
	bot_bar.add_theme_constant_override("separation", 10)
	main_vbox.add_child(bot_bar)

	_sell_btn = Button.new()
	UITheme.apply_button_colors(_sell_btn, Color("#6e1d34"), Color("#d4486b"))
	_sell_btn.pressed.connect(_on_sell_pressed)
	bot_bar.add_child(_sell_btn)

	var sp_left := Control.new()
	sp_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_bar.add_child(sp_left)

	_target_btn = Button.new()
	UITheme.apply_button_colors(_target_btn, Color("#462485"), Color("#9672eb"))
	_target_btn.pressed.connect(func():
		if GameState.ts >= 0 and GameState.ts < GameState.tw.size():
			SoundFX.sel()
			GameState.tw[GameState.ts]["tm"] = (int(GameState.tw[GameState.ts].get("tm", 0)) + 1) % 4
			refresh()
	)
	bot_bar.add_child(_target_btn)

	_branch_btn = Button.new()
	UITheme.apply_button_colors(_branch_btn, Color("#1f97eb"), Color("#d4e4f7"), Color.WHITE)
	_branch_btn.pressed.connect(func(): GameState.add_branch(GameState.ts))
	bot_bar.add_child(_branch_btn)

	_cap_btn = Button.new()
	UITheme.apply_button_colors(_cap_btn, Color("#462485"), Color("#9672eb"))
	_cap_btn.pressed.connect(func(): GameState.add_cap(GameState.ts))
	bot_bar.add_child(_cap_btn)

	var sp_right := Control.new()
	sp_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_bar.add_child(sp_right)

	_back_btn = Button.new()
	_back_btn.text = "Esc · Назад"
	UITheme.apply_button_colors(_back_btn, Color("#462485"), Color("#9672eb"))
	_back_btn.pressed.connect(close_editor)
	bot_bar.add_child(_back_btn)

func _unhandled_input(event: InputEvent) -> void:
	if not visible or GameState.pause:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: Key = (event as InputEventKey).keycode
		if kc == KEY_ESCAPE:
			if not GameState.arm.is_empty():
				GameState.arm = ""
				refresh()
			elif GameState.pk != null:
				GameState.pk = null
				refresh()
			else:
				close_editor()
			get_viewport().set_input_as_handled()
		elif kc == KEY_T:
			_target_btn.pressed.emit()
			get_viewport().set_input_as_handled()
		elif kc == KEY_E:
			_sell_btn.pressed.emit()
			get_viewport().set_input_as_handled()
		elif kc == KEY_Z and GameState.tw.size() > 1:
			SoundFX.nav()
			GameState.ts = (GameState.ts + 1) % GameState.tw.size()
			GameState.pk = null
			GameState.arm = ""
			_graph.reset_view()
			refresh()
			get_viewport().set_input_as_handled()

func close_editor() -> void:
	if visible:
		SoundFX.close()
	GameState.ts = -1
	GameState.pk = null
	GameState.arm = ""
	hovered_id = ""
	visible = false
	GameState.ui_changed.emit(1)

func _on_ui_changed(flags: int) -> void:
	if (flags & 2) != 0 or (flags & 1) != 0:
		refresh()

func _on_brain_pulsed(t: Dictionary) -> void:
	if visible and GameState.ts >= 0 and GameState.ts < GameState.tw.size() and GameState.tw[GameState.ts] == t:
		_graph.trigger_pulse()

func _on_brain_dis(t: Dictionary) -> void:
	if visible and GameState.ts >= 0 and GameState.ts < GameState.tw.size() and GameState.tw[GameState.ts] == t:
		_graph.queue_redraw()

func refresh() -> void:
	if GameState.ts < 0 or GameState.ts >= GameState.tw.size():
		if visible:
			SoundFX.close()
		visible = false
		return
	if not visible:
		SoundFX.open()
		_graph.reset_view()
	visible = true

	var t := GameState.tw[GameState.ts]
	var flat := GameState.fl(t)
	var us := 0
	for d in flat:
		if d["o"] != null:
			us += 1
	var cap_i := int(t["cap"])
	var ov := us >= cap_i

	_gold_lbl.text = "🩸 %d" % GameState.gold
	_cap_lbl.text = "🧠 %d/%d" % [us, cap_i]
	_cap_lbl.add_theme_color_override("font_color", Color("#ff7b93") if ov else Color("#ffe68a"))
	var ttl_s := "Мозг №%d" % (GameState.ts + 1)
	if t.get("sp") != null and t.get("wp") != null:
		pass
	elif float(t.get("sa", 0.0)) > 0.0:
		ttl_s += " · аура работает и без оружия"
	else:
		ttl_s += " · нужны спинной мозг и оружие"
	_title_lbl.text = ttl_s
	_refresh_mute()

	# Switcher buttons
	for c in _top_switcher.get_children():
		c.queue_free()
	if GameState.tw.size() > 1:
		for j in range(GameState.tw.size()):
			var sb := Button.new()
			sb.text = "🧠%d" % (j + 1)
			sb.custom_minimum_size = Vector2(40, 32)
			var is_cu := (j == GameState.ts)
			UITheme.apply_button_colors(sb, Color("#d9a640") if is_cu else Color("#44217d"), Color("#fff2a8") if is_cu else Color("#8a64d6"), Color("#2b1500") if is_cu else Color.WHITE)
			var idx := j
			sb.pressed.connect(func():
				SoundFX.nav()
				GameState.ts = idx
				GameState.pk = null
				GameState.arm = ""
				_graph.reset_view()
				refresh()
			)
			_top_switcher.add_child(sb)
		var nb := Button.new()
		nb.text = "▶ Z"
		UITheme.apply_button_colors(nb, Color("#432280"), Color("#8c66e0"))
		nb.pressed.connect(func():
			SoundFX.nav()
			GameState.ts = (GameState.ts + 1) % GameState.tw.size()
			GameState.pk = null
			GameState.arm = ""
			_graph.reset_view()
			refresh()
		)
		_top_switcher.add_child(nb)

	# Bottom action buttons
	var now := Time.get_ticks_msec() / 1000.0
	var refund := int(floor(float(t["paid"]) * 0.5))
	_sell_btn.text = ("E · 🗑 Точно? +%d" if (now - _sell_confirm_time < 3.0) else "E · 🗑 Продать +%d") % refund
	_target_btn.text = "T · 🎯 %s" % GameData.TM[int(t.get("tm", 0))]
	var bc_cost := GameData.branch_cost((t["br"] as Array).size())
	_branch_btn.text = "Мутация: ＋ ветка (%d)" % bc_cost
	_branch_btn.disabled = GameState.gold < bc_cost
	var cc_cost := GameData.cap_cost(cap_i)
	_cap_btn.text = "⚡ ёмкость +2 (%d)" % cc_cost
	_cap_btn.disabled = GameState.gold < cc_cost

	_refresh_inventory(t, flat, ov)
	_refresh_inspector(t, flat)
	_graph.queue_redraw()

func _refresh_mute() -> void:
	_mute_btn.text = "🔇" if SoundFX.muted else "🔊"

func _on_sell_pressed() -> void:
	if GameState.ts < 0 or GameState.ts >= GameState.tw.size():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _sell_confirm_time < 3.0:
		_sell_confirm_time = -999.0
		GameState.sell_tower(GameState.ts)
	else:
		SoundFX.sel()
		_sell_confirm_time = now
		GameState.say("Нажми ещё раз в течение 3 секунд, чтобы продать башню.")
		refresh()

func _on_graph_slot_clicked(slot: Dictionary) -> void:
	SoundFX.sel()
	if not GameState.arm.is_empty() and slot["k"] != "sp":
		if GameState.put_in_slot(GameState.ts, slot, GameState.arm):
			return
	var prev_sp: bool = GameState.pk != null and GameState.pk["k"] == "sp"
	GameState.arm = ""
	if GameState.pk != null and GameState.pk["k"] == slot["k"] and int(GameState.pk.get("i", -1)) == int(slot.get("i", -1)):
		GameState.pk = null
	else:
		GameState.pk = slot
	refresh()

func _on_organ_hovered(oid: String) -> void:
	if hovered_id != oid:
		hovered_id = oid
		if GameState.ts >= 0 and GameState.ts < GameState.tw.size():
			_refresh_inspector(GameState.tw[GameState.ts], GameState.fl(GameState.tw[GameState.ts]))

func _refresh_inventory(t: Dictionary, flat: Array, ov: bool) -> void:
	var pk_d: Variant = GameState.pk
	var mode_k: String = str(pk_d["k"]) if pk_d != null else "b"
	var nd: Variant = flat[int(pk_d["i"])] if (mode_k == "i" and pk_d != null) else null
	var cur: Variant = t.get("sp") if mode_k == "sp" else (t.get("wp") if mode_k == "w" else (nd["o"] if nd != null else null))

	_inv_rm_btn.visible = cur != null
	_inv_close_btn.visible = pk_d != null

	if mode_k == "sp":
		_inv_title.text = "Спинной мозг"
	elif mode_k == "w":
		_inv_title.text = "Оружие" + (" · " + str(GameData.O[str(cur)]["n"]) if cur != null else "")
	elif mode_k == "i":
		_inv_title.text = "Орган" + (" · " + str(GameData.O[str(cur)]["n"]) if cur != null else (" · ⚠" if ov else ""))
	else:
		_inv_title.text = "Инвентарь"

	for c in _inv_tabs.get_children():
		c.queue_free()
	for c in _inv_grid.get_children():
		c.queue_free()
	for c in _inv_sp_list.get_children():
		c.queue_free()

	if mode_k == "sp":
		_inv_tabs.get_parent().visible = false
		_inv_hint.visible = false
		_inv_grid.visible = false
		_inv_sp_list.visible = true
		if GameState.sp_inv.is_empty():
			var em := Label.new()
			em.text = "В инвентаре пусто. Купи спинной мозг (40🩸)."
			em.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_inv_sp_list.add_child(em)
		else:
			for q in GameState.sp_inv:
				var btn := Button.new()
				var lv_s := ("+%d · " % int(q["lv"])) if int(q.get("lv", 0)) > 0 else ""
				btn.text = "🧵 %sУрон %d · темп %s · R%d" % [lv_s, int(q["dmg"]), str(q["rate"]), int(q["range"])]
				btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
				UITheme.apply_button_colors(btn, Color("#4a3390"), Color("#6a52c0"))
				var sp_id := "#" + str(q["id"])
				btn.pressed.connect(func(): GameState.put_in_slot(GameState.ts, {"k": "sp"}, sp_id))
				_inv_sp_list.add_child(btn)
		return

	_inv_sp_list.visible = false
	_inv_grid.visible = true
	_inv_hint.visible = (mode_k == "b")

	var pool: Array[String] = []
	for k in GameData.K:
		if int(GameState.inv.get(k, 0)) > 0:
			var is_w := int(GameData.O[k].get("w", 0)) == 1
			if mode_k == "i" or mode_k == "b" or (is_w == (mode_k == "w")):
				pool.append(k)
	pool.sort_custom(func(a, b):
		var ca: int = int(GameData.CO[GameData.O[a]["c"]])
		var cb: int = int(GameData.CO[GameData.O[b]["c"]])
		if ca != cb:
			return ca < cb
		return int(GameData.O[a]["r"]) > int(GameData.O[b]["r"])
	)

	if mode_k != "w":
		var avail: Array = []
		for cat in GameData.CATS:
			for o_k in pool:
				if GameData.O[o_k]["c"] == cat[0]:
					avail.append(cat)
					break
		var has_cat := pk_cat == "all"
		for cat in avail:
			if cat[0] == pk_cat:
				has_cat = true
				break
		if not has_cat:
			pk_cat = "all"
		_inv_tabs.get_parent().visible = avail.size() > 1
		if avail.size() > 1:
			var all_b := Button.new()
			all_b.text = "Все (%d)" % pool.size()
			UITheme.apply_button_colors(all_b, Color("#d42b5d") if pk_cat == "all" else Color("#351b66"), Color("#ffa8c2") if pk_cat == "all" else Color("#6b4fa8"))
			all_b.add_theme_font_size_override("font_size", 11)
			all_b.pressed.connect(func(): pk_cat = "all"; SoundFX.sel(); refresh())
			_inv_tabs.add_child(all_b)
			for cat in avail:
				var cb := Button.new()
				cb.text = str(cat[1]).split(" ")[0]
				cb.tooltip_text = str(cat[1])
				var is_on: bool = pk_cat == str(cat[0])
				UITheme.apply_button_colors(cb, Color("#d42b5d") if is_on else Color("#351b66"), Color("#ffa8c2") if is_on else Color("#6b4fa8"))
				cb.add_theme_font_size_override("font_size", 11)
				var cid := str(cat[0])
				cb.pressed.connect(func(): pk_cat = cid; SoundFX.sel(); refresh())
				_inv_tabs.add_child(cb)
	else:
		_inv_tabs.get_parent().visible = false

	var vis: Array[String] = []
	for o_k in pool:
		if mode_k == "w" or pk_cat == "all" or GameData.O[o_k]["c"] == pk_cat:
			vis.append(o_k)

	if vis.is_empty():
		var em := Label.new()
		em.text = "В инвентаре пусто. Купи в лудке."
		em.add_theme_font_size_override("font_size", 12)
		_inv_grid.add_child(em)
		return

	for o_k in vis:
		var lk := false
		if mode_k == "i" and nd != null:
			var rq: String = str(GameData.O[o_k].get("rq", ""))
			if not rq.is_empty():
				var p_idx := int(nd["p"])
				var p_o = flat[p_idx]["o"] if p_idx >= 0 else null
				if p_idx < 0 or p_o == null or not rq.contains(str(p_o)):
					lk = true
		var sy := false
		if mode_k == "i" or mode_k == "b":
			sy = t.get("wp") != null and GameData.SYN.has(str(t["wp"]) + o_k)
		else:
			for q in flat:
				if q["o"] != null and GameData.SYN.has(o_k + str(q["o"])):
					sy = true
					break
		var tile := OrganTileButton.new()
		tile.setup(o_k, int(GameState.inv.get(o_k, 0)), {
			"draggable": true,
			"armed": GameState.arm == o_k,
			"locked": lk,
			"synergy": sy
		})
		tile.tile_hovered.connect(func(kid): _on_organ_hovered(kid))
		tile.tile_unhovered.connect(func(kid):
			if hovered_id == kid:
				_on_organ_hovered("")
		)
		tile.tile_clicked.connect(func(kid):
			if mode_k == "b":
				GameState.arm = "" if GameState.arm == kid else kid
				SoundFX.sel()
				refresh()
			elif GameState.pk != null:
				if GameState.arm == kid:
					GameState.put_in_slot(GameState.ts, GameState.pk, kid)
				else:
					GameState.arm = kid
					SoundFX.sel()
					refresh()
		)
		_inv_grid.add_child(tile)

func _refresh_inspector(t: Dictionary, flat: Array) -> void:
	for c in _inf_actions.get_children():
		c.queue_free()

	var id := hovered_id if not hovered_id.is_empty() else GameState.arm
	var p: Variant = GameState.pk
	if id.is_empty() and p != null and p["k"] != "sp":
		if p["k"] == "w" and t.get("wp") != null:
			id = str(t["wp"])
		elif p["k"] == "i":
			var idx := int(p["i"])
			if idx >= 0 and idx < flat.size() and flat[idx]["o"] != null:
				id = str(flat[idx]["o"])

	if not id.is_empty() and GameData.O.has(id):
		var o: Dictionary = GameData.O[id]
		var is_lg := int(o.get("lg", 0)) == 1
		var r := int(o["r"])
		var h_bg: Color = Color("#e87a14") if is_lg else ([Color.BLACK, Color("#d4982a"), Color("#3a7ce0"), Color("#8b44d9")][r])
		var h_fg := Color("#2b0c00") if (is_lg or r == 1) else (Color("#051b40") if r == 2 else Color("#1e053b"))
		_inf_header.add_theme_stylebox_override("panel", UITheme.make_panel_style(h_bg, Color("#140526"), 2, 4))
		_inf_header_cat.text = str(GameData.CN[o["c"]]) + (" · ✦ ЛЕГЕНДАРНЫЙ" if is_lg else "")
		_inf_header_cat.add_theme_color_override("font_color", h_fg)
		_inf_header_name.text = str(o["n"])
		_inf_header_name.add_theme_color_override("font_color", h_fg)
		_inf_header_icon.texture = GameData.get_organ_texture(id)
		_inf_header_icon.visible = true

		var dup := 0
		for z in flat:
			if z["o"] == id:
				dup += 1
		var inv_c := int(GameState.inv.get(id, 0))
		var in_slot: bool = hovered_id.is_empty() and GameState.arm.is_empty() and p != null and str(p["k"]) != "sp"
		var base_p := int(round(float(o["p"]) * 100.0))
		var bon_p := int(round((float(t.get("ab", 0.0)) + GameState.pk_v("prb")) * 100.0))
		var tot_p := mini(100, base_p + bon_p)
		var live := GameState.org_live(id, t)
		var kids := GameData.kids_of(id)

		var bb := "[color=#ffe485][b]%s[/b][/color]\n%s\n\n%s\n" % [str(o["t"]), GameState.place_tag_text(id, t), str(o["d"])]
		if not live.is_empty():
			bb += "\n[color=#b8f3ff]%s[/color]\n" % live
		bb += "\n[color=#d4c2ff]───────────────[/color]\n"
		bb += "Редкость: [b]%s[/b]\n" % GameData.RN[r]
		bb += "Веток открывает: [b]%s (%d)[/b]\n" % ["●".repeat(r), r]
		if GameData.SU.has(id):
			bb += "Радиус ауры: [b]%d px[/b]\n" % int(GameData.SU[id][2])
		else:
			var pstr := "100% (всегда)" if float(o["p"]) >= 1.0 else ("%d%%%s" % [tot_p, (" (%d+%d%%)" % [base_p, bon_p]) if bon_p > 0 else ""])
			bb += "Шанс: [b]%s[/b]\n" % pstr
		if int(o.get("w", 0)) == 1:
			bb += "Множители: [b]Ур ×%s · Темп ×%.2f · R×%s[/b]\n" % [str(o["dm"]), 1.0 / float(o["rt"]), str(o["rg"])]
		if GameData.TR.has(id):
			var tr: Array = GameData.TR[id]
			bb += "Триггер: [b]%s → %s[/b]\n" % [GameData.RFT[tr[0]], GameData.RFA[tr[1]]]
		bb += "Копии: [b]%s[/b]\n" % GameData.STM[o["st"]]
		bb += "Продажа: [b]%d 🩸[/b]\n" % GameData.SELLP[r]
		if dup > 1:
			bb += "\n[color=#ffb870]⚠ В этой башне уже %d шт.[/color]\n" % dup
		if not kids.is_empty():
			var kp: Array[String] = []
			for z in kids:
				kp.append("%s [b]%s[/b]" % [GameData.O[z]["i"], GameData.O[z]["n"]])
			bb += "\n[color=#c9f7b8]🔓 Открывает ниже: %s[/color]\n" % ", ".join(kp)
		var sy_lines: Array[String] = []
		var is_w := int(o.get("w", 0)) == 1
		for q in GameData.SYN.keys():
			var q_str := str(q)
			if (q_str.substr(0, 1) == id) if is_w else (q_str.substr(1, 1) == id):
				var oth: String = q_str.substr(1, 1) if is_w else q_str.substr(0, 1)
				var act := false
				if is_w:
					for z in flat:
						if z["o"] == oth:
							act = true
							break
				else:
					act = t.get("wp") == oth
				sy_lines.append("%s %s [b]%s[/b]: %s%s" % ["[color=#8fffa6]✓" if act else "[color=#ffd34d]✦", GameData.O[oth]["i"], GameData.SYN[q][0], GameData.SYN[q][1], " (АКТИВНА)[/color]" if act else "[/color]"])
		if not sy_lines.is_empty():
			bb += "\n" + "\n".join(sy_lines)
		_inf_rtl.text = bb

		if in_slot:
			var rmb := Button.new()
			rmb.text = "Убрать в инвентарь"
			UITheme.apply_button_colors(rmb, Color("#5b8dff"), Color("#172a73"))
			rmb.pressed.connect(func(): GameState.remove_slot(GameState.ts, GameState.pk))
			_inf_actions.add_child(rmb)
		elif p != null and p["k"] != "sp" and inv_c > 0 and not (p["k"] == "w" and not is_w):
			var putb := Button.new()
			putb.text = "✓ Вставить в выбранный слот"
			UITheme.apply_button_colors(putb, Color("#1a7a62"), Color("#8fffe0"))
			putb.pressed.connect(func(): GameState.put_in_slot(GameState.ts, GameState.pk, id))
			_inf_actions.add_child(putb)

		if inv_c > 0:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			_inf_actions.add_child(row)
			if inv_c >= 3:
				var mgb := Button.new()
				mgb.text = "⚗ Слить ×3"
				mgb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				UITheme.apply_button_colors(mgb, Color("#6828c9"), Color("#d8b0ff"))
				mgb.pressed.connect(func(): GameState.merge_org(id))
				row.add_child(mgb)
			var slb := Button.new()
			slb.text = "🩸 Продать +%d" % GameData.SELLP[r]
			slb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UITheme.apply_button_colors(slb, Color("#8c2228"), Color("#ff9aa2"))
			slb.pressed.connect(func(): GameState.sell_org(id, 1))
			row.add_child(slb)
	else:
		_inf_header.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#d4982a"), Color("#140526"), 2, 4))
		_inf_header_cat.text = "Башня"
		_inf_header_cat.add_theme_color_override("font_color", Color("#2b1500"))
		_inf_header_name.text = "Мозг №%d" % (GameState.ts + 1)
		_inf_header_name.add_theme_color_override("font_color", Color("#2b1500"))
		_inf_header_icon.visible = false

		var q_sp = t.get("sp")
		var us := 0
		for d in flat:
			if d["o"] != null:
				us += 1
		var w_id = t.get("wp")
		var W = GameData.O[str(w_id)] if w_id != null else null
		var p_dmg := 1.0 + GameState.pk_v("dmg")
		var p_spd := 1.0 + GameState.pk_v("spd")
		var p_rng := 1.0 + GameState.pk_v("rng")
		var bb := "Нагрузка: [b]%d/%d[/b]\n" % [us, int(t["cap"])]
		bb += "Спинной мозг: [b]%s[/b]\n" % (("урон %d%s" % [int(q_sp["dmg"]), (" (+%d)" % int(q_sp["lv"])) if int(q_sp.get("lv", 0)) > 0 else ""]) if q_sp != null else "нет")
		bb += "Оружие: [b]%s[/b]\n" % (("%s %s" % [str(W["i"]), str(W["n"])]) if W != null else "нет")
		if q_sp != null and W != null:
			var eff_d := int(round(float(q_sp["dmg"]) * float(W["dm"]) * float(t.get("am", 1.0)) * p_dmg))
			var eff_rt := snappedf(float(q_sp["rate"]) * float(W["rt"]) / float(t.get("ar", 1.0)) / p_spd, 0.01)
			var eff_rg := int(round(float(q_sp["range"]) * float(W["rg"]) * float(t.get("ag", 1.0)) * p_rng))
			bb += "Итоговый удар: [b]%d раз в %s с[/b]\n" % [eff_d, str(eff_rt)]
			bb += "Итоговая дальн.: [b]%d px[/b]\n" % eff_rg
		bb += "Бафы аур: [b]%s[/b]\n" % (("▲%d" % int(t["bf"])) if int(t.get("bf", 0)) > 0 else "нет")
		bb += "Цель: [b]%s[/b]\n" % GameData.TM[int(t.get("tm", 0))]
		bb += "Веток: [b]%d[/b]\n\n" % (t["br"] as Array).size()
		bb += "Перетащи орган из инвентаря в ячейку, или кликни по ячейке / органу, чтобы увидеть расчёты и вставить."
		_inf_rtl.text = bb

class _DropInventoryPanel extends PanelContainer:
	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		return typeof(data) == TYPE_DICTIONARY and data.get("src") == "node"

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if typeof(data) == TYPE_DICTIONARY and data.get("src") == "node" and GameState.ts >= 0:
			GameState.remove_slot(GameState.ts, {"k": data["k"], "i": int(data.get("i", -1))})
