"""Puts two pictures next to each other with labels, for docs/showcase.

python tools/pictures/before_after.py before.png after.png out.png "Title" ["Before label" "After label"]
"""
import sys
from PIL import Image, ImageDraw, ImageFont

before, after, out, title, *labels = sys.argv[1:]
labels = labels or ["BEFORE", "AFTER"]
W, H, GAP, TOP = 1280, 720, 16, 84
sheet = Image.new("RGB", (W * 2 + GAP * 3, H + TOP + GAP), "#14162a")
draw = ImageDraw.Draw(sheet)
draw.text((GAP + 4, TOP // 2), title, font=ImageFont.truetype("segoeuib.ttf", 40), fill="white", anchor="lm")
for i, path in enumerate((before, after)):
    x = GAP + i * (W + GAP)
    sheet.paste(Image.open(path).convert("RGB").resize((W, H), Image.LANCZOS), (x, TOP))
    font = ImageFont.truetype("segoeuib.ttf", 30)
    width = draw.textlength(labels[i], font=font)
    box = (x + (W - width) / 2 - 20, TOP + 16, x + (W + width) / 2 + 20, TOP + 64)
    draw.rounded_rectangle(box, 12, fill="#14162a" if i == 0 else "#e0812a")
    draw.text((x + W / 2, TOP + 40), labels[i], font=font, fill="white", anchor="mm")
sheet.save(out)
