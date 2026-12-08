extends Control

const BrainGraphCanvasScript = preload("res://scripts/brain_graph_canvas.gd")

var pk_cat: String = "all"
var inv_mode: String = "org" # "org" or "sp"
var hovered_id: String = ""

var _top_switcher: HBoxContainer
var _title_lbl: Label
var _gold_lbl: Label
var _mute_btn: Button

var _tab_org_btn: Button
var _tab_sp_btn: Button
var _inv_panel: PanelContainer
var _inv_title: Label
var _inv_rm_btn: Button
var _inv_close_btn: Button
var _inv_tabs: HBoxContainer
var _inv_tabs_scroll: ScrollContainer
var _inv_hint: Label
var _inv_grid: GridContainer
var _inv_sp_list: VBoxContainer
var _edge_rm_btn: Button

var _graph: Control
var _inf_panel: PanelContainer
var _rel_diagram: _RelationDiagram
var _inf_header: PanelContainer
var _inf_header_cat: Label
var _inf_header_name: Label
var _inf_rtl: RichTextLabel
var _inf_actions: VBoxContainer

var _sell_btn: Button
var _target_btn: Button
var _branch_btn: Button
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
	# 1. Fullscreen Brain Graph (never resizes when side panels update!)
	_graph = BrainGraphCanvasScript.new()
	_graph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_graph.slot_clicked.connect(_on_graph_slot_clicked)
	_graph.organ_hovered.connect(_on_organ_hovered)
	_graph.cap_upgrade_clicked.connect(func(): GameState.add_cap(GameState.ts))
	_graph.next_brain_clicked.connect(_cycle_next_brain)
	add_child(_graph)

	# 2. Floating Top HUD over the purple canopy
	_gold_lbl = UITheme.create_pill_label("🩸 0", Color("#2b1352"), Color("#926ce6"), Color.WHITE)
	_gold_lbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_gold_lbl.offset_left = 14
	_gold_lbl.offset_top = 10
	_gold_lbl.offset_right = 120
	_gold_lbl.offset_bottom = 44
	add_child(_gold_lbl)

	_mute_btn = Button.new()
	_mute_btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_mute_btn.offset_left = 128
	_mute_btn.offset_top = 10
	_mute_btn.offset_right = 166
	_mute_btn.offset_bottom = 44
	UITheme.apply_button_colors(_mute_btn, Color("#432280"), Color("#8c66e0"))
	_mute_btn.pressed.connect(func(): SoundFX.toggle(); _refresh_mute())
	add_child(_mute_btn)

	_top_switcher = HBoxContainer.new()
	_top_switcher.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_top_switcher.offset_left = -220
	_top_switcher.offset_right = 220
	_top_switcher.offset_top = 6
	_top_switcher.offset_bottom = 52
	_top_switcher.alignment = BoxContainer.ALIGNMENT_CENTER
	_top_switcher.add_theme_constant_override("separation", 8)
	add_child(_top_switcher)

	_title_lbl = UITheme.create_pill_label("Мозг №1", Color("#18082c"), Color("#754ec7"), Color("#efd9ff"))
	_title_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_title_lbl.offset_left = -322
	_title_lbl.offset_right = -14
	_title_lbl.offset_top = 10
	_title_lbl.offset_bottom = 44
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_title_lbl)

	# 3. Floating Left Inventory Panel with 2 BioWeaver Top Folder Tabs
	var left_wrap := Control.new()
	left_wrap.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left_wrap.offset_left = 12
	left_wrap.offset_right = 266
	left_wrap.offset_top = 62
	left_wrap.offset_bottom = -64
	left_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left_wrap)

	var tabs_top := HBoxContainer.new()
	tabs_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	tabs_top.offset_top = 0
	tabs_top.offset_bottom = 32
	tabs_top.add_theme_constant_override("separation", 4)
	left_wrap.add_child(tabs_top)

	_tab_org_btn = Button.new()
	_tab_org_btn.text = "◯ Органы"
	_tab_org_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_org_btn.pressed.connect(func():
		SoundFX.sel()
		inv_mode = "org"
		if GameState.pk != null and GameState.pk["k"] == "sp":
			GameState.pk = null
		refresh()
	)
	tabs_top.add_child(_tab_org_btn)

	_tab_sp_btn = Button.new()
	_tab_sp_btn.text = "◯-◇ Спинной"
	_tab_sp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_sp_btn.pressed.connect(func():
		SoundFX.sel()
		inv_mode = "sp"
		GameState.pk = {"k": "sp"}
		refresh()
	)
	tabs_top.add_child(_tab_sp_btn)

	_inv_panel = _DropInventoryPanel.new()
	_inv_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_inv_panel.offset_top = 30
	_inv_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#180836"), Color("#9672eb"), 3, 8))
	left_wrap.add_child(_inv_panel)

	var inv_v := VBoxContainer.new()
	inv_v.add_theme_constant_override("separation", 5)
	_inv_panel.add_child(inv_v)

	var inv_head := HBoxContainer.new()
	inv_head.add_theme_constant_override("separation", 4)
	inv_v.add_child(inv_head)
	_inv_title = Label.new()
	_inv_title.text = "Инвентарь"
	_inv_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_title.add_theme_color_override("font_color", Color("#f1e8ff"))
	_inv_title.add_theme_font_size_override("font_size", 13)
	inv_head.add_child(_inv_title)

	_inv_rm_btn = Button.new()
	_inv_rm_btn.text = "Убрать"
	_inv_rm_btn.add_theme_font_size_override("font_size", 11)
	UITheme.apply_button_colors(_inv_rm_btn, Color("#5b8dff"), Color("#172a73"))
	_inv_rm_btn.pressed.connect(_remove_selected_slot)
	inv_head.add_child(_inv_rm_btn)

	_inv_close_btn = Button.new()
	_inv_close_btn.text = "✕"
	_inv_close_btn.add_theme_font_size_override("font_size", 11)
	UITheme.apply_button_colors(_inv_close_btn, Color("#5b8dff"), Color("#172a73"))
	_inv_close_btn.pressed.connect(func():
		GameState.pk = null
		GameState.arm = ""
		refresh()
	)
	inv_head.add_child(_inv_close_btn)

	_inv_tabs_scroll = ScrollContainer.new()
	_inv_tabs_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_inv_tabs_scroll.custom_minimum_size = Vector2(0, 28)
	inv_v.add_child(_inv_tabs_scroll)
	_inv_tabs = HBoxContainer.new()
	_inv_tabs.add_theme_constant_override("separation", 4)
	_inv_tabs_scroll.add_child(_inv_tabs)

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

	# Edge utility buttons docked next to the left inventory panel (like BioWeaver screenshot!)
	var edge_btns := VBoxContainer.new()
	edge_btns.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	edge_btns.offset_left = 270
	edge_btns.offset_right = 304
	edge_btns.offset_top = -220
	edge_btns.offset_bottom = -68
	edge_btns.add_theme_constant_override("separation", 5)
	add_child(edge_btns)

	for zb_d in [["＋", 1.4], ["−", 1.0 / 1.4], ["⌂", 0.0]]:
		var zb := Button.new()
		zb.text = str(zb_d[0])
		zb.custom_minimum_size = Vector2(32, 32)
		UITheme.apply_button_colors(zb, Color("#351b66"), Color("#8c66e0"))
		var fac := float(zb_d[1])
		zb.pressed.connect(func():
			if fac == 0.0:
				_graph.reset_view()
			else:
				_graph.zoom_at(fac)
		)
		edge_btns.add_child(zb)

	_edge_rm_btn = Button.new()
	_edge_rm_btn.text = "✖"
	_edge_rm_btn.tooltip_text = "Убрать выбранный орган в инвентарь"
	_edge_rm_btn.custom_minimum_size = Vector2(32, 32)
	UITheme.apply_button_colors(_edge_rm_btn, Color("#5c1836"), Color("#ff5c8a"), Color("#ffd0e0"))
	_edge_rm_btn.pressed.connect(_remove_selected_slot)
	edge_btns.add_child(_edge_rm_btn)

	# 4. Floating Right Inspector Panel (with Visual Relation Diagram + Rarity Banner + Stats)
	_inf_panel = PanelContainer.new()
	_inf_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_inf_panel.offset_left = -322
	_inf_panel.offset_right = -12
	_inf_panel.offset_top = 62
	_inf_panel.offset_bottom = -64
	_inf_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#15072b"), Color("#9672eb"), 3, 8))
	add_child(_inf_panel)

	var inf_v := VBoxContainer.new()
	inf_v.add_theme_constant_override("separation", 0)
	_inf_panel.add_child(inf_v)

	_rel_diagram = _RelationDiagram.new()
	_rel_diagram.custom_minimum_size = Vector2(0, 146)
	inf_v.add_child(_rel_diagram)

	_inf_header = PanelContainer.new()
	inf_v.add_child(_inf_header)
	var ih_v := VBoxContainer.new()
	ih_v.add_theme_constant_override("separation", 1)
	_inf_header.add_child(ih_v)
	_inf_header_cat = Label.new()
	_inf_header_cat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inf_header_cat.add_theme_font_size_override("font_size", 11)
	ih_v.add_child(_inf_header_cat)
	_inf_header_name = Label.new()
	_inf_header_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inf_header_name.add_theme_font_size_override("font_size", 17)
	ih_v.add_child(_inf_header_name)

	var rtl_pad := MarginContainer.new()
	rtl_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rtl_pad.add_theme_constant_override("margin_left", 8)
	rtl_pad.add_theme_constant_override("margin_right", 8)
	rtl_pad.add_theme_constant_override("margin_top", 8)
	rtl_pad.add_theme_constant_override("margin_bottom", 4)
	inf_v.add_child(rtl_pad)

	_inf_rtl = RichTextLabel.new()
	_inf_rtl.bbcode_enabled = true
	_inf_rtl.fit_content = false
	_inf_rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inf_rtl.add_theme_font_size_override("normal_font_size", 13)
	_inf_rtl.add_theme_color_override("default_color", Color("#f1e8ff"))
	rtl_pad.add_child(_inf_rtl)

	_inf_actions = VBoxContainer.new()
	_inf_actions.add_theme_constant_override("separation", 5)
	inf_v.add_child(_inf_actions)

	# 5. Floating Bottom Action Bar (BioWeaver layout + Syringe "Мутация" button!)
	var bot_bar := HBoxContainer.new()
	bot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_bar.offset_left = 14
	bot_bar.offset_right = -14
	bot_bar.offset_top = -54
	bot_bar.offset_bottom = -8
	bot_bar.add_theme_constant_override("separation", 10)
	add_child(bot_bar)

	_sell_btn = Button.new()
	UITheme.apply_button_colors(_sell_btn, Color("#6e1d34"), Color("#d4486b"))
	_sell_btn.pressed.connect(_on_sell_pressed)
	bot_bar.add_child(_sell_btn)

	_target_btn = Button.new()
	UITheme.apply_button_colors(_target_btn, Color("#2f5fe0"), Color("#8eb5ff"), Color.WHITE)
	_target_btn.pressed.connect(func():
		if GameState.ts >= 0 and GameState.ts < GameState.tw.size():
			SoundFX.sel()
			GameState.tw[GameState.ts]["tm"] = (int(GameState.tw[GameState.ts].get("tm", 0)) + 1) % 4
			refresh()
	)
	bot_bar.add_child(_target_btn)

	var hint_b := Label.new()
	hint_b.text = "Колесо: зум · Перетаскивание: ЛКМ"
	hint_b.add_theme_font_size_override("font_size", 11)
	hint_b.add_theme_color_override("font_color", Color(0.95, 0.85, 0.9, 0.72))
	bot_bar.add_child(hint_b)

	var sp_left := Control.new()
	sp_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_bar.add_child(sp_left)

	# Syringe Injector Frame around "Мутация" button
	var syringe := HBoxContainer.new()
	syringe.add_theme_constant_override("separation", 0)
	bot_bar.add_child(syringe)

	var plunger := PanelContainer.new()
	plunger.custom_minimum_size = Vector2(28, 38)
	plunger.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#6a7185"), Color("#222633"), 2, 3))
	syringe.add_child(plunger)

	_branch_btn = Button.new()
	_branch_btn.custom_minimum_size = Vector2(210, 42)
	UITheme.apply_button_colors(_branch_btn, Color("#1f97eb"), Color("#d4e4f7"), Color.WHITE)
	_branch_btn.pressed.connect(func(): GameState.add_branch(GameState.ts))
	syringe.add_child(_branch_btn)

	var needle := PanelContainer.new()
	needle.custom_minimum_size = Vector2(22, 20)
	needle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	needle.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#8e96ab"), Color("#222633"), 2, 2))
	syringe.add_child(needle)

	var sp_right := Control.new()
	sp_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_bar.add_child(sp_right)

	_back_btn = Button.new()
	_back_btn.text = "Esc · Назад"
	UITheme.apply_button_colors(_back_btn, Color("#2f5fe0"), Color("#8eb5ff"), Color.WHITE)
	_back_btn.pressed.connect(close_editor)
	bot_bar.add_child(_back_btn)

func _remove_selected_slot() -> void:
	if GameState.pk != null:
		GameState.remove_slot(GameState.ts, GameState.pk)

func _cycle_next_brain() -> void:
	if GameState.tw.size() > 1:
		SoundFX.nav()
		GameState.ts = (GameState.ts + 1) % GameState.tw.size()
		GameState.pk = null
		GameState.arm = ""
		_graph.reset_view()
		refresh()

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
			_cycle_next_brain()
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

	if GameState.pk != null and GameState.pk["k"] == "sp":
		inv_mode = "sp"

	var t := GameState.tw[GameState.ts]
	var flat := GameState.fl(t)
	var us := 0
	for d in flat:
		if d["o"] != null:
			us += 1
	var cap_i := int(t["cap"])
	var ov := us >= cap_i

	_gold_lbl.text = "🩸 %d" % GameState.gold
	var ttl_s := "Мозг №%d" % (GameState.ts + 1)
	if t.get("sp") != null and t.get("wp") != null:
		ttl_s += " · %d/%d" % [us, cap_i]
	elif float(t.get("sa", 0.0)) > 0.0:
		ttl_s += " · аура работает и без оружия"
	else:
		ttl_s += " · нужны спинной мозг и оружие"
	_title_lbl.text = ttl_s
	_refresh_mute()

	# Top Brain Icon Switcher (BioWeaver style brains row with active us/cap badge!)
	for c in _top_switcher.get_children():
		c.queue_free()
	for j in range(GameState.tw.size()):
		var is_cu := (j == GameState.ts)
		var tw_j := GameState.tw[j]
		var fl_j := GameState.fl(tw_j)
		var us_j := 0
		for d in fl_j:
			if d["o"] != null:
				us_j += 1
		var cap_j := int(tw_j["cap"])
		var sb := Button.new()
		sb.text = ("🧠 %d/%d" % [us_j, cap_j]) if is_cu else ("🧠 %d" % (j + 1))
		sb.custom_minimum_size = Vector2(82 if is_cu else 54, 40 if is_cu else 34)
		UITheme.apply_button_colors(sb, Color("#8f2448") if is_cu else Color("#351854"), Color("#ffd34d") if is_cu else Color("#7852bf"), Color("#fff6d1") if is_cu else Color("#d9c2ff"))
		var idx := j
		sb.pressed.connect(func():
			SoundFX.nav()
			GameState.ts = idx
			GameState.pk = null
			GameState.arm = ""
			inv_mode = "org"
			_graph.reset_view()
			refresh()
		)
		_top_switcher.add_child(sb)

	# Bottom action buttons
	var now := Time.get_ticks_msec() / 1000.0
	var refund := int(floor(float(t["paid"]) * 0.5))
	_sell_btn.text = ("E · 🗑 Точно? +%d" if (now - _sell_confirm_time < 3.0) else "E · 🗑 +%d🩸") % refund
	_target_btn.text = "T · 🎯 %s" % GameData.TM[int(t.get("tm", 0))]
	var bc_cost := GameData.branch_cost((t["br"] as Array).size())
	_branch_btn.text = "Мутация (+ветка · %d🩸)" % bc_cost
	_branch_btn.disabled = GameState.gold < bc_cost

	# Style folder tabs
	var sp_active := (inv_mode == "sp")
	UITheme.apply_button_colors(_tab_org_btn, Color("#3a1e6e") if not sp_active else Color("#241145"), Color("#d2b8ff") if not sp_active else Color("#6e4eb5"), Color.WHITE if not sp_active else Color("#bba6e8"))
	UITheme.apply_button_colors(_tab_sp_btn, Color("#3a1e6e") if sp_active else Color("#241145"), Color("#d2b8ff") if sp_active else Color("#6e4eb5"), Color.WHITE if sp_active else Color("#bba6e8"))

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
	GameState.arm = ""
	if GameState.pk != null and GameState.pk["k"] == slot["k"] and int(GameState.pk.get("i", -1)) == int(slot.get("i", -1)):
		GameState.pk = null
	else:
		GameState.pk = slot
	if GameState.pk != null and GameState.pk["k"] == "sp":
		inv_mode = "sp"
	elif GameState.pk != null:
		inv_mode = "org"
	refresh()

func _on_organ_hovered(oid: String) -> void:
	if hovered_id != oid:
		hovered_id = oid
		if GameState.ts >= 0 and GameState.ts < GameState.tw.size():
			_refresh_inspector(GameState.tw[GameState.ts], GameState.fl(GameState.tw[GameState.ts]))

func _refresh_inventory(t: Dictionary, flat: Array, ov: bool) -> void:
	var pk_d: Variant = GameState.pk
	var mode_k: String = "sp" if inv_mode == "sp" else (str(pk_d["k"]) if pk_d != null else "b")
	var nd: Variant = flat[int(pk_d["i"])] if (mode_k == "i" and pk_d != null) else null
	var cur: Variant = t.get("sp") if mode_k == "sp" else (t.get("wp") if mode_k == "w" else (nd["o"] if nd != null else null))

	_inv_rm_btn.visible = cur != null
	_edge_rm_btn.visible = cur != null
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
		_inv_tabs_scroll.visible = false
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
		_inv_tabs_scroll.visible = avail.size() > 1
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
		_inv_tabs_scroll.visible = false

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
	if id.is_empty() and p != null and str(p["k"]) != "sp":
		if str(p["k"]) == "w" and t.get("wp") != null:
			id = str(t["wp"])
		elif str(p["k"]) == "i":
			var idx := int(p["i"])
			if idx >= 0 and idx < flat.size() and flat[idx]["o"] != null:
				id = str(flat[idx]["o"])

	if not id.is_empty() and GameData.O.has(id):
		var o: Dictionary = GameData.O[id]
		var is_lg := int(o.get("lg", 0)) == 1
		var r := int(o["r"])
		var h_bg: Color = Color("#e87a14") if is_lg else ([Color.BLACK, Color("#d4982a"), Color("#3a7ce0"), Color("#8b44d9")][r])
		var h_fg := Color("#2b0c00") if (is_lg or r == 1) else (Color("#051b40") if r == 2 else Color("#1e053b"))
		_inf_header.add_theme_stylebox_override("panel", UITheme.make_panel_style(h_bg, Color("#140526"), 2, 0))
		_inf_header_cat.text = str(GameData.CN[o["c"]]) + (" · ✦ ЛЕГЕНДАРНЫЙ" if is_lg else "")
		_inf_header_cat.add_theme_color_override("font_color", h_fg)
		_inf_header_name.text = str(o["n"])
		_inf_header_name.add_theme_color_override("font_color", h_fg)

		_rel_diagram.set_organ(id, t)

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

		var bb := "[color=#ffe485][b]%s[/b][/color]\n%s\n\n%s\n" % [str(o["t"]), GameState.place_tag_text(id, t), str(o["d"])]
		if not live.is_empty():
			bb += "\n[color=#b8f3ff]%s[/color]\n" % live
		bb += "\n[color=#d4c2ff]───────────────[/color]\n"
		bb += "Редкость: [b]%s[/b] · Веток: [b]%s[/b]\n" % [GameData.RN[r], "●".repeat(r)]
		if GameData.SU.has(id):
			bb += "Радиус ауры: [b]%d px[/b]\n" % int(GameData.SU[id][2])
		else:
			var pstr := "100% (всегда)" if float(o["p"]) >= 1.0 else ("%d%%%s" % [tot_p, (" (%d+%d%%)" % [base_p, bon_p]) if bon_p > 0 else ""])
			bb += "Шанс: [b]%s[/b] · Продажа: [b]%d 🩸[/b]\n" % [pstr, GameData.SELLP[r]]
		if int(o.get("w", 0)) == 1:
			bb += "Множители: [b]Ур ×%s · Темп ×%.2f · R×%s[/b]\n" % [str(o["dm"]), 1.0 / float(o["rt"]), str(o["rg"])]
		if GameData.TR.has(id):
			var tr: Array = GameData.TR[id]
			bb += "Триггер: [b]%s → %s[/b]\n" % [GameData.RFT[tr[0]], GameData.RFA[tr[1]]]
		bb += "Копии: [b]%s[/b]\n" % GameData.STM[o["st"]]
		if dup > 1:
			bb += "[color=#ffb870]⚠ В этой башне уже %d шт.[/color]\n" % dup
		_inf_rtl.text = bb

		if in_slot:
			var rmb := Button.new()
			rmb.text = "Убрать в инвентарь"
			UITheme.apply_button_colors(rmb, Color("#5b8dff"), Color("#172a73"))
			rmb.pressed.connect(_remove_selected_slot)
			_inf_actions.add_child(rmb)
		elif p != null and str(p["k"]) != "sp" and inv_c > 0 and not (str(p["k"]) == "w" and int(o.get("w", 0)) != 1):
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
		_inf_header.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#7ecfff"), Color("#140526"), 2, 0))
		_inf_header_cat.text = "Башня" if (p == null or str(p["k"]) != "sp") else "Спинной мозг"
		_inf_header_cat.add_theme_color_override("font_color", Color("#051b40"))
		_inf_header_name.text = "Мозг №%d" % (GameState.ts + 1)
		_inf_header_name.add_theme_color_override("font_color", Color("#051b40"))

		_rel_diagram.set_tower_summary(t)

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
		bb += "Цель: [b]%s[/b] · Веток: [b]%d[/b]\n\n" % [GameData.TM[int(t.get("tm", 0))], (t["br"] as Array).size()]
		bb += "Перетащи орган из инвентаря в ячейку, или кликни по ячейке / органу, чтобы увидеть связи и расчёты."
		_inf_rtl.text = bb

class _DropInventoryPanel extends PanelContainer:
	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		return typeof(data) == TYPE_DICTIONARY and data.get("src") == "node"

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if typeof(data) == TYPE_DICTIONARY and data.get("src") == "node" and GameState.ts >= 0:
			GameState.remove_slot(GameState.ts, {"k": data["k"], "i": int(data.get("i", -1))})

class _RelationDiagram extends Control:
	var _organ_id: String = ""
	var _left_tags: Array[Array] = [] # [text, color]
	var _right_tags: Array[Array] = []
	var _font: Font

	func _ready() -> void:
		_font = UITheme.get_app_font()
		clip_contents = true

	func set_organ(k: String, t: Variant) -> void:
		_organ_id = k
		_left_tags.clear()
		_right_tags.clear()
		var o: Dictionary = GameData.O[k]
		var rq: String = str(o.get("rq", ""))
		if int(o.get("w", 0)) == 1:
			_left_tags.append(["🦷 Оружие", Color("#ff9cb5")])
			_left_tags.append(["🧠 Ветка", Color("#7ee8ff")])
		elif GameData.SU.has(k):
			_left_tags.append(["🛡 Аура", Color("#8fffa6")])
			_left_tags.append(["🧠 Ветка", Color("#7ee8ff")])
		elif not rq.is_empty():
			for i in range(rq.length()):
				var c := rq.substr(i, 1)
				if GameData.O.has(c):
					_left_tags.append([str(GameData.O[c]["n"]), GameData.rarity_color(c)])
		else:
			_left_tags.append(["🧠 Ветка", Color("#7ee8ff")])

		var kids := GameData.kids_of(k)
		for z in kids:
			if _right_tags.size() < 5:
				_right_tags.append([str(GameData.O[z]["n"]), GameData.rarity_color(z)])

		var is_w := int(o.get("w", 0)) == 1
		for q in GameData.SYN.keys():
			var q_str := str(q)
			if (q_str.substr(0, 1) == k) if is_w else (q_str.substr(1, 1) == k):
				var oth: String = q_str.substr(1, 1) if is_w else q_str.substr(0, 1)
				if _right_tags.size() < 5 and GameData.O.has(oth):
					_right_tags.append(["✦ " + str(GameData.O[oth]["n"]), Color("#ffd34d")])
		if _right_tags.is_empty():
			_right_tags.append(["Эффект: " + str(o["t"]).substr(0, 14), Color("#c9b3ff")])
		var _unused_t = t
		queue_redraw()

	func set_tower_summary(t: Dictionary) -> void:
		_organ_id = str(t["wp"]) if t.get("wp") != null else ""
		_left_tags.clear()
		_right_tags.clear()
		_left_tags.append(["🧠 Мозг", Color("#ff9cb5")])
		if t.get("sp") != null:
			_left_tags.append(["🧵 Спинной", Color("#ffd34d")])
		var flat := GameState.fl(t)
		for d in flat:
			if d["o"] != null and _right_tags.size() < 5:
				var oo := str(d["o"])
				_right_tags.append([str(GameData.O[oo]["n"]), GameData.rarity_color(oo)])
		if _right_tags.is_empty():
			_right_tags.append(["Пустые слоты", Color("#9ef2ff")])
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#25104d"))
		# Subtle grid lines like BioWeaver inspector diagram
		for gx in range(0, int(size.x), 24):
			draw_line(Vector2(gx, 0), Vector2(gx, size.y), Color(1, 1, 1, 0.04), 1.0)
		for gy in range(0, int(size.y), 24):
			draw_line(Vector2(0, gy), Vector2(size.x, gy), Color(1, 1, 1, 0.04), 1.0)

		var center := size * 0.5
		var l_cnt := _left_tags.size()
		for i in range(l_cnt):
			var ty := center.y + (float(i) - float(l_cnt - 1) * 0.5) * 24.0
			var p_end := Vector2(88.0, ty)
			draw_line(Vector2(p_end.x, ty), Vector2(center.x - 24.0, center.y), Color(0.85, 0.8, 1.0, 0.55), 1.5, true)
			var col: Color = _left_tags[i][1]
			var box := Rect2(Vector2(6, ty - 9.0), Vector2(82, 18))
			draw_rect(box, Color("#15072b"))
			draw_rect(box, col, false, 1.5)
			draw_string(_font, Vector2(box.position.x + 4, ty + 4), str(_left_tags[i][0]), HORIZONTAL_ALIGNMENT_LEFT, 74, 9, Color.WHITE)

		var r_cnt := _right_tags.size()
		for i in range(r_cnt):
			var ty := center.y + (float(i) - float(r_cnt - 1) * 0.5) * 24.0
			var p_start := Vector2(size.x - 94.0, ty)
			draw_line(Vector2(center.x + 24.0, center.y), Vector2(p_start.x, ty), Color(0.85, 0.8, 1.0, 0.55), 1.5, true)
			var col: Color = _right_tags[i][1]
			var box := Rect2(Vector2(p_start.x, ty - 9.0), Vector2(88, 18))
			draw_rect(box, Color("#15072b"))
			draw_rect(box, col, false, 1.5)
			draw_string(_font, Vector2(box.position.x + 4, ty + 4), str(_right_tags[i][0]), HORIZONTAL_ALIGNMENT_LEFT, 80, 9, Color.WHITE)

		# Center node circle
		draw_circle(center, 25.0, Color(0.7, 0.45, 1.0, 0.28))
		draw_circle(center, 20.0, Color("#3a1b6e"))
		draw_arc(center, 20.0, 0.0, TAU, 24, Color("#d4c2ff"), 2.0, true)
		if not _organ_id.is_empty():
			var tex := GameData.get_organ_texture(_organ_id)
			if tex != null:
				draw_texture_rect(tex, Rect2(center - Vector2(16, 16), Vector2(32, 32)), false)
		else:
			draw_string(_font, center + Vector2(-9, 6), "🧠", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
