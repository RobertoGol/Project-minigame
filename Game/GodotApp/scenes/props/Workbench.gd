extends StaticBody3D

## Верстак C.A.M.P.: крафт по рецептам (мобильное меню, крупные кнопки).
## Рецепты: стимпак, радавейн, патроны, вода, еда, улучшение оружия/брони.

signal craft_requested(recipe_id: String)

const RECIPES := {
	"stimpak": {"name": "Стимпак", "cost": {"scrap": 3, "circuits": 1}, "give": {"stimpak": 1}},
	"radaway": {"name": "Радавейн", "cost": {"scrap": 3, "food": 1}, "give": {"radaway": 1}},
	"ammo": {"name": "Патроны x20", "cost": {"scrap": 2}, "give": {"ammo": 20}},
	"water": {"name": "Очищенная вода", "cost": {"scrap": 1}, "give": {"water": 1}},
	"food": {"name": "Консервы", "cost": {"scrap": 2}, "give": {"food": 1}},
	"circuits": {"name": "Электроника", "cost": {"scrap": 4}, "give": {"circuits": 1}},
}

func _ready() -> void:
	add_to_group("interactable")

func interact(_player: Node3D) -> void:
	emit_signal("craft_requested", "")
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("open_craft"):
		hud.open_craft(self)
	else:
		craft("stimpak")

func craft(recipe_id: String) -> bool:
	if not RECIPES.has(recipe_id):
		return false
	var recipe: Dictionary = RECIPES[recipe_id]
	if not GameState.spend_items(recipe["cost"]):
		GameState.log_msg("Недостаточно материалов для «%s»." % recipe["name"])
		return false
	for id in recipe["give"].keys():
		GameState.add_item(id, int(recipe["give"][id]))
	GameState.add_xp(5)
	GameState.log_msg("Создано: %s." % recipe["name"])
	AudioDirector.play("ui")
	return true

func upgrade_gear(kind: String) -> bool:
	var key := "weapon_lvl" if kind == "weapon" else "armor_lvl"
	var lvl := int(GameState.equipment.get(key, 1))
	var cost := {"scrap": 10 * lvl, "circuits": lvl}
	if not GameState.spend_items(cost):
		GameState.log_msg("Нужно %d хлама и %d электроники." % [10 * lvl, lvl])
		return false
	GameState.equipment[key] = lvl + 1
	GameState.log_msg("%s улучшено до уровня %d!" % [
		"Оружие" if kind == "weapon" else "Броня", lvl + 1])
	AudioDirector.play("levelup")
	return true
