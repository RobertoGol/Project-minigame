extends RefCounted

# ------------------------------------------------------------
# Цветовая палитра Fallout 76 × Log Horizon
# ------------------------------------------------------------
const COLOR_BG_DARK      = Color(0.04, 0.05, 0.04, 1.0)   # почти чёрный фон
const COLOR_BG_PANEL     = Color(0.07, 0.09, 0.07, 0.95)  # панель
const COLOR_BORDER_AMBER = Color(0.92, 0.62, 0.18, 0.9)   # янтарный	border (Fallout 76 акцент)
const COLOR_BORDER_GOLD  = Color(1.0, 0.78, 0.25, 0.9)    # золото (заголовки)
const COLOR_TEXT_MAIN    = Color(0.92, 0.94, 0.88, 1.0)   # основной текст
const COLOR_TEXT_DIM     = Color(0.62, 0.70, 0.62, 1.0)   # приглушённый текст
const COLOR_TEXT_GREEN   = Color(0.55, 0.95, 0.55, 1.0)   # терминал зелёный
const COLOR_TEXT_RED     = Color(0.95, 0.45, 0.45, 1.0)   # тревога / HP
const COLOR_TEXT_BLUE    = Color(0.55, 0.75, 0.95, 1.0)   # MP / магия
const COLOR_ACCENT       = Color(1.0, 0.78, 0.25, 1.0)    # общий акцент

# ------------------------------------------------------------
# StyleBox
# ------------------------------------------------------------
static func panel_style(bg: Color, border: Color = COLOR_BORDER_AMBER, radius: int = 6) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 9.0
	style.content_margin_bottom = 9.0
	return style

static func button_style(bg: Color, border: Color = COLOR_BORDER_AMBER, radius: int = 5) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style

# ------------------------------------------------------------
# Контейнеры
# ------------------------------------------------------------
static func make_panel(bg: Color = COLOR_BG_PANEL) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", panel_style(bg))
	return panel

static func make_vbox(separation: int = 8) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	return box

static func make_hbox(separation: int = 8) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	return box

static func make_grid(columns: int = 2, h_sep: int = 16, v_sep: int = 8) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", h_sep)
	grid.add_theme_constant_override("v_separation", v_sep)
	return grid

static func make_scroll() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return scroll

static func make_margin(l: int = 12, r: int = 12, t: int = 10, b: int = 10) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", l)
	margin.add_theme_constant_override("margin_right", r)
	margin.add_theme_constant_override("margin_top", t)
	margin.add_theme_constant_override("margin_bottom", b)
	return margin

# ------------------------------------------------------------
# Текст
# ------------------------------------------------------------
static func make_label(text: String, size: int = 15, color: Color = COLOR_TEXT_MAIN) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

static func make_title(text: String, size: int = 26) -> Label:
	var label := make_label(text, size, COLOR_BORDER_GOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label

static func make_section_header(text: String) -> Label:
	var label := make_label(text, 16, COLOR_BORDER_GOLD)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.02, 0.85))
	return label

static func make_hint(text: String) -> Label:
	return make_label(text, 12, COLOR_TEXT_DIM)

# ------------------------------------------------------------
# Кнопки
# ------------------------------------------------------------
static func make_button(text: String, min_size: Vector2 = Vector2(300, 46)) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", Color(0.93, 0.91, 0.84))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.88, 0.45))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.86, 0.35))
	button.add_theme_stylebox_override("normal", button_style(Color(0.09, 0.11, 0.09, 0.94), COLOR_BORDER_AMBER))
	button.add_theme_stylebox_override("hover", button_style(Color(0.16, 0.18, 0.13, 0.97), COLOR_BORDER_GOLD))
	button.add_theme_stylebox_override("pressed", button_style(Color(0.22, 0.20, 0.10, 0.98), COLOR_BORDER_GOLD))
	button.add_theme_stylebox_override("focus", button_style(Color(0.14, 0.16, 0.11, 0.96), COLOR_BORDER_GOLD))
	button.add_theme_stylebox_override("disabled", button_style(Color(0.06, 0.07, 0.06, 0.9), Color(0.35, 0.30, 0.20)))
	button.add_theme_color_override("font_disabled_color", Color(0.45, 0.45, 0.40))
	return button

static func make_icon_button(icon: String, min_size: Vector2 = Vector2(46, 46)) -> Button:
	var button := Button.new()
	button.text = icon
	button.custom_minimum_size = min_size
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
	button.add_theme_stylebox_override("normal", button_style(Color(0.09, 0.11, 0.09, 0.94), COLOR_BORDER_AMBER, 4))
	button.add_theme_stylebox_override("hover", button_style(Color(0.16, 0.18, 0.13, 0.97), COLOR_BORDER_GOLD, 4))
	button.add_theme_stylebox_override("pressed", button_style(Color(0.22, 0.20, 0.10, 0.98), COLOR_BORDER_GOLD, 4))
	return button

# ------------------------------------------------------------
# Поля ввода
# ------------------------------------------------------------
static func make_line_edit(placeholder: String, min_size: Vector2 = Vector2(300, 42)) -> LineEdit:
	var edit := LineEdit.new()
	edit.placeholder_text = placeholder
	edit.custom_minimum_size = min_size
	edit.add_theme_font_size_override("font_size", 16)
	edit.add_theme_color_override("font_color", Color(0.95, 0.93, 0.85))
	edit.add_theme_color_override("font_placeholder_color", Color(0.55, 0.58, 0.52))
	edit.add_theme_stylebox_override("normal", panel_style(Color(0.05, 0.06, 0.05, 0.95), COLOR_BORDER_AMBER))
	edit.add_theme_stylebox_override("focus", panel_style(Color(0.07, 0.08, 0.06, 0.97), COLOR_BORDER_GOLD))
	edit.add_theme_stylebox_override("read_only", panel_style(Color(0.04, 0.05, 0.04, 0.9), Color(0.35, 0.30, 0.20)))
	return edit

# ------------------------------------------------------------
# Слайдеры / чекбоксы / разделители
# ------------------------------------------------------------
static func make_slider(min_value: float, max_value: float, step: float, value: float) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(220, 24)
	return slider

static func make_check(text: String, pressed: bool) -> CheckButton:
	var check := CheckButton.new()
	check.text = text
	check.button_pressed = pressed
	check.add_theme_font_size_override("font_size", 15)
	check.add_theme_color_override("font_color", COLOR_TEXT_MAIN)
	return check

static func make_separator() -> HSeparator:
	var sep := HSeparator.new()
	sep.add_theme_constant_override("separation", 10)
	return sep

static func make_vseparator() -> VSeparator:
	var sep := VSeparator.new()
	sep.add_theme_constant_override("separation", 10)
	return sep

# ------------------------------------------------------------
# Прогресс-бары (Pip-Boy стиль)
# ------------------------------------------------------------
static func make_bar_style(bg: Color, fill: Color, radius: int = 3) -> Array:
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = bg
	bg_style.set_corner_radius_all(radius)

	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = fill
	fill_style.set_corner_radius_all(radius)

	return [bg_style, fill_style]

# ------------------------------------------------------------
# Pip-Boy таб-кнопки (для 4 разделов STATS/ITEM/DATA/RADIO)
# ------------------------------------------------------------
static func make_tab_button(text: String, active: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(120, 36)
	button.add_theme_font_size_override("font_size", 14)
	if active:
		button.add_theme_color_override("font_color", COLOR_BORDER_GOLD)
	else:
		button.add_theme_color_override("font_color", COLOR_TEXT_DIM)
	button.add_theme_color_override("font_hover_color", COLOR_TEXT_MAIN)
	if active:
		button.add_theme_stylebox_override("normal", button_style(COLOR_BORDER_GOLD, COLOR_BORDER_GOLD, 4))
		button.add_theme_color_override("font_color", COLOR_BG_DARK)
	else:
		button.add_theme_stylebox_override("normal", button_style(Color(0.06, 0.07, 0.06, 0.9), COLOR_BORDER_AMBER, 4))
	button.add_theme_stylebox_override("hover", button_style(Color(0.12, 0.14, 0.10, 0.95), COLOR_BORDER_GOLD, 4))
	button.add_theme_stylebox_override("pressed", button_style(COLOR_BORDER_GOLD, COLOR_BORDER_GOLD, 4))
	return button

# ------------------------------------------------------------
# Карточка информации (статистика, SPECIAL и т.п.)
# ------------------------------------------------------------
static func make_info_card(title: String, entries: Array) -> PanelContainer:
	var card := make_panel(Color(0.05, 0.06, 0.05, 0.92))
	card.custom_minimum_size = Vector2(260, 120)

	var vbox := make_vbox(6)
	card.add_child(vbox)

	var header := make_section_header(title)
	vbox.add_child(header)

	for entry in entries:
		var row := make_hbox(8)
		if typeof(entry[0]) == TYPE_STRING and typeof(entry[1]) == TYPE_STRING:
			var k := make_label(entry[0], 13, COLOR_TEXT_DIM)
			k.custom_minimum_size.x = 90
			row.add_child(k)
			var v := make_label(entry[1], 13, COLOR_TEXT_MAIN)
			row.add_child(v)
			vbox.add_child(row)
		elif typeof(entry[0]) == TYPE_STRING and typeof(entry[1]) == TYPE_COLOR:
			var k := make_label(entry[0], 13, COLOR_TEXT_DIM)
			k.custom_minimum_size.x = 90
			row.add_child(k)
			var swatch := ColorRect.new()
			swatch.custom_minimum_size = Vector2(16, 16)
			swatch.color = entry[1]
			row.add_child(swatch)
			vbox.add_child(row)
		elif typeof(entry[0]) == TYPE_STRING and typeof(entry[1]) == TYPE_INT:
			var k := make_label(entry[0], 13, COLOR_TEXT_DIM)
			k.custom_minimum_size.x = 90
			row.add_child(k)
			var v := make_label("%d" % entry[1], 13, COLOR_TEXT_MAIN)
			row.add_child(v)
			vbox.add_child(row)

	return card

# ------------------------------------------------------------
# Оверлей (полупрозрачный фон для модалок)
# ------------------------------------------------------------
static func style_overlay(rect: ColorRect) -> void:
	rect.color = Color(0.02, 0.03, 0.02, 0.80)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_STOP

# ------------------------------------------------------------
# Игнорировать мышь рекурсивно (для HUD-элементов за игровым миром)
# ------------------------------------------------------------
static func ignore_mouse(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		ignore_mouse(child)
