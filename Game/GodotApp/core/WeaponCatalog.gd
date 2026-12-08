extends RefCounted

## Каталог оружия: ВСЁ оружие игры в одном месте, с модификациями.
##
## Две «школы», как просил заказчик:
##   * **Пустошь** (Fallout 76/4 по духу, но имена свои — сеттинг Log Horizon):
##     пистолеты, винтовки, дробовики, тяжёлое, взрывчатка. У каждого оружия
##     слоты модов как в FO76 (ствол, магазин, прицел, дуло, рукоять,
##     приёмник, насадка) — мод меняет урон/скорострельность/дальность/
##     разброс/отдачу и иногда тип урона или расход патронов.
##   * **Тейбл-Лэнд** (Log Horizon): оружие 12 классов Элдер Тейла + кравт по
##     архетипам. Кравт (Crafting) — «Kankore/Кравт» в игре: рецепт требует
##     материал + уровень кравта, и у оружия есть стихийные/магические
##     свойства (огонь, лёд, свет, тьма, гром, природа).
##
## Данные только текстовые: ноль байт в репозитории на новое оружие.

## Слоты модификаций в порядке показа в UI.
const SLOTS := ["barrel", "magazine", "sight", "muzzle", "grip", "stock", "receiver", "nozzle", "blade", "rune"]
const SLOT_NAMES := {
	"barrel": "Ствол", "magazine": "Магазин", "sight": "Прицел", "muzzle": "Дуло",
	"grip": "Рукоять", "stock": "Приклад", "receiver": "Приёмник", "nozzle": "Насадка",
	"blade": "Клинок", "rune": "Руна",
}

## Производственные сабклассы Elder Tale, сгруппированные по игровому применению.
## Названия/функции сверены с Log Horizon Wiki; прогресс кравта — игровой слой.
const CRAFT_DISCIPLINES := {
	"weaponsmith": {"name": "Оружейник / Blacksmith", "makes": ["melee", "rifle", "pistol"], "level_max": 10},
	"swordsmith": {"name": "Swordsmith", "makes": ["melee"], "level_max": 10},
	"armorer": {"name": "Armorer", "makes": ["armor"], "level_max": 10},
	"artificer": {"name": "Artificer", "makes": ["accessory", "rune"], "level_max": 10},
	"magical_artificer": {"name": "Magical Artificer", "makes": ["magic", "rune"], "level_max": 10},
	"alchemist": {"name": "Alchemist", "makes": ["potion", "explosive"], "level_max": 10},
	"woodworker": {"name": "Woodworker / Carpenter", "makes": ["bow", "staff", "instrument"], "level_max": 10},
	"chef": {"name": "Chef", "makes": ["food"], "level_max": 10},
	"forager": {"name": "Forager", "makes": ["materials"], "level_max": 10},
	"tailor": {"name": "Tailor / Leatherworker", "makes": ["clothing", "leather"], "level_max": 10},
	"mechanic": {"name": "Mechanic", "makes": ["mechanism", "energy"], "level_max": 10},
}

## Архетипы оружия (для кравта и подсказок).
const ARCHETYPES := {
	"melee": "ближний бой", "pistol": "пистолет", "rifle": "винтовка",
	"shotgun": "дробовик", "heavy": "тяжёлое", "bow": "лук",
	"magic": "магия", "explosive": "взрывчатка", "throw": "метательное",
}

## ---------------------------------------------------------------- моды
## Каждый мод: slot, name, cost (материалы), mods (что меняет).
## Множители (dmg, rate, range) умножаются, прибавки (spread, recoil,
## crit, pierce, capacity) складываются, `damage_type` — переопределяет тип.
const MODS := {
	# --- Ствол ---
	"barrel_short": {"slot": "barrel", "name": "Короткий ствол", "cost": {"scrap": 4},
		"mods": {"range": 0.78, "spread": 0.03, "rate": 1.08}},
	"barrel_long": {"slot": "barrel", "name": "Длинный ствол", "cost": {"scrap": 8, "circuits": 1},
		"mods": {"range": 1.32, "spread": -0.01, "recoil": 0.12}},
	"barrel_heavy": {"slot": "barrel", "name": "Утяжелённый ствол", "cost": {"scrap": 10},
		"mods": {"dmg": 1.18, "rate": 0.88, "recoil": 0.2}},
	"barrel_aligned": {
		"slot": "barrel", "name": "Выверенный ствол",
		"cost": {"scrap": 6, "circuits": 2},
		"mods": {"spread": -0.04, "crit": 0.04}},
	"barrel_bayonet": {"slot": "barrel", "name": "Штык", "cost": {"scrap": 5},
		"mods": {"bash": 0.5, "melee_bonus": true}},
	# --- Магазин ---
	"mag_extended": {"slot": "magazine", "name": "Расширенный магазин", "cost": {"scrap": 7},
		"mods": {"capacity": 8}},
	"mag_drum": {
		"slot": "magazine", "name": "Барабанный магазин",
		"cost": {"scrap": 12, "circuits": 2},
		"mods": {"capacity": 24, "reload": 0.35}},
	"mag_quick": {"slot": "magazine", "name": "Быстрый магазин", "cost": {"scrap": 6},
		"mods": {"reload": -0.4}},
	"mag_piercing": {
		"slot": "magazine", "name": "Бронебойные патроны",
		"cost": {"scrap": 9, "circuits": 1},
		"mods": {"pierce": 0.25, "dmg": 0.96}},
	"mag_hollow": {"slot": "magazine", "name": "Экспансивные патроны", "cost": {"scrap": 9},
		"mods": {"dmg": 1.14, "pierce": -0.15}},
	# --- Прицел ---
	"sight_iron": {"slot": "sight", "name": "Штатный прицел", "cost": {},
		"mods": {}},
	"sight_scope": {"slot": "sight", "name": "Оптический прицел", "cost": {"scrap": 10, "circuits": 2},
		"mods": {"range": 1.25, "spread": -0.03, "zoom": 2}},
	"sight_night": {"slot": "sight", "name": "Ночной прицел", "cost": {"scrap": 8, "circuits": 3},
		"mods": {"spread": -0.02, "night_vision": true}},
	"sight_reflex": {"slot": "sight", "name": "Коллиматор", "cost": {"scrap": 6, "circuits": 1},
		"mods": {"spread": -0.025, "rate": 1.05}},
	# --- Дуло ---
	"muzzle_suppressor": {"slot": "muzzle", "name": "Глушитель", "cost": {"scrap": 8, "circuits": 2},
		"mods": {"recoil": -0.25, "range": 0.9, "stealth": true}},
	"muzzle_brake": {"slot": "muzzle", "name": "Дульный тормоз", "cost": {"scrap": 6},
		"mods": {"recoil": -0.3, "spread": -0.01}},
	"muzzle_compensator": {"slot": "muzzle", "name": "Компенсатор", "cost": {"scrap": 7},
		"mods": {"recoil": -0.18, "rate": 1.04}},
	# --- Рукоять ---
	"grip_comfort": {"slot": "grip", "name": "Эргономичная рукоять", "cost": {"scrap": 4},
		"mods": {"recoil": -0.15, "spread": -0.01}},
	"grip_precision": {"slot": "grip", "name": "Точная рукоять", "cost": {"scrap": 5, "circuits": 1},
		"mods": {"spread": -0.03, "crit": 0.03}},
	"grip_heavy": {"slot": "grip", "name": "Утяжелённая рукоять", "cost": {"scrap": 6},
		"mods": {"recoil": -0.35, "rate": 0.97}},
	# --- Приклад ---
	"stock_stable": {"slot": "stock", "name": "Устойчивый приклад", "cost": {"scrap": 8},
		"mods": {"spread": -0.025, "recoil": -0.22}},
	"stock_light": {"slot": "stock", "name": "Лёгкий приклад", "cost": {"scrap": 7},
		"mods": {"rate": 1.05, "spread": 0.01}},
	"stock_tactical": {
		"slot": "stock", "name": "Тактический приклад",
		"cost": {"scrap": 10, "circuits": 2},
		"mods": {"spread": -0.035, "rate": 1.03}},
	# --- Заточка и руны для ближнего оружия Elder Tale ---
	"blade_sharp": {"slot": "blade", "name": "Острейшая заточка", "cost": {"scrap": 6},
		"mods": {"dmg": 1.15, "rate": 0.97}},
	"blade_serrated": {"slot": "blade", "name": "Зубчатый край", "cost": {"scrap": 7},
		"mods": {"dmg": 1.08, "bleed": 0.2}},
	"blade_weighted": {"slot": "blade", "name": "Утяжелённое лезвие", "cost": {"scrap": 8},
		"mods": {"dmg": 1.22, "rate": 0.9}},
	"rune_fire": {"slot": "rune", "name": "Руна огня", "cost": {"circuits": 4, "artifact": 1},
		"mods": {"damage_type": "fire", "dmg": 1.12, "burn": 0.15}},
	"rune_ice": {"slot": "rune", "name": "Руна льда", "cost": {"circuits": 4, "artifact": 1},
		"mods": {"damage_type": "ice", "slow": 0.2}},
	"rune_light": {"slot": "rune", "name": "Руна света", "cost": {"circuits": 5, "artifact": 1},
		"mods": {"damage_type": "light", "dmg": 1.1}},
	# --- Приёмник ---
	"receiver_auto": {
		"slot": "receiver", "name": "Автоматический приёмник",
		"cost": {"scrap": 10, "circuits": 2},
		"mods": {"rate": 1.45, "dmg": 0.82, "spread": 0.02}},
	"receiver_hardened": {
		"slot": "receiver", "name": "Усиленный приёмник",
		"cost": {"scrap": 11, "circuits": 2},
		"mods": {"dmg": 1.15}},
	"receiver_piercing": {
		"slot": "receiver", "name": "Бронебойный приёмник",
		"cost": {"scrap": 12, "circuits": 3},
		"mods": {"pierce": 0.3}},
	"receiver_energy": {
		"slot": "receiver", "name": "Энергоприёмник",
		"cost": {"circuits": 6, "scrap": 8},
		"mods": {"damage_type": "energy", "dmg": 1.06, "capacity": -4}},
	"receiver_cryo": {"slot": "receiver", "name": "Криоприёмник", "cost": {"circuits": 7, "scrap": 9},
		"mods": {"damage_type": "ice", "slow": 0.35, "dmg": 1.02}},
	"receiver_flame": {
		"slot": "receiver", "name": "Огненный приёмник",
		"cost": {"circuits": 6, "scrap": 9},
		"mods": {"damage_type": "fire", "burn": 0.25, "range": 0.85}},
	# --- Насадка (тяжёлое и магия) ---
	"nozzle_vapor": {"slot": "nozzle", "name": "Распылитель пара", "cost": {"scrap": 8},
		"mods": {"range": 1.3, "dmg": 0.88}},
	"nozzle_compact": {"slot": "nozzle", "name": "Компактная насадка", "cost": {"scrap": 7},
		"mods": {"rate": 1.2, "range": 0.8}},
	"nozzle_crystal": {
		"slot": "nozzle", "name": "Кристаллическая насадка",
		"cost": {"circuits": 5, "artifact": 1},
		"mods": {"dmg": 1.25, "damage_type": "arcane"}},
	# --- Доп. баллистические ствольные варианты (FO4/FO76 attach-point style) ---
	"barrel_sniper": {
		"slot": "barrel", "name": "Снайперский ствол",
		"cost": {"scrap": 14, "circuits": 2},
		"mods": {"range": 1.42, "spread": -0.035, "rate": 0.84}},
	"barrel_ported": {"slot": "barrel", "name": "Портированный ствол", "cost": {"scrap": 9},
		"mods": {"spread": -0.018, "recoil": -0.12}},
	"barrel_fluted": {"slot": "barrel", "name": "Рифлёный ствол", "cost": {"scrap": 10, "circuits": 1},
		"mods": {"range": 1.12, "rate": 1.04}},
	"barrel_recon": {
		"slot": "barrel", "name": "Разведывательный ствол",
		"cost": {"scrap": 12, "circuits": 2},
		"mods": {"range": 1.2, "crit": 0.025}},
	"barrel_smoothbore": {"slot": "barrel", "name": "Гладкий канал", "cost": {"scrap": 8},
		"mods": {"spread": 0.025, "rate": 1.08, "range": 0.92}},
	"barrel_vented": {
		"slot": "barrel", "name": "Вентилируемый ствол",
		"cost": {"scrap": 11, "circuits": 1},
		"mods": {"rate": 1.08, "recoil": -0.08}},
	# --- Калибровка и режимы огня приёмника ---
	"receiver_calibrated": {
		"slot": "receiver", "name": "Калиброванный приёмник",
		"cost": {"scrap": 13, "circuits": 3},
		"mods": {"crit": 0.06, "spread": -0.018}},
	"receiver_powerful": {
		"slot": "receiver", "name": "Мощный приёмник",
		"cost": {"scrap": 15, "circuits": 3},
		"mods": {"dmg": 1.24, "rate": 0.86}},
	"receiver_furious": {
		"slot": "receiver", "name": "Ускоренный механизм",
		"cost": {"scrap": 12, "circuits": 3},
		"mods": {"rate": 1.24, "dmg": 0.92}},
	"receiver_semi_auto": {
		"slot": "receiver", "name": "Полуавтоматический механизм",
		"cost": {"scrap": 9, "circuits": 2},
		"mods": {"rate": 1.12, "spread": -0.01}},
	"receiver_burst": {
		"slot": "receiver", "name": "Трёхзарядный механизм",
		"cost": {"scrap": 13, "circuits": 4},
		"mods": {"rate": 1.18, "spread": 0.018}},
	"receiver_crystal": {
		"slot": "receiver", "name": "Кристальный ускоритель",
		"cost": {"circuits": 8, "artifact": 1},
		"mods": {"damage_type": "arcane", "dmg": 1.16}},
	"receiver_plasma": {
		"slot": "receiver", "name": "Плазменный преобразователь",
		"cost": {"circuits": 8, "scrap": 9},
		"mods": {"damage_type": "energy", "dmg": 1.12, "burn": 0.08}},
	"receiver_shock": {
		"slot": "receiver", "name": "Импульсный разрядник",
		"cost": {"circuits": 9, "scrap": 8},
		"mods": {"damage_type": "shock", "chain": 1, "dmg": 0.94}},
	"receiver_radiant": {
		"slot": "receiver", "name": "Радиационный сердечник",
		"cost": {"circuits": 6, "artifact": 1},
		"mods": {"damage_type": "radiation", "dmg": 1.08}},
	# --- Разновидности магазинов, подач и боеприпасов ---
	"mag_large": {
		"slot": "magazine", "name": "Магазин большой ёмкости",
		"cost": {"scrap": 10, "circuits": 1},
		"mods": {"capacity": 12, "reload": 0.22}},
	"mag_speedloader": {"slot": "magazine", "name": "Скорозарядник", "cost": {"scrap": 8},
		"mods": {"reload": -0.65}},
	"mag_drum_light": {
		"slot": "magazine", "name": "Лёгкий барабан",
		"cost": {"scrap": 11, "circuits": 1},
		"mods": {"capacity": 16, "reload": 0.18}},
	"mag_match": {"slot": "magazine", "name": "Матчевые патроны", "cost": {"scrap": 12, "circuits": 2},
		"mods": {"dmg": 1.12, "spread": -0.012}},
	"mag_ultracite": {
		"slot": "magazine", "name": "Ультракомпактный заряд",
		"cost": {"circuits": 6, "artifact": 1},
		"mods": {"dmg": 1.18, "capacity": -3, "damage_type": "energy"}},
	"mag_flechette": {
		"slot": "magazine", "name": "Картечь-флешетты",
		"cost": {"scrap": 10, "circuits": 2},
		"mods": {"pierce": 0.18, "spread": 0.02, "dmg": 1.04}},
	"mag_slug": {"slot": "magazine", "name": "Пуля-слаг", "cost": {"scrap": 9},
		"mods": {"range": 1.24, "spread": -0.055, "dmg": 1.08}},
	"mag_elemental": {
		"slot": "magazine", "name": "Стихийный заряд",
		"cost": {"circuits": 5, "artifact": 1},
		"mods": {"damage_type": "fire", "burn": 0.12, "dmg": 1.04}},
	# --- Прицельные системы: кольцевые, короткие/дальние, тепловые ---
	"sight_short_scope": {
		"slot": "sight", "name": "Короткий оптический прицел",
		"cost": {"scrap": 8, "circuits": 1},
		"mods": {"range": 1.12, "spread": -0.025}},
	"sight_long_scope": {
		"slot": "sight", "name": "Дальний прицел",
		"cost": {"scrap": 14, "circuits": 3},
		"mods": {"range": 1.42, "spread": -0.04, "rate": 0.96}},
	"sight_recon": {
		"slot": "sight", "name": "Разведывательная оптика",
		"cost": {"scrap": 12, "circuits": 3},
		"mods": {"range": 1.25, "crit": 0.04}},
	"sight_holo": {
		"slot": "sight", "name": "Голографический прицел",
		"cost": {"scrap": 9, "circuits": 3},
		"mods": {"spread": -0.03, "rate": 1.04}},
	"sight_thermal": {"slot": "sight", "name": "Тепловой визир", "cost": {"circuits": 6, "scrap": 10},
		"mods": {"spread": -0.02, "crit": 0.025, "night_vision": true}},
	"sight_night_vision": {
		"slot": "sight", "name": "Прицел ночного видения",
		"cost": {"circuits": 5, "scrap": 8},
		"mods": {"spread": -0.018, "night_vision": true}},
	# --- Дульные устройства ---
	"muzzle_flash_hider": {"slot": "muzzle", "name": "Пламегаситель", "cost": {"scrap": 7},
		"mods": {"recoil": -0.08, "stealth": true}},
	"muzzle_ported": {"slot": "muzzle", "name": "Портированный компенсатор", "cost": {"scrap": 9},
		"mods": {"recoil": -0.34, "spread": -0.012}},
	"muzzle_precision": {
		"slot": "muzzle", "name": "Точный тормоз-компенсатор",
		"cost": {"scrap": 11, "circuits": 2},
		"mods": {"recoil": -0.25, "spread": -0.02}},
	"muzzle_bayonet": {"slot": "muzzle", "name": "Штык-нож", "cost": {"scrap": 8},
		"mods": {"bash": 0.8, "melee_bonus": true}},
	"muzzle_brake_heavy": {"slot": "muzzle", "name": "Тяжёлый дульный тормоз", "cost": {"scrap": 10},
		"mods": {"recoil": -0.42, "rate": 0.97}},
	# --- Приклады и рукояти разных профилей ---
	"stock_marksman": {
		"slot": "stock", "name": "Приклад стрелка",
		"cost": {"scrap": 12, "circuits": 1},
		"mods": {"spread": -0.04, "range": 1.08}},
	"stock_recoil": {"slot": "stock", "name": "Амортизированный приклад", "cost": {"scrap": 11},
		"mods": {"recoil": -0.4, "rate": 0.96}},
	"stock_lightweight": {
		"slot": "stock", "name": "Складной лёгкий приклад",
		"cost": {"scrap": 9, "circuits": 1},
		"mods": {"rate": 1.10, "spread": 0.018}},
	"grip_forceful": {"slot": "grip", "name": "Силовая рукоять", "cost": {"scrap": 8},
		"mods": {"dmg": 1.07, "recoil": 0.08}},
	"grip_stabilized": {
		"slot": "grip", "name": "Стабилизированная рукоять",
		"cost": {"scrap": 9, "circuits": 1},
		"mods": {"spread": -0.035, "recoil": -0.18}},
	"grip_quickdraw": {"slot": "grip", "name": "Рукоять быстрого хвата", "cost": {"scrap": 7},
		"mods": {"rate": 1.08, "reload": -0.2}},
	# --- Насадки и энергетические фокусаторы ---
	"nozzle_flamer": {
		"slot": "nozzle", "name": "Фокусатор пламени",
		"cost": {"scrap": 10, "circuits": 3},
		"mods": {"damage_type": "fire", "burn": 0.2, "range": 1.08}},
	"nozzle_cryo": {"slot": "nozzle", "name": "Криорассеиватель", "cost": {"circuits": 7, "scrap": 8},
		"mods": {"damage_type": "ice", "slow": 0.3, "spread": 0.025}},
	"nozzle_plasma": {
		"slot": "nozzle", "name": "Плазменный фокусатор",
		"cost": {"circuits": 8, "artifact": 1},
		"mods": {"damage_type": "energy", "dmg": 1.16, "range": 0.92}},
	"nozzle_arc": {
		"slot": "nozzle", "name": "Дуговой разрядник",
		"cost": {"circuits": 7, "artifact": 1},
		"mods": {"damage_type": "shock", "chain": 1, "dmg": 0.94}},
	# --- Холодное оружие: наконечники и стихийные руны ---
	"blade_piercing": {"slot": "blade", "name": "Пробивной наконечник", "cost": {"scrap": 9},
		"mods": {"dmg": 1.12, "pierce": 0.25}},
	"blade_saw": {"slot": "blade", "name": "Пилообразная кромка", "cost": {"scrap": 10, "circuits": 1},
		"mods": {"dmg": 1.10, "burn": 0.04}},
	"blade_electrified": {
		"slot": "blade", "name": "Электрическая кромка",
		"cost": {"circuits": 5, "scrap": 8},
		"mods": {"damage_type": "shock", "dmg": 1.07}},
	"blade_heated": {"slot": "blade", "name": "Нагретая кромка", "cost": {"circuits": 4, "scrap": 8},
		"mods": {"damage_type": "fire", "burn": 0.18}},
	"rune_storm": {"slot": "rune", "name": "Руна грома", "cost": {"circuits": 6, "artifact": 1},
		"mods": {"damage_type": "shock", "chain": 1}},
	"rune_shadow": {"slot": "rune", "name": "Руна тени", "cost": {"circuits": 5, "artifact": 1},
		"mods": {"damage_type": "dark", "crit": 0.06}},
	"rune_nature": {"slot": "rune", "name": "Руна природы", "cost": {"food": 4, "artifact": 1},
		"mods": {"damage_type": "nature", "burn": 0.05}},
	"rune_arcane": {
		"slot": "rune", "name": "Руна тайной магии",
		"cost": {"circuits": 6, "artifact": 2},
		"mods": {"damage_type": "arcane", "dmg": 1.15}},

}

## ---------------------------------------------------------------- оружие
## Поля: name, archetype, tier (1..4), damage_type, dmg, rate (сек), range (м),
## spread (радианы), mag (ёмкость магазина), reload (сек), slots (доступные
## слоты), ammo ("" | "ammo" | "mp" | "arrow"), class (класс Log Horizon),
## cost, desc, aoe (для взрывчатки), legendary (флаг: может иметь эффект).
const WEAPONS := {
	# ======================= ПУСТОШЬ: пистолеты =======================
	"pipe_pistol": {
		"name": "Самодельный пистолет", "archetype": "pistol", "tier": 1,
		"damage_type": "bullet", "dmg": 11.0, "rate": 0.42, "range": 16.0,
		"spread": 0.05, "mag": 8, "reload": 1.5, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "muzzle", "grip"],
		"class": "any", "world": "wasteland",
		"cost": {"scrap": 8, "circuits": 1},
		"desc": "Труба, пружина и скотч. Стреляет и ладно.",
	},
	"ten_mm": {
		"name": "Пистолет «десятка»", "archetype": "pistol", "tier": 2,
		"damage_type": "bullet", "dmg": 16.0, "rate": 0.36, "range": 20.0,
		"spread": 0.04, "mag": 12, "reload": 1.4, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "muzzle", "grip", "stock", "receiver"],
		"class": "any", "world": "wasteland",
		"cost": {"scrap": 16, "circuits": 3},
		"desc": "Крепкий служебный пистолет, много модов.",
	},
	"revolver": {
		"name": "Револьвер «Завет»", "archetype": "pistol", "tier": 3,
		"damage_type": "bullet", "dmg": 34.0, "rate": 0.85, "range": 24.0,
		"spread": 0.02, "mag": 6, "reload": 2.4, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "grip"],
		"class": "any", "world": "wasteland",
		"cost": {"scrap": 26, "circuits": 4},
		"desc": "Один патрон — одно дело. Медленно, зато наверняка.",
	},
	"energy_pistol": {
		"name": "Энергопистолет", "archetype": "pistol", "tier": 3,
		"damage_type": "energy", "dmg": 22.0, "rate": 0.5, "range": 22.0,
		"spread": 0.0, "mag": 20, "reload": 2.0, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "muzzle", "receiver"],
		"class": "any", "world": "wasteland",
		"cost": {"scrap": 22, "circuits": 8},
		"desc": "Луч вместо пули: нет разброса, но жрёт электронику.",
	},
	"gauss_pistol": {
		"name": "Гаусс-пистолет", "archetype": "pistol", "tier": 4,
		"damage_type": "energy", "dmg": 40.0, "rate": 0.9, "range": 28.0,
		"spread": 0.01, "mag": 10, "reload": 2.2, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "receiver", "grip"],
		"class": "any", "world": "wasteland", "legendary": true,
		"cost": {"scrap": 40, "circuits": 14, "fusion_core": 1},
		"desc": "Разгоняет снаряд магнитами. Тяжёлый, точный, злой.",
	},

	"gamma_pistol": {
		"name": "Гамма-пистолет", "archetype": "pistol", "tier": 3,
		"damage_type": "radiation", "dmg": 25.0, "rate": 0.75, "range": 19.0,
		"spread": 0.025, "mag": 8, "reload": 1.8, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "muzzle", "grip", "receiver"],
		"class": "any", "world": "wasteland", "cost": {"scrap": 24, "circuits": 10},
		"desc": "Импульс излучения; хороший выбор против живых целей.",
	},
	"western_revolver": {
		"name": "Западный револьвер", "archetype": "pistol", "tier": 3,
		"damage_type": "bullet", "dmg": 38.0, "rate": 0.78, "range": 26.0,
		"spread": 0.02, "mag": 6, "reload": 2.1, "ammo": "ammo",
		"slots": ["barrel", "sight", "grip", "muzzle"],
		"class": "any", "world": "wasteland", "cost": {"scrap": 28, "circuits": 3},
		"desc": "Точный крупнокалиберный револьвер с длинным стволом.",
	},
	"single_action_revolver": {
		"name": "Однозарядный револьвер", "archetype": "pistol", "tier": 2,
		"damage_type": "bullet", "dmg": 30.0, "rate": 1.0, "range": 22.0,
		"spread": 0.025, "mag": 6, "reload": 2.6, "ammo": "ammo",
		"slots": ["barrel", "sight", "grip"],
		"class": "any", "world": "wasteland", "cost": {"scrap": 20, "circuits": 2},
		"desc": "Классика с медленным ручным взводом.",
	},
	"alien_blaster": {
		"name": "Инопланетный бластер", "archetype": "pistol", "tier": 4,
		"damage_type": "energy", "dmg": 33.0, "rate": 0.48, "range": 24.0,
		"spread": 0.0, "mag": 18, "reload": 2.3, "ammo": "ammo",
		"slots": ["barrel", "sight", "receiver", "grip"],
		"class": "any", "world": "wasteland", "legendary": true,
		"cost": {"scrap": 36, "circuits": 18},
		"desc": "Компактный энергетический ствол с необычной подачей заряда.",
	},

	# ======================= ПУСТОШЬ: винтовки =======================
	"pipe_rifle": {
		"name": "Самодельный карабин", "archetype": "rifle", "tier": 1,
		"damage_type": "bullet", "dmg": 15.0, "rate": 0.75, "range": 26.0,
		"spread": 0.03, "mag": 5, "reload": 2.0, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "muzzle", "grip"],
		"class": "any", "world": "wasteland",
		"cost": {"scrap": 12, "circuits": 2},
		"desc": "Первый шаг к настоящему оружию.",
	},
	"hunting_rifle": {
		"name": "Охотничий карабин", "archetype": "rifle", "tier": 2,
		"damage_type": "bullet", "dmg": 26.0, "rate": 0.95, "range": 34.0,
		"spread": 0.015, "mag": 5, "reload": 2.2, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "muzzle", "grip", "stock", "receiver"],
		"class": "any", "world": "wasteland",
		"cost": {"scrap": 22, "circuits": 3},
		"desc": "Точность важнее скорости — классика Пустоши.",
	},
	"combat_rifle": {
		"name": "Боевой карабин", "archetype": "rifle", "tier": 3,
		"damage_type": "bullet", "dmg": 22.0, "rate": 0.42, "range": 30.0,
		"spread": 0.03, "mag": 20, "reload": 1.8, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "muzzle", "grip", "stock", "receiver"],
		"class": "any", "world": "wasteland",
		"cost": {"scrap": 30, "circuits": 6},
		"desc": "Полуавтоматика: подходит и в ближний бой, и в средний.",
	},
	"lever_rifle": {
		"name": "Рычажный карабин", "archetype": "rifle", "tier": 3,
		"damage_type": "bullet", "dmg": 38.0, "rate": 1.05, "range": 32.0,
		"spread": 0.02, "mag": 8, "reload": 2.0, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "muzzle", "receiver"],
		"class": "any", "world": "wasteland",
		"cost": {"scrap": 34, "circuits": 5},
		"desc": "Каждый выстрел — рычаг. Смачно и смертельно.",
	},
	"railway_rifle": {
		"name": "Рельсовый карабин", "archetype": "rifle", "tier": 4,
		"damage_type": "physical", "dmg": 46.0, "rate": 1.3, "range": 28.0,
		"spread": 0.025, "mag": 4, "reload": 2.6, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "receiver"],
		"class": "any", "world": "wasteland", "legendary": true,
		"cost": {"scrap": 44, "circuits": 10},
		"desc": "Забивает в цель железнодорожный костыль. Слышно на два квартала.",
	},
	"gauss_rifle": {
		"name": "Гаусс-винтовка", "archetype": "rifle", "tier": 4,
		"damage_type": "energy", "dmg": 52.0, "rate": 1.5, "range": 40.0,
		"spread": 0.0, "mag": 6, "reload": 2.8, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "receiver", "grip"],
		"class": "any", "world": "wasteland", "legendary": true,
		"cost": {"scrap": 52, "circuits": 18, "fusion_core": 1},
		"desc": "Снайперская энергетика. Один выстрел — одна история.",
	},
	"tesla_rifle": {
		"name": "Тесла-карабин", "archetype": "rifle", "tier": 4,
		"damage_type": "shock", "dmg": 18.0, "rate": 0.3, "range": 20.0,
		"spread": 0.08, "mag": 16, "reload": 2.2, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "receiver"],
		"class": "any", "world": "wasteland", "chain": 3, "legendary": true,
		"cost": {"scrap": 46, "circuits": 22},
		"desc": "Разряд прыгает по трём целям — толпа врагов тает.",
	},


	"rifle": {
		"name": "Карабин рейдера", "archetype": "rifle", "tier": 2,
		"damage_type": "bullet", "dmg": 20.0, "rate": 1.0, "range": 30.0,
		"spread": 0.02, "mag": 12, "reload": 2.0, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "muzzle", "grip", "stock", "receiver"],
		"class": "soldier", "world": "wasteland",
		"cost": {"scrap": 24, "circuits": 5},
		"desc": "Надёжная винтовка рейдера, патроны не бесконечны.",
	},


	"handmade_rifle": {
		"name": "Самодельная штурмовая винтовка", "archetype": "rifle", "tier": 3,
		"damage_type": "bullet", "dmg": 21.0, "rate": 0.38, "range": 31.0,
		"spread": 0.035, "mag": 30, "reload": 2.1, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "muzzle", "grip", "stock", "receiver"],
		"class": "any", "world": "wasteland",
		"cost": {"scrap": 32, "circuits": 5}, "desc": "Самодельная, но модульная: классический карабин Пустоши.",
	},
	"fixer_rifle": {
		"name": "Карабин «Тихий ход»", "archetype": "rifle", "tier": 4,
		"damage_type": "bullet", "dmg": 30.0, "rate": 0.42, "range": 34.0,
		"spread": 0.018, "mag": 20, "reload": 1.8, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "muzzle", "grip", "stock", "receiver"],
		"class": "assassin", "world": "wasteland", "legendary": true,
		"cost": {"scrap": 44, "circuits": 12}, "desc": "Тихий прицельный карабин для рейдов и засад.",
	},
	"alien_disintegrator": {
		"name": "Инопланетный дезинтегратор", "archetype": "rifle", "tier": 4,
		"damage_type": "energy", "dmg": 35.0, "rate": 0.6, "range": 32.0,
		"spread": 0.01, "mag": 24, "reload": 2.5, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "receiver"],
		"class": "any", "world": "wasteland", "legendary": true,
		"cost": {"scrap": 40, "circuits": 18}, "desc": "Технология неизвестного происхождения, модифицируемая в поле.",
	},
	"laser_musket": {
		"name": "Лазерный мушкет", "archetype": "rifle", "tier": 3,
		"damage_type": "energy", "dmg": 42.0, "rate": 1.4, "range": 36.0,
		"spread": 0.005, "mag": 1, "reload": 1.6, "ammo": "ammo",
		"slots": ["barrel", "sight", "stock", "receiver"],
		"class": "any", "world": "wasteland",
		"cost": {"scrap": 28, "circuits": 14}, "desc": "Ручная динамо-машина питает один сильный лазерный импульс.",
	},

	"submachine_gun": {
		"name": "Пистолет-пулемёт", "archetype": "rifle", "tier": 2,
		"damage_type": "bullet", "dmg": 10.0, "rate": 0.15, "range": 18.0,
		"spread": 0.075, "mag": 30, "reload": 2.1, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "muzzle", "grip", "stock", "receiver"],
		"class": "any", "world": "wasteland", "cost": {"scrap": 24, "circuits": 3},
		"desc": "Скорострельный ближний бой, расход патронов высокий.",
	},
	"assault_rifle": {
		"name": "Штурмовая винтовка", "archetype": "rifle", "tier": 3,
		"damage_type": "bullet", "dmg": 18.0, "rate": 0.32, "range": 28.0,
		"spread": 0.04, "mag": 30, "reload": 2.2, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "muzzle", "grip", "stock", "receiver"],
		"class": "any", "world": "wasteland", "cost": {"scrap": 32, "circuits": 5},
		"desc": "Сбалансированная винтовка для боевых дистанций.",
	},
	"black_powder_rifle": {
		"name": "Пороховая винтовка", "archetype": "rifle", "tier": 2,
		"damage_type": "physical", "dmg": 58.0, "rate": 1.8, "range": 30.0,
		"spread": 0.012, "mag": 1, "reload": 3.2, "ammo": "ammo",
		"slots": ["barrel", "sight", "stock", "muzzle"],
		"class": "any", "world": "wasteland", "cost": {"scrap": 20, "planks": 2},
		"desc": "Старый пороховой заряд: долгая перезарядка, тяжёлый выстрел.",
	},
	"radium_rifle": {
		"name": "Радиевая винтовка", "archetype": "rifle", "tier": 3,
		"damage_type": "radiation", "dmg": 20.0, "rate": 0.44, "range": 27.0,
		"spread": 0.04, "mag": 20, "reload": 2.0, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "muzzle", "grip", "stock", "receiver"],
		"class": "any", "world": "wasteland", "cost": {"scrap": 28, "circuits": 8},
		"desc": "Пули оставляют радиоактивное заражение.",
	},
	"syringer": {
		"name": "Шприцемёт", "archetype": "rifle", "tier": 2,
		"damage_type": "physical", "dmg": 8.0, "rate": 1.1, "range": 22.0,
		"spread": 0.01, "mag": 6, "reload": 2.0, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "stock", "receiver"],
		"class": "any", "world": "wasteland", "cost": {"scrap": 18, "circuits": 5},
		"desc": "Специализированный ствол для ослабляющих инъекций.",
	},
	"laser_carbine": {
		"name": "Лазерный карабин V63", "archetype": "rifle", "tier": 4,
		"damage_type": "energy", "dmg": 25.0, "rate": 0.28, "range": 32.0,
		"spread": 0.012, "mag": 24, "reload": 2.4, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "muzzle", "stock", "receiver"],
		"class": "any", "world": "wasteland", "legendary": true,
		"cost": {"scrap": 42, "circuits": 18},
		"desc": "Энергетическая винтовка с быстрой импульсной очередью.",
	},

	# ======================= ПУСТОШЬ: дробовики =======================
	"double_barrel": {
		"name": "Двустволка", "archetype": "shotgun", "tier": 1,
		"damage_type": "physical", "dmg": 48.0, "rate": 0.9, "range": 12.0,
		"spread": 0.12, "mag": 2, "reload": 2.4, "ammo": "ammo", "pellets": 8,
		"slots": ["barrel", "muzzle", "grip"],
		"class": "any", "world": "wasteland",
		"cost": {"scrap": 14, "circuits": 1},
		"desc": "Два ствола. Восемь дробин. Ответ короткий.",
	},
	"pump_shotgun": {
		"name": "Помповый дробовик", "archetype": "shotgun", "tier": 2,
		"damage_type": "physical", "dmg": 52.0, "rate": 1.0, "range": 14.0,
		"spread": 0.1, "mag": 6, "reload": 2.6, "ammo": "ammo", "pellets": 8,
		"slots": ["barrel", "magazine", "sight", "muzzle", "grip"],
		"class": "any", "world": "wasteland",
		"cost": {"scrap": 26, "circuits": 3},
		"desc": "Щёлк-клац — и снова готов.",
	},
	"combat_shotgun": {
		"name": "Боевой дробовик", "archetype": "shotgun", "tier": 3,
		"damage_type": "physical", "dmg": 44.0, "rate": 0.55, "range": 15.0,
		"spread": 0.085, "mag": 8, "reload": 2.2, "ammo": "ammo", "pellets": 8,
		"slots": ["barrel", "magazine", "sight", "muzzle", "grip", "stock", "receiver"],
		"class": "any", "world": "wasteland",
		"cost": {"scrap": 32, "circuits": 5},
		"desc": "Тесно в коридоре? Это как раз для коридора.",
	},

	# ======================= ПУСТОШЬ: тяжёлое =======================
	"minigun": {
		"name": "Мультиствол", "archetype": "heavy", "tier": 4,
		"damage_type": "bullet", "dmg": 9.0, "rate": 0.11, "range": 26.0,
		"spread": 0.06, "mag": 120, "reload": 4.0, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "receiver"],
		"class": "any", "world": "wasteland", "legendary": true,
		"cost": {"scrap": 58, "circuits": 12, "fusion_core": 1},
		"desc": "Свист стволов и море гильз. Тяжёлый до неприличия.",
	},
	"flamer": {
		"name": "Пламегон", "archetype": "heavy", "tier": 3,
		"damage_type": "fire", "dmg": 12.0, "rate": 0.14, "range": 9.0,
		"spread": 0.14, "mag": 100, "reload": 3.4, "ammo": "ammo", "burn": 0.3,
		"slots": ["barrel", "nozzle", "magazine", "receiver"],
		"class": "any", "world": "wasteland",
		"cost": {"scrap": 36, "circuits": 8},
		"desc": "Струя огня и запах горелой смолы.",
	},
	"cryolator": {
		"name": "Криолятор", "archetype": "heavy", "tier": 3,
		"damage_type": "ice", "dmg": 14.0, "rate": 0.18, "range": 12.0,
		"spread": 0.1, "mag": 60, "reload": 3.0, "ammo": "ammo", "slow": 0.5,
		"slots": ["barrel", "nozzle", "magazine", "receiver"],
		"class": "any", "world": "wasteland",
		"cost": {"scrap": 34, "circuits": 12},
		"desc": "Останавливает и превращает врагов в ледяные статуи.",
	},
	"cal50_machinegun": {
		"name": "Тяжёлый пулемёт калибра .50", "archetype": "heavy", "tier": 4,
		"damage_type": "bullet", "dmg": 22.0, "rate": 0.22, "range": 32.0,
		"spread": 0.045, "mag": 75, "reload": 3.4, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "receiver", "stock"],
		"class": "any", "world": "wasteland", "legendary": true,
		"cost": {"scrap": 54, "circuits": 10},
		"desc": "Тяжёлый калибр удерживает дальнюю линию.",
	},
	"gatling_gun": {
		"name": "Гатлинг-пулемёт", "archetype": "heavy", "tier": 3,
		"damage_type": "bullet", "dmg": 26.0, "rate": 0.5, "range": 30.0,
		"spread": 0.028, "mag": 250, "reload": 4.2, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "receiver", "stock"],
		"class": "any", "world": "wasteland", "cost": {"scrap": 42, "circuits": 8},
		"desc": "Ручной пулемёт с большой ёмкостью и медленным темпом.",
	},
	"gatling_laser": {
		"name": "Лазерный гатлинг", "archetype": "heavy", "tier": 4,
		"damage_type": "energy", "dmg": 14.0, "rate": 0.12, "range": 29.0,
		"spread": 0.035, "mag": 120, "reload": 3.8, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "receiver", "stock"],
		"class": "any", "world": "wasteland", "legendary": true,
		"cost": {"scrap": 50, "circuits": 20},
		"desc": "Многоканальный лазерный огонь.",
	},
	"gauss_minigun": {
		"name": "Гаусс-миниган", "archetype": "heavy", "tier": 4,
		"damage_type": "energy", "dmg": 18.0, "rate": 0.16, "range": 32.0,
		"spread": 0.04, "mag": 500, "reload": 4.8, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "receiver", "stock"],
		"class": "any", "world": "wasteland", "legendary": true,
		"cost": {"scrap": 70, "circuits": 26, "fusion_core": 1},
		"desc": "Гаусс-разгон с высокой скорострельностью и тяжёлым питанием.",
	},
	"cremator": {
		"name": "Крематор", "archetype": "heavy", "tier": 4,
		"damage_type": "fire", "dmg": 80.0, "rate": 1.8, "range": 30.0,
		"spread": 0.025, "mag": 1, "reload": 3.2, "ammo": "ammo", "aoe": 4.0, "burn": 0.22,
		"slots": ["barrel", "magazine", "sight", "muzzle", "receiver"],
		"class": "any", "world": "wasteland", "legendary": true,
		"cost": {"scrap": 58, "circuits": 18},
		"desc": "Огненный снаряд взрывается и поджигает врагов рядом.",
	},

	"missile_launcher": {
		"name": "Ракетница", "archetype": "explosive", "tier": 4,
		"damage_type": "explosive", "dmg": 120.0, "rate": 2.6, "range": 40.0,
		"spread": 0.02, "mag": 1, "reload": 3.6, "ammo": "ammo", "aoe": 6.0,
		"slots": ["barrel", "sight", "receiver", "muzzle"],
		"class": "any", "world": "wasteland", "legendary": true,
		"cost": {"scrap": 64, "circuits": 14, "fusion_core": 2},
		"desc": "Площадной урон 6 м. Осторожно со своими.",
	},


	"gatling_plasma": {
		"name": "Гатлинг-плазма", "archetype": "heavy", "tier": 4,
		"damage_type": "energy", "dmg": 13.0, "rate": 0.13, "range": 28.0,
		"spread": 0.055, "mag": 100, "reload": 3.8, "ammo": "ammo",
		"slots": ["barrel", "magazine", "sight", "receiver", "stock"],
		"class": "any", "world": "wasteland", "legendary": true,
		"cost": {"scrap": 52, "circuits": 22}, "desc": "Высокая плотность плазменного огня.",
	},
	"pepper_shaker": {
		"name": "Дробовик «Перечница»", "archetype": "heavy", "tier": 4,
		"damage_type": "physical", "dmg": 32.0, "rate": 0.42, "range": 18.0,
		"spread": 0.09, "mag": 50, "reload": 3.0, "ammo": "ammo", "pellets": 8,
		"slots": ["barrel", "magazine", "sight", "muzzle", "receiver"],
		"class": "any", "world": "wasteland",
		"cost": {"scrap": 46, "circuits": 16}, "desc": "Тяжёлый гибрид пулемёта и дробовика.",
	},

	# ======================= ПУСТОШЬ: луки и метательное =======================
	"bow": {
		"name": "Самодельный лук", "archetype": "bow", "tier": 1,
		"damage_type": "arrow", "dmg": 13.0, "rate": 0.85, "range": 22.0,
		"spread": 0.02, "mag": 1, "reload": 0.9, "ammo": "arrow",
		"slots": ["barrel", "sight", "grip"],
		"class": "ranger", "world": "wasteland",
		"cost": {"scrap": 10, "food": 2},
		"desc": "Без патронов и почти без шума.",
	},
	"compound_bow": {
		"name": "Композитный лук", "archetype": "bow", "tier": 3,
		"damage_type": "arrow", "dmg": 30.0, "rate": 1.05, "range": 32.0,
		"spread": 0.008, "mag": 1, "reload": 1.0, "ammo": "arrow",
		"slots": ["barrel", "sight", "grip", "receiver"],
		"class": "ranger", "world": "wasteland",
		"cost": {"scrap": 24, "circuits": 4},
		"desc": "Блочные плечи — стрела летит как снаряд.",
	},
	"crossbow": {
		"name": "Арбалет", "archetype": "bow", "tier": 2,
		"damage_type": "arrow", "dmg": 36.0, "rate": 1.6, "range": 26.0,
		"spread": 0.004, "mag": 1, "reload": 1.8, "ammo": "arrow",
		"slots": ["barrel", "sight", "grip", "muzzle"],
		"class": "ranger", "world": "wasteland",
		"cost": {"scrap": 18, "circuits": 2, "planks": 4},
		"desc": "Тяжёлый болт, медленно, зато пробивает броню.",
	},
	"throwing_knives": {
		"name": "Метательные ножи", "archetype": "throw", "tier": 2,
		"damage_type": "physical", "dmg": 18.0, "rate": 0.4, "range": 16.0,
		"spread": 0.03, "mag": 6, "reload": 1.2, "ammo": "arrow",
		"slots": ["grip", "barrel"],
		"class": "assassin", "world": "wasteland",
		"cost": {"scrap": 12},
		"desc": "Шесть ножей, тишина и точность.",
	},
	"grenade": {
		"name": "Осколочная граната", "archetype": "explosive", "tier": 2,
		"damage_type": "explosive", "dmg": 70.0, "rate": 1.4, "range": 18.0,
		"spread": 0.05, "mag": 3, "reload": 1.6, "ammo": "ammo", "aoe": 5.0,
		"slots": [],
		"class": "any", "world": "wasteland",
		"cost": {"scrap": 10, "circuits": 2},
		"desc": "Площадной урон 5 м, хорошо против группы.",
	},

	# ======================= ТЕЙБЛ-ЛЭНД (Log Horizon) =======================
	"kukri": {
		"name": "Кукры Акацуки", "archetype": "melee", "tier": 2,
		"damage_type": "physical", "dmg": 16.0, "rate": 0.34, "range": 2.6,
		"spread": 0.0, "mag": 0, "reload": 0.0, "ammo": "",
		"slots": ["barrel", "grip", "blade", "rune"], "class": "assassin", "world": "elder_tale",
		"cost": {"scrap": 12, "circuits": 2},
		"desc": "Быстрые парные клинки, почти без перезарядки.",
	},
	"assassin_daggers": {
		"name": "Кинжалы «Тень»", "archetype": "melee", "tier": 3,
		"damage_type": "dark", "dmg": 24.0, "rate": 0.3, "range": 2.8,
		"spread": 0.0, "mag": 0, "reload": 0.0, "ammo": "",
		"slots": ["barrel", "grip", "blade", "rune"], "class": "assassin", "world": "elder_tale",
		"craft": {"level": 8, "item": "artifact", "count": 1},
		"cost": {"scrap": 20, "circuits": 4},
		"desc": "Тьма на клинке: шанс крита выше, из тени — вдвойне.",
	},
	"longsword": {
		"name": "Длинный меч стража", "archetype": "melee", "tier": 2,
		"damage_type": "heavy", "dmg": 24.0, "rate": 0.7, "range": 3.0,
		"spread": 0.0, "mag": 0, "reload": 0.0, "ammo": "",
		"slots": ["barrel", "grip", "blade", "rune"], "class": "guardian", "world": "elder_tale",
		"cost": {"scrap": 18, "circuits": 3},
		"desc": "Тяжёлый удар, хорош против одиночной цели.",
	},
	"tower_shield_blade": {
		"name": "Клинок башни", "archetype": "melee", "tier": 3,
		"damage_type": "heavy", "dmg": 32.0, "rate": 0.85, "range": 3.2,
		"spread": 0.0, "mag": 0, "reload": 0.0, "ammo": "",
		"slots": ["barrel", "grip", "blade", "rune"], "class": "guardian", "world": "elder_tale",
		"craft": {"level": 7, "item": "scrap", "count": 30},
		"cost": {"scrap": 28, "circuits": 3},
		"desc": "Урон растёт от брони щита — танк бьёт тем сильнее, чем крепче стоит.",
	},
	"katana": {
		"name": "Катана Мурасаки", "archetype": "melee", "tier": 3,
		"damage_type": "physical", "dmg": 28.0, "rate": 0.45, "range": 3.4,
		"spread": 0.0, "mag": 0, "reload": 0.0, "ammo": "",
		"slots": ["barrel", "grip", "blade", "rune"], "class": "samurai", "world": "elder_tale",
		"craft": {"level": 9, "item": "artifact", "count": 1},
		"cost": {"scrap": 26, "circuits": 5},
		"desc": "Иайдо: первый удар мгновенный, второй — сразу за первым.",
	},
	"naginata": {
		"name": "Нагината", "archetype": "melee", "tier": 3,
		"damage_type": "physical", "dmg": 26.0, "rate": 0.62, "range": 4.6,
		"spread": 0.0, "mag": 0, "reload": 0.0, "ammo": "",
		"slots": ["barrel", "grip", "blade", "rune"], "class": "samurai", "world": "elder_tale",
		"cost": {"scrap": 24, "circuits": 3, "planks": 6},
		"desc": "Длинное древко — бьёт дальше меча.",
	},
	"swashbuckler_rapier": {
		"name": "Рапира дуэлянта", "archetype": "melee", "tier": 2,
		"damage_type": "physical", "dmg": 20.0, "rate": 0.4, "range": 3.2,
		"spread": 0.0, "mag": 0, "reload": 0.0, "ammo": "",
		"slots": ["barrel", "grip", "blade", "rune"], "class": "swashbuckler", "world": "elder_tale",
		"cost": {"scrap": 16, "circuits": 2},
		"desc": "Лёгкий выпад и быстрый отход — оружие дуэлянта.",
	},
	"monk_gauntlets": {
		"name": "Боевые наручи монаха", "archetype": "melee", "tier": 2,
		"damage_type": "physical", "dmg": 18.0, "rate": 0.32, "range": 2.4,
		"spread": 0.0, "mag": 0, "reload": 0.0, "ammo": "",
		"slots": ["grip", "rune"], "class": "monk", "world": "elder_tale",
		"cost": {"scrap": 14, "circuits": 2},
		"desc": "Серии ударов; с ростом ци урон растёт по нарастающей.",
	},
	"staff": {
		"name": "Посох писца", "archetype": "magic", "tier": 2,
		"damage_type": "magic", "dmg": 18.0, "rate": 0.6, "range": 12.0,
		"spread": 0.0, "mag": 0, "reload": 0.0, "ammo": "mp",
		"slots": ["barrel", "sight", "receiver"], "class": "scribe", "world": "elder_tale",
		"cost": {"circuits": 6, "scrap": 8},
		"desc": "Магический снаряд, расходует MP вместо патронов.",
	},
	"sorcerer_orb": {
		"name": "Сфера чародея", "archetype": "magic", "tier": 3,
		"damage_type": "fire", "dmg": 30.0, "rate": 0.9, "range": 18.0,
		"spread": 0.0, "mag": 0, "reload": 0.0, "ammo": "mp",
		"slots": ["barrel", "receiver", "grip"], "class": "sorcerer", "world": "elder_tale",
		"craft": {"level": 6, "item": "artifact", "count": 2},
		"cost": {"circuits": 14, "scrap": 12},
		"desc": "Огненный шар из ладони: стихийный урон и поджог.",
	},
	"enchanter_wand": {
		"name": "Жезл зачарователя", "archetype": "magic", "tier": 3,
		"damage_type": "arcane", "dmg": 24.0, "rate": 0.55, "range": 16.0,
		"spread": 0.0, "mag": 0, "reload": 0.0, "ammo": "mp",
		"slots": ["barrel", "receiver"], "class": "enchanter", "world": "elder_tale",
		"craft": {"level": 8, "item": "circuits", "count": 20},
		"cost": {"circuits": 16, "scrap": 10},
		"desc": "Усиливает союзников и бьёт чистой магией.",
	},
	"summoner_staff": {
		"name": "Посох призывателя", "archetype": "magic", "tier": 3,
		"damage_type": "nature", "dmg": 22.0, "rate": 0.7, "range": 20.0,
		"spread": 0.0, "mag": 0, "reload": 0.0, "ammo": "mp",
		"slots": ["barrel", "receiver"], "class": "summoner", "world": "elder_tale",
		"cost": {"circuits": 12, "scrap": 14, "food": 4},
		"desc": "Духи-клинки бьют сами, пока вы держите посох.",
	},
	"shrine_bow": {
		"name": "Лук святилища", "archetype": "bow", "tier": 3,
		"damage_type": "light", "dmg": 26.0, "rate": 0.7, "range": 34.0,
		"spread": 0.005, "mag": 1, "reload": 0.8, "ammo": "arrow",
		"slots": ["barrel", "sight", "grip"], "class": "kannagi", "world": "elder_tale",
		"craft": {"level": 7, "item": "planks", "count": 10},
		"cost": {"scrap": 20, "circuits": 4, "planks": 8},
		"desc": "Стрелы освещают цель: по нежити и тьме — двойной урон.",
	},
	"cleric_mace": {
		"name": "Булава клирика", "archetype": "melee", "tier": 2,
		"damage_type": "light", "dmg": 20.0, "rate": 0.75, "range": 2.8,
		"spread": 0.0, "mag": 0, "reload": 0.0, "ammo": "",
		"slots": ["barrel", "grip", "rune"], "class": "cleric", "world": "elder_tale",
		"cost": {"scrap": 16, "circuits": 3},
		"desc": "Каждый удар по врагу возвращает немного HP.",
	},
	"druid_sickle": {
		"name": "Серп друида", "archetype": "melee", "tier": 2,
		"damage_type": "nature", "dmg": 22.0, "rate": 0.6, "range": 3.0,
		"spread": 0.0, "mag": 0, "reload": 0.0, "ammo": "",
		"slots": ["barrel", "grip", "rune"], "class": "druid", "world": "elder_tale",
		"cost": {"scrap": 14, "circuits": 2, "food": 3},
		"desc": "Природный урон, лечит владельца в чаще.",
	},
	"bard_lute": {
		"name": "Лютня барда", "archetype": "magic", "tier": 2,
		"damage_type": "sound", "dmg": 16.0, "rate": 0.5, "range": 14.0,
		"spread": 0.0, "mag": 0, "reload": 0.0, "ammo": "mp",
		"slots": ["barrel", "receiver"], "class": "bard", "world": "elder_tale",
		"cost": {"scrap": 12, "circuits": 4, "planks": 4},
		"desc": "Волна звука бьёт и даёт союзникам AP.",
	},
	"alchemist_flask": {
		"name": "Колба алхимика", "archetype": "explosive", "tier": 2,
		"damage_type": "fire", "dmg": 44.0, "rate": 1.2, "range": 14.0,
		"spread": 0.04, "mag": 4, "reload": 1.8, "ammo": "mp", "aoe": 4.0,
		"slots": ["nozzle"], "class": "alchemist", "world": "elder_tale",
		"cost": {"scrap": 12, "circuits": 2, "water": 2},
		"desc": "Огненная смесь по площади; требует MP на заряд.",
	},
	"fists": {
		"name": "Кулаки", "archetype": "melee", "tier": 1,
		"damage_type": "physical", "dmg": 7.0, "rate": 0.55, "range": 2.2,
		"spread": 0.0, "mag": 0, "reload": 0.0, "ammo": "",
		"slots": [], "class": "any", "world": "elder_tale",
		"cost": {},
		"desc": "Всегда с собой. Урон растёт от силы.",
	},
}

## ---------------------------------------------------------------- эффекты
## Легендарные эффекты FO76 (имена свои): срабатывают на урон/попадание.
const LEGENDARY := {
	"two_shot": {"name": "Двойной выстрел", "desc": "Выстрел выпускает второй снаряд.",
		"dmg": 1.0, "extra_projectile": 1, "weight": 8},
	"explosive": {"name": "Взрывные боеприпасы", "desc": "Попадание наносит усиленный урон.",
		"dmg": 1.0, "aoe_bonus": 2.0, "weight": 6},
	"bloodied": {"name": "Кровожадный", "desc": "Урон растёт, когда HP низкое (+до 50%).",
		"dmg": 1.0, "low_hp_bonus": 0.5, "weight": 7},
	"anti_armor": {"name": "Бронебойный", "desc": "Игнорирует 25% брони цели.",
		"dmg": 1.0, "pierce": 0.25, "weight": 7},
	"vampire": {"name": "Вампирский", "desc": "Попадание возвращает 3% HP.",
		"dmg": 1.0, "lifesteal": 0.03, "weight": 5},
	"instigating": {"name": "Первый удар", "desc": "Двойной урон по цели с полным HP.",
		"dmg": 1.0, "full_hp_bonus": 1.0, "weight": 5},
	"junkie": {"name": "Зависимый", "desc": "+5% урона за каждую зависимость (до +35%).",
		"dmg": 1.0, "per_addiction": 0.05, "weight": 4},
	"quad": {"name": "Учетверённый", "desc": "Ёмкость магазина ×4.",
		"dmg": 1.0, "capacity_mul": 4, "weight": 5},
	"swing_speed": {"name": "Стремительный", "desc": "Скорость атаки +25%.",
		"dmg": 1.0, "rate": 1.25, "weight": 6},
	"lucky": {"name": "Счастливый", "desc": "Крит-шанс +10%.",
		"dmg": 1.0, "crit": 0.10, "weight": 5},
}
