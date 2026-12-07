extends RefCounted

## Единая палитра и фабрика мобильного UI (Pip-Boy + Log Horizon).
## Все размеры рассчитаны на тач: минимальная кнопка 56x56, шрифт >= 14.

const BG_DARK := Color(0.04, 0.05, 0.04, 1.0)
const BG_PANEL := Color(0.07, 0.09, 0.07, 0.95)
const BORDER_AMBER := Color(0.92, 0.62, 0.18, 0.9)
const BORDER_GOLD := Color(1.0, 0.78, 0.25, 0.9)
const TEXT_MAIN := Color(0.92, 0.94, 0.88, 1.0)
const TEXT_DIM := Color(0.62, 0.70, 0.62, 1.0)
const TEXT_GREEN := Color(0.55, 0.95, 0.55, 1.0)
const TEXT_RED := Color(0.95, 0.45, 0.45, 1.0)
const TEXT_BLUE := Color(0.55, 0.75, 0.95, 1.0)
const ACCENT := Color(1.0, 0.78, 0.25, 1.0)

## Крупный шрифт на маленьких экранах: множитель от 1.0 до 1.35.
static func ui_scale() -> float:
	var vp := DisplayServer.screen_get_size()
	var short_side := mini(vp.x, vp.y)
	if short_side >= 1400:
		return 1.0
	if short_side >= 1000:
		return 1.15
	return 1.3

static func fs(size: int) -> int:
	return int(round(float(size) * ui_scale()))

static func panel_style(bg: Color, border: Color = BORDER_AMBER, radius: int = 8) -> StyleBoxFlat:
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

static func button_style(bg: Color, border: Color = BORDER_AMBER, radius: int = 6) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	return style

static func make_panel(bg: Color = BG_PANEL) -> PanelContainer:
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

static func make_grid(columns: int = 2, h_sep: int = 12, v_sep: int = 8) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", h_sep)
	grid.add_theme_constant_override("v_separation", v_sep)
	return grid

static func make_scroll(horizontal: bool = false) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if horizontal else ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if horizontal else ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	return scroll

static func make_margin(l: int = 12, r: int = 12, t: int = 10, b: int = 10) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", l)
	margin.add_theme_constant_override("margin_right", r)
	margin.add_theme_constant_override("margin_top", t)
	margin.add_theme_constant_override("margin_bottom", b)
	return margin

static func make_label(text: String, size: int = 15, color: Color = TEXT_MAIN) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", fs(size))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

static func make_wrapped(text: String, size: int = 14, color: Color = TEXT_MAIN) -> Label:
	var label := make_label(text, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

static func make_title(text: String, size: int = 26) -> Label:
	var label := make_label(text, size, BORDER_GOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.02, 0.85))
	return label

static func make_section_header(text: String) -> Label:
	var label := make_label(text, 16, BORDER_GOLD)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.02, 0.85))
	return label

static func make_hint(text: String) -> Label:
	return make_label(text, 12, TEXT_DIM)

## Единый звук интерфейса: подключаем один раз на кнопку, а не в каждом экране.
## Звук идёт через AudioDirector (пул плееров), поэтому UI не создаёт узлов.
static func _wire_sfx(button: Button) -> void:
	button.pressed.connect(func() -> void:
		var tree := Engine.get_main_loop() as SceneTree
		if tree == null or tree.root == null:
			return
		var audio := tree.root.get_node_or_null("AudioDirector")
		if audio and audio.has_method("play"):
			audio.play("ui"))

static func make_button(text: String, min_size: Vector2 = Vector2(280, 54)) -> Button:
	var button := Button.new()
	_wire_sfx(button)
	button.text = text
	button.custom_minimum_size = min_size
	button.add_theme_font_size_override("font_size", fs(16))
	button.add_theme_color_override("font_color", Color(0.93, 0.91, 0.84))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.88, 0.45))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.86, 0.35))
	button.add_theme_stylebox_override("normal", button_style(Color(0.09, 0.11, 0.09, 0.94)))
	button.add_theme_stylebox_override("hover", button_style(Color(0.16, 0.18, 0.13, 0.97), BORDER_GOLD))
	button.add_theme_stylebox_override("pressed", button_style(Color(0.22, 0.20, 0.10, 0.98), BORDER_GOLD))
	button.add_theme_stylebox_override("focus", button_style(Color(0.14, 0.16, 0.11, 0.96), BORDER_GOLD))
	button.add_theme_stylebox_override("disabled", button_style(Color(0.06, 0.07, 0.06, 0.9), Color(0.35, 0.30, 0.20)))
	button.add_theme_color_override("font_disabled_color", Color(0.45, 0.45, 0.40))
	return button

static func make_round_button(text: String, diameter: float = 84.0) -> Button:
	var button := Button.new()
	_wire_sfx(button)
	button.text = text
	button.custom_minimum_size = Vector2(diameter, diameter)
	button.size = Vector2(diameter, diameter)
	button.add_theme_font_size_override("font_size", fs(15))
	button.add_theme_color_override("font_color", Color(1.0, 0.94, 0.80))
	var normal := button_style(Color(0.10, 0.12, 0.10, 0.62), BORDER_AMBER, int(diameter * 0.5))
	var pressed := button_style(Color(0.30, 0.24, 0.10, 0.85), BORDER_GOLD, int(diameter * 0.5))
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("focus", normal)
	button.add_theme_stylebox_override("pressed", pressed)
	button.focus_mode = Control.FOCUS_NONE
	return button

static func make_icon_button(icon: String, min_size: Vector2 = Vector2(56, 56)) -> Button:
	var button := make_button(icon, min_size)
	button.add_theme_font_size_override("font_size", fs(20))
	return button

static func make_line_edit(placeholder: String, min_size: Vector2 = Vector2(280, 52)) -> LineEdit:
	var edit := LineEdit.new()
	edit.placeholder_text = placeholder
	edit.custom_minimum_size = min_size
	edit.add_theme_font_size_override("font_size", fs(17))
	edit.add_theme_color_override("font_color", Color(0.95, 0.93, 0.85))
	edit.add_theme_color_override("font_placeholder_color", Color(0.55, 0.58, 0.52))
	edit.add_theme_stylebox_override("normal", panel_style(Color(0.05, 0.06, 0.05, 0.95)))
	edit.add_theme_stylebox_override("focus", panel_style(Color(0.07, 0.08, 0.06, 0.97), BORDER_GOLD))
	return edit

static func make_slider(min_value: float, max_value: float, step: float, value: float) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(200, 34)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return slider

static func make_check(text: String, pressed: bool) -> CheckButton:
	var check := CheckButton.new()
	check.text = text
	check.button_pressed = pressed
	check.add_theme_font_size_override("font_size", fs(15))
	check.add_theme_color_override("font_color", TEXT_MAIN)
	return check

static func make_separator() -> HSeparator:
	var sep := HSeparator.new()
	sep.add_theme_constant_override("separation", 8)
	return sep

static func make_auto_label(text: String, size: int = 13, color: Color = TEXT_DIM) -> Label:
	var label := make_wrapped(text, size, color)
	label.custom_minimum_size.x = 60
	return label

static func make_info_card(title: String, entries: Array) -> PanelContainer:
	var card := make_panel(Color(0.05, 0.06, 0.05, 0.92))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vbox := make_vbox(6)
	card.add_child(vbox)
	vbox.add_child(make_section_header(title))
	for entry in entries:
		var row := make_hbox(8)
		row.add_child(make_label(String(entry[0]), 13, TEXT_DIM))
		var value = entry[1]
		if value is Color:
			var swatch := ColorRect.new()
			swatch.custom_minimum_size = Vector2(18, 18)
			swatch.color = value
			swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(swatch)
		else:
			row.add_child(make_wrapped(String(value), 13, TEXT_MAIN))
		vbox.add_child(row)
	return card

static func style_overlay(rect: ColorRect) -> void:
	rect.color = Color(0.02, 0.03, 0.02, 0.86)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_STOP

static func ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		ignore_mouse(child)

static func add_fullscreen(parent: Node) -> Control:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(layer)
	return layer
