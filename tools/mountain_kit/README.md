# mountain_kit: 4 малюнки → гора для гри

Бере чотири малюнки **однієї** гори (перед, правий бік, зад, лівий бік) на білому фоні й робить готову легку гору для Godot.

## Встановити (один раз)

```bash
bash setup.sh
```

Потрібні Python 3.10+, доступ до GitHub і PyPI, близько 1,5 ГБ місця і 4 ГБ пам'яті. Відеокарта не потрібна.

## Зібрати гору

```bash
. .venv/bin/activate

# 1. Проба форми: близько 10 секунд, можна просто з аркуша 2x2
python3 make_mountain.py --name m03 --sheet sheet.jpg --out out --no-sr --atlas 2048

# 2. Чистова: 4 великі малюнки, близько 6 хвилин на 2 ядрах
python3 make_mountain.py --name m03 --front f.jpg --right r.jpg --back b.jpg --left l.jpg --out out
```

Аркуш: угорі перед і правий бік, унизу зад і лівий бік.

| Файл | Що це |
|---|---|
| `m03.glb` | LOD0 / LOD1 / LOD2: 24 / 8 / 2,5 тис. трикутників |
| `m03_atlas.jpg` | текстура 4096x4096, 4 малюнки 2x2 |
| `m03_preview.jpg` | 12 кадрів для перевірки, у гру не класти |
| `m03_report.json` | розміри моделі й попередження |

## Перевірити перед грою

1. У `report.json` порожній список `warnings`.
2. У `preview.jpg` на 0, 90, 180, 270 градусах гора така сама, як на малюнках.
3. На 45, 135, 225, 315 немає «парусів», дір і великих розмазаних смуг. Трохи м'якої фарби там нормально.

| Попередження | Що робити |
|---|---|
| Гора торкається краю | Перемалювати з більшим білим полем |
| Висоти відрізняються понад 15 % | Перемалювати той бік, що випадає |
| Контури не дзеркальні | Зад має бути дзеркалом переду, лівий бік дзеркалом правого |

Форму кодом не «виправляти»: якщо гора негарна, міняємо малюнок.

## Поставити в Godot

- Шейдер `mountain_light.gdshader`, один на всі гори. Якщо в проєкті вже є виправлена версія, лишити її.
- Перед моделі дивиться на +Z. Потрібні UV, UV2 і COLOR.
- `COLOR.r` вибір малюнка, `COLOR.b` перехід у траву. `COLOR.g` і `COLOR.a` легкий шейдер не використовує.
- Масштаб = потрібна висота в метрах / `height` із `report.json`.
- Текстура: стиснення VRAM, mipmaps, без `source_color`.
- LOD перемикати приблизно за 9 і 18 км. Автоматичні LOD вимкнути, тіней гора не відкидає.
- Повертати гору не більше ніж на 30 градусів: сонце намальоване. Для різноманіття міняти розмір, ширину й сусідів.

## Промпт 1: аркуш (Nano Banana, новий чат)

Обрати свій збережений стиль Сінкая (або додати `style_sample.png`). Рядок `THE MOUNTAIN` щоразу описувати по-новому: 3–4 помітні прикмети (вершина, плече, сніжний цирк, стіна), бо саме за ними нейромережа тримає одну гору в усіх видах.

```
Create a turnaround sheet of ONE real mountain, as if it were a single physical clay model on a turntable photographed from 4 sides. It is the SAME object in every view; only the camera moves around it.

16:9 image, 2x2 grid, plain white background, wide clear white space between the views.
Top left: FRONT. Top right: RIGHT SIDE (camera moved 90 degrees to the right around the mountain). Bottom left: BACK (camera moved 180 degrees). Bottom right: LEFT SIDE (camera moved 90 degrees to the left).

THE MOUNTAIN: [ОПИС, наприклад: one sharp main summit near the centre; a lower flat-topped shoulder on the left of the front view; a large snow bowl on the front face just below the summit; a tall dark cliff wall on the right of the front view; grassy ledges around the foot].

Make it truly one mountain:
- First design the mountain as a 3D shape, then paint each view of that same shape.
- Every landmark appears in every view where it would really be visible, in the right place. Example: the shoulder on the LEFT of FRONT is on the RIGHT of BACK, is in front of the summit in LEFT SIDE and is hidden behind it in RIGHT SIDE. The snow bowl on the front face is centred in FRONT, near the left edge in RIGHT SIDE, near the right edge in LEFT SIDE, and not visible in BACK.
- The outline of BACK is the mirror image of the outline of FRONT. The outline of LEFT SIDE is the mirror image of the outline of RIGHT SIDE.
- Same height, same scale, same snow line, same camera distance and camera height (slightly from above) in all four views. Summit centred in every view, base on the same level.
- Rock faces differ between views because we see different sides; never copy or simply flip a view.

Style: hand-painted anime background in Makoto Shinkai style (my saved style): large chiselled angular rock blocks with flat faces, ledges and cracks, clean colour shapes, crisp edges, visible brush strokes. No thin spikes, no melted shapes.

Light: the sun stays in one fixed place, to the right of the mountain as seen from the front. FRONT is lit from the right. RIGHT SIDE is fully sunlit. BACK is lit from the left. LEFT SIDE is in cool blue shade with visible details.

IMPORTANT: absolutely NO trees, forests, bushes or any plants except short grass. The ledges at the foot are only flat grass and bare rock.

The whole mountain with its base is visible in every view, not touching the edges. No trees, sky, mist, ground plane, shadows on the ground, text, labels, arrows or frames.
```

Перед кроком 2 перевірити: прикмети на своїх місцях у кожному виді; зад дзеркальний переду, лівий бік правому; гора не торкається краю. Ні — перегенерувати.

## Промпт 2: розрізати й покращити (той самий або новий чат, додати аркуш)

Обрати той самий збережений стиль. Nano Banana видає по одній картинці: першим повідомленням промпт для FRONT, далі коротке «Now the same for RIGHT SIDE.», «…BACK.», «…LEFT SIDE.».

```
The attached image is a 2x2 turnaround sheet of one mountain for my game: top left FRONT, top right RIGHT SIDE, bottom left BACK, bottom right LEFT SIDE.

Take ONLY the FRONT view and output it as one separate 16:9 image in the highest resolution you can, on a plain white background.

Keep it exactly the same picture: the same outline, summit, shoulders, ridges, cliffs, snow shapes, grass ledges, light direction, shadows and colours. Do not rotate, crop, redesign or add anything.

SIZE (very important, the same for all four views): the mountain is centred left to right; its highest point is at 25% of the image height from the top and its base line is at 78% of the image height from the top, so the mountain is about half as tall as the image. Do not zoom in, even if the view is narrow: a narrow view simply has more white space on the left and right.

Improve only the painting quality, staying in the same hand-painted Makoto Shinkai anime background style (my saved style): crisp chiselled rock blocks with flat faces, ledges and fine cracks, clean colour shapes, deliberate visible brush strokes, sharp clean edges. It must still look hand-painted: no photographic texture, no noise, no smudgy or muddy AI detail, no over-sharpening halos, no blur.

Remove any trees and bushes and fill their place with the same grass and rock. No sky, mist, ground, text or frames.
```

Наступні повідомлення: `Now do exactly the same for the RIGHT SIDE view, with exactly the same SIZE rule.` і так само для BACK і LEFT SIDE.

Готові 4 малюнки: `python3 make_mountain.py --name m03 --front f.png --right r.png --back b.png --left l.png --out out`.

## Як це працює

1. Білий фон дає контур гори, вершину й рівень землі.
2. Нейромережа вгадує глибину кожного малюнка.
3. Перед і зад стають рельєфами і з'єднуються по гребеню. Глибині віримо наполовину, решта звичайний схил.
4. Бічний контур підганяється під бокові малюнки.
5. Кожна точка має дві проєкції: передню або задню й бокову. Шейдер вибирає за напрямом камери.
6. Meshoptimizer прибирає зайві трикутники.
7. Real-ESRGAN робить малюнок чітким, зверху йдуть дрібні тріщини зі шматочків того самого малюнка.

Глибина це здогадка, тому впритул по діагоналі фарба місцями тягнеться.

## Ліцензії

- Depth Anything V2 **Small**: Apache 2.0, комерційне використання дозволене. Версії Base і Large мають некомерційну ліцензію (CC-BY-NC-4.0), **не підміняти ними**.
- Real-ESRGAN: BSD 3-Clause. Meshoptimizer: MIT.

Моделі потрібні лише для збірки, у гру вони не потрапляють.

## Папка rebuilt

(У грі вже стоять: assets/painted_mountains/src.) `m01_light.glb` і `m02_light.glb`: наявні дві гори, перезібрані на моделі Small. Розкладка UV та сама, тому підходять до вже готових атласів 4096.
