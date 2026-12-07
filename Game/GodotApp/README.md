# Пепел Аппалачии — Fallout 76 × Log Horizon (Godot 4.7.2, Android 16)

Мобильная выживалка в духе **Fallout 76** (радиация, C.A.M.P., V.A.T.S., лутинг)
и **Log Horizon** (классы, гильдия, репутация фракций, Кодекс, профессии).
Полностью самостоятельный проект: **ни одного файла из Fallout 4/Bethesda не
используется** — вся графика собирается процедурно из примитивов (low-poly,
плоские цвета), звук синтезируется в рантайме, поэтому проект весит мегабайты и
легален для публикации в Google Play / RuStore.

- Движок: **Godot 4.7.2**, рендерер **Mobile (Vulkan)**, физика **Jolt**, 30 Гц.
- Цель: **Android 16 (API 36)**, `arm64-v8a`, landscape, 16 КБ-страницы памяти.
- Управление: два пальца — стик слева, свайп камеры и крупные кнопки справа.
  На ПК всё работает с клавиатуры/мыши (включена эмуляция касаний мышью).

---

## Запуск за 60 секунд

1. Откройте в Godot 4.7.2 файл `Game/GodotApp/project.godot`.
2. Нажмите **F5** — откроется главное меню.
3. `НОВАЯ ИГРА` → имя, класс, SPECIAL → **НАЧАТЬ ИГРУ**.

Быстрый запуск из папки проекта:

```bash
# Linux / macOS
./run_game.sh
# Windows
run_game.bat
# Или вручную
godot --path Game/GodotApp
```

---

## Что внутри (играбельный цикл)

| Система | Реализация |
|---|---|
| Выживание | HP/MP/AP/RAD, голод, жажда, радиация режет максимум HP (как в F76), смерть → респаун |
| Камера | 1-е и 3-е лицо, `SpringArm3D` не проваливается сквозь стены, кнопка `1/3 ЛИЦО` |
| Мобильное управление | виртуальный стик + свайп обзора + кнопки ОГОНЬ / V.A.T.S. / ПРЫЖОК / ДЕЙСТВИЕ / СКРЫТ. |
| V.A.T.S. | выбор части тела, шанс попадания, расход AP и патронов |
| Бой | 10 классов Log Horizon с двумя навыками, Сверхнавык (Overskill), агро |
| Враги | сожжённые, гончие, супермутанты, **Альфа-Бегемот** (рейд-босс с зоной удара) |
| C.A.M.P. | верстак (крафт, улучшение оружия/брони), ядро базы, костёр (отдых), оборона из 3 волн |
| Мир | процедурные лагерь и руины, MultiMesh-трава и камни, цикл дня/ночи, рад-бури и пепел |
| Транспорт | машина-караван и вертолёт (летает), управление с того же стика |
| RPG | SPECIAL, уровни/опыт, профессии → специализации, репутация 3 фракций, Кодекс мутантов |
| Меню | главное меню, профиль, настройки, создание персонажа, карта, инвентарь, персонаж, навыки, кодекс, фракции, профессии, крафт, сохранения |
| Сохранения | 5 слотов JSON в `user://saves/`, автосейв перед сменой сцены |

---

## Мобильная оптимизация (Android 16)

- `rendering_method = mobile` (Vulkan), **MSAA off**, анизотропия off.
- Физика **30 Гц**, HUD обновляется по сигналам (не в `_process`), фон меню — 20 FPS,
  карта — 15 FPS, день/ночь — 4 Гц, выживание — 1 тик/сек.
- Материалы и меши **кэшируются** (`WorldBuilder.mat/box_mesh/...`), трава и камни —
  `MultiMeshInstance3D` (1 draw call на слой), у мелких объектов тени отключены.
- `PerfDirector` сам снижает качество (тени → дальность/частицы), если FPS падает
  ниже 42, и возвращает обратно при 56+.
- Экраны сбора мусора: все модальные окна создаются по требованию и удаляются.

## Сборка .aab / .apk для Android 16

Самый короткий путь — скрипт (он сам прогоняет тесты и правит `targetSdk`):

```bash
GODOT=/путь/к/godot ./tools/build_android.sh apk   # .apk для теста на телефоне
GODOT=/путь/к/godot ./tools/build_android.sh aab   # .aab для Google Play / RuStore
./tools/build_android.sh test                      # только FullSystemTest
```

Вручную:

1. `Project → Install Android Build Template…` (для Godot 4.7.2).
2. Настройки экспорта уже в `export_presets.cfg`: `target_sdk=36`, `min_sdk=24`,
   только `arm64-v8a`, пакет `com.appalachia.ashfall`, landscape.
3. `Project → Export → Android → Export Project` → `build/appalachia.aab`.
4. Для магазина: подпишите release-keystore, загрузите `.aab` в Google Play / RuStore.
5. Быстрая установка на телефон: **Remote Deploy** (иконка Android в редакторе).

Если параметры проекта нужно пересоздать: `SetupProject.gd` (см. ниже) —
он заново прописывает рендерер, физику, автозагрузки и раскладку ввода.

---

## Управление

**Телефон:** левый стик — движение (до упора = бег), свайп справа — камера,
ОГОНЬ — атака, V.A.T.S. — прицеливание, ПРЫЖОК, ДЕЙСТВИЕ (лут/верстак/транспорт),
СКРЫТ. — присесть, 1/3 ЛИЦО — камера, верхняя лента — карта, персонаж, навыки,
кодекс, фракции, профессии, пауза.

**ПК:** WASD, Shift — бег, Ctrl/C — скрытность, Space — прыжок, Enter — атака,
F — действие, Tab — камера, V — V.A.T.S., M/I/K/P — карта/инвентарь/навыки/персонаж,
F5/F9 — быстрые сохранение/загрузка, Esc — пауза.

---

## Тесты и инструменты

```bash
godot --headless --path . --script res://tools/FullSystemTest.gd   # всё: настройки, компиляция, логика
godot --headless --path . --script res://tools/GameplayTest.gd     # бой, лут, крафт, V.A.T.S., транспорт, оборона, сейвы
godot --headless --path . --script res://tools/UiFlowTest.gd       # меню → персонаж → лагерь → все экраны HUD
godot --headless --path . --script res://tools/WalkthroughTest.gd  # ходьба, прыжок, бой, V.A.T.S., оборона, руины с боссом
godot --headless --path . --script res://tools/SetupProject.gd     # перезаписать project.godot
```

`FullSystemTest.gd` выводит отчёт `[PASS]/[FAIL]` и код возврата: `0` — проект
готов к экспорту, `1` — есть ошибки.

---

## Структура

```
Game/GodotApp/
├── project.godot          настройки Android 16 (mobile-рендерер, 30 Гц физика)
├── export_presets.cfg     пресет Android: API 36, arm64-v8a, landscape
├── autoload/              GameState, Survival, Vats, Profile, Faction, Codex,
│                          Profession, Save, Perf, Audio (10 автозагрузок)
├── core/
│   ├── UiKit.gd           палитра Pip-Boy и фабрика тач-UI
│   ├── WorldBuilder.gd    процедурные локации, кэш материалов/мешей, MultiMesh
│   └── MobileControls.gd  стик + свайп камеры
├── scenes/
│   ├── player/            Player.tscn/.gd (1/3 лицо), Hud.tscn/.gd (стик, кнопки, 10 экранов)
│   ├── enemies/           Enemy.gd (4 типа), RaidBoss.gd (телеграф удара)
│   ├── props/             LootItem, Workbench (крафт), CampCore (оборона), CampRestSpot
│   ├── vehicles/          VehicleBase.gd, Heli.gd
│   ├── world/             WorldDirector.gd + Camp.tscn, Ruins.tscn
│   └── ui/                MainMenu, CharacterCreate, WorldMap, MenuBackground
└── tools/                 SetupProject, GameplayTest, UiFlowTest, WalkthroughTest,
                           FullSystemTest, build_android.sh
```

## Чем можно заменить процедурные ассеты

Игра писалась так, чтобы арт можно было подменить без правки логики:
скачайте CC0-паки **Kenney (Survival Kit)** или **Quaternius (Post-Apocalypse)**
в `Game/GodotApp/assets/` и замените меши в `core/WorldBuilder.gd`
(и скелет в `scenes/player/Player.gd::_build_rig()`). Лицензии CC0 разрешают
коммерческое использование; ассеты Fallout использовать нельзя.
