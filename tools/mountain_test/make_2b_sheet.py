#!/usr/bin/env python3
"""Stage 2B sheet: Bietschhorn from 4 bearings, a close-up of the main one and
the colour / light target. Usage: make_2b_sheet.py RENDER_DIR TARGET.jpg OUT.png"""
import sys
from PIL import Image, ImageDraw, ImageFont

FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
CELLS = [("225", "225° (ПдЗх) - головний"), ("180", "180° (Пд)"), ("090", "90° (Сх)"),
         ("270", "270° (Зх)"), ("225_close", "225° - крупний план"), (None, "Ціль: robson_target_315 (кольори, сніг, світло)")]


def main(src, target, out):
    cw, ch, head = 960, 540, 60
    sheet = Image.new("RGB", (cw * 3, head + ch * 2), (24, 26, 30))
    d = ImageDraw.Draw(sheet)
    big, small = ImageFont.truetype(FONT, 30), ImageFont.truetype(FONT, 26)
    d.text((16, 14), "Bietschhorn, етап 2Б: swissALTI3D (© swisstopo), текстури rock_cliff / grass_meadow / snow_soft, небо з гри",
           font=big, fill=(235, 235, 235))
    for i, (name, text) in enumerate(CELLS):
        im = Image.open(target if name is None else "%s/%s.png" % (src, name)).convert("RGB")
        if name is None:  # fit the 2:1 target into the 16:9 cell
            im = im.resize((cw, int(im.height * cw / im.width)), Image.LANCZOS)
            cell = Image.new("RGB", (cw, ch), (24, 26, 30))
            cell.paste(im, (0, (ch - im.height) // 2))
            im = cell
        else:
            im = im.resize((cw, ch), Image.LANCZOS)
        x, y = (i % 3) * cw, head + (i // 3) * ch
        sheet.paste(im, (x, y))
        d.rectangle((x + 8, y + 8, x + 18 + d.textlength(text, font=small), y + 46), fill=(0, 0, 0))
        d.text((x + 13, y + 12), text, font=small, fill=(255, 255, 255))
    sheet.save(out)


if __name__ == "__main__":
    main(*sys.argv[1:4])
