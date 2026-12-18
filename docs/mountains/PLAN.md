# Гори: які потрібні (чернетка, 2026-12-17)

Схема: `plan_draft.jpg`. Стоять m02 і m03 (поки на тестових місцях), m01 видалено.

## Типи

| # | Тип | Висота | Скільки моделей | Скільки разів на карті |
|---|---|---|---|---|
| A | Велика снігова вершина | 1000–1200 м | 4 (m02, m03 + 2 нові) | ~15 (південь і північ) |
| B | Довгий хребет: стіна з виїмками й сідлами | 700–1000 м | 2 | ~6 |
| C | Нижча зелена гора без снігу, ліс і скелі | 500–700 м | 2–3 | ~11 (ближче до річки) |
| D | Кам'яний Зуб: гострий шпиль | ~1400 м | 1 (унікальна) | 1 |
| E | Скеля Цитаделі над фіордом | є в рельєфі | 0 (поки рельєф) | 1 |
| F | Скелі й камені 50–200 м, стіни ущелин | — | пізніше | біля проходів |

Кожну модель ставимо кілька разів з різним поворотом і розміром (±15%), щоб не було видно повторів.

## Як малювати в Nano Banana (щоб 4 боки були однією горою)

1. Спершу вид спереду. Потім **давати його як референс** для кожного іншого боку:
   «the same mountain, seen from its right side (camera turned 90°)».
2. Однакове світло на всіх 4 (сонце зліва зверху), той самий стиль, білий або чистий фон,
   гора повністю в кадрі з підніжжям, 16:9, без дерев перед горою, без хмар на схилах.
3. Якщо можна — більша роздільність (2K/4K), бо 1344 px дає м'яку фарбу зблизька.

Шаблон: *Makoto Shinkai anime painting of a single [TYPE], full view including its base,
isolated on a plain white background, soft sunlight from the upper left, crisp painted
detail, no clouds, no trees in front, 16:9.*

## Перші дві нові гори (рядок THE MOUNTAIN для промпту 1 з tools/mountain_kit/README.md)

**m04, довгий хребет:** one long mountain ridge, about four times wider than it is tall, running left to right across the FRONT view; three rocky summits along its crest, the middle one the highest, the left one a blunt flat-topped block, the right one a sharp tooth; two deep grassy saddles (notches) between the summits; a thin patch of old snow only in a shaded gully just below the middle summit; long grassy slopes and bands of grey rock on the front face; in RIGHT SIDE and LEFT SIDE the ridge is seen end-on, so it looks narrow and steep, a tall triangular profile with the summits one behind another.

**m05, зелена гора без снігу:** one rounded green mountain, lower and broader than an alpine peak, no snow at all; a broad grassy dome summit with a small rocky crown on top; one long gentle grassy shoulder stepping down on the left of the FRONT view; a steep grey rock wall with ledges on the right of the FRONT view; a wide grassy hollow (meadow bowl) on the front face below the summit; most slopes covered in bright summer grass with scattered bare rock outcrops.

**m07, другий хребет:** one long mountain ridge, about four times wider than it is tall, running left to right across the FRONT view; its crest is a row of many small jagged rock teeth; a deep wide U-shaped grassy pass in the middle of the ridge, its floor at about one third of the ridge's height; the highest point is a massive square-topped rock tower at the right end of the FRONT view; the left end slopes down in a long, gentle grassy tail with a few rock ribs; the front face is steep grey cliffs with grassy ledges, the back face (BACK view) is mostly long grassy slopes with only a few rock bands; a small patch of old snow only in the shaded corner under the rock tower; in RIGHT SIDE and LEFT SIDE the ridge is seen end-on, so it looks narrow and steep, a tall triangular profile with the rock tower nearest in RIGHT SIDE and the grassy tail nearest in LEFT SIDE.

**m08, снігова вершина:** one big alpine peak, its snow cap covering the top third; a slightly rounded snowy summit dome a little left of centre in the FRONT view; a long, gently sloping snowfield on the left shoulder; a dark rock rib (arête) running straight down the middle of the front face from the summit, splitting the snow; a lower sharp rocky secondary peak with only a little snow on the right of the FRONT view; a small hanging glacier with blue ice cracks under the summit on the front face; below the snow, grey cliff bands and then wide green grassy slopes down to the foot.

**m09, широкий сніговий масив:** one huge wide snowy massif, about three times wider than it is tall, running left to right across the FRONT view; four snowy summits along one long crest, the second from the left the highest and broad, the rightmost a sharp rocky horn; a wide snowfield (glacier) spread across the upper front face, broken by dark rock ribs running down; a deep snowy col (notch) between the highest summit and the next one; below the snow, a long band of grey cliffs, then wide green grassy slopes down to the foot; in RIGHT SIDE and LEFT SIDE the massif is seen end-on, so it looks narrower and steeper, the summits one behind another, the rocky horn nearest in RIGHT SIDE.
(Бічні види були збільшені ~1.4 раза: зведені до висоти FRONT, оригінали `*_orig`. Лівий бік не зовсім дзеркальний правому, 13%: на кадрах швів не видно.)

Далі за планом: низький скелястий хребет-перемичка 400–500 м; гострий ріг; ще одна зелена гора (столова).

## Південь: перша спроба розстановки (2026-12-17)

Схема: `south_layout.png` (сітка MAP_SPEC; червона лінія — межа поля бою; жовті — проходи).
Північ (m02, m03) поки не чіпаємо.

- 20 гір з 7 моделей (кожна 2–4 рази, повернута й іншого розміру):
  - передній ряд уздовж межі (сітка y ≈ 94–101), фасадом на північ;
  - зелені гори перед ним (y ≈ 76–90), осторонь заходів на смуги аеродромів;
  - задній ряд за межею (y ≈ 103–106): його видно, але туди не долетіти.
- Проходи: x ≈ 47, x ≈ 62 (на південь від нашого аеродрому), x ≈ 81.
- Чого бракує для повної картини:
  - гори стоять «зубцями» на рівному плато: між ними немає спільної основи
    (нижчих передгір'їв-перемичок, на яких стоїть ланцюг);
  - за межею поле тягнеться до самого обрію: немає далекого фону гір;
  - моделей мало (7), повтори з часом стануть помітні;
  - скелі й стіни ущелин у проходах (тип F).

Як влаштовано (для коду): модель стоїть у кількох місцях (`mesh` у SPECS);
сітка зіткнень одна на модель (у її одиницях); земля під горами печеться
шматками — один на кожну групу гір, що стоять поряд (`pad_<вид>_<n>.res`).

## Далекий фон за південним краєм (2026-12-17)

- Смуга далеких гір намальована в самому небі (`shaders/sky.gdshader`, `far_ranges`):
  стоїть на обрії над південною половиною, у серпанку обрію; ввечері й уночі
  темніє разом із небом. Тільки на карті Вальдмарку.
- Джерело: панорами з Nano Banana в `assets/style/src/far_range_*.jpg` (білий фон,
  туман унизу). `tools/make_far_range.py` вирізає небо, ріже кожну по її обрію до
  однієї висоти, ставить підряд панорами, а за ними їхні дзеркальні копії, шви
  плавно змішує, і складає довгу смугу у два рядки текстури 4096 завширшки.
  Друкує `FAR_TILE` і `FAR_UP` для шейдера.
- Зараз 3 панорами: смуга ~115° без повтору.
- Поки не відбивається у воді (море на заході, фон на півдні).

## m10: низький скельний хребет-перемичка (2026-12-18)

- Зібрано з 4 видів Nano Banana (бокові зведено до висоти переду, полотно ширше в 1.1 раза).
  Модель 6.95 × 3.54 × 1.29 одиниць: вийшла вже ~5:1, розтягувати не треба.
- Стоїть 4 рази (r_1…r_4, 400–465 м заввишки, 2.2–2.5 км завдовжки): східна стінка
  аеродромного проходу, між хребтом m04 і сніговою m03, біля моря перед західною сніговою,
  на сході між хребтом m07 і кутовою горою. Проходи й заходи на смуги вільні.
- Попередження набору: правий і лівий контури різняться на 10%; на 8 ракурсах швів не видно.

## m11: гостра вершина-ріг (2026-12-18)

- 4 види Nano Banana вийшли одного розміру (контури сходяться до 1%), попереджень немає.
  Модель 7.08 × 6.74 × 2.66 одиниць.
- Стоїть 2 рази в задньому ряду (b_2 ~1330 м у кінці західного проходу, b_4 ~1220 м)
  замість копій m03 і m08: повторів менше.
- Далі: зелена столова гора (m12), промт 1 дано.

## m12: зелена столова гора (2026-12-18)

- 4 види Nano Banana, модель 6.82 × 6.18 × 1.62 одиниць; правий і лівий контур
  різняться на 10% (швів на ракурсах не видно).

## Розстановка на всю карту (2026-12-18)

Генератор: `tools/mountain_test/layout_mountains.py` (пише блок SPECS у
`scripts/painted_mountains.gd` між мітками LAYOUT; `--plan файл.png` малює схему).
Після нього: перепекти землю (`build_painted_mountains.gd`, тепер ~година).

- Зони з `docs/campaign/MAP_SPEC.md`: південні гори (y 71–104), північні (y −4…25),
  східний хребет (x 88–104); ряд за краєм карти.
- Що далі від ріки Сівер (y ≈ 50), то вище: біля країв снігові вершини до ~1500 м,
  посередині хребти, ближче до ріки зелені гори (і рідше: між ними видно рівнину).
- Щільно: обриси гір заходять одна на одну, масиви, а не окремі камені.
- Вільні: море, ріка, заходи на смуги обох аеродромів, три південні проходи,
  серпантин, фіорд і Цитадель, столиця, Гавань, Кам'яний Зуб, Вовчий Яр,
  Крота, Вельс, завод.
- Одне сонце (з північного заходу). Кожен вид намальовано зі своїм світлом,
  тож гора повертається до глядача (з боку ріки) тим видом, де світло падає з
  боку сонця, а де навпаки — дзеркалиться (`"mirror": true`, дзеркало по ширині).
  Поверх намальованого світла легке спільне сонце: схили від сонця трохи темніші
  й холодніші (`sun_shade` у `shaders/painted_mountain.gdshader`, гладкі нормалі
  печуться в LOD-сітки).
- Масив під горами: земля під кожною горою й між сусідніми піднята на ~0.4 її висоти
  (150–650 м, береться найвища з сусідніх), трохи хвиляста; до звичайної землі
  спадає на 1.8 км від підніжжя. Біля вільних місць підйом зникає, тож проходи
  стали ущелинами, а долини аеродромів лишилися рівними.
- Через підйом шейдер землі малював сніг і скелі на зелених пагорбах (його межа
  була 520–760 м, лишилася від старих гір з рельєфу). Межу піднято до 1600–2000 м,
  сніг до 2000 м; вище 760 м на старій карті була лише скеля Цитаделі.
- Землю тепер печемо квадратами по 8 км (96 файлів, ~58 МБ) з покажчиком гір
  поруч для кожних 500 м: ~13 хв замість годин.
- Намальований далекий фон у небі з висоти понад ~1.2 км плавно зникає (з 3 км
  він висів над серпанком вирізками; справжні гори тоді вже видно).
- Що варто перевірити на «фініші»: 269 гір (кожна окремий виклик малювання; на
  екрані зазвичай до ~150), 12 атласів 4096 (~21 МБ кожен у пам'яті відеокарти,
  разом ~250 МБ), 58 МБ ділянок землі. Якщо телефон не потягне: атласи 2048 для
  зелених гір, рідше задній ряд.
- Приклад щільності від автора: `ref/density_example.jpg`.

### Fix: banks round the mountains' feet

Low flight showed straight dark banks across the valleys. The bake made
three steps in the ground: the foothill ring was cut off at the pad's edge
(big mountains' crest sat far out); a mountain's own flat foot met the
others' blended ground in a step at its outline (feet blended one after
another, others' foothills not fading); two outlines touching with feet at
different heights. Now: the foothills fade out by PAD; the near feet are
weighed together (the nearest outweighs all at its outline), the others'
foothills fade to nothing at any outline; the ground rises to the higher
foot over the last 300 m on both sides of the lower one's outline (its
skirt buried a little, not the higher one floating). The lift under the low
green mountains is smaller (~100 m under a 700 m one). Map-wide, pixels
steeper than 100 m / 25 m: 7217 before, 2955 now (the plain map: 4073).

## Ланцюги гір (грудень)
- Розстановка: `tools/mountain_test/layout_mountains.py` — ланцюги за схемою `docs/mountains/chains_scheme.jpg` (ряди G/R/S/S+ від річки до краю 64 км), 136 гір.
- Сніг: `snow_cap` на кожну гору (частка висоти моделі), сніг лише на верхівках; однакові гори — однаковий сніг.
- Земля піднята під ланцюгами (`_lift`), кільця-кратери прибрано (`_hill` = 0).
- Стеля: карта 2000 м, перший літак 1600 м (+100 м за рівень двигуна). Старт 1200 м.
- Далекий фон у небі ×3 більший, з боку моря його немає.
- Щільна розстановка (А+Б+В+Г): пояси від річки до краю заповнені суцільно (~394 гори), гори заходять одна на одну;
  заборонені зони зменшені до самих об'єктів, проходи й заходи на посадку — вузькі прольоти ~0.75 км.

## Село Пельменя (історія 3.0)

MAP_SPEC 3.0, точка 19 (61, 43): на північ від ріки. У `layout_mountains.py`
є список `LATE`: місця, додані вже після розстановки. Гори, що на них
заходять, прибираються, решта стоїть де стояла (той самий seed). Знято 5 гір;
коло 1.6 км іде в `KEEP_CIRCLES`, тож запікання вирівнює там підніжжя.
`valley_life.gd` завжди будує тут село: червоні дахи, церква, вулиця вздовж ріки.

Гірський пост для S2 (MAP_SPEC 3.0, точка 23: 48, 86) так само в `LATE`:
коло 1.3 км, знято ще 3 гори (лишилось 386). Пост стоїть біля західного
перевалу, тож долина від нього відкривається до нашої рівнини.
