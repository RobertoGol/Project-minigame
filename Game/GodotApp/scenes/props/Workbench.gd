extends StaticBody3D

const REG := preload("res://core/Registry.gd")

## Верстак C.A.M.P.: крафт по рецептам (мобильное меню, крупные кнопки).
## Рецепты: стимпак, радавейн, патроны, вода, еда, улучшение оружия/брони.

signal craft_requested(recipe_id: String)

const RECIPES := {
	"stimpak": {"name": "Стимпак", "cost": {"scrap": 3, "circuits": 1}, "give": {"stimpak": 1}},
	"radaway": {"name": "Радавейн", "cost": {"scrap": 3, "food": 1}, "give": {"radaway": 1}},
	"ammo": {"name": "Патроны x20", "cost": {"scrap": 2}, "give": {"ammo": 20}},
	"arrow": {"name": "Стрелы x12", "cost": {"scrap": 2, "planks": 1}, "give": {"arrow": 12}},
	"planks": {"name": "Доски x4", "cost": {"scrap": 2}, "give": {"planks": 4}},
	"water": {"name": "Очищенная вода", "cost": {"scrap": 1}, "give": {"water": 1}},
	"food": {"name": "Консервы", "cost": {"scrap": 2}, "give": {"food": 1}},
	"circuits": {"name": "Электроника", "cost": {"scrap": 4}, "give": {"circuits": 1}},
	# Кухня Нянты (Log Horizon): еда восстанавливает больше, чем консервы.
	"guild_stew": {"name": "Похлёбка гильдии", "cost": {"food": 2, "water": 1},
		"give": {"food": 1}, "bonus": "вкуснее консервов"},
	"nyanta_tea": {"name": "Чай Нянты", "cost": {"water": 2, "food": 1},
		"give": {"water": 1}, "bonus": "меньше радиации в воде"},
	"mana_potion": {"name": "Зелье маны", "cost": {"circuits": 1, "scrap": 2},
		"give": {"mana_potion": 1}, "bonus": "+30 MP при использовании"},
}

const WB := preload("res://core/WorldBuilder.gd")
const ScultaModels := preload("res://core/ScultaModels.gd")

func _ready() -> void:
	add_to_group("interactable")
	WB.mark_build_blocker(self)
	var model := ScultaModels.make_model("workbench")
	if model:
		add_child(model)
	# Навесной фонарь на стойке: виден издалека и подсвечивает зону крафта.
	var bulb := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.14
	mesh.height = 0.28
	bulb.mesh = mesh
	bulb.position = Vector3(0.6, 1.9, 0)
	bulb.material_override = WB.mat(Color(1.0, 0.9, 0.6), 0.0, 1.0, Color(1.0, 0.8, 0.4), 2.2)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bulb)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.82, 0.5)
	glow.light_energy = 1.3
	glow.omni_range = 6.0
	glow.position = Vector3(0.6, 1.9, 0)
	add_child(glow)
	var stand := MeshInstance3D.new()
	var post := BoxMesh.new()
	post.size = Vector3(0.08, 2.0, 0.08)
	stand.mesh = post
	stand.position = Vector3(0.6, 1.0, 0)
	stand.material_override = WB.tex_mat("metal", 1.0, Color(0.72, 0.72, 0.74), 0.5)
	add_child(stand)
	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.4, 1.6, 1.2)
		cs.shape = shape
		cs.position = Vector3(0, 0.8, 0)
		add_child(cs)

func interact(_player: Node3D) -> void:
	emit_signal("craft_requested", "")
	var hud := REG.node(get_tree(), "hud")
	if hud and hud.has_method("open_craft"):
		hud.open_craft(self)
	else:
		craft("stimpak")

func craft(recipe_id: String) -> bool:
	if not RECIPES.has(recipe_id):
		return false
	var recipe: Dictionary = RECIPES[recipe_id]
	var cost := _discounted(recipe["cost"])
	if not GameState.spend_items(cost):
		GameState.log_msg("Недостаточно материалов для «%s»." % recipe["name"])
		return false
	for id in recipe["give"].keys():
		GameState.add_item(id, int(recipe["give"][id]))
	GameState.add_xp(5)
	if recipe_id == "guild_stew":
		GameState.hunger = minf(100.0, GameState.hunger + 20.0)
	if recipe_id == "nyanta_tea":
		GameState.thirst = minf(100.0, GameState.thirst + 20.0)
	QuestManager.register_craft(recipe_id)
	StatsManager.register_craft()
	FactionManager.register_daily("crafts")
	ChronicleManager.log_event("first_craft", "Создано на верстаке: %s." % String(recipe["name"]))
	GameState.log_msg("Создано: %s." % recipe["name"])
	AudioDirector.play("ui")
	return true

## Перк «Оружейник» снижает цену крафта и улучшений.
static func discounted(cost: Dictionary) -> Dictionary:
	var mult := 1.0 - PerkManager.bonus("craft_cost") - GuildManager.building_bonus("craft")
	var out := {}
	for id in cost.keys():
		out[id] = maxi(1, int(round(float(cost[id]) * mult)))
	return out

func _discounted(cost: Dictionary) -> Dictionary:
	return discounted(cost)

## Переплавка: превращает «мусор» (неиспользуемые артефакты/лишние модули)
## в хлам и электронику — второй путь к ресурсам, если лут надоел.
func recycle_junk() -> int:
	var junk := {"artifact": 1, "fusion_core": 1}
	var produced := 0
	for id in junk.keys():
		var count := int(GameState.inventory.get(id, 0))
		if count <= 0:
			continue
		GameState.take_item(String(id), count)
		var scrap := count * (8 if id == "artifact" else 14)
		GameState.add_item("scrap", scrap)
		GameState.add_item("circuits", count * 2)
		produced += scrap
		GameState.log_msg("Переплавлено %d × %s → %d хлама." % [count, id, scrap])
	if produced == 0:
		GameState.log_msg("Переплавлять нечего: нет артефактов и ядерных блоков.")
	AudioDirector.play("ui")
	return produced

func upgrade_gear(kind: String) -> bool:
	var key := "weapon_lvl" if kind == "weapon" else ("craft_level" if kind == "craft" else "armor_lvl")
	var lvl := int(GameState.equipment.get(key, 1))
	if kind == "craft" and lvl >= 10:
		GameState.log_msg("Уровень кравта уже максимальный.")
		return false
	var cost: Dictionary = _discounted({"scrap": 10 * lvl, "circuits": lvl})
	if not GameState.spend_items(cost):
		GameState.log_msg("Нужно %d хлама и %d электроники." % [10 * lvl, lvl])
		return false
	GameState.equipment[key] = lvl + 1
	var label := "Оружие" if kind == "weapon" else ("Кравт" if kind == "craft" else "Броня")
	GameState.log_msg("%s улучшено до уровня %d!" % [label, lvl + 1])
	AudioDirector.play("levelup")
	return true
