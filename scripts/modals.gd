extends Control

var lab_tab: String = "org"
var lab_cat: String = "all"
var lab_sel: String = ""
var _mode: String = "" # "lab", "perk", "win", "codex"

var _backdrop: ColorRect
var _box: PanelContainer
var _content: VBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.04, 0.01, 0.03, 0.84)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if _mode in ["lab", "codex"]:
				close_modal()
	)
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_box = PanelContainer.new()
	_box.custom_minimum_size = Vector2(720, 520)
	_box.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#1f0a1a"), Color("#964578"), 2, 14))
	center.add_child(_box)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_box.add_child(margin)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 8)
	margin.add_child(_content)

	GameState.perk_modal_requested.connect(open_perk)
	GameState.win_modal_requested.connect(open_win)

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE and _mode in ["lab", "codex"]:
			close_modal()
			get_viewport().set_input_as_handled()

func close_modal() -> void:
	visible = false
	_mode = ""
	if GameState.pause:
		GameState.pause = false

func open_lab(tab: String = "") -> void:
	if not tab.is_empty():
		lab_tab = tab
	_mode = "lab"
	visible = true
	_box.custom_minimum_size = Vector2(740, 560)
	_render_lab()

func open_perk() -> void:
	if GameState.over:
		return
	GameState.pause = true
	_mode = "perk"
	visible = true
	_box.custom_minimum_size = Vector2(720, 340)
	_clear_content()

	var hdr := Label.new()
	hdr.text = "🧬 МУТАЦИЯ ОРГАНИЗМА — выбери 1 из 3"
	hdr.add_theme_font_size_override("font_size", 19)
	hdr.add_theme_color_override("font_color", Color("#ffd8e8"))
	_content.add_child(hdr)

	var sub := Label.new()
	sub.text = "Босс повержен! Выбери постоянное усиление для всего организма:"
	sub.add_theme_color_override("font_color", Color(0.95, 0.9, 1.0, 0.88))
	_content.add_child(sub)

	var pool := GameData.PERKS.duplicate()
	pool.shuffle()
	var grid := HBoxContainer.new()
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("separation", 10)
	_content.add_child(grid)

	for i in range(mini(3, pool.size())):
		var p: Dictionary = pool[i]
		var pid: String = str(p["id"])
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.text = ""
		UITheme.apply_button_colors(btn, Color("#361547"), Color("#a864e8"))
		var vb := VBoxContainer.new()
		vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := MarginContainer.new()
		m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		m.add_theme_constant_override("margin_left", 12)
		m.add_theme_constant_override("margin_right", 12)
		m.add_theme_constant_override("margin_top", 12)
		m.add_theme_constant_override("margin_bottom", 12)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(m)
		m.add_child(vb)

		var ico := Label.new()
		ico.text = str(p["i"])
		ico.add_theme_font_size_override("font_size", 28)
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(ico)

		var nm := Label.new()
		var cnt := GameState.pk_n(pid)
		nm.text = str(p["n"]) + ((" (есть ×%d)" % cnt) if cnt > 0 else "")
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nm.add_theme_font_size_override("font_size", 16)
		nm.add_theme_color_override("font_color", Color("#ffe485"))
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(nm)

		var ds := Label.new()
		ds.text = str(p["d"])
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ds.add_theme_font_size_override("font_size", 13)
		ds.add_theme_color_override("font_color", Color("#ebd9ff"))
		ds.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(ds)

		btn.pressed.connect(func():
			close_modal()
			GameState.pick_perk(pid)
		)
		grid.add_child(btn)

func open_win() -> void:
	GameState.pause = true
	_mode = "win"
	visible = true
	_box.custom_minimum_size = Vector2(640, 380)
	_clear_content()

	var hdr := Label.new()
	hdr.text = "👑 ПОБЕДА! АУТОИММУННЫЙ ЛЕВИАФАН ПОВЕРЖЕН!"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 19)
	hdr.add_theme_color_override("font_color", Color("#ffd34d"))
	_content.add_child(hdr)

	var p_lbl := Label.new()
	p_lbl.text = "Организм выдержал все 30 волн и сохранил иммунную стабильность."
	p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(p_lbl)

	var perk_tot := 0
	for v in GameState.perks.values():
		perk_tot += int(v)

	var stats := PanelContainer.new()
	stats.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0, 0, 0, 0.3), Color("#6b2e52"), 1, 10))
	_content.add_child(stats)
	var sg := GridContainer.new()
	sg.columns = 2
	sg.add_theme_constant_override("h_separation", 20)
	sg.add_theme_constant_override("v_separation", 8)
	stats.add_child(sg)
	for row_txt in [
		"Пройдено волн: %d" % GameState.wave,
		"Убито патогенов: %d" % GameState.kills,
		"Жизней осталось: %d/%d ❤" % [GameState.lives, GameState.max_lives],
		"Выращено мозгов: %d" % GameState.tw.size(),
		"Мутаций собрано: %d" % perk_tot,
		"Запас крови: %d 🩸" % GameState.gold
	]:
		var l := Label.new()
		l.text = row_txt
		l.add_theme_font_size_override("font_size", 14)
		sg.add_child(l)

	var act := HBoxContainer.new()
	act.alignment = BoxContainer.ALIGNMENT_CENTER
	act.add_theme_constant_override("separation", 12)
	_content.add_child(act)

	var cont_b := Button.new()
	cont_b.text = "♾ Продолжить (Бесконечный режим)"
	UITheme.apply_button_colors(cont_b, Color("#1a7a62"), Color("#8fffe0"))
	cont_b.pressed.connect(close_modal)
	act.add_child(cont_b)

	var rst_b := Button.new()
	rst_b.text = "⟲ Начать новый забег"
	UITheme.apply_button_colors(rst_b, Color("#8c2228"), Color("#ff9aa2"))
	rst_b.pressed.connect(func():
		close_modal()
		GameState.reset_game()
	)
	act.add_child(rst_b)

func open_codex() -> void:
	_mode = "codex"
	visible = true
	_box.custom_minimum_size = Vector2(760, 620)
	_clear_content()

	var hdr := HBoxContainer.new()
	_content.add_child(hdr)
	var ttl := Label.new()
	ttl.text = "📖 Справочник организма"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_font_size_override("font_size", 18)
	ttl.add_theme_color_override("font_color", Color("#ffd8e8"))
	hdr.add_child(ttl)
	var xb := Button.new()
	xb.text = "✕"
	UITheme.apply_button_colors(xb, Color("#431c31"), Color("#763354"))
	xb.pressed.connect(close_modal)
	hdr.add_child(xb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(scroll)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	scroll.add_child(vb)

	var intro := Label.new()
	intro.text = "Орган срабатывает, только если сработал его родитель. Копии одного органа в одной башне имеют убывающую отдачу (2-я копия ~65%, 3-я ~48%). Яд, кровь и змеиный яд масштабируются от урона выстрела и игнорируют броню. Волна без утечек лечит +1 ❤, победа над боссом лечит +2 ❤ и даёт выбор мутации. Финальный босс выходит на 30-й волне."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_size_override("font_size", 12)
	vb.add_child(intro)

	var eh := Label.new()
	eh.text = "🦠 Патогены и враги · %d" % GameData.EN_INF.size()
	eh.add_theme_font_size_override("font_size", 14)
	eh.add_theme_color_override("font_color", Color("#ff4d7d"))
	vb.add_child(eh)

	for z in GameData.EN_INF:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#250e1b"), Color("#682b48"), 1, 8))
		var cv := VBoxContainer.new()
		card.add_child(cv)
		var b_l := Label.new(); b_l.text = str(z[0]); b_l.add_theme_color_override("font_color", Color("#ffd8e8"))
		var s_l := Label.new(); s_l.text = str(z[1]); s_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; s_l.add_theme_font_size_override("font_size", 12)
		cv.add_child(b_l); cv.add_child(s_l)
		vb.add_child(card)

	for cat in GameData.CATS:
		var ks: Array[String] = []
		for k in GameData.K:
			if GameData.O[k]["c"] == cat[0]:
				ks.append(k)
		var ch := Label.new()
		ch.text = "%s · %d" % [str(cat[1]), ks.size()]
		ch.add_theme_font_size_override("font_size", 14)
		ch.add_theme_color_override("font_color", Color("#ff4d7d"))
		vb.add_child(ch)
		var csub := Label.new()
		csub.text = str(cat[2])
		csub.add_theme_font_size_override("font_size", 11)
		vb.add_child(csub)
		for k in ks:
			var o: Dictionary = GameData.O[k]
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#250e1b"), Color("#682b48"), 1, 8))
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 8)
			card.add_child(hb)
			var ic_r := TextureRect.new()
			ic_r.texture = GameData.get_organ_texture(k)
			ic_r.custom_minimum_size = Vector2(28, 28)
			ic_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic_r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hb.add_child(ic_r)
			var rtl := RichTextLabel.new()
			rtl.bbcode_enabled = true
			rtl.fit_content = true
			rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rtl.add_theme_font_size_override("normal_font_size", 12)
			var p_txt := "аура" if GameData.SU.has(k) else (("шанс %d%%" % int(round(float(o["p"]) * 100.0))) if float(o["p"]) < 1.0 else "всегда")
			var bb := "[b]%s[/b] · %s · %s · веток: %d · продажа %d🩸\n" % [str(o["n"]), "✦ легендарный" if int(o.get("lg", 0)) == 1 else GameData.RN[int(o["r"])], p_txt, int(o["r"]), GameData.SELLP[int(o["r"])]]
			bb += "[color=#ffe485]%s[/color] · [color=#e5ceff]%s[/color]\n%s" % [str(o["t"]), GameData.STM[o["st"]], str(o["d"])]
			if not str(o.get("rq", "")).is_empty():
				bb += "\n🔗 " + GameData.rq_text(k)
			var kd := GameData.kids_of(k)
			if not kd.is_empty():
				var kp: Array[String] = []
				for z in kd:
					kp.append("%s %s" % [GameData.O[z]["i"], GameData.O[z]["n"]])
				bb += "\n[color=#c9f7b8]🔓 Открывает ниже: %s[/color]" % ", ".join(kp)
			if GameData.TR.has(k):
				var tr: Array = GameData.TR[k]
				bb += "\n⚙ Триггер: %s → %s" % [GameData.RFT[tr[0]], GameData.RFA[tr[1]]]
			var sy := GameData.syn_list(k)
			if not sy.is_empty():
				bb += "\n[color=#ff4d7d]%s[/color]" % "\n".join(sy)
			rtl.text = bb
			hb.add_child(rtl)
			vb.add_child(card)

func _clear_content() -> void:
	for c in _content.get_children():
		c.queue_free()

func _render_lab() -> void:
	_clear_content()
	var hdr := HBoxContainer.new()
	_content.add_child(hdr)
	var ttl := Label.new()
	ttl.text = "⚗️ Биолаборатория"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_font_size_override("font_size", 19)
	ttl.add_theme_color_override("font_color", Color("#ffd8e8"))
	hdr.add_child(ttl)
	var xb := Button.new()
	xb.text = "✕"
	UITheme.apply_button_colors(xb, Color("#431c31"), Color("#763354"))
	xb.pressed.connect(close_modal)
	hdr.add_child(xb)

	# Tabs
	var sp_cnt := GameState.sp_inv.size()
	for t in GameState.tw:
		if t.get("sp") != null:
			sp_cnt += 1
	var pk_cnt := 0
	for v in GameState.perks.values():
		pk_cnt += int(v)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	_content.add_child(tabs)
	for td in [["org", "🧬 Органы"], ["sp", "🧵 Спинные мозги (%d)" % sp_cnt], ["pk", "✦ Мутации (%d)" % pk_cnt]]:
		var tb := Button.new()
		tb.text = td[1]
		var on: bool = lab_tab == str(td[0])
		UITheme.apply_button_colors(tb, Color("#d42b5d") if on else Color("#35152a"), Color("#ff9ab5") if on else Color("#75365e"))
		var tid := str(td[0])
		tb.pressed.connect(func(): SoundFX.sel(); lab_tab = tid; _render_lab())
		tabs.add_child(tb)

	if lab_tab == "org":
		var own: Array[String] = []
		for k in GameData.K:
			if int(GameState.inv.get(k, 0)) > 0:
				own.append(k)
		own.sort_custom(func(a, b):
			var ma := 1 if int(GameState.inv[a]) >= 3 else 0
			var mb := 1 if int(GameState.inv[b]) >= 3 else 0
			if ma != mb: return ma > mb
			var ca: int = int(GameData.CO[GameData.O[a]["c"]])
			var cb: int = int(GameData.CO[GameData.O[b]["c"]])
			if ca != cb: return ca < cb
			return int(GameData.O[a]["r"]) > int(GameData.O[b]["r"])
		)
		var ex_cnt := 0
		for k in own:
			ex_cnt += maxi(0, int(GameState.inv[k]) - 2)
		var top_r := HBoxContainer.new()
		_content.add_child(top_r)
		var hint := Label.new()
		hint.text = "Выбери орган, чтобы увидеть характеристики, слить 3× в редкость выше или продать."
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hint.add_theme_font_size_override("font_size", 12)
		top_r.add_child(hint)
		if ex_cnt > 0:
			var sa_b := Button.new()
			sa_b.text = "🩸 Продать всё лишнее (>2 шт)"
			UITheme.apply_button_colors(sa_b, Color("#8c2228"), Color("#ff9aa2"))
			sa_b.pressed.connect(func(): GameState.sell_all_excess(); _render_lab())
			top_r.add_child(sa_b)

		var avail: Array = []
		for c in GameData.CATS:
			for k in own:
				if GameData.O[k]["c"] == c[0]:
					avail.append(c)
					break
		var cat_valid := lab_cat == "all"
		for c in avail:
			if c[0] == lab_cat:
				cat_valid = true
				break
		if not cat_valid:
			lab_cat = "all"
		if avail.size() > 1:
			var ft := HBoxContainer.new()
			ft.add_theme_constant_override("separation", 4)
			_content.add_child(ft)
			var ab := Button.new()
			ab.text = "Все (%d)" % own.size()
			UITheme.apply_button_colors(ab, Color("#d42b5d") if lab_cat == "all" else Color("#351b66"), Color("#ffa8c2") if lab_cat == "all" else Color("#6b4fa8"))
			ab.add_theme_font_size_override("font_size", 11)
			ab.pressed.connect(func(): SoundFX.sel(); lab_cat = "all"; _render_lab())
			ft.add_child(ab)
			for c in avail:
				var cb := Button.new()
				cb.text = str(c[1]).split(" ")[0]
				cb.tooltip_text = str(c[1])
				var on: bool = lab_cat == str(c[0])
				UITheme.apply_button_colors(cb, Color("#d42b5d") if on else Color("#351b66"), Color("#ffa8c2") if on else Color("#6b4fa8"))
				cb.add_theme_font_size_override("font_size", 11)
				var cid := str(c[0])
				cb.pressed.connect(func(): SoundFX.sel(); lab_cat = cid; _render_lab())
				ft.add_child(cb)

		var vis: Array[String] = []
		for k in own:
			if lab_cat == "all" or GameData.O[k]["c"] == lab_cat:
				vis.append(k)
		if lab_sel.is_empty() or int(GameState.inv.get(lab_sel, 0)) <= 0 or not (lab_sel in vis):
			lab_sel = vis[0] if not vis.is_empty() else ""

		if not lab_sel.is_empty() and GameData.O.has(lab_sel):
			var o: Dictionary = GameData.O[lab_sel]
			var rc := GameData.rarity_color(lab_sel)
			var cnt := int(GameState.inv[lab_sel])
			var det := PanelContainer.new()
			det.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#2a1236"), rc, 2, 10))
			_content.add_child(det)
			var dhb := HBoxContainer.new()
			dhb.add_theme_constant_override("separation", 10)
			det.add_child(dhb)
			var dic := TextureRect.new()
			dic.texture = GameData.get_organ_texture(lab_sel)
			dic.custom_minimum_size = Vector2(44, 44)
			dic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			dic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			dhb.add_child(dic)
			var drtl := RichTextLabel.new()
			drtl.bbcode_enabled = true
			drtl.fit_content = true
			drtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			drtl.add_theme_font_size_override("normal_font_size", 12)
			var bb := "[b]%s[/b]  [color=#ffe485][%s · %s][/color]  ×%d\n" % [str(o["n"]), "✦ ЛЕГЕНДАРНЫЙ" if int(o.get("lg", 0)) == 1 else GameData.RN[int(o["r"])], GameData.CN[o["c"]], cnt]
			bb += "[color=#ffe485]%s[/color]  %s\n%s" % [str(o["t"]), GameState.place_tag_text(lab_sel, null), str(o["d"])]
			var kd := GameData.kids_of(lab_sel)
			if not kd.is_empty():
				var kp: Array[String] = []
				for z in kd:
					kp.append("%s %s" % [GameData.O[z]["i"], GameData.O[z]["n"]])
				bb += "\n[color=#c9f7b8]🔓 Открывает: %s[/color]" % ", ".join(kp)
			var sy := GameData.syn_list(lab_sel)
			if not sy.is_empty():
				bb += "\n[color=#ffd34d]✦ %s[/color]" % " · ".join(sy)
			drtl.text = bb
			dhb.add_child(drtl)
			var dact := VBoxContainer.new()
			dact.add_theme_constant_override("separation", 5)
			dhb.add_child(dact)
			if cnt >= 3:
				var mgb := Button.new()
				mgb.text = "⚗ Слить ×3"
				UITheme.apply_button_colors(mgb, Color("#6828c9"), Color("#d8b0ff"))
				mgb.pressed.connect(func():
					var nk := GameState.merge_org(lab_sel)
					if not nk.is_empty():
						lab_sel = nk
						lab_cat = "all"
					_render_lab()
				)
				dact.add_child(mgb)
			var slb := Button.new()
			slb.text = "🩸 Продать +%d" % GameData.SELLP[int(o["r"])]
			UITheme.apply_button_colors(slb, Color("#8c2228"), Color("#ff9aa2"))
			slb.pressed.connect(func(): GameState.sell_org(lab_sel, 1); _render_lab())
			dact.add_child(slb)

		var sc := ScrollContainer.new()
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_content.add_child(sc)
		var grid := GridContainer.new()
		grid.columns = 7
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		sc.add_child(grid)
		if vis.is_empty():
			var em := Label.new(); em.text = "В инвентаре нет свободных органов."; grid.add_child(em)
		else:
			for k in vis:
				var tile := OrganTileButton.new()
				tile.setup(k, int(GameState.inv[k]), {"armed": lab_sel == k})
				tile.tile_clicked.connect(func(kid): SoundFX.sel(); lab_sel = kid; _render_lab())
				grid.add_child(tile)

	elif lab_tab == "sp":
		var hint := Label.new()
		hint.text = "Шлифовка повышает урон на +20%, ускоряет темп на 8% и даёт +14 дальности (до +6). Можно поглощать лишние спинные мозги из инвентаря вместо полной цены крови!"
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.add_theme_font_size_override("font_size", 12)
		_content.add_child(hint)

		var sc := ScrollContainer.new()
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_content.add_child(sc)
		var grid := GridContainer.new()
		grid.columns = 3
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		sc.add_child(grid)

		var all_sp: Array[Dictionary] = []
		for i in range(GameState.tw.size()):
			var t := GameState.tw[i]
			if t.get("sp") != null:
				all_sp.append({"q": t["sp"], "loc": "Мозг №%d" % (i + 1), "eq": true, "si": -1})
		for i in range(GameState.sp_inv.size()):
			all_sp.append({"q": GameState.sp_inv[i], "loc": "Инвентарь", "eq": false, "si": i})

		if all_sp.is_empty():
			var em := Label.new(); em.text = "Нет спинных мозгов."; grid.add_child(em)
		else:
			for it in all_sp:
				var q: Dictionary = it["q"]
				var lv := int(q.get("lv", 0))
				var uc := 35 + lv * 22
				var can_feed: bool = GameState.sp_inv.size() > (0 if bool(it["eq"]) else 1)
				var card := PanelContainer.new()
				card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#2a1228"), Color("#b46cff") if lv >= 3 else (Color("#4d9bff") if lv >= 1 else Color("#75365e")), 2, 10))
				grid.add_child(card)
				var cv := VBoxContainer.new()
				cv.add_theme_constant_override("separation", 5)
				card.add_child(cv)
				var tlbl := Label.new()
				tlbl.text = "🧵 %s%s" % [("+%d · " % lv) if lv > 0 else "", it["loc"]]
				cv.add_child(tlbl)
				var slbl := Label.new()
				slbl.text = "Урон: %d · Темп: %s с · Дальн.: %d" % [int(q["dmg"]), str(q["rate"]), int(q["range"])]
				slbl.add_theme_font_size_override("font_size", 12)
				cv.add_child(slbl)
				var act := HBoxContainer.new()
				act.add_theme_constant_override("separation", 4)
				cv.add_child(act)
				if lv < 6:
					var upb := Button.new()
					upb.text = "✨ +1 (%d🩸)" % uc
					upb.disabled = GameState.gold < uc
					upb.add_theme_font_size_override("font_size", 11)
					UITheme.apply_button_colors(upb, Color("#1a7a62"), Color("#8fffe0"))
					upb.pressed.connect(func():
						if GameState.gold >= uc and int(q.get("lv", 0)) < 6:
							GameState.gold -= uc
							GameState.up_sp(q, 1)
							SoundFX.buy()
							GameState.say("✨ Спинной мозг отшлифован до +%d!" % int(q["lv"]))
							GameState.ui_changed.emit(3)
							_render_lab()
					)
					act.add_child(upb)
					if can_feed:
						var fdb := Button.new()
						fdb.text = "🧬 Погл. (10🩸)"
						fdb.disabled = GameState.gold < 10
						fdb.add_theme_font_size_override("font_size", 11)
						UITheme.apply_button_colors(fdb, Color("#6828c9"), Color("#d8b0ff"))
						fdb.pressed.connect(func():
							if GameState.gold >= 10 and int(q.get("lv", 0)) < 6:
								var di := -1
								for idx in range(GameState.sp_inv.size()):
									if GameState.sp_inv[idx] != q:
										di = idx
										break
								if di >= 0:
									GameState.gold -= 10
									GameState.sp_inv.remove_at(di)
									GameState.up_sp(q, 1)
									SoundFX.gacha()
									GameState.say("🧬 Спинной мозг поглотил запасной и вырос до +%d!" % int(q["lv"]))
									GameState.ui_changed.emit(3)
									_render_lab()
						)
						act.add_child(fdb)
				else:
					var mxb := Button.new()
					mxb.text = "Макс (+6)"
					mxb.disabled = true
					mxb.add_theme_font_size_override("font_size", 11)
					act.add_child(mxb)
				var rrb := Button.new()
				rrb.text = "🎲 25🩸"
				rrb.disabled = GameState.gold < 25
				rrb.add_theme_font_size_override("font_size", 11)
				UITheme.apply_button_colors(rrb, Color("#431c31"), Color("#763354"))
				rrb.pressed.connect(func():
					if GameState.gold >= 25:
						GameState.gold -= 25
						GameState.reroll_sp(q)
						SoundFX.gacha()
						GameState.say("🎲 Характеристики спинного мозга переброшены: урон %d, темп %s, дальн. %d" % [int(q["dmg"]), str(q["rate"]), int(q["range"])])
						GameState.ui_changed.emit(3)
						_render_lab()
				)
				act.add_child(rrb)
				if not it["eq"]:
					var ssb := Button.new()
					ssb.text = "🩸 +20"
					ssb.add_theme_font_size_override("font_size", 11)
					UITheme.apply_button_colors(ssb, Color("#8c2228"), Color("#ff9aa2"))
					var si := int(it["si"])
					ssb.pressed.connect(func():
						if si >= 0 and si < GameState.sp_inv.size():
							GameState.sp_inv.remove_at(si)
							GameState.gold += 20
							SoundFX.sell()
							GameState.say("🩸 Спинной мозг продан за +20 крови.")
							GameState.ui_changed.emit(3)
							_render_lab()
					)
					act.add_child(ssb)

	else:
		var hint := Label.new()
		hint.text = "Мутации выдаются на выбор после победы над каждым боссом (каждые 5 волн)."
		hint.add_theme_font_size_override("font_size", 12)
		_content.add_child(hint)
		var sc := ScrollContainer.new()
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_content.add_child(sc)
		var grid := GridContainer.new()
		grid.columns = 3
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		sc.add_child(grid)
		var any_pk := false
		for p in GameData.PERKS:
			var cnt := GameState.pk_n(str(p["id"]))
			if cnt > 0:
				any_pk = true
				var card := PanelContainer.new()
				card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#2c123a"), Color("#b46cff"), 2, 10))
				var cv := VBoxContainer.new()
				card.add_child(cv)
				var tl := Label.new(); tl.text = "%s %s ×%d" % [str(p["i"]), str(p["n"]), cnt]
				var dl := Label.new(); dl.text = str(p["d"]); dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; dl.add_theme_font_size_override("font_size", 12)
				cv.add_child(tl); cv.add_child(dl)
				grid.add_child(card)
		if not any_pk:
			var em := Label.new(); em.text = "Пока нет мутаций. Победи босса на 5-й волне!"; grid.add_child(em)
