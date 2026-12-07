# Текстуры: источники и лицензии

Все тайлы сжаты до **256×256 JPEG (q80)** и весят 3–23 КБ каждый; исходники
были 1–2 МБ, то есть пакет уменьшен примерно в 40 раз без видимой потери
качества на телефоне (тайл на экране занимает 40–120 px).

| Файл | Что это | Источник | Лицензия |
|---|---|---|---|
| `grass_tile.jpg` | трава | godot-demo-projects (3d/truck_town) | MIT / CC0-совместимо |
| `concrete_tile.jpg` | бетон | godot-demo-projects (3d/truck_town) | MIT / CC0-совместимо |
| `cobble_tile.jpg` | булыжник | godot-demo-projects (material_testers) | MIT |
| `brick_tile.jpg`, `brick_red_tile.jpg` | кирпич | godot-demo-projects (MIT) / three.js (MIT) | MIT |
| `sand_tile.jpg` | песок | godot-demo-projects | MIT |
| `metal_tile.jpg` | шлифованный алюминий | godot-demo-projects | MIT |
| `wood_dark_tile.jpg` | дерево (тёмное) | godot-demo-projects | MIT |
| `planks_tile.jpg` | доски | three.js | MIT |

Файлы `*_rough.jpg` — производные карты шероховатости (обеспечивание +
контраст), сгенерированы скриптом из тех же тайлов, тоже под MIT.

Ничего из Fallout/Log Horizon не используется. При необходимости любой тайл
можно заменить: игра читает файлы по именам из `core/Textures.gd`.
