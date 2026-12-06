extends RefCounted

const BG_DARK := Color(0.075, 0.088, 0.118, 1.0)
const BG_SURFACE := Color(0.115, 0.135, 0.18, 0.98)
const BG_ELEVATED := Color(0.15, 0.175, 0.23, 1.0)
const BORDER_SUBTLE := Color(0.24, 0.29, 0.38, 1.0)
const BORDER_ACCENT := Color(0.85, 0.68, 0.28, 1.0)
const TEXT_MAIN := Color(0.92, 0.94, 0.97, 1.0)
const TEXT_MUTED := Color(0.62, 0.68, 0.78, 1.0)
const GOLD := Color(0.94, 0.76, 0.32, 1.0)

static func make_style(bg: Color, border: Color, radius: int = 8, border_w: int = 1, pad_h: int = 10, pad_v: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s

static func apply_button_accent(btn: Button, bg: Color, border: Color) -> void:
	btn.add_theme_stylebox_override("normal", make_style(bg, border, 6, 1, 12, 7))
	btn.add_theme_stylebox_override("hover", make_style(bg.lightened(0.12), border.lightened(0.15), 6, 1, 12, 7))
	btn.add_theme_stylebox_override("pressed", make_style(bg.darkened(0.15), border, 6, 1, 12, 7))
	btn.add_theme_stylebox_override("disabled", make_style(Color(0.11, 0.12, 0.15, 0.7), Color(0.2, 0.22, 0.27, 0.6), 6, 1, 12, 7))

static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 13

	# Labels
	t.set_color("font_color", "Label", TEXT_MAIN)

	# PanelContainer
	t.set_stylebox("panel", "PanelContainer", make_style(BG_SURFACE, BORDER_SUBTLE, 8, 1, 12, 10))

	# Buttons
	var btn_norm := make_style(Color(0.17, 0.20, 0.27, 1.0), Color(0.30, 0.36, 0.48, 1.0), 6, 1, 12, 7)
	var btn_hover := make_style(Color(0.22, 0.26, 0.35, 1.0), GOLD * Color(1, 1, 1, 0.75), 6, 1, 12, 7)
	var btn_press := make_style(Color(0.13, 0.15, 0.20, 1.0), GOLD, 6, 1, 12, 7)
	var btn_dis := make_style(Color(0.11, 0.12, 0.15, 0.75), Color(0.20, 0.22, 0.27, 0.5), 6, 1, 12, 7)
	for cls in ["Button", "OptionButton"]:
		t.set_stylebox("normal", cls, btn_norm)
		t.set_stylebox("hover", cls, btn_hover)
		t.set_stylebox("pressed", cls, btn_press)
		t.set_stylebox("disabled", cls, btn_dis)
		t.set_color("font_color", cls, TEXT_MAIN)
		t.set_color("font_hover_color", cls, Color.WHITE)
		t.set_color("font_disabled_color", cls, Color(0.48, 0.52, 0.60, 1.0))

	# TabContainer
	var tab_panel := make_style(Color(0.085, 0.098, 0.132, 1.0), BORDER_SUBTLE, 0, 1, 0, 0)
	tab_panel.border_width_left = 0
	tab_panel.border_width_right = 0
	tab_panel.border_width_bottom = 0
	t.set_stylebox("panel", "TabContainer", tab_panel)

	var tab_sel := make_style(BG_ELEVATED, GOLD, 6, 1, 16, 8)
	tab_sel.corner_radius_bottom_left = 0
	tab_sel.corner_radius_bottom_right = 0
	tab_sel.border_width_bottom = 2
	var tab_unsel := make_style(Color(0.10, 0.115, 0.15, 1.0), BORDER_SUBTLE, 6, 1, 16, 8)
	tab_unsel.corner_radius_bottom_left = 0
	tab_unsel.corner_radius_bottom_right = 0
	var tab_hov := make_style(Color(0.135, 0.155, 0.205, 1.0), Color(0.45, 0.52, 0.65, 1.0), 6, 1, 16, 8)
	tab_hov.corner_radius_bottom_left = 0
	tab_hov.corner_radius_bottom_right = 0
	t.set_stylebox("tab_selected", "TabContainer", tab_sel)
	t.set_stylebox("tab_unselected", "TabContainer", tab_unsel)
	t.set_stylebox("tab_hovered", "TabContainer", tab_hov)
	t.set_color("font_selected_color", "TabContainer", GOLD)
	t.set_color("font_unselected_color", "TabContainer", TEXT_MUTED)
	t.set_color("font_hovered_color", "TabContainer", TEXT_MAIN)

	# ProgressBar
	var pb_bg := make_style(Color(0.07, 0.08, 0.11, 1.0), Color(0.22, 0.25, 0.33, 1.0), 4, 1, 0, 0)
	var pb_fill := make_style(Color(0.28, 0.72, 0.45, 1.0), Color(0.4, 0.85, 0.55, 0.6), 4, 0, 0, 0)
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	# RichTextLabel / TextEdit
	var log_bg := make_style(Color(0.065, 0.075, 0.10, 1.0), BORDER_SUBTLE, 6, 1, 10, 8)
	t.set_stylebox("normal", "RichTextLabel", log_bg)
	t.set_stylebox("normal", "TextEdit", log_bg)
	t.set_stylebox("read_only", "TextEdit", log_bg)
	t.set_color("font_color", "RichTextLabel", TEXT_MAIN)

	return t

static func category_hex(category: String) -> String:
	match category:
		"COMBAT":
			return "#ff6b6b"
		"FEAT":
			return "#ffd166"
		"SOCIAL":
			return "#f48fb1"
		"HOSPITAL":
			return "#ffa94d"
		"SANCTUARY":
			return "#4dd0e1"
		"ALCHEMY":
			return "#81c784"
		"GACHA":
			return "#ba68c8"
		"PRISON":
			return "#e57373"
		"ARTISAN":
			return "#aed581"
		"EVENT":
			return "#fff176"
		"EVALUATION":
			return "#64b5f6"
		_:
			return "#90a4ae"

static func ldr_tier_description(tier_num: int) -> String:
	match tier_num:
		1:
			return "Camina en línea recta hacia el enemigo, ignora ataques de área, no usa pociones a tiempo y entra en pánico sin un superior."
		2:
			return "Mantiene orden en patrullas, esquiva ataques de área y administra talleres en la base (+50% materiales y menos discusiones)."
		3:
			return "Gestiona pociones del escuadrón al 35% de vida y emite Alertas de Crisis a tiempo en la interfaz global."
		4:
			return "Ejecuta retiradas tácticas, prioriza vidas y aplica sacrificios calculados de tropas N para salvar unidades de alta rareza."
		5:
			return "Autonomía perfecta: predice patrones AoE de jefes, evacúa con botín y elimina el riesgo de Permadeath en misiones online."
	return ""
