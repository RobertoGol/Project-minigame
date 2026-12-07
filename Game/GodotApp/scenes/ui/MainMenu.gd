extends Control

## Главное меню: продолжение, новая игра, профиль, настройки, карта миров.
## Кнопка «Выход» намеренно скрыта на Android (жест «Домой» = выход).

const UiKit := preload("res://core/UiKit.gd")
const MenuBg := preload("res://scenes/ui/MenuBackground.gd")

var continue_button: Button
var profile_label: Label
var overlay: Control = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := MenuBg.new()
	add_child(bg)
	_build()
	ProfileManager.profile_changed.connect(_refresh_profile)
	_refresh_profile()

func _build() -> void:
	var panel := UiKit.make_panel(Color(0.04, 0.06, 0.05, 0.86))
	panel.anchor_left = 0.06
	panel.anchor_right = 0.06
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = 0.0
	panel.offset_right = 520.0
	panel.offset_top = -300.0
	panel.offset_bottom = 300.0
	add_child(panel)
	var margin := UiKit.make_margin(20, 20, 18, 18)
	panel.add_child(margin)
	var box := UiKit.make_vbox(10)
	margin.add_child(box)

	var title := UiKit.make_label("VAULT 76", 60, Color(1.0, 0.78, 0.25))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := UiKit.make_label("×  LOG HORIZON", 28, Color(0.86, 0.93, 0.84))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var tagline := UiKit.make_label("Акиба · Древнее Знание · Гильдия", 13,
		UiKit.TEXT_DIM)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tagline)
	box.add_child(UiKit.make_separator())

	profile_label = UiKit.make_wrapped("", 14, UiKit.TEXT_GREEN)
	box.add_child(profile_label)

	continue_button = UiKit.make_button("ПРОДОЛЖИТЬ", Vector2(460, 60))
	continue_button.pressed.connect(_on_continue)
	box.add_child(continue_button)

	var new_btn := UiKit.make_button("НОВАЯ ИГРА", Vector2(460, 60))
	new_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/ui/CharacterCreate.tscn"))
	box.add_child(new_btn)

	var profile_btn := UiKit.make_button("ПРОФИЛЬ ИГРОКА", Vector2(460, 56))
	profile_btn.pressed.connect(_show_profile)
	box.add_child(profile_btn)

	var settings_btn := UiKit.make_button("НАСТРОЙКИ", Vector2(460, 56))
	settings_btn.pressed.connect(_show_settings)
	box.add_child(settings_btn)

	var credits_btn := UiKit.make_button("ОБ ИГРЕ", Vector2(460, 56))
	credits_btn.pressed.connect(_show_credits)
	box.add_child(credits_btn)

	if OS.get_name() != "Android" and OS.get_name() != "iOS":
		var quit := UiKit.make_button("ВЫХОД", Vector2(460, 52))
		quit.pressed.connect(func() -> void: get_tree().quit())
		box.add_child(quit)

	# Правая колонка: слоты сохранений
	var saves := UiKit.make_panel(Color(0.04, 0.05, 0.04, 0.82))
	saves.anchor_left = 1.0
	saves.anchor_right = 1.0
	saves.anchor_top = 0.5
	saves.anchor_bottom = 0.5
	saves.offset_left = -440.0
	saves.offset_right = -24.0
	saves.offset_top = -220.0
	saves.offset_bottom = 220.0
	add_child(saves)
	var sbox := UiKit.make_vbox(8)
	saves.add_child(sbox)
	sbox.add_child(UiKit.make_label("СОХРАНЕНИЯ", 16, UiKit.BORDER_GOLD))
	for slot in range(3):
		var meta := SaveManager.slot_meta(slot)
		var btn := UiKit.make_button(
			"Слот %d — пусто" % slot if meta.is_empty() else "Слот %d — %s, ур.%d" % [
				slot, String(meta.get("nickname", "")), int(meta.get("level", 1))],
			Vector2(380, 56))
		btn.pressed.connect(func() -> void: _load_slot(slot))
		sbox.add_child(btn)
	sbox.add_child(UiKit.make_hint("Быстрое сохранение в игре — кнопка «СОХРАНЕНИЯ» в паузе."))

func _refresh_profile() -> void:
	if profile_label == null:
		return
	if ProfileManager.has_profile():
		profile_label.text = "Профиль: %s · %s" % [ProfileManager.nickname,
			String(ProfileManager.character.get("class_id", "guardian"))]
		continue_button.disabled = false
	else:
		profile_label.text = "Профиль не создан — начните новую игру."
		continue_button.disabled = true

func _switch_scene(path: String) -> void:
	get_tree().change_scene_to_file(path)

func _on_continue() -> void:
	if not ProfileManager.continue_game():
		get_tree().change_scene_to_file("res://scenes/ui/CharacterCreate.tscn")
		return
	get_tree().change_scene_to_file("res://scenes/world/Camp.tscn")

func _load_slot(slot: int) -> void:
	if not SaveManager.has_slot(slot):
		return
	SaveManager.load_from_slot(slot)
	ProfileManager.has_character = true
	ProfileManager.character = GameState.character_data()
	ProfileManager.nickname = GameState.player_name
	ProfileManager.save_profile()
	get_tree().change_scene_to_file("res://scenes/world/Camp.tscn")

func _modal(title: String) -> VBoxContainer:
	if overlay:
		overlay.queue_free()
	overlay = ColorRect.new()
	UiKit.style_overlay(overlay)
	add_child(overlay)
	var panel := UiKit.make_panel(Color(0.04, 0.05, 0.04, 0.98))
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -340.0
	panel.offset_right = 340.0
	panel.offset_top = -260.0
	panel.offset_bottom = 260.0
	overlay.add_child(panel)
	var margin := UiKit.make_margin(18, 18, 16, 16)
	panel.add_child(margin)
	var box := UiKit.make_vbox(10)
	margin.add_child(box)
	box.add_child(UiKit.make_title(title, 24))
	box.add_child(UiKit.make_separator())
	var scroll := UiKit.make_scroll()
	box.add_child(scroll)
	var body := UiKit.make_vbox(8)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var close := UiKit.make_button("ЗАКРЫТЬ", Vector2(280, 52))
	close.pressed.connect(func() -> void:
		overlay.queue_free()
		overlay = null)
	box.add_child(close)
	return body

func _show_profile() -> void:
	var body := _modal("ПРОФИЛЬ")
	var edit := UiKit.make_line_edit("Имя персонажа", Vector2(520, 54))
	edit.text = ProfileManager.nickname
	body.add_child(edit)
	var info := UiKit.make_label("", 13, UiKit.TEXT_DIM)
	info.text = "Класс: %s\nУровень: %d\nКрышки: %d\nПрофессия: %s" % [
		GameState.main_class, GameState.level, GameState.gold, GameState.profession]
	body.add_child(info)
	var login := UiKit.make_button("ВОЙТИ / СОЗДАТЬ ПРОФИЛЬ", Vector2(520, 54))
	login.pressed.connect(func() -> void:
		ProfileManager.login(edit.text)
		if not ProfileManager.has_profile():
			_switch_scene("res://scenes/ui/CharacterCreate.tscn")
			return
		_refresh_profile())
	body.add_child(login)
	var reset := UiKit.make_button("УДАЛИТЬ ПЕРСОНАЖА", Vector2(520, 52))
	reset.pressed.connect(func() -> void:
		ProfileManager.delete_character()
		_refresh_profile())
	body.add_child(reset)

func _show_settings() -> void:
	var body := _modal("НАСТРОЙКИ")
	var sliders := [
		["Общая громкость", "master", 0.0, 1.0],
		["Музыка", "music", 0.0, 1.0],
		["Звуки", "sfx", 0.0, 1.0],
		["Чувствительность", "sensitivity", 0.3, 3.0],
	]
	for s in sliders:
		var row := UiKit.make_hbox(12)
		body.add_child(row)
		var label := UiKit.make_label(String(s[0]), 14, UiKit.TEXT_MAIN)
		label.custom_minimum_size.x = 240
		row.add_child(label)
		var slider := UiKit.make_slider(float(s[2]), float(s[3]), 0.05,
			float(ProfileManager.settings.get(String(s[1]), 1.0)))
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key: String = String(s[1])
		slider.value_changed.connect(func(v: float) -> void: ProfileManager.set_setting(key, v))
		row.add_child(slider)
	for c in [["Показывать FPS", "show_fps"], ["Стик у правого края (левша)", "lefty"]]:
		var check := UiKit.make_check(String(c[0]), bool(ProfileManager.settings.get(String(c[1]), false)))
		var ckey: String = String(c[1])
		check.toggled.connect(func(p: bool) -> void: ProfileManager.set_setting(ckey, p))
		body.add_child(check)
	body.add_child(UiKit.make_hint("Графика: Vulkan Mobile, MSAA выкл., физика 30 Гц — батарея телефона экономится."))

func _show_credits() -> void:
	var body := _modal("ОБ ИГРЕ")
	body.add_child(UiKit.make_wrapped(
		"«Акиба: Край Земли» — мобильная RPG по мотивам Log Horizon: гильдия, "
		+ "классы и Сверхнавыки, рейды, Древнее Знание, репутация фракций. "
		+ "Механики выживания (C.A.M.P., радиация, V.A.T.S.) остались как "
		+ "«система мира», но сеттинг, имена и сюжет — аниме и манга Log Horizon.\n\n"
		+ "Весь проект собран процедурно из примитивов: никаких ресурсов Fallout 4 "
		+ "или других игр не используется. Ассеты можно заменить на CC0-паки "
		+ "Kenney / Quaternius, не меняя код.\n\n"
		+ "Движок: Godot 4.7.2, рендерер Mobile, Jolt Physics, 30 Гц физика.", 14, UiKit.TEXT_MAIN))
	body.add_child(UiKit.make_hint("Сборка: Android 16 (API 36), arm64-v8a, landscape."))
