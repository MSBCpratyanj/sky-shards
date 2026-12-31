"""Fills the empty space between the pieces of the creature textures with the nearest colours.
Without it, that black shows as dark seams when a creature is seen from further away.
Run after build.py --full:  python tools/creatures/fill_gaps.py [id ...]"""
import sys, pathlib, time
import numpy as np
from PIL import Image

FOLDER = pathlib.Path(__file__).resolve().parents[2] / "assets/creatures"


def place(name):
    """Each creature has a folder of its own; its saddle lies there too."""
    return FOLDER / name.removesuffix("_saddle")


def shrink(a, w):
    a, w = a * w, w
    a = a.reshape(a.shape[0] // 2, 2, a.shape[1] // 2, 2, -1).sum((1, 3))
    w = w.reshape(w.shape[0] // 2, 2, w.shape[1] // 2, 2, 1).sum((1, 3))
    return a / np.maximum(w, 1e-6), np.minimum(w, 1.0)


def fill(a, w):
    if a.shape[0] <= 1 or w.min() >= 1:
        return a
    small = fill(*shrink(a, w))
    return a * w + small.repeat(2, 0).repeat(2, 1) * (1 - w)


def run(name):
    maps = {m: Image.open(place(name) / f"{name}_{m}.png") for m in ("albedo", "normal", "orm")}
    used = np.asarray(maps["orm"].convert("RGB"))[..., 1:2] > 3 # nothing is perfectly smooth
    if used.mean() > 0.999:
        return "done before"
    for m, image in maps.items():
        a = np.asarray(image).astype(np.float32)
        full = fill(a, used.astype(np.float32))
        if m == "albedo" and a.shape[2] == 4: # gaps do not glow
            full[..., 3:] = np.where(used, a[..., 3:], 0)
        mode = image.mode
        image.close() # Windows replaces no file that is open
        new, old = place(name) / f"{name}_{m}.new", place(name) / f"{name}_{m}.png"
        Image.fromarray(np.clip(full + 0.5, 0, 255).astype(np.uint8), mode).save(new, "PNG", optimize=False)
        for i in range(90): # another program may hold the file for a moment
            try:
                new.replace(old)
                break
            except OSError:
                if i == 89:
                    raise
                time.sleep(1)
    return "%.0f %% used" % (used.mean() * 100)


names = sys.argv[1:] or sorted({p.name[:-len("_orm.png")] for p in FOLDER.glob("*/*_orm.png")})
for name in names:
    print(name, run(name))
