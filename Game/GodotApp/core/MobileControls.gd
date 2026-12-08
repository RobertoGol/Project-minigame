extends Control

## Виртуальные элементы управления для телефона (Android 16, landscape):
##  * левый аналоговый стик (движение);
##  * правый блок действий (крупные кнопки, 52+ px, «безопасные» отступы);
##  * свайп по правой половине экрана — поворот камеры и наклон.
##
## Класс ничего не знает об игроке: он только эмитит сигналы и отдаёт
## нормализованные значения (move_vec, look_delta, sprint).

signal action_pressed(action: String)
signal move_changed(vec: Vector2)
signal look_dragged(delta: Vector2)

const STICK_RADIUS := 92.0
const KNOB_RADIUS := 34.0
const DEAD_ZONE := 0.12

var move_vec: Vector2 = Vector2.ZERO
var sprinting: bool = false
var look_sensitivity: float = 1.0
var visible_buttons: bool = true

var _stick_center: Vector2 = Vector2.ZERO
var _knob: Vector2 = Vector2.ZERO
var _touch_id: int = -1
var _look_id: int = -1
var _look_last: Vector2 = Vector2.ZERO
var _invert_sticks: bool = false

func _ready() -> void:
	name = "MobileControls"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# IGNORE: касания должны проходить к кнопкам HUD и в _unhandled_input.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_invert_sticks = ProfileManager.is_lefty()
	resized.connect(_layout)
	_layout()

func viewport_size() -> Vector2:
	var vp := get_viewport_rect().size
	if vp.x < 10.0 or vp.y < 10.0:
		return Vector2(1280, 720)
	return vp

func _layout() -> void:
	var size_now := viewport_size()
	var margin := 34.0
	var left_x := margin + STICK_RADIUS
	if _invert_sticks:
		left_x = size_now.x - margin - STICK_RADIUS
	_stick_center = Vector2(left_x, size_now.y - margin - STICK_RADIUS)
	_knob = _stick_center
	look_sensitivity = ProfileManager.get_sensitivity() * 0.42
	queue_redraw()

func set_move(vec: Vector2) -> void:
	move_vec = vec
	emit_signal("move_changed", move_vec)

func reset() -> void:
	_touch_id = -1
	_look_id = -1
	sprinting = false
	set_move(Vector2.ZERO)
	_knob = _stick_center
	queue_redraw()

func _draw() -> void:
	# Стик
	draw_circle(_stick_center, STICK_RADIUS, Color(0.05, 0.07, 0.05, 0.38))
	draw_arc(_stick_center, STICK_RADIUS, 0.0, TAU, 40, Color(1.0, 0.78, 0.25, 0.55), 3.0, true)
	draw_circle(_knob, KNOB_RADIUS, Color(0.95, 0.85, 0.55, 0.55))
	draw_arc(_knob, KNOB_RADIUS, 0.0, TAU, 28, Color(1.0, 0.92, 0.70, 0.9), 2.5, true)
	# Подсказка «куда смотреть»
	var center := viewport_size() * 0.5
	draw_line(center + Vector2(-16, 0), center + Vector2(16, 0), Color(1, 1, 1, 0.10), 2.0)
	draw_line(center + Vector2(0, -16), center + Vector2(0, 16), Color(1, 1, 1, 0.10), 2.0)

# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_drag(event as InputEventScreenDrag)

func _handle_touch(t: InputEventScreenTouch) -> void:
	var pos := t.position
	var vs := viewport_size()
	var is_left_zone := pos.x < vs.x * 0.5
	var is_lower_zone := pos.y > vs.y * 0.30
	if _invert_sticks:
		is_left_zone = not is_left_zone
	if t.pressed:
		# Плавающий стик: касание в нижней трети «своей» половины ставит базу
		# стика под палец — так удобнее на разных диагоналях экрана.
		if is_left_zone and is_lower_zone and _touch_id == -1:
			_touch_id = t.index
			_stick_center = pos
			_knob = pos
			queue_redraw()
			accept_event()
		elif not is_left_zone and _look_id == -1:
			_look_id = t.index
			_look_last = pos
			accept_event()
	else:
		if t.index == _touch_id:
			_touch_id = -1
			set_move(Vector2.ZERO)
			sprinting = false
			_knob = _stick_center
			queue_redraw()
		if t.index == _look_id:
			_look_id = -1

func _handle_drag(d: InputEventScreenDrag) -> void:
	if d.index == _touch_id:
		var offset := d.position - _stick_center
		if offset.length() > STICK_RADIUS:
			offset = offset.normalized() * STICK_RADIUS
		_knob = _stick_center + offset
		var norm := offset / STICK_RADIUS
		if norm.length() < DEAD_ZONE:
			norm = Vector2.ZERO
		set_move(norm)
		sprinting = norm.length() > 0.92
		queue_redraw()
		accept_event()
	elif d.index == _look_id:
		var delta := d.position - _look_last
		_look_last = d.position
		emit_signal("look_dragged", delta * look_sensitivity)
		accept_event()
