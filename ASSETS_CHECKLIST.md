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
| `STORY_SPEC.md` | `docs/campaign/` | є стара версія; твоя нова її замінить (я покажу різницю) |
| `DIALOGUES.md` | `docs/campaign/` | є стара версія; замінить |
| `MAP_SPEC.md` | `docs/campaign/` | ✅ уже покладено (з чату) |
| `FLIGHT_WT_REFERENCE.md` | `docs/campaign/` | бракує |
| `HANDOFF.md` | `docs/campaign/` | є версія в репо; якщо в тебе новіша — замінить |
| `NEEDS.md` | `docs/campaign/` | є версія в репо; я дописуватиму туди список моделей |

## Локалізація → `docs/localization/`

Формат: JSON, ключ → `speaker`, `radio_noise`, `text` або `variants`. Гра читає лише `locale/strings.csv`, тому з цих файлів його збере скрипт.

| Файл | Папка |
|---|---|
| `uk_*.json` (усі українські) | `docs/localization/uk/` |
| `en_*.json` (усі англійські) | `docs/localization/en/` |

Пари мають називатися однаково після префікса: `uk_act1.json` ↔ `en_act1.json`.

## Карти

| Файл | Папка | Стан |
|---|---|---|
| `campaign_map.png` | `assets/campaign/` | ✅ уже покладено: це фон екрана кампанії в грі |
| `map_schematic.png` | `docs/campaign/maps/` | ✅ уже покладено: лише довідка |

## Концепт-арти зон → `docs/concepts/zones/`

| Файл | Папка |
|---|---|
| `zone_01*.png` … `zone_07*.png` | `docs/concepts/zones/` |

## Портрети персонажів → `assets/portraits/`

PNG на прозорому фоні. Бажані назви:

| Персонаж | Файл |
|---|---|
| «Іній» | `portrait_inii.png` |
| Майор «Дід» Гнатюк | `portrait_did.png` |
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
| Оператор прожекторів | `portrait_searchlight.png` |
| Лейтенант Бойко «Бульдозер» | `portrait_buldozer.png` |
| Матрос «Якір» | `portrait_yakir.png` |
| Штурман Мирон | `portrait_myron.png` |
| Бортмеханік Стас | `portrait_stas.png` |
| Стрілець Тимко | `portrait_tymko.png` |
| Капітан «Гордого» | `portrait_gordyi_captain.png` |
| Вахтовий «Гордого» | `portrait_gordyi_watch.png` |
| Корвенський пілот (ведений Барона) | `portrait_korven_pilot.png` |

## Значки й нагороди → `assets/ui/`

PNG на прозорому фоні.

| Що | Папка |
|---|---|
| Значки (іконки інтерфейсу, мітки місій, типи цілей) | `assets/ui/icons/` |
| Нагороди (медалі, ордени, відзнаки) | `assets/ui/awards/` |
