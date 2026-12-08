class_name OrganTileButton
extends Button

signal tile_hovered(organ_id: String)
signal tile_unhovered(organ_id: String)
signal tile_clicked(organ_id: String)

var organ_id: String = ""
var draggable: bool = false
var is_armed: bool = false
var is_locked: bool = false
var has_syn: bool = false

func setup(k: String, count: int, opts: Dictionary = {}) -> void:
	organ_id = k
	draggable = bool(opts.get("draggable", false))
	is_armed = bool(opts.get("armed", false))
	is_locked = bool(opts.get("locked", false))
	has_syn = bool(opts.get("synergy", false))
	var o: Dictionary = GameData.O[k]
	var rc: Color = GameData.rarity_color(k)
	var is_lg: bool = int(o.get("lg", 0)) == 1
	var r: int = int(o.get("r", 1))

	custom_minimum_size = Vector2(74, 72)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tooltip_text = "%s — %s" % [str(o["n"]), str(o["t"])]
	text = ""

	var bg := Color("#5e2e0c") if is_lg else Color("#2a1354")
	var bd := Color("#4de8ff") if is_armed else rc
	var st := UITheme.make_panel_style(bg, bd, 3 if is_armed else 2, 8)
	st.content_margin_left = 3
	st.content_margin_right = 3
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	var st_hov := st.duplicate()
	st_hov.bg_color = bg.lightened(0.14)
	st_hov.border_color = Color("#fff2a8") if not is_armed else Color("#4de8ff")
	add_theme_stylebox_override("normal", st)
	add_theme_stylebox_override("hover", st_hov)
	add_theme_stylebox_override("pressed", st_hov)

	for c in get_children():
		c.queue_free()

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_theme_constant_override("separation", 1)
	add_child(root)

	var tex_rect := TextureRect.new()
	tex_rect.texture = GameData.get_organ_texture(k)
	tex_rect.custom_minimum_size = Vector2(34, 34)
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tex_rect)

	var nm := Label.new()
	nm.text = str(o["n"])
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.add_theme_font_size_override("font_size", 10)
	nm.add_theme_color_override("font_color", Color("#f6ecff"))
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(nm)

	var dots := Label.new()
	dots.text = "●".repeat(r)
	dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dots.add_theme_font_size_override("font_size", 8)
	dots.add_theme_color_override("font_color", rc)
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dots)

	# Top-right count badge
	var cnt_lbl := Label.new()
	cnt_lbl.text = "×%d" % count
	cnt_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	cnt_lbl.offset_left = -30
	cnt_lbl.offset_top = 2
	cnt_lbl.offset_right = -2
	cnt_lbl.offset_bottom = 17
	cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cnt_lbl.add_theme_font_size_override("font_size", 10)
	var cst := StyleBoxFlat.new()
	cst.bg_color = Color("#6828c9") if count >= 3 else Color(0.06, 0.02, 0.12, 0.88)
	cst.border_color = Color("#ffe485") if count >= 3 else Color(1, 1, 1, 0.25)
	cst.set_border_width_all(1)
	cst.set_corner_radius_all(5)
	cst.content_margin_left = 3
	cst.content_margin_right = 3
	cnt_lbl.add_theme_stylebox_override("normal", cst)
	cnt_lbl.add_theme_color_override("font_color", Color("#fff6b8") if count >= 3 else Color.WHITE)
	cnt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cnt_lbl)

	# Top-left badges
	var bad := ""
	if has_syn:
		bad += "✦"
	if is_locked:
		bad += "🔒"
	elif not str(o.get("rq", "")).is_empty():
		bad += "🔗"
	if not bad.is_empty():
		var blbl := Label.new()
		blbl.text = bad
		blbl.position = Vector2(3, 1)
		blbl.add_theme_font_size_override("font_size", 10)
		blbl.add_theme_color_override("font_color", Color("#ffd34d") if has_syn else (Color("#ff7b93") if is_locked else Color("#9ef2ff")))
		blbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(blbl)

	if not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)
	if not mouse_entered.is_connected(_on_enter):
		mouse_entered.connect(_on_enter)
	if not mouse_exited.is_connected(_on_exit):
		mouse_exited.connect(_on_exit)

func _on_pressed() -> void:
	tile_clicked.emit(organ_id)

func _on_enter() -> void:
	tile_hovered.emit(organ_id)

func _on_exit() -> void:
	tile_unhovered.emit(organ_id)

func _get_drag_data(_at_position: Vector2) -> Variant:
	if not draggable or organ_id.is_empty():
		return null
	SoundFX.pick()
	var prev := TextureRect.new()
	prev.texture = GameData.get_organ_texture(organ_id)
	prev.custom_minimum_size = Vector2(48, 48)
	prev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	set_drag_preview(prev)
	return {"src": "inv", "id": organ_id}
