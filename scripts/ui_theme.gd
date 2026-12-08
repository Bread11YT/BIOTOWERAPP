class_name UITheme
extends RefCounted

static var _app_font: Font = null

static func get_app_font() -> Font:
	if _app_font == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Segoe UI", "Segoe UI Emoji", "Segoe UI Symbol", "Arial", "Noto Sans", "DejaVu Sans"])
		sf.allow_system_fallback = true
		_app_font = sf
	return _app_font

static func make_panel_style(bg: Color = Color("#1c0a3b"), border: Color = Color("#9672eb"), bw: int = 2, radius: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 4
	return s

static func make_button_style(bg: Color, border: Color, bw: int = 2, radius: int = 7) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 5
	s.content_margin_bottom = 5
	return s

static func apply_button_colors(btn: Button, bg: Color, border: Color, text_col: Color = Color("#f9e4ec")) -> void:
	btn.add_theme_stylebox_override("normal", make_button_style(bg, border))
	btn.add_theme_stylebox_override("hover", make_button_style(bg.lightened(0.14), border.lightened(0.2)))
	btn.add_theme_stylebox_override("pressed", make_button_style(bg.darkened(0.18), border))
	var dis := make_button_style(bg.darkened(0.45), border.darkened(0.45))
	dis.bg_color.a = 0.5
	dis.border_color.a = 0.5
	btn.add_theme_stylebox_override("disabled", dis)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(text_col.r, text_col.g, text_col.b, 0.42))

static func create_pill_label(text: String, bg: Color, border: Color, fg: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	var st := make_panel_style(bg, border, 2, 14)
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	lbl.add_theme_stylebox_override("normal", st)
	lbl.add_theme_color_override("font_color", fg)
	lbl.add_theme_font_size_override("font_size", 15)
	return lbl
