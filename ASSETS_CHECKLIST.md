# ASSETS_CHECKLIST — куди класти матеріали

Розклади файли за таблицею. Коли закінчиш, напиши «розклав». Тоді я перевірю:

- чи всі файли на місці;
- чи файли не зіпсовані;
- чи PNG справді мають прозорий фон;
- чи збігаються ключі в українській і англійській локалізації.

Після перевірки зроблю коміт.

## Два правила

- **`docs/`** — довідкові матеріали: документи, схеми, концепти, вихідні тексти. У цій папці лежить `.gdignore`, тому Godot її не імпортує і в APK вона не потрапляє.
- **`assets/`** — те, що гра показує сама: фон екрана кампанії, портрети, значки, нагороди. Ці файли йдуть в APK.

Якщо твої назви файлів інші, ніж тут, клади їх як є у вказану папку, а я зіставлю під час перевірки. Якщо файла немає в таблиці, напиши мені, куди він має йти.

## Документи → `docs/campaign/`

| Файл | Папка | Стан |
|---|---|---|
| `STORY_SPEC.md` | `docs/campaign/` | ⏳ нова версія прийшла (архів 1), чекає твого підтвердження заміни |
| `DIALOGUES.md` | `docs/campaign/` | ⏳ нова версія прийшла (архів 1), чекає твого підтвердження заміни |
| `MAP_SPEC.md` | `docs/campaign/` | ✅ уже покладено (з чату) |
| `FLIGHT_WT_REFERENCE.md` | `docs/campaign/` | бракує: у репозиторії його немає (була лише згадка в HANDOFF.md), надішли окремо |
| `HANDOFF.md` | `docs/campaign/` | є версія в репо; якщо в тебе новіша — замінить |
| `NEEDS.md` | `docs/campaign/` | є версія в репо; я дописуватиму туди список моделей |

## Локалізація → `docs/localization/`

Формат: JSON, ключ → `speaker`, `radio_noise`, `text` або `variants`. Гра читає лише `locale/strings.csv`, тому з цих файлів його збере скрипт.

| Файл | Папка | Стан |
|---|---|---|
| `uk_*.json` (усі українські) | `docs/localization/uk/` | ✅ 7 файлів: act1–act5, common, ui |
| `en_*.json` (усі англійські) | `docs/localization/en/` | ✅ 7 файлів, ключі збігаються (936) |

Пари мають називатися однаково після префікса: `uk_act1.json` ↔ `en_act1.json`.

## Карти

| Файл | Папка | Стан |
|---|---|---|
| `campaign_map.png` | `assets/campaign/` | ✅ уже покладено: це фон екрана кампанії в грі |
| `map_schematic.png` | `docs/campaign/maps/` | ✅ уже покладено: лише довідка |

## Концепт-арти зон → `docs/concepts/zones/`

| Файл | Папка | Стан |
|---|---|---|
| `zone_01*.png` … `zone_07*.png` | `docs/concepts/zones/` | ✅ 7 файлів |

## Портрети персонажів → `assets/portraits/`

✅ Усі 22. Портрети навмисно з намальованим тлом (віконце рації), без прозорості. Назва файлу = id мовця в JSON локалізації (`speaker`), тому три файли перейменовано: `portrait_did` → `portrait_ded`, `portrait_inii` → `portrait_iniy`, `portrait_searchlight` → `portrait_searchlight_op`.

| Персонаж | Файл |
|---|---|
| «Іній» | `portrait_iniy.png` |
| Майор «Дід» Гнатюк | `portrait_ded.png` |
| «Пельмень» | `portrait_pelmen.png` |
| Ліда «Ключ» | `portrait_lida.png` |
| Тітка Ганна | `portrait_hanna.png` |
| Барон Шторм | `portrait_baron.png` |
| Капітан Варга | `portrait_varga.png` |
| Октавіан Грей | `portrait_grey.png` |
| Диктор «Радіо Корвен» | `portrait_radio_korven.png` |
| Адмірал Корнійчук | `portrait_korniychuk.png` |
| Генерал Ковтун | `portrait_kovtun.png` |
| Пілот транспортника | `portrait_transport_pilot.png` |
| Диспетчер бази | `portrait_dispatcher.png` |
| Оператор прожекторів | `portrait_searchlight_op.png` |
| Лейтенант Бойко «Бульдозер» | `portrait_buldozer.png` |
| Матрос «Якір» | `portrait_yakir.png` |
| Штурман Мирон | `portrait_myron.png` |
| Бортмеханік Стас | `portrait_stas.png` |
| Стрілець Тимко | `portrait_tymko.png` |
| Капітан «Гордого» | `portrait_gordyi_captain.png` |
| Вахтовий «Гордого» | `portrait_gordyi_watch.png` |
| Корвенський пілот (ведений Барона) | `portrait_korven_pilot.png` |

## Значки й нагороди → `assets/ui/`

✅ Аркуші прийшли й нарізані на окремі значки (PNG з прозорістю, квадратні). Самі аркуші-оригінали лежать у `docs/art/icon_sheets/`, тому в APK вони не потрапляють.

| Аркуш | Значки (`assets/ui/icons/`) |
|---|---|
| `icons_upgrades` (3×2) | `upgrade_armor`, `upgrade_guns`, `upgrade_engine`, `upgrade_rockets`, `upgrade_locked`, `upgrade_mechanic` |
| `icons_objectives` (4×3) | `obj_kill_air`, `obj_kill_ground`, `obj_kill_ship`, `obj_destroy_bridge`, `obj_protect`, `obj_escort`, `obj_reach`, `obj_time_limit`, `obj_survive`, `obj_photo`, `obj_bomb`, `obj_night` |
| `icons_acts` (5×1) | `act_1` … `act_5` |
| `icons_status` (3×2), верхній ряд | `mission_locked`, `mission_done`, `mission_best` |
| `icons_status`, нижній ряд | нагороди-заглушки → `assets/ui/awards/`: `medal_bronze`, `medal_silver`, `medal_gold` |

Справжніх нагород ще немає; поки їх замінюють медалі з `icons_status`. Коли намалюєш нагороди, клади їх у `assets/ui/awards/` (PNG на прозорому фоні).

## Фони, головне меню, завантаження, логотип → `assets/` (чекаю архіви)

| Що | Файл | Папка | Формат |
|---|---|---|---|
| 22 фони сцен (заставки) | `bg_*.png` (назви як у тебе) | `assets/backgrounds/scenes/` | без прозорості, альбомні (як концепти, 16:9) |
| Фон головного меню | `bg_main_menu.png` | `assets/backgrounds/` | без прозорості, 16:9; ліва третина спокійна (там кнопки) |
| 2 екрани завантаження | `loading_1.png`, `loading_2.png` | `assets/backgrounds/loading/` | без прозорості, 16:9 |
| Логотип VALDMARK PILOT | `logo_valdmark_pilot.png` | `assets/ui/` | PNG на прозорому фоні |

Якщо назви фонів сцен у тебе інші, залишай свої: я зіставлю їх із заставками в DIALOGUES.md і покажу таблицю.
