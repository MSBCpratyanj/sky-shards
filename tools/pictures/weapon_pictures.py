"""Sorts the pictures of tests/pictures/shot_arms.gd into docs/showcase and joins those of before and after.

python tools/pictures/weapon_pictures.py <folder with before> <folder with after>
"""
import os
import subprocess
import sys
from PIL import Image, ImageDraw, ImageFont

BEFORE, AFTER = sys.argv[1:3]
HERE = os.path.join(os.path.dirname(__file__), "..", "..")
OUT = os.path.join(HERE, "docs", "showcase", "weapon_overhaul")
SKIPPER = os.path.join(HERE, "docs", "showcase", "sunskipper")
NAMES = {"blade": "Crystal Blade", "spear": "Crystal Spear", "star_blade": "Dawn Blade", "crossbow": "Crystal Crossbow"}
FILES = {"blade": "crystal_blade", "spear": "crystal_spear", "star_blade": "dawn_blade", "crossbow": "crystal_crossbow"}


def save(source: str, *place: str) -> None:
    if not os.path.exists(source):
        print("missing", source)
        return
    path = os.path.join(*place)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.open(source).convert("RGB").save(path, quality=90)


def join(before: str, after: str, title: str, *place: str) -> None:
    path = os.path.join(*place)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if os.path.exists(before) and os.path.exists(after):
        subprocess.run([sys.executable, os.path.join(HERE, "tools", "before_after.py"), before, after, path, title], check=True)
    else:
        print("missing", before, after)


def sheet(sources: list, labels: list, columns: int, title: str, *place: str) -> None:
    """Several pictures with a name below each other and beside each other."""
    width, height, gap, top = 960, 540, 12, 76
    rows = -(-len(sources) // columns)
    big = Image.new("RGB", (columns * (width + gap) + gap, top + rows * (height + gap)), "#14162a")
    draw = ImageDraw.Draw(big)
    draw.text((gap + 4, top // 2), title, font=ImageFont.truetype("segoeuib.ttf", 36), fill="white", anchor="lm")
    font = ImageFont.truetype("segoeuib.ttf", 26)
    for i, source in enumerate(sources):
        x, y = gap + i % columns * (width + gap), top + i // columns * (height + gap)
        big.paste(Image.open(source).convert("RGB").resize((width, height), Image.LANCZOS), (x, y))
        if not labels[i]:
            continue
        size = draw.textlength(labels[i], font=font)
        draw.rounded_rectangle((x + 12, y + 12, x + 36 + size, y + 52), 9, fill="#14162a")
        draw.text((x + 24, y + 32), labels[i], font=font, fill="white", anchor="lm")
    path = os.path.join(*place)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    big.save(path, quality=90)


for id, file in FILES.items():
    old, new = lambda shot: f"{BEFORE}/{id}_{shot}.png", lambda shot: f"{AFTER}/{id}_{shot}.png"
    shoots = id == "crossbow"
    for folder, of in (("before", old), ("after", new)):
        save(of("close_right"), OUT, folder, file + ".jpg")
        save(of("body_side"), OUT, folder, file + "_held.jpg")
        save(of("close_grip"), OUT, folder, file + "_grip.jpg")
        save(of("close_front"), OUT, folder, file + "_front.jpg")
    save(new("body_front"), OUT, "after", file + "_body.jpg")
    save(new("equipped"), OUT, "after", file + "_play.jpg")
    title = NAMES[id]
    join(old("close_right"), new("close_right"), title, OUT, "comparisons", file + ".jpg")
    join(old("body_front"), new("body_front"), title + ": in the hand", OUT, "comparisons", file + "_held.jpg")
    join(old("inventory"), new("inventory"), title + ": inventory", OUT, "inventory", file + "_details.jpg")
    save(new("hotbar"), OUT, "inventory", file + "_hotbar.jpg")
    save(new("workbench"), OUT, "inventory", file + "_workbench.jpg")
    Image.open(os.path.join(HERE, "assets", "icons", id + ".png")).save(os.path.join(OUT, "inventory", file + "_icon.png"))
    join(old("night_body"), new("night_body"), title + ": at night", OUT, "nighttime", file + ".jpg")
    steps = [f"shot_side_{i}" for i in (1, 2, 3, 5)] if shoots else [f"fight_side_0_{i}" for i in (1, 2, 3, 4)]
    sheet([old(step) for step in steps] + [new(step) for step in steps], ["Before", "", "", "", "After", "", "", ""], 4, title + (": a shot" if shoots else ": a blow"), OUT, "combat", file + ".jpg")
    save(new("hit_creature_3" if shoots else "fight_side_0_3"), OUT, "combat", file + "_impact.jpg")
    skies = ["sunset", "rain", "storm", "fog"]
    sheet([new("sky_" + sky) for sky in skies], [sky.capitalize() for sky in skies], 2, title, OUT, "nighttime", file + "_weather.jpg")
sheet([f"{AFTER}/{id}_body_side.png" for id in FILES], list(NAMES.values()), 2, "The four new weapons in the game", OUT, "all_four.jpg")

for number, name, source in (
        (1, "old_weapon", f"{BEFORE}/crossbow_equipped_aim.png"), (2, "equipped", f"{AFTER}/sunskipper_equipped.png"),
        (3, "close_left", f"{AFTER}/sunskipper_close_left.png"), (4, "close_right", f"{AFTER}/sunskipper_close_right.png"),
        (5, "front_and_muzzle", f"{AFTER}/sunskipper_close_front.png"), (6, "held", f"{AFTER}/sunskipper_body_front.png"),
        (7, "shot", f"{AFTER}/sunskipper_shot_side_3.png"), (8, "night", f"{AFTER}/sunskipper_night_close.png"),
        (9, "inventory", f"{AFTER}/sunskipper_inventory.png"), (10, "hotbar", f"{AFTER}/sunskipper_hotbar.png"),
        (11, "workbench", f"{AFTER}/sunskipper_workbench.png")):
    save(source, SKIPPER, f"{number:02d}_{name}.jpg")
join(f"{BEFORE}/crossbow_aim_side.png", f"{AFTER}/sunskipper_aim_side.png", "The old weapon that shoots, and the Sunskipper", SKIPPER, "12_before_after.jpg")
