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

У грі лежать копії 288×288: однакова піксельна сітка 144×144, збільшена вдвічі; у кожній клітинці переважний колір оригіналу. Оригінали 1254×1254 — у `docs/art/portraits/`. Додано два силуети-заглушки: `portrait_unknown_radio_voice` і `portrait_reserve_flight`.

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

## Фони, головне меню, завантаження, логотип → `assets/`

| Що | Файл | Папка | Стан |
|---|---|---|---|
| Фони сцен (заставки) | `bg_*.png` | `assets/backgrounds/scenes/` | ✅ **18 із 22** (див. нижче), 1670–1672×941, 16:9, без прозорості |
| Фон головного меню | `bg_main_menu.png` | `assets/backgrounds/` | ✅ 1672×941, без прозорості, ліва третина спокійна |
| 2 екрани завантаження | `loading_1.png`, `loading_2.png` | `assets/backgrounds/loading/` | ✅ 1672×941, без прозорості |
| Логотип VALDMARK PILOT | `logo_valdmark_pilot.png` | `assets/ui/` | ✅ 1774×887, справжня прозорість, чистий край на темному й світлому тлі |

Прийшло 18 фонів сцен, а не 22. Разом із меню, двома екранами завантаження й логотипом це якраз 22 файли. Якщо 4 фони сцен ще будуть, клади їх у ту саму папку.

На двох фонах є англійський текст: газета в `bg_ceasefire` («CEASEFIRE…») і табличка частот у `bg_radio_room` («FREQUENCIES»).

Фони великі: 21 файл, разом ≈ 50 МБ. Коли робитимемо екран заставок, їх варто стиснути для APK.

### Який фон до якої заставки (пропозиція)

Заставки взято з `campaign/dialogues.json`, ремарки — з DIALOGUES.md.

| Заставка | Фон | Чому |
|---|---|---|
| `gordyi` (пролог) | `bg_gordyi` | місток «Гордого», туман над морем |
| `aerodrome_morning` | `bg_aerodrome_morning`, потім `bg_mess_hall` | назва та сама; ремарка каже «їдальня аеродрому» |
| `after_m01` | `bg_airfield_day` | літак щойно сів, весь в інеї |
| `varga_trust` | `bg_airfield_day` | ? (у ремарці місця немає) |
| `siren` | `bg_mess_hall` | «Знову їдальня. Сніданок» |
| `after_m04` | `bg_mess_hall` | ? (оцінка Діда) |
| `bullet` | `bg_hangar_night` | ангар, ніч, Ліда латає крило №7 |
| `retreat` | `bg_briefing` | штаб, карта з червоними стрілками до ріки, на дошці три мости |
| `after_m05`, `after_m06` | `bg_briefing` | ? (розбір вильоту) |
| `hospital` | `bg_hospital` | польовий шпиталь |
| `bullet_in_safe` | `bg_ded_office` | кабінет Діда, ніч, сейф |
| `polar_night` | `bg_radio_room` | радіостанція |
| `after_m10` | `bg_airfield_day` | ? |
| `after_m11` | `bg_korova_crashlanded` | «Корова» після засідки |
| `barn` | `bg_barn` | сарай, гасова лампа |
| `grade_m12` | `bg_hangar_night` | ? (нічний виліт) |
| `before_m13` | `bg_varga_office` | розмова з Варгою |
| `after_m13` | `bg_ded_office` | ? |
| `cold_coffee` | `bg_varga_office` | кабінет Варги, відчинене вікно (втік) |
| `no_coffee`, `after_m15` | `bg_mess_hall` | «Їдальня. Ранок» |
| `on_ice` | `bg_on_ice` | замерзла ріка, два літаки |
| `citadel` | `bg_map_room` | штаб, карта |
| `night_before_assault` | `bg_feast` | ангар уночі, Ганна роздає пиріжки |
| `between_phases_m19` | `bg_citadel_captured` | ? (між фазами штурму) |
| `epilogue` | `bg_ceasefire`, `bg_citadel_captured` | газета «Припинення вогню», монтаж |
| `post_credits` | `bg_grey_office` | кабінет Грея, острів у тумані |

«?» означає, що в ремарці місця немає і фон узято за змістом. Виправ, якщо треба.
