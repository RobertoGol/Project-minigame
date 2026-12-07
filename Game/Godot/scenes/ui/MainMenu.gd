extends Control

const UiKit = preload("res://scenes/ui/UiKit.gd")
const MenuBg = preload("res://scenes/ui/MenuBackground.gd")

var login_overlay: ColorRect
var login_edit: LineEdit
var login_title: Label
var settings_overlay: ColorRect
var continue_button: Button
var profile_label: Label
var rank_label: Label
var score_label: Label

var login_mode: String = "login"

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_background()
	_build_top_bar()
	_build_menu()
	_build_bottom_bar()
	_build_login_overlay()
	_build_settings_overlay()
	_refresh_profile()

func _build_background() -> void:
	var bg := MenuBg.new()
	bg.name = "Background"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

func _build_top_bar() -> void:
	var panel := UiKit.make_panel(Color(0.05, 0.07, 0.05, 0.82))
	panel.name = "ServerPanel"
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -320.0
	panel.offset_right = -20.0
	panel.offset_top = 20.0
	panel.offset_bottom = 132.0
	add_child(panel)

	var vbox := UiKit.make_vbox(2)
	panel.add_child(vbox)
	vbox.add_child(UiKit.make_label("СЕРВЕР: APPALACHIA #76", 13, Color(1.0, 0.78, 0.25)))
	vbox.add_child(UiKit.make_label("ОНЛАЙН: 76 ИГРОКОВ", 12, Color(0.75, 0.82, 0.72)))
	vbox.add_child(UiKit.make_label("СЕЗОН: ПЕРЕРОЖДЕНИЕ", 12, Color(0.75, 0.82, 0.72)))
	vbox.add_child(UiKit.make_label("СТАТУС: СТАБИЛЕН", 12, Color(0.55, 0.95, 0.55)))

# RANK и S.C.O.R.E. справа под сервер-панелью
func _build_rank_score() -> void:
	var panel := UiKit.make_panel(Color(0.05, 0.07, 0.05, 0.85))
	panel.name = "RankScorePanel"
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -320.0
	panel.offset_right = -20.0
	panel.offset_top = 142.0
	panel.offset_bottom = 212.0
	add_child(panel)

	var vbox := UiKit.make_vbox(4)
	panel.add_child(vbox)

	rank_label = UiKit.make_label("RANK 1/100", 14, Color(1.0, 0.78, 0.25))
	rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(rank_label)

	score_label = UiKit.make_label("S.C.O.R.E. 0/1000", 14, Color(0.95, 0.85, 0.45))
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(score_label)

func _build_menu() -> void:
	var center := UiKit.make_vbox(12)
	center.name = "MenuBox"
	center.anchor_left = 0.08
	center.anchor_right = 0.08
	center.anchor_top = 0.5
	center.anchor_bottom = 0.5
	center.offset_left = 0.0
	center.offset_right = 480.0
	center.offset_top = -280.0
	center.offset_bottom = 280.0
	add_child(center)

	var title := UiKit.make_label("VAULT 76", 68, Color(1.0, 0.78, 0.25))
	title.add_theme_constant_override("outline_size", 8)
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.02, 0.9))
	center.add_child(title)

	var sub := UiKit.make_label("×  LOG HORIZON", 32, Color(0.85, 0.92, 0.82))
	center.add_child(sub)

	center.add_child(UiKit.make_label("Аппалачия • Выживание • Древнее Знание", 13, Color(0.62, 0.70, 0.60)))
	center.add_child(UiKit.make_separator())

	continue_button = UiKit.make_button("ПРОДОЛЖИТЬ")
	continue_button.pressed.connect(_on_continue)
	center.add_child(continue_button)

	var new_button := UiKit.make_button("НОВАЯ ИГРА")
	new_button.pressed.connect(func() -> void: _open_login("new"))
	center.add_child(new_button)

	var login_button := UiKit.make_button("ВОЙТИ В ПРОФИЛЬ")
	login_button.pressed.connect(func() -> void: _open_login("login"))
	center.add_child(login_button)

	var character_button := UiKit.make_button("ПЕРСОНАЖ  [CHARACTER]")
	character_button.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/ui/CharacterCreate.tscn"))
	center.add_child(character_button)

	var settings_button := UiKit.make_button("НАСТРОЙКИ")
	settings_button.pressed.connect(_open_settings)
	center.add_child(settings_button)

	var credits_button := UiKit.make_button("КРЕДИТЫ")
	credits_button.pressed.connect(_show_credits)
	center.add_child(credits_button)

	var quit_button := UiKit.make_button("ВЫХОД")
	quit_button.pressed.connect(func() -> void: get_tree().quit())
	center.add_child(quit_button)

func _show_credits() -> void:
	var overlay := ColorRect.new()
	UiKit.style_overlay(overlay)
	add_child(overlay)

	var panel := UiKit.make_panel(Color(0.06, 0.08, 0.06, 0.98))
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -300.0
	panel.offset_right = 300.0
	panel.offset_top = -220.0
	panel.offset_bottom = 220.0
	overlay.add_child(panel)

	var vbox := UiKit.make_vbox(10)
	panel.add_child(vbox)
	vbox.add_child(UiKit.make_title("КРЕДИТЫ", 24))

	var credits := [
		"Fallout 76 × Log Horizon",
		"",
		"Gamedesign: Todd Howard (Bethesda)",
		"Log Horizon: Маму레 トウ",
		"",
		"Игровой движок: Godot 4.7.2",
		"",
		"Спасибо за игру!",
	]
	for c in credits:
		var lbl := UiKit.make_label(c, 14 if c != "" else 12,
			Color(1.0, 0.78, 0.25) if c == "Fallout 76 × Log Horizon" else Color(0.82, 0.86, 0.78))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(lbl)

	vbox.add_child(UiKit.make_separator())
	var close := UiKit.make_button("ЗАКРЫТЬ", Vector2(560, 44))
	close.pressed.connect(func() -> void:
		overlay.queue_free())
	vbox.add_child(close)

func _build_bottom_bar() -> void:
	profile_label = UiKit.make_label("", 13, Color(0.78, 0.82, 0.74))
	profile_label.anchor_left = 0.0
	profile_label.anchor_right = 0.0
	profile_label.anchor_top = 1.0
	profile_label.anchor_bottom = 1.0
	profile_label.offset_left = 24.0
	profile_label.offset_right = 700.0
	profile_label.offset_top = -44.0
	profile_label.offset_bottom = -18.0
	add_child(profile_label)

	var version := UiKit.make_label("Godot 4.7.2  •  build 0.4  •  Fallout 76 × Log Horizon", 12, Color(0.55, 0.62, 0.54))
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version.anchor_left = 0.0
	version.anchor_right = 1.0
	version.anchor_top = 1.0
	version.anchor_bottom = 1.0
	version.offset_left = 0.0
	version.offset_right = -24.0
	version.offset_top = -44.0
	version.offset_bottom = -18.0
	add_child(version)

func _build_login_overlay() -> void:
	login_overlay = ColorRect.new()
	login_overlay.name = "LoginOverlay"
	UiKit.style_overlay(login_overlay)
	login_overlay.visible = false
	add_child(login_overlay)

	var panel := UiKit.make_panel(Color(0.06, 0.08, 0.06, 0.98))
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -240.0
	panel.offset_right = 240.0
	panel.offset_top = -140.0
	panel.offset_bottom = 140.0
	login_overlay.add_child(panel)

	var vbox := UiKit.make_vbox(12)
	panel.add_child(vbox)

	login_title = UiKit.make_title("ВХОД В ПРОФИЛЬ", 24)
	vbox.add_child(login_title)
	vbox.add_child(UiKit.make_label("Введите имя персонажа:", 14, Color(0.82, 0.86, 0.78)))

	login_edit = UiKit.make_line_edit("Имя персонажа", Vector2(420, 44))
	vbox.add_child(login_edit)

	var row := UiKit.make_hbox(10)
	vbox.add_child(row)
	var ok := UiKit.make_button("ВОЙТИ", Vector2(200, 44))
	ok.pressed.connect(_on_login_submit)
	row.add_child(ok)
	var cancel := UiKit.make_button("ОТМЕНА", Vector2(200, 44))
	cancel.pressed.connect(func() -> void: login_overlay.visible = false)
	row.add_child(cancel)

	login_edit.text_submitted.connect(func(_text: String) -> void: _on_login_submit())

func _build_settings_overlay() -> void:
	settings_overlay = ColorRect.new()
	settings_overlay.name = "SettingsOverlay"
	UiKit.style_overlay(settings_overlay)
	settings_overlay.visible = false
	add_child(settings_overlay)

	var panel := UiKit.make_panel(Color(0.06, 0.08, 0.06, 0.98))
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -320.0
	panel.offset_right = 320.0
	panel.offset_top = -260.0
	panel.offset_bottom = 260.0
	settings_overlay.add_child(panel)

	var vbox := UiKit.make_vbox(10)
	panel.add_child(vbox)
	vbox.add_child(UiKit.make_title("НАСТРОЙКИ", 24))

	vbox.add_child(_setting_slider("Громкость (общая)", "master", 0.0, 1.0, 0.05,
		float(ProfileManager.settings.get("master", 0.8)), _on_master_changed))
	vbox.add_child(_setting_slider("Музыка", "music", 0.0, 1.0, 0.05,
		float(ProfileManager.settings.get("music", 0.6)), _on_music_changed))
	vbox.add_child(_setting_slider("Звуки", "sfx", 0.0, 1.0, 0.05,
		float(ProfileManager.settings.get("sfx", 0.8)), _on_sfx_changed))
	vbox.add_child(_setting_slider("Чувствительность мыши", "sensitivity", 0.2, 4.0, 0.1,
		float(ProfileManager.settings.get("sensitivity", 1.0)), _on_sens_changed))

	vbox.add_child(UiKit.make_separator())

	var full := UiKit.make_check("Полноэкранный режим", bool(ProfileManager.settings.get("fullscreen", false)))
	full.toggled.connect(_on_fullscreen_toggled)
	vbox.add_child(full)

	var fps := UiKit.make_check("Показывать FPS", bool(ProfileManager.settings.get("show_fps", false)))
	fps.toggled.connect(_on_fps_toggled)
	vbox.add_child(fps)

	vbox.add_child(UiKit.make_separator())
	var close := UiKit.make_button("ЗАКРЫТЬ", Vector2(560, 44))
	close.pressed.connect(func() -> void: settings_overlay.visible = false)
	vbox.add_child(close)

func _setting_slider(title: String, key: String, min_v: float, max_v: float, step: float,
		value: float, callback: Callable) -> VBoxContainer:
	var box := UiKit.make_vbox(2)
	box.add_child(UiKit.make_label(title, 14, Color(0.82, 0.86, 0.78)))
	var slider := UiKit.make_slider(min_v, max_v, step, value)
	slider.value_changed.connect(callback)
	box.add_child(slider)
	return box

func _refresh_profile() -> void:
	if ProfileManager.has_profile():
		continue_button.visible = true
		var data := GameState.character_data()
		profile_label.text = "ПИЛОТ: %s   •   УР. %d   •   %s   •   %s" % [
			ProfileManager.nickname,
			int(float(data.get("level", 1))),
			GameState.main_class,
			GameState.guild_name
		]
	else:
		continue_button.visible = false
		profile_label.text = "ПРОФИЛЬ НЕ СОЗДАН — начните новую игру"

func _open_login(mode: String) -> void:
	login_mode = mode
	login_title.text = "НОВЫЙ ПЕРСОНАЖ" if mode == "new" else "ВХОД В ПРОФИЛЬ"
	login_overlay.visible = true
	login_edit.text = ProfileManager.nickname
	login_edit.grab_focus()

func _on_login_submit() -> void:
	var nick := login_edit.text
	if nick.strip_edges() == "":
		nick = "Странник"
	ProfileManager.login(nick)
	login_overlay.visible = false
	if login_mode == "new":
		get_tree().change_scene_to_file("res://scenes/ui/CharacterCreate.tscn")
	elif ProfileManager.has_profile():
		_start_game()
	else:
		get_tree().change_scene_to_file("res://scenes/ui/CharacterCreate.tscn")

func _on_continue() -> void:
	if ProfileManager.continue_game():
		get_tree().change_scene_to_file("res://scenes/locations/Camp.tscn")

func _start_game() -> void:
	if ProfileManager.continue_game():
		get_tree().change_scene_to_file("res://scenes/locations/Camp.tscn")

func _open_settings() -> void:
	settings_overlay.visible = true

func _on_master_changed(value: float) -> void:
	ProfileManager.set_setting("master", value)

func _on_music_changed(value: float) -> void:
	ProfileManager.set_setting("music", value)

func _on_sfx_changed(value: float) -> void:
	ProfileManager.set_setting("sfx", value)

func _on_sens_changed(value: float) -> void:
	ProfileManager.set_setting("sensitivity", value)

func _on_fullscreen_toggled(pressed: bool) -> void:
	ProfileManager.set_setting("fullscreen", pressed)

func _on_fps_toggled(pressed: bool) -> void:
	ProfileManager.set_setting("show_fps", pressed)
