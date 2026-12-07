extends Node

const Textures := preload("res://core/Textures.gd")

## Адаптивное качество под Android 16:
##  * Vulkan Mobile рендерер, MSAA off, физика 30 Гц (задано в project.godot);
##  * если FPS стабильно ниже порога — гасим тени и частицы, потом дальность;
##  * если FPS высокий — возвращаем тени.

@export var low_fps: float = 42.0
@export var high_fps: float = 56.0
@export var check_interval: float = 3.0

var quality_step: int = 0  # 0 = максимум, 1 = без теней, 2 = минимум
var _accum: float = 0.0
var supports_mobile: bool = false
## Настройка «Графика»: 0 — авто (адаптив), 1/2/3 — фиксированный шаг.
var manual_mode: int = 0

func _ready() -> void:
	supports_mobile = OS.has_feature("mobile") or OS.get_name() in ["Android", "iOS"]
	# Консервативный старт: на телефоне сразу 30 кадров, десктоп — без потолка.
	if int(ProfileManager.settings.get("fps_limit", 60)) == 60 and supports_mobile:
		Engine.max_fps = 60
	_apply_step(0, true)

func _process(delta: float) -> void:
	_accum += delta
	if _accum < check_interval:
		return
	_accum = 0.0
	var fps := Engine.get_frames_per_second()
	if fps <= 0.0:
		return
	if manual_mode != 0:
		# Пользователь выбрал качество вручную — авто-подстройка выключена.
		return
	if fps < low_fps and quality_step < 2:
		_set_step(quality_step + 1)
	elif fps > high_fps and quality_step > 0:
		_set_step(quality_step - 1)

## Принудительно выставить качество (из настроек).
func force_step(step: int) -> void:
	manual_mode = 0 if step < 0 else 1
	if step < 0:
		_set_step(0)
		return
	quality_step = clampi(step, 0, 2)
	_apply_step(quality_step, false)

func _set_step(step: int) -> void:
	quality_step = clampi(step, 0, 2)
	_apply_step(quality_step, false)
	print("[Perf] Качество -> шаг %d (FPS %d)" % [quality_step, Engine.get_frames_per_second()])

func _apply_step(step: int, initial: bool) -> void:
	var tree := get_tree()
	if tree == null:
		return
	# Материалы на текстурах живут в общем кэше: на низком шаге они
	# отдают альбедо без карты шероховатости (экономия заполнения).
	Textures.apply_quality(step)
	var shadows_on := step == 0
	for node in tree.get_nodes_in_group("sun"):
		if node is DirectionalLight3D:
			(node as DirectionalLight3D).shadow_enabled = shadows_on
	for node in tree.get_nodes_in_group("gpuparticles"):
		if node is GPUParticles3D:
			(node as GPUParticles3D).emitting = step < 2
	# На минимальном шаге гасим и «одноразовые» эффекты боя (искры, пыль).
	if step >= 2:
		for fx in tree.get_nodes_in_group("fx_burst"):
			if is_instance_valid(fx):
				fx.queue_free()
	for node in tree.get_nodes_in_group("far_plane"):
		if node is Camera3D:
			(node as Camera3D).far = 55.0 if step >= 2 else 110.0
	if initial:
		# На старте сразу применяем шаг без ожидания FPS-замеров.
		print("[Perf] Стартовое качество: шаг %d (%s)" % [step, "мобильный" if supports_mobile else "десктоп"])
