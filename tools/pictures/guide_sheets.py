"""Drawing, before and now next to each other for docs/showcase/field_guide.
python tools/pictures/guide_sheets.py <folder before> <folder now> id [id ...]
The folders hold pictures of tests/pictures/shot_creatures.gd; the drawing comes from tools/creatures/preview/<id>_guide.png
(tools/creatures/build.py <id> --guide)."""
import json, os, sys
from PIL import Image, ImageDraw, ImageFont, ImageOps
OUT = 'docs/showcase/field_guide'
W, H, TOP, GAP = 600, 500, 60, 10
before, now, ids = sys.argv[1], sys.argv[2], sys.argv[3:]
names = {s['id']: s['name'] for s in json.load(open('data/species.json', encoding='utf-8'))}
bold = ImageFont.truetype('C:/Windows/Fonts/arialbd.ttf', 26)
os.makedirs(OUT, exist_ok=True)


def drawing(name):
    picture = Image.open(f'tools/creatures/preview/{name}_guide.png').convert('RGB')
    scale = 1.5 if picture.width >= 2160 and picture.width % 1080 == 0 and picture.height > 800 else 1 # made with GUIDE_SCALE=1.5
    width = {'stormshell': 612, 'obsidian_warden': 612}.get(name, 720) * scale
    return picture.crop((0, 0, round(width), picture.height)) # the first field is the drawing


for name in ids:
    sheet = Image.new('RGB', (W * 3 + GAP * 2, H + TOP), '#2a2d33')
    draw = ImageDraw.Draw(sheet)
    pictures = (drawing(name), Image.open(f'{before}/{name}_bare.png').convert('RGB'), Image.open(f'{now}/{name}_bare.png').convert('RGB'))
    for c, (picture, label) in enumerate(zip(pictures, (f'{names[name]}: Drawing', 'Before', 'Now'))):
        x = c * (W + GAP)
        fitted = ImageOps.pad(picture, (W, H), Image.LANCZOS, color=picture.getpixel((3, 3))) if c == 0 else ImageOps.fit(picture, (W, H), Image.LANCZOS, centering=(.42, .5))
        sheet.paste(fitted, (x, TOP))
        draw.text((x + 10, 14), label, font=bold, fill='white')
    sheet.save(f'{OUT}/{name}.jpg', quality=90)
    print(name)
