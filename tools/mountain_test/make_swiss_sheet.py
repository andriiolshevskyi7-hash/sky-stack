#!/usr/bin/env python3
"""Swiss casting sheet: 4 chosen views of one mountain, Robson 315 (stage 2A,
GLO-30) for comparison, and a note. Usage:
make_swiss_sheet.py RENDER_DIR KEY OUT.png ROBSON.png B1 B2 B3 B4"""
import json
import os
import sys
from PIL import Image, ImageDraw, ImageFont

SIDE = {0: "Пн", 45: "ПнСх", 90: "Сх", 135: "ПдСх", 180: "Пд", 225: "ПдЗх", 270: "Зх", 315: "ПнЗх"}
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FONT_R = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"


def label(d, x, y, text, font):
    d.rectangle((x + 8, y + 8, x + 18 + d.textlength(text, font=font), y + 44), fill=(0, 0, 0))
    d.text((x + 13, y + 11), text, font=font, fill=(255, 255, 255))


def main(src, key, out, robson, *bearings):
    meta = json.load(open(os.path.join(os.path.dirname(__file__), "../../assets/mountain_test", key + ".json")))
    cw, ch, head = 960, 540, 60
    sheet = Image.new("RGB", (cw * 3, head + ch * 2), (24, 26, 30))
    d = ImageDraw.Draw(sheet)
    big, small, reg = ImageFont.truetype(FONT, 30), ImageFont.truetype(FONT, 26), ImageFont.truetype(FONT_R, 26)
    d.text((16, 14), "%s - swissALTI3D 2 м (© swisstopo), робоча сітка 4 м, висота x%.1f, сіра форма, без згладжування"
           % (meta["title"], meta["exaggeration"]), font=big, fill=(235, 235, 235))
    cells = [(0, 0), (1, 0), (0, 1), (1, 1)]
    for (cx, cy), b in zip(cells, bearings):
        b = int(b)
        im = Image.open("%s/%s_%03d.png" % (src, key, b)).convert("RGB").resize((cw, ch), Image.LANCZOS)
        sheet.paste(im, (cx * cw, head + cy * ch))
        label(d, cx * cw, head + cy * ch, "%d°  камера з: %s" % (b, SIDE[b]), small)
    im = Image.open(robson).convert("RGB").resize((cw, ch), Image.LANCZOS)
    sheet.paste(im, (2 * cw, head))
    label(d, 2 * cw, head, "Для порівняння: Robson 315° (2А, GLO-30 30 м)", small)
    x, y = 2 * cw + 24, head + ch + 24
    lines = [
        "Вершина: %.0f м (swissALTI3D)" % meta["summit_m"],
        "Ділянка 10x10 км; довкола 40x40 км GLO-30",
        "Меш: %d тис. трикутників (адаптивно)" % round(meta["near_triangles"] / 1000),
        "Ребра > %d° гострі; normal map і AO" % meta["crease_deg"],
        "запечені з повної сітки 2 м",
        "Без ерозії, шуму та згладжування",
    ]
    for ln in lines:
        d.text((x, y), ln, font=reg, fill=(225, 225, 225))
        y += 44
    sheet.save(out)


if __name__ == "__main__":
    main(*sys.argv[1:])
