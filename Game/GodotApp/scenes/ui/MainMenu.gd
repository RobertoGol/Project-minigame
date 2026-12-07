extends Control

## Главное меню: продолжение, новая игра, профиль, настройки, карта миров.
## Кнопка «Выход» намеренно скрыта на Android (жест «Домой» = выход).

const UiKit := preload("res://core/UiKit.gd")
const MenuBg := preload("res://scenes/ui/MenuBackground.gd")

var continue_button: Button
var profile_label: Label
var overlay: Control = null
var _fps_label: Label
## У меню свой лёгкий «движок» музыки настроения дороги.
var _music_mood: String = ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := MenuBg.new()
	add_child(bg)
	_build()
	ProfileManager.profile_changed.connect(_refresh_profile)
	_refresh_profile()
	# В меню звучит спокойная тема; при входе в игру мир сам сменит настроение.
	MusicDirector.set_mood("road")
	AudioDirector.play("ui")
	var timer := Timer.new()
	timer.wait_time = 0.5
	timer.autostart = true
	timer.timeout.connect(_tick)
	add_child(timer)

## Раз в полсекунды: FPS в углу (если включено) и «пульс» меню.
func _tick() -> void:
	if _fps_label == null:
		return
	_fps_label.visible = bool(ProfileManager.settings.get("show_fps", false))
	if _fps_label.visible:
		_fps_label.text = "%d FPS · шаг %d · 3D %d%%" % [Engine.get_frames_per_second(),
			PerfDirector.quality_step, int(ProfileManager.settings.get("render_scale", 100))]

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

	var title := UiKit.make_label("АКИБА", 60, Color(1.0, 0.78, 0.25))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := UiKit.make_label("×  КРАЙ ЗЕМЛИ", 28, Color(0.86, 0.93, 0.84))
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
	# Счётчик производительности: виден только при включённой настройке.
	_fps_label = UiKit.make_label("", 12, UiKit.TEXT_GREEN)
	_fps_label.visible = false
	sbox.add_child(_fps_label)
	sbox.add_child(UiKit.make_hint("Версия 1.0.0 · Godot 4.7 · Mobile-рендерер · без интернета"))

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
		["Масштаб HUD", "hud_scale", 0.8, 1.4],
	]
	for s in sliders:
		var row := UiKit.make_hbox(12)
		body.add_child(row)
		var label := UiKit.make_label(String(s[0]), 14, UiKit.TEXT_MAIN)
		label.custom_minimum_size.x = 240
		row.add_child(label)
		var value: float = float(ProfileManager.settings.get(String(s[1]), 1.0))
		var slider := UiKit.make_slider(float(s[2]), float(s[3]), 0.05, value)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Применяем на отпускании пальца: каждый тик слайдера не пишет файл.
		var key: String = String(s[1])
		slider.drag_ended.connect(func(_changed: bool) -> void:
			ProfileManager.set_setting(key, slider.value))
		row.add_child(slider)
	body.add_child(UiKit.make_section_header("ПРОИЗВОДИТЕЛЬНОСТЬ"))
	# Три рычага для слабых устройств: качество, FPS, внутреннее разрешение.
	for o in [["Графика", "quality", ["АВТО", "ВЫСОКАЯ", "СРЕДНЯЯ", "НИЗКАЯ"], []],
			["Потолок FPS", "fps_limit", ["60", "30", "БЕЗ ПРЕДЕЛА"], [60, 30, 0]],
			["Разрешение 3D", "render_scale", ["100%", "85%", "70%", "50%"], [100, 85, 70, 50]]]:
		_option_row(body, String(o[0]), String(o[1]), o[2], o[3])
	body.add_child(UiKit.make_hint(
		"Совет для нижне-среднего сегмента: «Графика: НИЗКАЯ» + «30 FPS» + «85%». "
		+ "Внутреннее разрешение 3D не влияет на чёткость интерфейса."))
	body.add_child(UiKit.make_section_header("УПРАВЛЕНИЕ И ЗВУК"))
	for c in [["Показывать FPS", "show_fps"], ["Стик у правого края (левша)", "lefty"],
			["Автонаведение огня", "auto_aim"], ["Вибрация при уроне", "vibration"],
			["Процедурная музыка", "music_on"], ["LOD теней", "shadow_lod"]]:
		var check := UiKit.make_check(String(c[0]), bool(ProfileManager.settings.get(String(c[1]), false)))
		var ckey: String = String(c[1])
		check.toggled.connect(func(p: bool) -> void: ProfileManager.set_setting(ckey, p))
		body.add_child(check)
	body.add_child(UiKit.make_hint(
		"Рендерер Vulkan Mobile, MSAA выкл., физика 30 Гц, вся графика процедурная — "
		+ "сборка весит единицы мегабайт и работает без сети."))
	var reset := UiKit.make_button("СБРОСИТЬ НАСТРОЙКИ", Vector2(520, 52))
	reset.pressed.connect(func() -> void:
		ProfileManager.reset_settings()
		_show_settings())
	body.add_child(reset)

## Строка-переключатель дискретной настройки (значения могут быть не 0..N).
func _option_row(body: Node, title: String, key: String, values: Array, raw: Array) -> void:
	var row := UiKit.make_hbox(12)
	body.add_child(row)
	var label := UiKit.make_label(title, 14, UiKit.TEXT_MAIN)
	label.custom_minimum_size.x = 240
	row.add_child(label)
	var current: int = int(ProfileManager.settings.get(key, 0))
	var idx: int = clampi(current, 0, values.size() - 1)
	if not raw.is_empty():
		var found := raw.find(current)
		if found >= 0:
			idx = found
	var btn := UiKit.make_button(String(values[idx]), Vector2(240, 46))
	btn.pressed.connect(func() -> void:
		var next: int = (idx + 1) % values.size()
		idx = next
		ProfileManager.set_setting(key, int(raw[next]) if not raw.is_empty() else next)
		btn.text = String(values[next]))
	row.add_child(btn)

func _show_credits() -> void:
	var body := _modal("ОБ ИГРЕ И АВТОРАХ")
	body.add_child(UiKit.make_section_header("ЧТО ЭТО"))
	body.add_child(UiKit.make_wrapped(
		"«Акиба: Край Земли» — мобильная RPG по мотивам Log Horizon: гильдия «Акиба», "
		+ "10 классов и Сверхнавык, рейды, Древнее Знание, репутация, союзники-партийцы. "
		+ "Механики выживания (C.A.M.P., радиация, V.A.T.S.) взяты как «система мира».",
		14, UiKit.TEXT_MAIN))
	body.add_child(UiKit.make_section_header("ТЕХНОЛОГИИ"))
	body.add_child(UiKit.make_wrapped(
		"Godot 4.7.2 · рендерер Mobile (Vulkan) · Jolt Physics · физика 30 Гц · "
		+ "Android 16 (target API 36, min API 24) · arm64-v8a · landscape.",
		13, UiKit.TEXT_DIM))
	body.add_child(UiKit.make_section_header("АССЕТЫ"))
	body.add_child(UiKit.make_wrapped(
		"Вся графика и звук генерируются кодом: примитивы, MultiMesh-трава, "
		+ "процедурная музыка на AudioStreamGenerator. Никакие файлы Fallout, "
		+ "Log Horizon или других игр не используются — лицензионно чисто. "
		+ "Ассеты можно заменить CC0-паками (Kenney / Quaternius), не меняя код.",
		13, UiKit.TEXT_DIM))
	body.add_child(UiKit.make_section_header("СОЗДАТЕЛИ"))
	var credits := [
		["Идея и сеттинг", "Log Horizon (Мамаре Тоно) — фанатская адаптация"],
		["Код и дизайн систем", "проект Project-minigame"],
		["Движок", "Godot Engine (MIT)"],
		["Физика", "Jolt Physics (MIT)"],
	]
	for row_data in credits:
		var row := UiKit.make_hbox(12)
		body.add_child(row)
		var left := UiKit.make_label(String(row_data[0]), 13, UiKit.TEXT_BLUE)
		left.custom_minimum_size.x = 220
		row.add_child(left)
		row.add_child(UiKit.make_label(String(row_data[1]), 13, UiKit.TEXT_MAIN))
	body.add_child(UiKit.make_section_header("СОХРАНЕНИЯ"))
	body.add_child(UiKit.make_wrapped(
		"5 слотов JSON в user://saves/. Мета-прогресс (фракции, кодекс, профессии, "
		+ "задания, гильдия, журнал, оружие, развитие, сложность) хранится в том же файле.",
		13, UiKit.TEXT_DIM))
	var wipe := UiKit.make_button("УДАЛИТЬ ВСЕ СОХРАНЕНИЯ", Vector2(520, 52))
	wipe.pressed.connect(func() -> void:
		for slot in range(SaveManager.MAX_SLOTS):
			SaveManager.delete_slot(slot)
		ProfileManager.delete_character()
		ProfileManager.settings = ProfileManager.DEFAULT_SETTINGS.duplicate()
		ProfileManager.save_settings()
		_refresh_profile()
		overlay.queue_free()
		overlay = null
		_show_credits())
	body.add_child(wipe)
	body.add_child(UiKit.make_hint("Версия 1.0.0 · сборка для Android 16"))
