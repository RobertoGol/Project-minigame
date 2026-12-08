extends Node

## Процедурный звук без внешних ассетов: шаги, выстрелы, Гейгер,
## выстрел V.A.T.S., подбор лута, тревога базы.

const MIX_RATE := 22050

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _pool_index: int = 0

func _ready() -> void:
	# Небольшой пул плееров: на Android не создаём новый узел на каждый звук.
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_streams["step"] = _make_tone(0.09, 120.0, "noise")
	_streams["shot"] = _make_tone(0.16, 900.0, "saw")
	_streams["punch"] = _make_tone(0.12, 180.0, "noise")
	_streams["loot"] = _make_tone(0.20, 720.0, "sine_up")
	_streams["geiger"] = _make_tone(0.03, 2400.0, "click")
	_streams["ui"] = _make_tone(0.06, 1400.0, "sine")
	_streams["levelup"] = _make_tone(0.45, 520.0, "sine_up")
	_streams["hurt"] = _make_tone(0.18, 220.0, "saw_down")
	# Дополнительные звуки интерфейса: наведение/нажатие и «голос» портала.
	_streams["hover"] = _make_tone(0.04, 1800.0, "sine")
	_streams["confirm"] = _make_tone(0.22, 660.0, "sine_up")
	_streams["deny"] = _make_tone(0.14, 160.0, "saw_down")

func play(name: String) -> void:
	if not _streams.has(name) or _players.is_empty():
		return
	var p := _players[_pool_index]
	_pool_index = (_pool_index + 1) % _players.size()
	p.stream = _streams[name]
	if p.playing:
		p.stop()
	p.play()

func _make_tone(duration: float, freq: float, kind: String) -> AudioStreamWAV:
	var count := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / float(MIX_RATE)
		var env := 1.0 - float(i) / float(count)
		var v := 0.0
		match kind:
			"noise":
				v = randf_range(-1.0, 1.0) * env * 0.5
			"click":
				v = (1.0 if (i % 220) < 3 else -0.2) * env * 0.35
			"saw":
				v = (fmod(t * freq, 1.0) * 2.0 - 1.0) * env * 0.45
			"saw_down":
				v = (fmod(t * freq * (1.0 - env * 0.6), 1.0) * 2.0 - 1.0) * env * 0.5
			"sine_up":
				v = sin(TAU * freq * t * (1.0 + (1.0 - env))) * env * 0.4
			_:
				v = sin(TAU * freq * t) * env * 0.35
		var s := int(clampf(v, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, s)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	return stream
