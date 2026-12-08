# Project-minigame

Мобильная игра **«Пепел Аппалачии»** — Fallout 76 × Log Horizon на Godot 4.7.2
под Android 16. Здесь два каталога с игрой:

| Каталог | Что это |
|---|---|
| [`Game/GodotApp/`](Game/GodotApp) | **Актуальная сборка по `Game/GameEdit.txt`** — 10 автозагрузок, мобильное управление, C.A.M.P., V.A.T.S., фракции, кодекс, профессии, 4 теста. Открывать этот `project.godot`. |
| [`Game/Godot/`](Game/Godot) | Ранний прототип проекта. Оставлен как история разработки. |
| [`Game/Web/`](Game/Web) | Браузерная версия-эксперимент. |

## Быстрый старт

1. Установите **Godot 4.7.2**.
2. Откройте `Game/GodotApp/project.godot`, нажмите **F5**.
3. Меню → «НОВАЯ ИГРА» → класс и SPECIAL → «НАЧАТЬ ИГРУ».

Проверка перед экспортом `.aab` для Android 16:

```bash
cd Game/GodotApp
godot --headless --path . --script res://tools/FullSystemTest.gd
```

Подробности — в [`Game/GodotApp/README.md`](Game/GodotApp/README.md):
управление, системы, мобильная оптимизация, настройка Android-экспорта и тесты.

`Game/GameEdit.txt` — исходное ТЗ и переписка по дизайну; реализация следует ему
(1/3 лицо, виртуальный стик, SpringArm3D, мобильная оптимизация, 10 менеджеров,
фракции, профессии, кодекс, `FullSystemTest`), но код написан заново и без
использования ресурсов Fallout 4 (только процедурная low-poly графика).
Fallout76_startup.docx


### Оружие, моды и стартовая локация

64 вида оружия, 90 модов по слотам, сборка малополигональных 3D-прототипов и
система кравта описаны в [`Game/GodotApp/docs/WEAPONS.md`](Game/GodotApp/docs/WEAPONS.md).
Новая игра начинается у процедурного выхода из Убежища 76 и пути к Flatwoods;
подробнее: [`Game/GodotApp/docs/VAULT76_START.md`](Game/GodotApp/docs/VAULT76_START.md).
