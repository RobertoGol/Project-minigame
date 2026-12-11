extends StaticBody3D

const REG := preload("res://core/Registry.gd")

## Торговец «Караванного союза» рядом с машиной-караваном.
## Экономика на крышках: покупка/продажа ресурсов, перк «Твёрдый торг»
## даёт скидку 20% при покупке и +10% при продаже.
##
## Статусы конечны, поэтому все цены считаются на месте, без таймеров.

const WB := preload("res://core/WorldBuilder.gd")
const ScultaModels := preload("res://core/ScultaModels.gd")

## id -> {price: цена покупки, name: имя}
const STOCK := {
	"stimpak": {"name": "Стимпак", "price": 45},
	"radaway": {"name": "Радавейн", "price": 40},
	"ammo": {"name": "Патроны x20", "price": 25},
	"scrap": {"name": "Хлам x5", "price": 30},
	"circuits": {"name": "Электроника x2", "price": 55},
	"fusion_core": {"name": "Ядерный блок", "price": 160},
	"water": {"name": "Очищенная вода", "price": 15},
	"food": {"name": "Консервы", "price": 18},
	"artifact": {"name": "Артефакт аномалии", "price": 220},
	"perk_module": {"name": "Модуль перка", "price": 300},
}

## Что торговец принимает: id -> цена за штуку.
const BUYBACK := {
	"scrap": 4, "circuits": 12, "artifact": 90, "fusion_core": 70,
	"water": 5, "food": 6, "ammo": 1,
}

const PACKAGES := {"scrap": 5, "circuits": 2, "ammo": 20}

## Специальные лоты: не кладутся в рюкзак, а применяются сразу.
const SPECIAL_OFFERS := ["perk_module"]

signal trade_done(kind: String, item_id: String)

var _label: Label3D

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("trader")
	WB.mark_build_blocker(self)
	_build_visual()

func _build_visual() -> void:
	var model := ScultaModels.make_model("trader_stall")
	if model:
		add_child(model)
	else:
		# Compact procedural fallback if GLB import is unavailable.
		WB.mesh_node(self, WB.box_mesh(Vector3(2.0, 0.9, 0.7)), Vector3(0, 0.45, 0),
			WB.tex_mat("planks", 2.0, Color(0.92, 0.86, 0.78), 0.9))
		WB.mesh_node(self, WB.box_mesh(Vector3(0.5, 0.9, 0.42)), Vector3(0, 1.35, 0),
			WB.mat(Color(0.36, 0.30, 0.42)))
		WB.mesh_node(self, WB.box_mesh(Vector3(0.3, 0.3, 0.3)), Vector3(0, 1.95, 0),
			WB.mat(Color(0.80, 0.64, 0.50)))
		WB.mesh_node(self, WB.box_mesh(Vector3(0.42, 0.12, 0.44)), Vector3(0, 2.15, 0),
			WB.mat(Color(0.24, 0.20, 0.26)))
		WB.mesh_node(self, WB.cyl_mesh(0.08, 2.6, 6), Vector3(-0.85, 1.3, -0.3),
			WB.tex_mat("metal", 1.0, Color(0.7, 0.7, 0.72), 0.5))
		WB.mesh_node(self, WB.sphere_mesh(0.16, 6, 4), Vector3(-0.85, 2.65, -0.3),
			WB.mat(Color(1.0, 0.85, 0.5), 0.0, 1.0, Color(1.0, 0.8, 0.45), 2.6))
		for i in 3:
			WB.mesh_node(self, WB.box_mesh(Vector3(0.26, 0.22, 0.26)),
				Vector3(-0.5 + float(i) * 0.5, 1.0, 0.1), WB.mat(Color(0.52, 0.42, 0.24)))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.86, 0.55)
	light.light_energy = 1.8
	light.omni_range = 8.0
	light.position = Vector3(-0.85, 2.6, -0.3)
	add_child(light)
	_label = WB.label3d(self, "ТОРГОВЕЦ", Vector3(0, 2.5, 0), Color(1.0, 0.86, 0.45), 30)
	_label.pixel_size = 0.01
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.0, 2.2, 1.0)
	cs.shape = shape
	cs.position = Vector3(0, 1.1, 0)
	add_child(cs)

# ---------------------------------------------------------------- цены

func buy_price(item_id: String) -> int:
	var data: Dictionary = STOCK.get(item_id, {})
	if data.is_empty():
		return 0
	var mult := 1.0 - PerkManager.bonus("trade") - FactionManager.bonus("trade_discount")
	return maxi(1, int(round(float(data["price"]) * mult)))

func sell_price(item_id: String) -> int:
	var base := int(BUYBACK.get(item_id, 0))
	if base <= 0:
		return 0
	return maxi(1, int(round(float(base) * (1.0 + PerkManager.bonus("trade") * 0.5))))

func package_amount(item_id: String) -> int:
	return int(PACKAGES.get(item_id, 1))

# ---------------------------------------------------------------- торговля

func buy(item_id: String) -> bool:
	if not STOCK.has(item_id):
		return false
	var price := buy_price(item_id)
	if GameState.gold < price:
		GameState.log_msg("Не хватает крышек: нужно %d, у вас %d." % [price, GameState.gold])
		return false
	GameState.add_gold(-price)
	if item_id == "perk_module":
		_offer_perk_module()
	else:
		GameState.add_item(item_id, package_amount(item_id))
	GameState.log_msg("Куплено: %s за %d крышек." % [String(STOCK[item_id]["name"]), price])
	AudioDirector.play("ui")
	FactionManager.register_daily("trades")
	trade_done.emit("buy", item_id)
	return true

## «Модуль перка» открывает случайную доступную карту — как набор карт в F76.
func _offer_perk_module() -> void:
	var pool: Array[String] = []
	for id in PerkManager.PERKS.keys():
		if PerkManager.is_available(String(id)) and not PerkManager.is_equipped(String(id)):
			pool.append(String(id))
	if pool.is_empty():
		GameState.log_msg("Все доступные карты уже надеты — модуль отложен.")
		GameState.add_item("perk_module", 1)
		return
	var picked := pool[randi() % pool.size()]
	PerkManager.learn(picked)
	GameState.log_msg("Модуль открыл перк «%s». Откройте ПЕРКИ и наденьте его." % picked)

func sell(item_id: String) -> bool:
	if int(GameState.inventory.get(item_id, 0)) <= 0:
		GameState.log_msg("Продавать нечего.")
		return false
	var price := sell_price(item_id)
	if price <= 0:
		GameState.log_msg("Торговец это не берёт.")
		return false
	GameState.take_item(item_id, 1)
	GameState.add_gold(price)
	GameState.log_msg("Продано: %s за %d крышек." % [item_id, price])
	AudioDirector.play("ui")
	trade_done.emit("sell", item_id)
	return true

func sell_all_scrap() -> int:
	var sold := 0
	while int(GameState.inventory.get("scrap", 0)) > 0 and sold < 50:
		if not sell("scrap"):
			break
		sold += 1
	if sold > 0:
		GameState.log_msg("Продано %d хлама." % sold)
	return sold

func interact(_player: Node3D) -> void:
	var hud := REG.node(get_tree(), "hud")
	if hud and hud.has_method("open_screen"):
		hud.open_screen("trader")
	else:
		GameState.log_msg("Торговец: «Подходи, у меня всё есть».")
