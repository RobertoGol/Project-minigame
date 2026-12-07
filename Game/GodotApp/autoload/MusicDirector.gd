extends Node

## Процедурная музыка без ассетов (лицензионно чисто).
##
## Синтез в AudioStreamGenerator: дрон-бас + пентатоническое арпеджио,
## два настроения — «дорога» (мажорная пентатоника) и «ночь/бой» (минорная).
## Меняется плавно, качество низкое осознанно: моно 22050 Гц, буфер 0.25 с.
##
## Оптимизация: буфер заполняется не каждый кадр, а только когда осталось
## меньше половины; буфер маленький, поэтому стоимость — доли миллисекунды.

const MIX_RATE := 22050.0
const BUFFER_LEN := 0.25
## Шаги пентатоники в полутонах от базовой ноты.
const SCALE_MAJOR := [0, 2, 4, 7, 9, 12, 14, 16]
const SCALE_MINOR := [0, 3, 5, 7, 10, 12, 15, 17]

@export var base_freq: float = 110.0   # ля малой октавы
@export var master_gain: float = 0.16

var mood: String = "road"      # road | night | combat
var enabled: bool = true

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _phase: float = 0.0          # фаза дрона
var _arp_index: int = 0
var _arp_phase: float = 0.0
var _arp_timer: float = 0.0
var _arp_period: float = 0.34
var _drone_freq: float = 110.0
var _target_drone: float = 110.0
var _chord_time: float = 0.0
var _chord_step: int = 0

func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = BUFFER_LEN
	_player = AudioStreamPlayer.new()
	_player.name = "MusicPlayer"
	_player.bus = "Music"
	_player.stream = gen
	_player.volume_db = linear_to_db(clampf(master_gain, 0.001, 1.0))
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback
	if _playback == null:
		enabled = false
		GameState.log_msg("[Музыка] Генератор недоступен на этом устройстве.")
		return
	ProfileManager.settings_changed.connect(_apply_enabled)
	_apply_enabled()

## Настройка «музыка включена» глушит генератор, а не только шину:
## так мобильное устройство не тратит CPU на синтез в тишину.
func _apply_enabled() -> void:
	var want := bool(ProfileManager.settings.get("music_on", true))
	if _player == null:
		return
	if want and not _player.playing:
		_player.play()
		_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback
	elif not want and _player.playing:
		_player.stop()
		_playback = null

func _process(delta: float) -> void:
	if not enabled or _playback == null:
		return
	# Заполняем буфер только когда он наполовину опустел — экономия CPU.
	var frames_available := _playback.get_frames_available()
	if frames_available <= 0:
		return
	var to_fill := mini(frames_available, int(MIX_RATE * BUFFER_LEN * 0.5))
	if to_fill <= 0:
		return
	_fill(to_fill, delta)

## Единая точка входа: тональность выбирается по состоянию мира.
func _fill(count: int, delta: float) -> void:
	var scale: Array = SCALE_MINOR if mood != "road" else SCALE_MAJOR
	_arp_period = 0.5 if mood == "night" else (0.24 if mood == "combat" else 0.34)
	var buffer := PackedVector2Array()
	buffer.resize(count)
	var dt := 1.0 / MIX_RATE
	_arp_timer += delta * 0.25   # музыка не обязана идти в такт кадрам
	for i in count:
		# Дрон: две расстроенные синусоиды + мягкая пила.
		_drone_freq = lerpf(_drone_freq, _target_drone, 0.0006)
		_phase = fmod(_phase + _drone_freq * dt, 1.0)
		var drone := sin(_phase * TAU) * 0.35 + sin(_phase * TAU * 1.005) * 0.22
		drone += (fmod(_phase * 2.0, 1.0) * 2.0 - 1.0) * 0.06
		# Арпеджио: короткие ноты с затуханием.
		var arp := 0.0
		if _arp_timer >= _arp_period:
			_arp_timer = 0.0
			_arp_index = (_arp_index + 1) % scale.size()
			_arp_phase = 0.0
		var note: float = base_freq * 4.0 * pow(2.0, float(scale[_arp_index]) / 12.0)
		_arp_phase += note * dt
		var env := clampf(1.0 - (_arp_timer / _arp_period), 0.0, 1.0)
		arp = sin(_arp_phase * TAU) * 0.10 * env * env
		var sample := clampf(drone * 0.7 + arp, -1.0, 1.0)
		buffer[i] = Vector2(sample, sample)
	_playback.push_buffer(buffer)
	# Смена аккорда раз в 8 секунд — музыка не «стоит на одном месте».
	_chord_time += 0.25
	if _chord_time >= 8.0:
		_chord_time = 0.0
		_chord_step = (_chord_step + 1) % 4
		_target_drone = base_freq * (1.0 if _chord_step % 2 == 0 else 0.75)

## Вызывается из мира: лагерь = «дорога», ночь = «ночь», бой/рейд = «бой».
func set_mood(new_mood: String) -> void:
	if new_mood == mood:
		return
	mood = new_mood
	GameState.log_msg("[Музыка] Настроение: %s" % mood)

func stop_music() -> void:
	if _player:
		_player.stop()
	_playback = null

func start_music() -> void:
	if _player and enabled and not _player.playing:
		_player.play()
		_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback

func is_playing() -> bool:
	return _player != null and _player.playing
