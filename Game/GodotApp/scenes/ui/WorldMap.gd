extends Control

## Тактическая карта: игрок, враги, транспорт, лагерь. Перерисовка 15 FPS
## и только когда карта видима на экране.

const WORLD_HALF := 48.0

var pulse: float = 0.0
var _accum: float = 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(900, 460)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_accum += delta
	if _accum < 0.066:
		return
	pulse += _accum
	_accum = 0.0
	queue_redraw()

func _to_screen(p: Vector2) -> Vector2:
	var margin := 30.0
	var w := maxf(size.x - margin * 2.0, 10.0)
	var h := maxf(size.y - margin * 2.0, 10.0)
	return Vector2(
		margin + (p.x + WORLD_HALF) / (WORLD_HALF * 2.0) * w,
		margin + (p.y + WORLD_HALF) / (WORLD_HALF * 2.0) * h)

func _draw() -> void:
	var s := size
	if s.x < 10.0 or s.y < 10.0:
		return
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.03, 0.05, 0.04, 0.96))
	# Сетка
	for i in 9:
		var t := float(i) / 8.0
		draw_line(Vector2(30.0 + t * (s.x - 60.0), 30.0),
			Vector2(30.0 + t * (s.x - 60.0), s.y - 30.0), Color(0.2, 0.3, 0.2, 0.22))
		draw_line(Vector2(30.0, 30.0 + t * (s.y - 60.0)),
			Vector2(s.x - 30.0, 30.0 + t * (s.y - 60.0)), Color(0.2, 0.3, 0.2, 0.22))
	draw_rect(Rect2(Vector2(30, 30), Vector2(s.x - 60.0, s.y - 60.0)),
		Color(0.92, 0.62, 0.18, 0.6), false, 2.0)

	# Постройки C.A.M.P.
	for entry in GameState.camp_objects:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var bp := _to_screen(Vector2(float(entry.get("x", 0)) * 4.0,
			float(entry.get("z", 0)) * 4.0))
		draw_rect(Rect2(bp - Vector2(3, 3), Vector2(6, 6)), Color(0.5, 0.85, 1.0, 0.85))

	# Радиационные аномалии
	for a in get_tree().get_nodes_in_group("anomaly"):
		if not is_instance_valid(a):
			continue
		var ap := _to_screen(Vector2(a.global_position.x, a.global_position.z))
		var r := float(a.get("radius")) if a.get("radius") != null else 5.0
		draw_circle(ap, 5.0, Color(0.55, 1.0, 0.35, 0.85))
		draw_arc(ap, maxf(8.0, r * 1.4), 0.0, TAU, 18, Color(0.5, 1.0, 0.35, 0.4), 1.5)

	# События мира
	for ev in get_tree().get_nodes_in_group("world_event"):
		if not is_instance_valid(ev):
			continue
		var ep := _to_screen(Vector2(ev.global_position.x, ev.global_position.z))
		var done: bool = bool(ev.get("finished"))
		var col := Color(0.45, 0.9, 0.5, 0.8) if done else Color(1.0, 0.75, 0.25, 1.0)
		draw_rect(Rect2(ep - Vector2(5, 5), Vector2(10, 10)), col)
		if not done:
			draw_arc(ep, 10.0 + sin(pulse * 3.0) * 2.0, 0.0, TAU, 16,
				Color(1.0, 0.8, 0.3, 0.6), 2.0)

	# Лагерь
	var camp := _to_screen(Vector2(0, 0))
	draw_circle(camp, 12.0, Color(0.25, 0.55, 0.95, 0.7))
	draw_string(ThemeDB.fallback_font, camp + Vector2(16, 5), "C.A.M.P.",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.6, 0.85, 1.0))

	# Транспорт
	for v in get_tree().get_nodes_in_group("interactable"):
		if not is_instance_valid(v):
			continue
		var script = v.get_script()
		var path := String(script.resource_path) if script else ""
		if not (path.ends_with("VehicleBase.gd") or path.ends_with("Heli.gd")):
			continue
		var pos := _to_screen(Vector2(v.global_position.x, v.global_position.z))
		draw_rect(Rect2(pos - Vector2(5, 5), Vector2(10, 10)), Color(0.95, 0.85, 0.4, 0.9))

	# Враги
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		var pos := _to_screen(Vector2(e.global_position.x, e.global_position.z))
		var boss: bool = bool(e.get("is_boss"))
		draw_circle(pos, 6.0 if boss else 4.0, Color(0.95, 0.25, 0.20, 0.9))
		if boss:
			draw_arc(pos, 12.0 + sin(pulse * 3.0) * 3.0, 0.0, TAU, 20,
				Color(1.0, 0.7, 0.2, 0.8), 2.0, true)

	# Игрок
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player and is_instance_valid(player):
		var pos := _to_screen(Vector2(player.global_position.x, player.global_position.z))
		draw_circle(pos, 6.0, Color(0.35, 1.0, 0.55, 1.0))
		var yaw := 0.0
		var pivot := player.get("pivot") as Node3D
		if pivot:
			yaw = pivot.rotation.y
		var dir := Vector2(sin(yaw), cos(yaw)) * 20.0
		draw_line(pos, pos - dir, Color(0.35, 1.0, 0.55, 0.8), 3.0)

	# Легенда
	var legend := "◆ вы · ● мутанты · ▪ транспорт · ▲ событие · ◆ аномалия · ▪ C.A.M.P."
	draw_string(ThemeDB.fallback_font, Vector2(36, s.y - 10.0), legend,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.7, 0.8, 0.7, 0.9))
