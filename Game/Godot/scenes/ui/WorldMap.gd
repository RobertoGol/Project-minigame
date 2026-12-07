extends Control

const WORLD_HALF := 30.0

var pulse: float = 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(600, 340)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	pulse += delta
	queue_redraw()

func _to_screen(p: Vector2) -> Vector2:
	var margin := 40.0
	var w := maxf(size.x - margin * 2.0, 10.0)
	var h := maxf(size.y - margin * 2.0, 10.0)
	var x := margin + (p.x + WORLD_HALF) / (WORLD_HALF * 2.0) * w
	var y := margin + (p.y + WORLD_HALF) / (WORLD_HALF * 2.0) * h
	return Vector2(x, y)

func _draw() -> void:
	var s := size
	if s.x < 10.0 or s.y < 10.0:
		return

	draw_rect(Rect2(Vector2.ZERO, s), Color(0.03, 0.05, 0.04, 0.96))

	for i in 7:
		var v := -WORLD_HALF + float(i) * 10.0
		draw_line(_to_screen(Vector2(v, -WORLD_HALF)), _to_screen(Vector2(v, WORLD_HALF)),
			Color(0.11, 0.20, 0.13, 0.55), 1.0)
		draw_line(_to_screen(Vector2(-WORLD_HALF, v)), _to_screen(Vector2(WORLD_HALF, v)),
			Color(0.11, 0.20, 0.13, 0.55), 1.0)

	var top_left := _to_screen(Vector2(-WORLD_HALF, -WORLD_HALF))
	var bottom_right := _to_screen(Vector2(WORLD_HALF, WORLD_HALF))
	draw_rect(Rect2(top_left, bottom_right - top_left), Color(0.55, 0.78, 0.45, 0.85), false, 2.0)

	var camp_rect := Rect2(_to_screen(Vector2(-13, -11)), _to_screen(Vector2(13, 9)) - _to_screen(Vector2(-13, -11)))
	draw_rect(camp_rect, Color(0.16, 0.26, 0.16, 0.55))
	draw_rect(camp_rect, Color(0.5, 0.75, 0.4, 0.6), false, 1.5)

	var road_a := _to_screen(Vector2(0, 3))
	var road_b := _to_screen(Vector2(26, 24))
	draw_line(road_a, road_b, Color(0.45, 0.38, 0.22, 0.6), 3.0)

	draw_string(ThemeDB.fallback_font, Vector2(14, 24), "Сектор 76 • Лагерь «Тихий Ручей»",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.72, 0.80, 0.68))

	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player:
		var pp := _to_screen(Vector2(player.global_position.x, player.global_position.z))
		var glow := 10.0 + sin(pulse * 4.0) * 2.0
		draw_circle(pp, glow, Color(1.0, 0.9, 0.25, 0.18))
		draw_circle(pp, 5.0, Color(1.0, 0.9, 0.25))
		draw_string(ThemeDB.fallback_font, pp + Vector2(-11, -14), "ВЫ",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.92, 0.45))

	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			var ep := _to_screen(Vector2(e.global_position.x, e.global_position.z))
			draw_circle(ep, 4.5, Color(0.9, 0.25, 0.2))
			draw_circle(ep, 9.0, Color(0.9, 0.25, 0.2, 0.12))

	for node in get_tree().get_nodes_in_group("interactable"):
		if not is_instance_valid(node):
			continue
		var np := _to_screen(Vector2(node.global_position.x, node.global_position.z))
		var scr = node.get_script()
		var path := String(scr.resource_path) if scr else ""
		if path.ends_with("VehicleBase.gd"):
			draw_rect(Rect2(np - Vector2(4, 4), Vector2(8, 8)), Color(0.3, 0.65, 0.95))
			draw_rect(Rect2(np - Vector2(7, 7), Vector2(14, 14)), Color(0.3, 0.65, 0.95, 0.2))
		elif path.ends_with("Workbench.gd"):
			draw_rect(Rect2(np - Vector2(4, 4), Vector2(8, 8)), Color(0.4, 0.9, 0.85))
			draw_string(ThemeDB.fallback_font, np + Vector2(7, 4), "Верстак",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.5, 0.95, 0.9))
		elif path.ends_with("LootItem.gd"):
			draw_circle(np, 3.2, Color(1.0, 0.8, 0.25))

	var ruins := _to_screen(Vector2(26, 24))
	draw_circle(ruins, 6.0, Color(0.75, 0.55, 0.35))
	draw_string(ThemeDB.fallback_font, ruins + Vector2(-16, -12), "РУИНЫ",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.9, 0.75, 0.5))

	var legend_y := s.y - 18.0
	draw_circle(Vector2(22, legend_y), 4.0, Color(1.0, 0.9, 0.25))
	draw_string(ThemeDB.fallback_font, Vector2(32, legend_y + 4), "вы",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.8, 0.85, 0.78))
	draw_circle(Vector2(76, legend_y), 4.0, Color(0.9, 0.25, 0.2))
	draw_string(ThemeDB.fallback_font, Vector2(86, legend_y + 4), "враги",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.8, 0.85, 0.78))
	draw_rect(Rect2(Vector2(140, legend_y - 4), Vector2(8, 8)), Color(0.3, 0.65, 0.95))
	draw_string(ThemeDB.fallback_font, Vector2(154, legend_y + 4), "транспорт",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.8, 0.85, 0.78))
	draw_rect(Rect2(Vector2(238, legend_y - 4), Vector2(8, 8)), Color(0.4, 0.9, 0.85))
	draw_string(ThemeDB.fallback_font, Vector2(252, legend_y + 4), "верстак",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.8, 0.85, 0.78))
	draw_circle(Vector2(330, legend_y), 3.2, Color(1.0, 0.8, 0.25))
	draw_string(ThemeDB.fallback_font, Vector2(340, legend_y + 4), "лут",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.8, 0.85, 0.78))
