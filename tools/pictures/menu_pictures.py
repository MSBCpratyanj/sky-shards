"""Joins the pictures of the menus before (docs/showcase/menus/NN_*.jpg) and after the new design.

python tools/pictures/menu_pictures.py after_folder      (made by tests/pictures/shot_menus.gd at 1280x720)
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

PAIRS = [
    ("inventory", "08_inventory", "bag"),
    ("friends", "09_creatures", "friend_stats"),
    ("bestiary", "11_creatures_bestiary", "friends_bestiary"),
    ("journal", "13_journal_story", "journal_story"),
    ("islands", "14_journal_islands", "journal_islands"),
    ("research", "16_journal_research", "journal_research"),
    ("companions", "18_journal_companions", "journal_companions"),
    ("workbench", "06_workbench", "craft"),
    ("saddles", "07_workbench_saddles", "craft_saddles"),
    ("build", "05_build", "build"),
]
OLD = Path("docs/showcase/menus")
OUT = Path("docs/showcase/menus_new")
W, H, GAP, TOP = 960, 540, 12, 46

after = Path(sys.argv[1])
OUT.mkdir(parents=True, exist_ok=True)
bold = ImageFont.truetype("segoeuib.ttf", 22)
for path in sorted(after.glob("*.png")):
    Image.open(path).convert("RGB").save(OUT / (path.stem + ".jpg"), quality=88)
for name, old, new in PAIRS:
    sheet = Image.new("RGB", (W * 2 + GAP * 3, H + TOP + GAP), "#14162a")
    draw = ImageDraw.Draw(sheet)
    for i, (label, path) in enumerate((("Before", OLD / (old + ".jpg")), ("After", after / (new + ".png")))):
        x = GAP + i * (W + GAP)
        draw.text((x + 2, TOP // 2), label, font=bold, fill="white" if i == 0 else "#ffb347", anchor="lm")
        sheet.paste(Image.open(path).convert("RGB").resize((W, H), Image.LANCZOS), (x, TOP))
    sheet.save(OUT / ("compare_" + name + ".jpg"), quality=88)
    print(name)
