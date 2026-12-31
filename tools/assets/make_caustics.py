"""Light under rippled water: assets/water/ripples.png, seamless, for shaders/world/underwater.gdshader.

Red and green: two patterns of light on the ground. Rays from straight above are bent by a surface of waves and counted
where they land. Blue and alpha: slope of the surface in x and z, 0.5 is flat. Run from the project folder; needs numpy, PIL.
"""
import numpy as np
from PIL import Image

SIZE = 512
RAYS = 4 # per pixel and direction


def waves(seed, size, low, high, count):
    """Slopes of a sum of waves that fit the tile."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:size, 0:size] / size
    sx = np.zeros((size, size))
    sz = np.zeros((size, size))
    for _ in range(count):
        k = rng.uniform(low, high)
        turn = rng.uniform(0, 2 * np.pi)
        kx, kz = round(k * np.cos(turn)), round(k * np.sin(turn))
        if kx == kz == 0:
            continue
        slope = np.cos(2 * np.pi * (kx * x + kz * y) + rng.uniform(0, 2 * np.pi)) / np.hypot(kx, kz) ** 0.55
        sx += slope * kx / np.hypot(kx, kz)
        sz += slope * kz / np.hypot(kx, kz)
    scale = np.sqrt((sx ** 2 + sz ** 2).mean())
    return sx / scale, sz / scale


def caustic(seed):
    fine = SIZE * RAYS
    sx, sz = waves(seed, fine, 2.0, 7.0, 34)
    y, x = np.mgrid[0:fine, 0:fine] / RAYS
    reach = SIZE * 0.020
    px, pz = (x + sx * reach) % SIZE, (y + sz * reach) % SIZE
    light = np.zeros((SIZE, SIZE))
    ix, iz = np.floor(px).astype(int), np.floor(pz).astype(int)
    fx, fz = px - ix, pz - iz
    for ox, oz, w in [(0, 0, (1 - fx) * (1 - fz)), (1, 0, fx * (1 - fz)), (0, 1, (1 - fx) * fz), (1, 1, fx * fz)]:
        np.add.at(light, ((iz + oz) % SIZE, (ix + ox) % SIZE), w)
    light /= RAYS * RAYS # 1 = as bright as without waves
    blur = sum(np.roll(light, (a, b), (0, 1)) * w for a, b, w in [(0, 0, 4), (1, 0, 2), (-1, 0, 2), (0, 1, 2), (0, -1, 2), (1, 1, 1), (-1, -1, 1), (1, -1, 1), (-1, 1, 1)]) / 16
    return np.clip(blur / 5.0, 0, 1) ** 0.5 # the shader squares it and multiplies by 5


a, b = caustic(3), caustic(11)
sx, sz = waves(23, SIZE, 1.5, 9.0, 40)
flat = [np.clip(0.5 + s * 0.16, 0, 1) for s in (sx, sz)]
Image.fromarray((np.stack([a, b, *flat], -1) * 255).round().astype(np.uint8), "RGBA").save("assets/water/ripples.png", optimize=True)
print("mean light", [round(float((p ** 2 * 5).mean()), 3) for p in (a, b)], "brightest", [round(float(p.max() ** 2 * 5), 2) for p in (a, b)])
