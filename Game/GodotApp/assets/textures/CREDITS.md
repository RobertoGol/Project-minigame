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
| `slate_tile.jpg` | сланец/кровельный камень | godot-demo-projects (marble) | MIT |
| `plaid_tile.jpg` | клетчатая ткань (тенты, сумки) | godot-demo-projects (polyhaven) | MIT |
| `canvas_tile.jpg` | грубая ткань/брезент | godot-demo-projects (wool) | MIT |
| `leaves_card.png` | листва с альфой (кусты, кроны) | godot-demo-projects (truck_town) | MIT |
| `signwood_tile.jpg` (+rough/normal) | дерево дорожных вывесок (узкие доски) | сгенерировано процедурно для проекта | CC0 |
| `wornpaint_tile.jpg` (+rough/normal) | облупившаяся эмаль дорожных щитов | сгенерировано процедурно для проекта | CC0 |
| `water_tile.jpg` | вода (каустика) | three.js | MIT |
| `ice_tile.jpg` | лёд | three.js (ambientCG Ice002) | CC0 → MIT-репо |
| `lava_tile.jpg` | лава | three.js | MIT |
| `lightwood_tile.jpg` | светлая древесина | glTF-Sample-Assets (ChairDamask) | CC BY 4.0 |
| `shipwood_tile.jpg` | корабельное дерево (тёмное) | godot-demo-projects (polyhaven) | MIT |
| `blockstone_tile.jpg` | тёсаный камень | three.js (lightmap rocks) | MIT |
| `snow_tile.jpg` | снежная корка | производный от `ice_tile` | MIT |
| `paving_tile.jpg` | светлое мощение площади | производный от `blockstone_tile` | MIT |
| `charred_tile.jpg` | выжженный тёмный металл | производный от `metal_tile` | MIT |
| `leather_normal.jpg`, `metal_detail_normal.jpg`, `water_normal.jpg` | детальные нормали (кожа, металл, рябь) | glTF-Sample-Assets / three.js | CC BY 4.0 / MIT |
| `leather_tile.jpg` | бесшовная зернистая кожа | процедурно сгенерировано для проекта | CC0 |
| `ice_normal.jpg`, `lava_normal.jpg` | нормали льда и лавы, производные от существующих тайлов | процедурно сгенерировано для проекта | CC0 |

Файлы `*_rough.jpg` — производные карты шероховатости (обеспечивание +
контраст), сгенерированы скриптом из тех же тайлов, тоже под MIT.

Файлы `*_normal.jpg` — производные карты нормалей (128×128, разность яркости
по Собелю) для исходных лицензированных тайлов; `ice_normal.jpg` и `lava_normal.jpg`
созданы тем же способом из входящих в проект тайлов (CC0). Исходные фотографии не были бесшовными, поэтому
тайлы пересобраны способом «сдвиг на полпериода + смешивание в полосе у краёв»
(источники для каждой категории — те же, что в таблице): при повторе швов и
«сетки» нет, зеркальная мозаика не использовалась, чтобы не было калейдоскопа.

`grass_card.png` — нарисованная процедурно (16 травинок, альфа 128×128, 13 КБ)
карточка для billboard-травы: собственный арт, лицензия — как у проекта.

Итого пакет: 74 изображения, **≈651 КБ** (альбедо + шероховатость + нормали + две
альфа-карточки). Основные альбедо — JPEG q72 (процедурная кожа — q86),
карты шероховатости ужаты до 160 px,
карточка травы пережата в 8-битный PNG с альфой (4,3 КБ вместо 13 КБ).

Текстурные файлы не взяты из Fallout/Log Horizon; это не игровые ассеты из этих
произведений. Названия систем и вики-источники для каталога оружия описаны в
`../docs/WEAPONS.md`. При необходимости любой тайл можно заменить: игра читает файлы по именам из `core/Textures.gd`.
