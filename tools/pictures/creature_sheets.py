"""Joins the pictures of tests/pictures/shot_creatures.gd into labelled sheets for docs/showcase.
python tools/pictures/creature_sheets.py <folder with the pictures>"""
import json, os, sys
from PIL import Image, ImageDraw, ImageFont
src = sys.argv[1]
out = 'docs/showcase/creatures'
os.makedirs(out, exist_ok=True)
species = json.load(open('data/species.json', encoding='utf-8'))
bold = ImageFont.truetype('C:/Windows/Fonts/segoeuib.ttf', 30)
thin = ImageFont.truetype('C:/Windows/Fonts/segoeui.ttf', 22)
KINDS = [('bare', 'without saddle'), ('saddle', 'with saddle'), ('ride', 'ridden')]
W, H = 560, 315
for part, name in ((species[:12], 'friendly'), (species[12:], 'hostile')):
    for half in (0, 1):
        rows = part[half * 6:half * 6 + 6]
        sheet = Image.new('RGB', (W * 3 + 40, len(rows) * (H + 52) + 20), '#171d2b')
        draw = ImageDraw.Draw(sheet)
        for r, info in enumerate(rows):
            y = 10 + r * (H + 52)
            draw.text((10, y + 2), info['name'], font=bold, fill='white')
            for c, (kind, label) in enumerate(KINDS):
                picture = Image.open(f"{src}/{info['id']}_{kind}.png").convert('RGB')
                picture.save(f"{out}/{info['id']}_{kind}.jpg", quality=90)
                sheet.paste(picture.resize((W, H), Image.LANCZOS), (10 + c * (W + 10), y + 44))
                if c:
                    draw.text((10 + c * (W + 10), y + 10), label, font=thin, fill='#a9b6cc')
        sheet.save(f'docs/showcase/7_{name}_{half + 1}.jpg', quality=90)
