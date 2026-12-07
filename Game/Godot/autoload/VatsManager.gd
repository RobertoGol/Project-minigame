extends Node

signal vats_toggled(active: bool, target: Node3D)

var is_active: bool = false
var selected_target: Node3D = null
var selected_part: String = "torso"
var ap_drain_per_sec: float = 4.0

const PART_MODIFIERS := {
	"torso": { "chance_mod": 1.0,  "dmg_mult": 1.0, "ap_cost": 20 },
	"head":  { "chance_mod": 0.55, "dmg_mult": 2.2, "ap_cost": 30 },
	"arms":  { "chance_mod": 0.75, "dmg_mult": 0.8, "ap_cost": 25 },
	"legs":  { "chance_mod": 0.75, "dmg_mult": 0.8, "ap_cost": 25 }
}

func toggle_vats(target: Node3D = null) -> void:
	if is_active or target == null:
		is_active = false
		selected_target = null
	else:
		is_active = true
		selected_target = target
		selected_part = "torso"
	emit_signal("vats_toggled", is_active, selected_target)

func cycle_part() -> void:
	if not is_active:
		return
	var parts := ["torso", "head", "arms", "legs"]
	var idx := (parts.find(selected_part) + 1) % parts.size()
	selected_part = parts[idx]
	GameState.log_msg("V.A.T.S. цель: " + selected_part.to_upper())

func _process(delta: float) -> void:
	if not is_active:
		return
	if not is_instance_valid(selected_target) or GameState.ap <= 1.0:
		toggle_vats(null)
		return
	GameState.ap = maxf(0.0, GameState.ap - ap_drain_per_sec * delta)

func calculate_hit_chance(distance: float, part: String) -> int:
	var base: float = 95.0 - distance * 2.2 + float(GameState.special["P"]) * 3.0
	var mod: float = float(PART_MODIFIERS[part]["chance_mod"])
	return clampi(int(base * mod), 5, 95)

func execute_shot(player_pos: Vector3) -> void:
	if not is_active or not is_instance_valid(selected_target):
		return
	var mod: Dictionary = PART_MODIFIERS[selected_part]
	var cost: float = float(mod["ap_cost"])
	if GameState.ap < cost or GameState.inventory["ammo"] <= 0:
		GameState.log_msg("Недостаточно AP или патронов!")
		return

	GameState.ap -= cost
	GameState.inventory["ammo"] -= 1
	var dist := player_pos.distance_to(selected_target.global_position)
	var chance := calculate_hit_chance(dist, selected_part)

	if randi() % 100 < chance:
		var dmg: float = (18.0 + float(GameState.special["P"]) * 2.0) * float(mod["dmg_mult"])
		if selected_target.has_method("take_damage"):
			selected_target.take_damage(dmg, selected_part, 35.0)
		GameState.log_msg("Попадание в %s (%d%%)! Урон: %d" % [selected_part, chance, int(dmg)])
	else:
		GameState.log_msg("Промах по %s (%d%%)!" % [selected_part, chance])
