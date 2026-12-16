#!/usr/bin/env python3
"""Stage 2A sheet: grey | colour for each bearing, references underneath.
Usage: make_2a_sheet.py RENDER_DIR OUT.png [REF.jpg ...]"""
import sys
from PIL import Image, ImageDraw, ImageFont

BEARINGS = [(315, "315° (ПнЗх) - основний"), (0, "0° (Пн)"), (90, "90° (Сх)")]
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def main(src, out, refs):
    cw, ch, head = 960, 540, 60
    rh = 270 if refs else 0
    sheet = Image.new("RGB", (cw * 2, head + ch * len(BEARINGS) + (rh + 50 if refs else 0)), (24, 26, 30))
    d = ImageDraw.Draw(sheet)
    big, small = ImageFont.truetype(FONT, 30), ImageFont.truetype(FONT, 26)
    d.text((16, 14), "Mount Robson, етап 2А: ліворуч сіра форма, праворуч прості кольори (без текстур)",
           font=big, fill=(235, 235, 235))
    for r, (b, name) in enumerate(BEARINGS):
        for c, mode in enumerate(("grey", "color")):
            im = Image.open("%s/%03d_%s.png" % (src, b, mode)).convert("RGB").resize((cw, ch), Image.LANCZOS)
            x, y = c * cw, head + r * ch
            sheet.paste(im, (x, y))
            label = "%s - %s" % (name, "сіра" if mode == "grey" else "кольори")
            d.rectangle((x + 8, y + 8, x + 18 + d.textlength(label, font=small), y + 46), fill=(0, 0, 0))
            d.text((x + 13, y + 12), label, font=small, fill=(255, 255, 255))
    if refs:
        y = head + ch * len(BEARINGS) + 8
        d.text((16, y), "Ваші референси:", font=small, fill=(235, 235, 235))
        x = 0
        for p in refs:
            im = Image.open(p).convert("RGB")
            im = im.resize((int(im.width * rh / im.height), rh), Image.LANCZOS)
            sheet.paste(im, (x, y + 42))
            x += im.width + 6
    sheet.save(out)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3:])
