#!/usr/bin/env python3
"""Packs the 8 casting frames of one mountain into a labelled 4x2 sheet.
Usage: make_grid.py RENDER_DIR KEY OUT.png"""
import json, os, sys
from PIL import Image, ImageDraw, ImageFont

BEARINGS = [0, 45, 90, 135, 180, 225, 270, 315]
SIDE = {0: "Пн", 45: "ПнСх", 90: "Сх", 135: "ПдСх", 180: "Пд", 225: "ПдЗх", 270: "Зх", 315: "ПнЗх"}
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def main(src, key, out):
    meta = json.load(open(os.path.join(os.path.dirname(__file__), "../../assets/mountain_test", key + ".json")))
    cw, ch = 800, 450
    head = 56
    sheet = Image.new("RGB", (cw * 4, head + ch * 2), (24, 26, 30))
    d = ImageDraw.Draw(sheet)
    big = ImageFont.truetype(FONT, 30)
    small = ImageFont.truetype(FONT, 24)
    d.text((16, 12), "%s - вершина %.0f м (GLO-30), ділянка 20x20 км, висота x%.1f, сіра форма"
           % (meta["title"], meta["summit_m"], meta["exaggeration"]), font=big, fill=(235, 235, 235))
    for i, b in enumerate(BEARINGS):
        im = Image.open(os.path.join(src, "%s_%03d.png" % (key, b))).convert("RGB").resize((cw, ch), Image.LANCZOS)
        x, y = (i % 4) * cw, head + (i // 4) * ch
        sheet.paste(im, (x, y))
        label = "%d°  камера з: %s" % (b, SIDE[b])
        d.rectangle((x + 8, y + 8, x + 16 + d.textlength(label, font=small), y + 44), fill=(0, 0, 0))
        d.text((x + 12, y + 12), label, font=small, fill=(255, 255, 255))
    sheet.save(out)


if __name__ == "__main__":
    main(*sys.argv[1:4])
