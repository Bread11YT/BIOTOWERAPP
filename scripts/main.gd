extends Control

const BattlefieldCanvasScript = preload("res://scripts/battlefield_canvas.gd")
const BrainEditorOverlayScript = preload("res://scripts/brain_editor_overlay.gd")
const GachaPanelScript = preload("res://scripts/gacha_panel.gd")
const ModalsScript = preload("res://scripts/modals.gd")

var _gold_lbl: Label
var _lives_lbl: Label
var _wave_lbl: Label
var _go_btn: Button
var _spd_btn: Button
var _box_btn: Button
var _bsp_btn: Button
var _lab_btn: Button
var _adr_btn: Button
var _rst_btn: Button
var _cdx_btn: Button
var _snd_btn: Button

var _battlefield: Control
var _gacha_panel: PanelContainer
var _perk_bar: HFlowContainer
var _info_lbl: Label
var _info_dot: ColorRect
var _brain_editor: Control
var _modals: Control

var _rst_confirm_time: float = -999.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var th := Theme.new()
	th.default_font = UITheme.get_app_font()
	th.default_font_size = 14
	theme = th
	_build_ui()
	GameState.ui_changed.connect(_on_ui_changed)
	GameState.message_logged.connect(_on_message_logged)
	_refresh_hud()
	_on_message_logged(GameState.get_last_info())

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#12050c")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var outer := MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("margin_left", 12)
	outer.add_theme_constant_override("margin_right", 12)
	outer.add_theme_constant_override("margin_top", 10)
	outer.add_theme_constant_override("margin_bottom", 10)
	add_child(outer)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	outer.add_child(vbox)

	# Top HUD Bar
	var bar_panel := PanelContainer.new()
	bar_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#240d1b"), Color("#6e2b4b"), 2, 12))
	vbox.add_child(bar_panel)

	var bar := HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", 7)
	bar.add_theme_constant_override("v_separation", 6)
	bar_panel.add_child(bar)

	_gold_lbl = UITheme.create_pill_label("🩸 260", Color("#2d0f1f"), Color("#9e3157"), Color("#ff9cb5"))
	bar.add_child(_gold_lbl)

	_lives_lbl = UITheme.create_pill_label("❤ 25/25", Color("#2d0f1f"), Color("#a82a45"), Color("#ff7b89"))
	bar.add_child(_lives_lbl)

	_wave_lbl = UITheme.create_pill_label("Волна 0/30", Color("#2d0f1f"), Color("#9e7226"), Color("#ffe08a"))
	bar.add_child(_wave_lbl)

	_go_btn = Button.new()
	_go_btn.text = "Волна 1"
	UITheme.apply_button_colors(_go_btn, Color("#c92452"), Color("#ff9ab5"), Color.WHITE)
	_go_btn.pressed.connect(func(): GameState.start_wave())
	bar.add_child(_go_btn)

	_spd_btn = Button.new()
	_spd_btn.text = "×1"
	_spd_btn.tooltip_text = "Скорость игры"
	UITheme.apply_button_colors(_spd_btn, Color("#371528"), Color("#763354"))
	_spd_btn.pressed.connect(func():
		GameState.spd = (GameState.spd % 3) + 1
		SoundFX.sel()
		_refresh_hud()
	)
	bar.add_child(_spd_btn)

	_box_btn = Button.new()
	_box_btn.text = "Лудка (30)"
	UITheme.apply_button_colors(_box_btn, Color("#371528"), Color("#763354"))
	_box_btn.pressed.connect(func(): GameState.roll_gacha())
	bar.add_child(_box_btn)

	_bsp_btn = Button.new()
	_bsp_btn.text = "Спинной мозг (40)"
	UITheme.apply_button_colors(_bsp_btn, Color("#371528"), Color("#763354"))
	_bsp_btn.pressed.connect(func(): GameState.buy_sp())
	bar.add_child(_bsp_btn)

	_lab_btn = Button.new()
	_lab_btn.text = "⚗️ Лаба"
	_lab_btn.tooltip_text = "Слияние и продажа органов, шлифовка спинных мозгов, мутации"
	UITheme.apply_button_colors(_lab_btn, Color("#371528"), Color("#763354"))
	_lab_btn.pressed.connect(func(): SoundFX.sel(); _modals.open_lab())
	bar.add_child(_lab_btn)

	_adr_btn = Button.new()
	_adr_btn.text = "Адреналин"
	_adr_btn.tooltip_text = "Ускоряет стрельбу ×3. Заряжается от убийств (бесплатно на 100%) или за кровь"
	UITheme.apply_button_colors(_adr_btn, Color("#371528"), Color("#763354"))
	_adr_btn.pressed.connect(func(): GameState.activate_adr())
	bar.add_child(_adr_btn)

	_rst_btn = Button.new()
	_rst_btn.text = "⟲"
	_rst_btn.tooltip_text = "Начать заново"
	UITheme.apply_button_colors(_rst_btn, Color("#371528"), Color("#763354"))
	_rst_btn.pressed.connect(_on_reset_pressed)
	bar.add_child(_rst_btn)

	_cdx_btn = Button.new()
	_cdx_btn.text = "📖"
	_cdx_btn.tooltip_text = "Справочник органов и врагов"
	UITheme.apply_button_colors(_cdx_btn, Color("#371528"), Color("#763354"))
	_cdx_btn.pressed.connect(func(): SoundFX.sel(); _modals.open_codex())
	bar.add_child(_cdx_btn)

	_snd_btn = Button.new()
	_snd_btn.text = "🔊"
	_snd_btn.tooltip_text = "Звук вкл/выкл (M)"
	UITheme.apply_button_colors(_snd_btn, Color("#371528"), Color("#763354"))
	_snd_btn.pressed.connect(func(): SoundFX.toggle(); _refresh_sound())
	bar.add_child(_snd_btn)

	# Battlefield Wrapper (stays fixed size — overlays float on top without shrinking it!)
	var bf_frame := PanelContainer.new()
	bf_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bf_frame.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#1a0710"), Color("#783052"), 2, 12))
	vbox.add_child(bf_frame)

	var bf_layer := Control.new()
	bf_layer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bf_layer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bf_frame.add_child(bf_layer)

	var aspect := AspectRatioContainer.new()
	aspect.ratio = 16.0 / 9.0
	aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bf_layer.add_child(aspect)

	_battlefield = BattlefieldCanvasScript.new()
	_battlefield.tower_or_field_clicked.connect(func(pos: Vector2): GameState.try_place_or_select(pos))
	aspect.add_child(_battlefield)

	# Zoom +/- buttons on battlefield
	var cz := HBoxContainer.new()
	cz.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cz.offset_left = -92
	cz.offset_top = -48
	cz.offset_right = -10
	cz.offset_bottom = -10
	cz.add_theme_constant_override("separation", 6)
	bf_layer.add_child(cz)
	for pair in [["＋", 1.4], ["−", 1.0 / 1.4]]:
		var zb := Button.new()
		zb.text = pair[0]
		zb.custom_minimum_size = Vector2(38, 38)
		UITheme.apply_button_colors(zb, Color(0.14, 0.05, 0.1, 0.85), Color("#8a3a60"), Color("#ffd6e5"))
		var fac: float = pair[1]
		zb.pressed.connect(func(): _battlefield.zoom_at(fac))
		cz.add_child(zb)

	# Floating Perk Bar (at top-left inside battlefield, never shrinks battlefield!)
	_perk_bar = HFlowContainer.new()
	_perk_bar.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_perk_bar.offset_left = 10
	_perk_bar.offset_top = 8
	_perk_bar.offset_right = 560
	_perk_bar.offset_bottom = 72
	_perk_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_perk_bar.add_theme_constant_override("h_separation", 6)
	_perk_bar.add_theme_constant_override("v_separation", 4)
	_perk_bar.visible = false
	bf_layer.add_child(_perk_bar)

	# Floating Gacha Panel (anchored bottom-center over battlefield, never resizes battlefield!)
	_gacha_panel = GachaPanelScript.new()
	_gacha_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_gacha_panel.offset_left = -380
	_gacha_panel.offset_right = 380
	_gacha_panel.offset_top = -236
	_gacha_panel.offset_bottom = -10
	bf_layer.add_child(_gacha_panel)

	# Bottom Info Bar (fixed height)
	var info_panel := PanelContainer.new()
	info_panel.custom_minimum_size = Vector2(0, 38)
	info_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#1f0a17"), Color("#632844"), 1, 10))
	vbox.add_child(info_panel)
	var info_h := HBoxContainer.new()
	info_h.add_theme_constant_override("separation", 8)
	info_panel.add_child(info_h)
	_info_dot = ColorRect.new()
	_info_dot.color = Color("#ff5c8a")
	_info_dot.custom_minimum_size = Vector2(8, 8)
	_info_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_h.add_child(_info_dot)
	_info_lbl = Label.new()
	_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_lbl.add_theme_font_size_override("font_size", 14)
	_info_lbl.add_theme_color_override("font_color", Color("#f5d5e1"))
	info_h.add_child(_info_lbl)

	# Brain Editor Overlay & Modals
	_brain_editor = BrainEditorOverlayScript.new()
	add_child(_brain_editor)

	_modals = ModalsScript.new()
	add_child(_modals)

func _process(_delta: float) -> void:
	var T := Time.get_ticks_msec() / 1000.0
	if _info_dot != null:
		_info_dot.modulate.a = 0.45 + 0.55 * absf(sin(T * 2.2))

	var req := GameState.adr_req()
	var free := GameState.adk >= req
	var cost := GameState.adr_cost()
	var as_txt := ""
	if GameState.adr > 0.0:
		as_txt = "⚡ Адреналин %dс" % int(ceil(GameState.adr))
	elif free:
		as_txt = "⚡ Адреналин (БЕСПЛАТНО)"
	elif GameState.adc > 0.0:
		as_txt = "Адреналин %dс (%d/%d)" % [int(ceil(GameState.adc)), GameState.adk, req]
	else:
		as_txt = "Адреналин (%d🩸 · %d/%d)" % [cost, GameState.adk, req]
	if _adr_btn.text != as_txt:
		_adr_btn.text = as_txt
	_adr_btn.disabled = (not free and (GameState.gold < cost or GameState.adc > 0.0)) or GameState.over or GameState.pause
	if GameState.adr > 0.0 or (free and GameState.adr <= 0.0):
		UITheme.apply_button_colors(_adr_btn, Color("#e68a19"), Color("#fff099"), Color("#2b0c00"))
	else:
		UITheme.apply_button_colors(_adr_btn, Color("#371528"), Color("#763354"))

	if GameState.lives <= 8:
		var pulse := 0.5 + 0.5 * sin(T * 5.0)
		_lives_lbl.add_theme_color_override("font_color", Color("#ff7b89").lerp(Color.WHITE, pulse))
	else:
		_lives_lbl.add_theme_color_override("font_color", Color("#ff7b89"))

	if _rst_confirm_time > 0.0 and T - _rst_confirm_time >= 3.0:
		_rst_confirm_time = -999.0
		_rst_btn.text = "⟲"

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_M:
			SoundFX.toggle()
			_refresh_sound()
			if _brain_editor.visible:
				_brain_editor.refresh()
			get_viewport().set_input_as_handled()

func _on_reset_pressed() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _rst_confirm_time < 3.0:
		_rst_confirm_time = -999.0
		_rst_btn.text = "⟲"
		GameState.reset_game()
	else:
		SoundFX.sel()
		_rst_confirm_time = now
		_rst_btn.text = "Точно?"

func _on_ui_changed(_flags: int) -> void:
	_refresh_hud()

func _on_message_logged(text: String) -> void:
	if _info_lbl != null:
		_info_lbl.text = text

func _refresh_sound() -> void:
	_snd_btn.text = "🔇" if SoundFX.muted else "🔊"

func _refresh_hud() -> void:
	_gold_lbl.text = "🩸 %d" % GameState.gold
	_lives_lbl.text = "❤ %d/%d" % [maxi(0, GameState.lives), GameState.max_lives]
	_wave_lbl.text = "Волна %d%s" % [GameState.wave, " ♾" if GameState.won else "/30"]

	var ea := GameState.can_early()
	if ea:
		_go_btn.disabled = false
		_go_btn.text = "⚡ Волна %d (+%d🩸)" % [GameState.wave + 1, GameState.early_bonus()]
		UITheme.apply_button_colors(_go_btn, Color("#1968b8"), Color("#a8ecff"), Color.WHITE)
	else:
		_go_btn.disabled = GameState.run or GameState.over or GameState.pause
		_go_btn.text = "👑 Финал (w30)" if GameState.wave + 1 == 30 else ("Волна %d" % (GameState.wave + 1))
		UITheme.apply_button_colors(_go_btn, Color("#c92452"), Color("#ff9ab5"), Color.WHITE)

	_spd_btn.text = "×%d" % GameState.spd
	UITheme.apply_button_colors(_spd_btn, Color("#c92452") if GameState.spd > 1 else Color("#371528"), Color("#ff9cb8") if GameState.spd > 1 else Color("#763354"))

	_box_btn.disabled = GameState.gold < 30 or GameState.over
	_bsp_btn.disabled = GameState.gold < 40 or GameState.over

	var has_merge := false
	for k in GameData.K:
		if int(GameState.inv.get(k, 0)) >= 3:
			has_merge = true
			break
	_lab_btn.text = "⚗️ Лаба ✦" if has_merge else "⚗️ Лаба"
	UITheme.apply_button_colors(_lab_btn, Color("#511d42") if has_merge else Color("#371528"), Color("#ffd34d") if has_merge else Color("#763354"))

	for c in _perk_bar.get_children():
		c.queue_free()
	var any_p := false
	for p in GameData.PERKS:
		var cnt := GameState.pk_n(str(p["id"]))
		if cnt > 0:
			any_p = true
			var pill := UITheme.create_pill_label("%s %s%s" % [str(p["i"]), str(p["n"]), (" ×%d" % cnt) if cnt > 1 else ""], Color("#2b0f3a"), Color("#8a4dbf"), Color("#f3d8ff"))
			pill.tooltip_text = str(p["d"])
			pill.mouse_filter = Control.MOUSE_FILTER_PASS
			pill.add_theme_font_size_override("font_size", 12)
			_perk_bar.add_child(pill)
	_perk_bar.visible = any_p
	_refresh_sound()
