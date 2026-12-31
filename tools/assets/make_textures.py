"""Generates every seamless PBR texture set in assets/textures (original, no downloads).

    python tools/assets/make_textures.py [name ...]

Each surface gives three 512x512 PNGs:
    <name>_albedo.png  RGB colour, A = height (used for terrain height blending)
    <name>_normal.png  OpenGL style normal map (Godot's convention)
    <name>_orm.png     R = ambient occlusion, G = roughness, B = metallic
Also writes the .import files so Godot builds mipmaps and VRAM compression.

"build" makes the set of the building parts instead: build_albedo.png (RGB colour, A = height) and
build_detail.png (RG = normal, B = roughness, A = ambient occlusion), each with the layers below one
another: timber, ashlar, slate, forged. materials.gd reads them as one texture array.
"""
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

N = 512
OUT = Path(__file__).resolve().parents[2] / "assets" / "textures"
Y, X = np.mgrid[0:N, 0:N] / N


# --- Seamless building blocks -------------------------------------------------

def smooth(t):
    return t * t * t * (t * (t * 6 - 15) + 10)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def perlin(px, py, seed, x=X, y=Y):
    """Periodic gradient noise, roughly -1..1, with px by py cells."""
    angle = np.random.default_rng(seed).random((py, px)) * 2 * np.pi
    fx, fy = x * px, y * py
    ix, iy = np.floor(fx).astype(int), np.floor(fy).astype(int)
    tx, ty = fx - ix, fy - iy

    def corner(ox, oy):
        a = angle[(iy + oy) % py, (ix + ox) % px]
        return np.cos(a) * (tx - ox) + np.sin(a) * (ty - oy)

    u, v = smooth(tx), smooth(ty)
    top = corner(0, 0) * (1 - u) + corner(1, 0) * u
    bottom = corner(0, 1) * (1 - u) + corner(1, 1) * u
    return (top * (1 - v) + bottom * v) * 1.5


def fbm(px, py, seed, octaves=5, gain=0.5, x=X, y=Y):
    total, amp, norm = 0, 1.0, 0
    for i in range(octaves):
        total = total + perlin(px << i, py << i, seed + i * 17, x, y) * amp
        norm += amp
        amp *= gain
    return total / norm


def worley(cells, seed, x=X, y=Y):
    """Periodic cell noise: nearest distance, second distance, random value per cell."""
    rng = np.random.default_rng(seed)
    pts, ids = rng.random((cells, cells, 2)), rng.random((cells, cells))
    fx, fy = x * cells, y * cells
    ix, iy = np.floor(fx).astype(int), np.floor(fy).astype(int)
    d1, d2, cid = np.full(x.shape, 9.0), np.full(x.shape, 9.0), np.zeros(x.shape)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            cx, cy = (ix + ox) % cells, (iy + oy) % cells
            d = np.hypot(ix + ox + pts[cy, cx, 0] - fx, iy + oy + pts[cy, cx, 1] - fy)
            near = d < d1
            d2 = np.where(near, d1, np.minimum(d2, d))
            cid = np.where(near, ids[cy, cx], cid)
            d1 = np.where(near, d, d1)
    return d1, d2, cid


def blur(a, radius):
    """Seamless gaussian blur."""
    f = np.fft.fftfreq(N) * N
    kernel = np.exp(-2 * (np.pi * radius / N) ** 2 * (f[:, None] ** 2 + f[None, :] ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * kernel))


def norm(a):
    return (a - a.min()) / (a.max() - a.min() + 1e-9)


def ramp(t, *stops):
    """Colour gradient; stops are (position, '#rrggbb')."""
    pos = [s[0] for s in stops]
    rgb = np.array([[int(s[1][i:i + 2], 16) / 255 for i in (1, 3, 5)] for s in stops])
    return np.stack([np.interp(t, pos, rgb[:, c]) for c in range(3)], -1)


# --- Surfaces: each returns (albedo, height, roughness, metallic, normal strength) ---

def grass():
    # Short blades: noise stretched along a warped direction, in two layers.
    warp = fbm(4, 4, 1, 3) * 0.05
    blades = norm(fbm(48, 10, 2, 3, x=(X + warp) % 1) + 0.8 * fbm(14, 52, 3, 3, y=(Y + warp) % 1))
    clumps = norm(fbm(6, 6, 4, 4))
    h = norm(blades * 0.7 + clumps * 0.5)
    c = ramp(h * 0.75 + clumps * 0.25, (0.1, "#0c4a4c"), (0.45, "#167a72"), (0.7, "#2aa38c"), (0.95, "#7fd8a4"))
    dry = step(0.62, 0.8, norm(fbm(9, 9, 5, 4)))[..., None] * 0.35
    return c * (1 - dry) + ramp(h, (0, "#3a6a4c"), (1, "#c3d98a")) * dry, h, 0.92 - 0.15 * h, 0 * h, 5


def moss():
    d1, d2, cid = worley(18, 11, (X + fbm(6, 6, 12, 3) * 0.03) % 1, (Y + fbm(6, 6, 13, 3) * 0.03) % 1)
    fuzz = norm(fbm(40, 40, 14, 3))
    h = norm(np.clip(1 - d1 * 1.1, 0, 1) * 0.8 + fuzz * 0.45 + norm(fbm(5, 5, 15, 3)) * 0.3)
    c = ramp(h, (0.1, "#2f2142"), (0.45, "#5d4279"), (0.75, "#84689d"), (1.0, "#b99cc0"))
    return c * (0.9 + 0.2 * cid[..., None]), h, 0.95 - 0.1 * h, 0 * h, 6


def dirt():
    """Packed soil: crumbs, faint cracks and a few half-buried stones of mixed size."""
    base = norm(fbm(7, 7, 21, 6, 0.6))
    crumbs = norm(fbm(34, 34, 25, 4, 0.65))
    wx, wy = fbm(9, 9, 26, 3) * 0.02, fbm(9, 9, 27, 3) * 0.02
    big, _, big_id = worley(9, 22, (X + wx) % 1, (Y + wy) % 1)
    small, _, small_id = worley(24, 23, (X + wx) % 1, (Y + wy) % 1)
    stones = step(1.0, 0.75, big / (0.12 + 0.18 * big_id)) * (big_id > 0.72)
    stones = np.maximum(stones, step(1.0, 0.7, small / (0.14 + 0.16 * small_id)) * (small_id > 0.86))
    h = norm(base * 0.5 + crumbs * 0.35 + stones * 0.45)
    c = ramp(norm(base * 0.65 + crumbs * 0.45), (0.05, "#3f2a35"), (0.5, "#6f4c4e"), (0.95, "#a07a6a"))
    stone = ramp(norm(big_id * 0.4 + crumbs * 0.6), (0, "#5f5060"), (1, "#8f7f88"))
    return c * (1 - stones[..., None]) + stone * stones[..., None], h, 0.95 - 0.12 * stones, 0 * h, 6


def rock():
    wx, wy = fbm(4, 4, 31, 4) * 0.08, fbm(4, 4, 32, 4) * 0.08
    d1, d2, cid = worley(6, 33, (X + wx) % 1, (Y + wy) % 1)
    crack = step(0.0, 0.10, d2 - d1)
    ridged = 1 - np.abs(fbm(6, 6, 34, 6, 0.55))
    strata = 0.5 + 0.5 * np.sin((Y * 7 + fbm(3, 3, 35, 4) * 0.7) * 2 * np.pi)
    h = norm((norm(ridged) * 0.55 + cid * 0.3 + strata * 0.15) * (0.55 + 0.45 * crack))
    c = ramp(norm(h * 0.7 + norm(fbm(5, 5, 36, 5)) * 0.4), (0.05, "#2b2140"), (0.4, "#57476f"), (0.7, "#80709a"), (1, "#b7a9c4"))
    lichen = step(0.66, 0.8, norm(fbm(10, 10, 37, 5)))[..., None] * 0.35
    return c * (1 - lichen) + np.array([0.25, 0.58, 0.52]) * lichen, h, 0.88 - 0.15 * h, 0 * h, 9


def stone_block():
    """Cut stone for building: chiselled face with chips, pits and fine cracks."""
    wx, wy = fbm(5, 5, 41, 4) * 0.05, fbm(5, 5, 42, 4) * 0.05
    d1, d2, _ = worley(3, 43, (X + wx) % 1, (Y + wy) % 1)
    crack = step(0.0, 0.025, d2 - d1)
    grain = norm(fbm(24, 24, 44, 5, 0.65))
    broad = norm(fbm(4, 4, 45, 4))
    p1, _, pid = worley(26, 46)
    pits = 1 - step(0.28, 0.1, p1) * (pid > 0.7)
    h = norm((broad * 0.45 + grain * 0.4) * (0.7 + 0.3 * crack) + 0.35 * pits)
    c = ramp(norm(broad * 0.5 + grain * 0.6), (0.05, "#625c76"), (0.5, "#8d87a0"), (1, "#bdb7c9"))
    return c * (0.6 + 0.4 * crack)[..., None] * (0.75 + 0.25 * pits)[..., None], h, 0.9 - 0.12 * grain, 0 * h, 6


def wood_planks():
    """Four horizontal planks per tile, each with its own grain, tone, knots and nails."""
    planks = 4
    row = np.floor(Y * planks).astype(int)
    local = Y * planks - row
    rng = np.random.default_rng(51)
    shift, tone = rng.random(planks)[row], rng.random(planks)[row]
    gx = (X + shift) % 1
    warp = fbm(3, 12, 52, 3, x=gx) * 0.35
    rings = 0.5 + 0.5 * np.sin((local * 3.2 + warp * 2.2 + tone * 5) * 2 * np.pi)
    fibre = norm(fbm(5, 110, 53, 3, x=gx))
    knot = np.zeros((N, N))
    for k in range(5):
        kx, ky = rng.random(), (rng.integers(planks) + 0.5 + rng.uniform(-0.15, 0.15)) / planks
        dx = np.abs(X - kx)
        d = np.hypot(np.minimum(dx, 1 - dx) * 1.0, (Y - ky) * 1.7)
        knot = np.maximum(knot, step(0.045, 0.012, d))
    edge = np.minimum(local, 1 - local)
    seam = step(0.0, 0.05, edge)
    joint = np.minimum(np.abs(gx - 0.5), 1.0)
    seam = seam * step(0.0, 0.006, joint)
    nail = np.zeros((N, N))
    for off in (0.028, -0.028):
        for v in (0.25, 0.75):
            nail = np.maximum(nail, step(0.0075, 0.005, np.hypot(gx - 0.5 - off, (local - v) / planks)))
    h = norm((0.6 + rings * 0.12 + fibre * 0.22 - knot * 0.12) * (0.35 + 0.65 * seam) + nail * 0.1)
    t = np.clip(rings * 0.35 + fibre * 0.45 + tone * 0.3 - knot * 0.7, 0, 1)
    c = ramp(t, (0, "#4d2814"), (0.35, "#8f5429"), (0.7, "#c48445"), (1, "#e6b475"))
    c = c * (0.3 + 0.7 * seam)[..., None] * (1 - nail)[..., None] + np.array([0.42, 0.42, 0.48]) * nail[..., None]
    return c, h, np.clip(0.78 - 0.12 * rings + 0.12 * knot, 0, 1) * (1 - nail) + 0.4 * nail, nail * 0.9, 5


def bark():
    warp = fbm(4, 4, 61, 4) * 0.12
    ridge = 1 - np.abs(perlin(12, 3, 62, (X + warp) % 1) * 1.4)
    h = norm(ridge * 0.75 + norm(fbm(26, 8, 63, 4)) * 0.4)
    c = ramp(h, (0.1, "#2a1530"), (0.5, "#5d3560"), (0.85, "#8f6388"), (1, "#b991a8"))
    return c, h, 0.93 - 0.08 * h, 0 * h, 8


def leaves():
    """Overlapping leaf clusters in greyscale, so foliage can be tinted per tree."""
    wx = fbm(8, 8, 71, 3) * 0.03
    d1, d2, cid = worley(13, 72, (X + wx) % 1, Y)
    e1, _, eid = worley(24, 73)
    h = norm(np.clip(1 - d1, 0, 1) * 0.6 + np.clip(1 - e1, 0, 1) * 0.35 + cid * 0.35)
    c = ramp(norm(h * 0.8 + eid * 0.2), (0.05, "#5c5c66"), (0.5, "#b4b4b8"), (1, "#ffffff"))
    return c, h, 0.75 - 0.15 * h, 0 * h, 7


def crystal():
    """Faceted planes with inner veins, greyscale for tinting."""
    d1, d2, cid = worley(5, 81)
    e1, e2, eid = worley(9, 82)
    edge = 1 - step(0.0, 0.05, d2 - d1)
    vein = step(0.9, 0.99, 1 - np.abs(fbm(5, 5, 83, 5)))
    h = norm(cid * 0.6 + eid * 0.25 + edge * 0.35)
    c = ramp(np.clip(cid * 0.5 + eid * 0.2 + edge * 0.4 + vein * 0.35, 0, 1), (0, "#6f7f94"), (0.5, "#b9cbd9"), (1, "#ffffff"))
    return c, h, 0.12 + 0.18 * eid + 0.1 * vein, 0 * h, 4


def fabric():
    """Woven suit cloth, greyscale for tinting."""
    u, v = np.sin(X * 64 * 2 * np.pi), np.sin(Y * 64 * 2 * np.pi)
    weave = np.where((np.floor(X * 64) + np.floor(Y * 64)) % 2 == 0, np.abs(u), np.abs(v))
    wear = norm(fbm(5, 5, 91, 5))
    h = norm(weave * 0.6 + wear * 0.5)
    return ramp(h * 0.5 + wear * 0.5, (0, "#a2a2a6"), (1, "#ffffff")), h, 0.85 + 0.1 * wear, 0 * h, 2.5


def metal():
    """Brushed, slightly scratched panel metal, greyscale for tinting."""
    brush = norm(fbm(4, 150, 101, 2))
    wear = norm(fbm(6, 6, 102, 5))
    scratch = step(0.965, 0.995, 1 - np.abs(perlin(5, 9, 103)))
    h = norm(brush * 0.3 + wear * 0.3 - scratch * 0.3)
    c = ramp(np.clip(wear * 0.6 + brush * 0.25 + scratch * 0.3, 0, 1), (0, "#8f939c"), (1, "#f4f6fa"))
    return c, h, np.clip(0.35 + 0.25 * wear - 0.1 * scratch, 0, 1), 0.85 + 0 * h, 1.5


# --- Grounds of the outer sky ---

def reefsand():
    """Pale coral sand: soft ripples, grains, and broken shells that lie on top."""
    warp = fbm(3, 3, 201, 3) * 0.10
    ripple = 0.5 + 0.5 * np.sin(((Y * 14 + X * 3) + warp * 14) * 2 * np.pi)
    grain = norm(fbm(90, 90, 202, 2))
    broad = norm(fbm(4, 4, 203, 4))
    d1, _, cid = worley(20, 204, (X + fbm(8, 8, 205, 2) * 0.03) % 1, Y)
    shell = step(0.20, 0.13, d1) * (cid > 0.80)
    ring = 0.5 + 0.5 * np.sin(d1 * 90)
    h = norm(ripple ** 1.6 * 0.20 + broad * 0.44 + grain * 0.20 + shell * (0.35 + 0.2 * ring))
    c = ramp(norm(h * 0.55 + grain * 0.25 + broad * 0.3), (0.05, "#c7ab8a"), (0.5, "#e6d2b4"), (0.95, "#fbf1de"))
    tint = np.where((cid > 0.9)[..., None], np.array([1.0, 0.80, 0.76]), np.array([1.0, 0.98, 0.95]))
    return c * (1 - shell[..., None]) + tint * (0.82 + 0.18 * ring[..., None]) * shell[..., None], h, 0.9 - 0.1 * shell, 0 * h, 3


def reefrock():
    """Dead coral: full of holes in three sizes, with the little stars of the animals that built it."""
    wx, wy = fbm(5, 5, 211, 3) * 0.05, fbm(5, 5, 212, 3) * 0.05
    big, _, big_id = worley(9, 213, (X + wx) % 1, (Y + wy) % 1)
    mid, _, mid_id = worley(21, 214, (X + wx) % 1, (Y + wy) % 1)
    small, _, small_id = worley(46, 215)
    crowd = step(0.35, 0.65, norm(fbm(4, 4, 218, 3)))  # they come in groups
    hole = np.maximum(step(0.24, 0.10, big) * (big_id > 0.62) * 0.9, step(0.30, 0.12, mid) * (mid_id > 0.35) * crowd)
    hole = np.maximum(hole, step(0.34, 0.12, small) * (small_id > 0.5) * (1 - crowd) * 0.6)
    stars = np.clip(1 - small * 1.5, 0, 1)
    ridged = norm(1 - np.abs(fbm(5, 5, 219, 6, 0.55)))
    body = norm(norm(fbm(4, 4, 216, 5)) * 0.6 + ridged * 0.5)
    h = norm(body * 0.75 + stars * 0.16 - hole * 0.6)
    c = ramp(norm(body * 0.8 + stars * 0.2), (0.05, "#8f8185"), (0.5, "#c4b4aa"), (0.95, "#f4eada"))
    rose = step(0.52, 0.75, norm(fbm(6, 6, 217, 4)))[..., None] * 0.45
    c = c * (1 - rose) + c * np.array([1.05, 0.80, 0.84]) * rose
    return c * (1 - 0.46 * hole[..., None] * np.array([0.9, 1.0, 1.0])), h, 0.92 - 0.05 * h, 0 * h, 8


def mycel():
    """Damp forest floor under mushrooms: felt of fine threads with tiny round caps in it. Light and dark only count."""
    threads = np.zeros_like(X)
    for i, (px, py) in enumerate(((9, 7), (7, 10), (15, 13))):
        warp = fbm(6, 6, 221 + i, 3) * 0.10
        threads = np.maximum(threads, step(0.90, 1.0, 1 - np.abs(perlin(px, py, 224 + i, (X + warp) % 1, (Y - warp) % 1))) * (1 - 0.25 * i))
    felt = norm(fbm(52, 52, 227, 3))
    lumps = norm(fbm(7, 7, 228, 4))
    d1, _, cid = worley(26, 229, (X + fbm(9, 9, 230, 2) * 0.02) % 1, Y)
    cap = np.sqrt(np.clip(1 - (d1 / (0.24 + 0.2 * cid)) ** 2, 0, 1)) * (cid > 0.62)
    h = norm(lumps * 0.42 + felt * 0.30 + threads * 0.20 + cap * 0.45)
    c = ramp(norm(h * 0.7 + threads * 0.35), (0.05, "#173c44"), (0.45, "#2c7a78"), (0.8, "#63b8a0"), (1, "#c5f0d0"))
    return c, h, 0.9 - 0.2 * cap, 0 * h, 5


def karst():
    """Limestone that rain has run down for ages: upright flutes and broken ledges, dark streaks from above."""
    warp = fbm(5, 3, 241, 4) * 0.09
    flute = norm(1 - np.abs(perlin(13, 2, 242, (X + warp) % 1) * 1.3)) * 0.6 + norm(1 - np.abs(perlin(29, 4, 248, (X - warp) % 1) * 1.3)) * 0.4
    ridged = norm(1 - np.abs(fbm(5, 7, 243, 6, 0.58)))
    d1, d2, cid = worley(5, 249, (X + fbm(6, 6, 250, 4) * 0.10) % 1, (Y + warp) % 1)
    crack = step(0.0, 0.07, d2 - d1 + np.clip(fbm(5, 5, 251, 3), 0, 1) * 0.5)
    h = norm((flute * 0.42 + ridged * 0.40 + cid * 0.24) * (0.5 + 0.5 * crack))
    streak = step(0.50, 0.78, norm(fbm(24, 1, 246, 3, x=(X + warp * 0.7) % 1))) * (0.5 + 0.5 * norm(fbm(3, 3, 252, 3)))
    c = ramp(norm(h * 0.85 + norm(fbm(4, 4, 245, 4)) * 0.25), (0.05, "#4f4d5a"), (0.40, "#8c888d"), (0.72, "#bdb7af"), (1, "#f0eadc"))
    c = c * (1 - streak[..., None] * np.array([0.40, 0.34, 0.31]))
    ochre = step(0.58, 0.82, norm(fbm(6, 3, 247, 4)))[..., None] * 0.4
    return c * (1 - ochre) + c * np.array([1.12, 0.96, 0.74]) * ochre, h, 0.92 - 0.1 * h, 0 * h, 9


# --- Layers of the building parts: calm and broad, as the edges are drawn by the shader ---

def timber():
    """Sawn wood with the grain along x: long soft streaks, a few open cracks and knots. No seams."""
    bend = fbm(2, 5, 201, 3) * 0.030
    rng = np.random.default_rng(202)
    knots, pull = np.zeros((N, N)), np.zeros((N, N))
    for k in range(4): # the grain flows around a knot
        kx, ky, size = rng.random(), (k + rng.uniform(0.2, 0.8)) / 4, rng.uniform(0.016, 0.026)
        dx, dy = (X - kx + 0.5) % 1 - 0.5, (Y - ky + 0.5) % 1 - 0.5
        d = np.hypot(dx * 0.55, dy)
        knots = np.maximum(knots, step(size, size * 0.35, d))
        pull += np.sign(dy) * size * 1.2 * np.exp(-(d / (size * 2.2)) ** 2)
    y = (Y + bend - pull) % 1
    broad = norm(fbm(1, 9, 203, 3, y=y))
    streak = norm(fbm(2, 34, 204, 3, y=y))
    fibre = norm(fbm(7, 120, 205, 2, y=y))
    crack = step(0.955, 0.995, 1 - np.abs(perlin(2, 17, 206, X, y))) * step(0.52, 0.75, norm(fbm(4, 7, 207, 2)))
    h = norm(0.55 + streak * 0.30 + broad * 0.15 + fibre * 0.13 - crack * 0.55 - knots * 0.12)
    t = np.clip(broad * 0.42 + streak * 0.44 + fibre * 0.14, 0, 1)
    c = ramp(t, (0.12, "#8a6a52"), (0.45, "#b99474"), (0.68, "#d2ae8b"), (0.95, "#ecd0ae"))
    c = c * (1 - 0.38 * crack - 0.32 * knots)[..., None]
    return c, h, 0.76 - 0.10 * streak + 0.1 * crack, 0 * h, 4.5


def ashlar():
    """Face of a hewn stone: broad worn patches, shallow chisel dents, few chips and hairlines."""
    wx, wy = fbm(4, 4, 211, 3) * 0.05, fbm(4, 4, 212, 3) * 0.05
    broad = norm(fbm(3, 3, 213, 3))
    d1, d2, cid = worley(7, 214, (X + wx) % 1, (Y + wy) % 1)
    facet = norm(cid * 0.7 + np.clip(1 - d1, 0, 1) * 0.5) # flat dents of the chisel
    facet = blur(facet, 3)
    grain = norm(fbm(30, 30, 215, 4, 0.6))
    e1, e2, _ = worley(3, 216, (X + wx * 1.6) % 1, (Y + wy * 1.6) % 1)
    hair = step(0.022, 0.0, e2 - e1) * step(0.55, 0.72, norm(fbm(3, 3, 217, 2)))
    p1, _, pid = worley(15, 218, (X + wx) % 1, (Y + wy) % 1)
    chip = step(0.45, 0.05, p1) * (pid > 0.93) * 0.6
    h = norm(0.5 + facet * 0.28 + broad * 0.25 + grain * 0.10 - hair * 0.5 - chip * 0.35)
    t = np.clip(broad * 0.45 + facet * 0.38 + grain * 0.17, 0, 1)
    c = ramp(t, (0.15, "#857d92"), (0.5, "#a9a0b2"), (0.9, "#cdc4cf"))
    return c * (1 - 0.40 * hair - 0.18 * chip)[..., None], h, 0.86 - 0.08 * facet, 0 * h, 4


def slate():
    """Split slate: thin sheets broken off in steps, with their edges across y."""
    warp = fbm(5, 3, 221, 4) * 0.10
    y = (Y + warp) % 1
    sheets = (y * 5) % 1
    lip = step(0.0, 0.05, sheets) * step(1.0, 0.55, sheets)
    broad = norm(fbm(3, 4, 222, 3))
    grain = norm(fbm(26, 14, 223, 4, 0.6))
    h = norm(0.4 + (1 - sheets) * 0.22 + broad * 0.35 + grain * 0.16)
    t = np.clip(broad * 0.55 + grain * 0.28 + lip * 0.17, 0, 1)
    c = ramp(t, (0.1, "#7f8d92"), (0.5, "#a7b4b6"), (0.95, "#d5dedb"))
    return c, h, 0.70 - 0.12 * broad, 0 * h, 3.5


def forged():
    """Hammered metal with soft round dents."""
    d1, _, cid = worley(9, 231)
    dents = blur(np.clip(d1, 0, 1), 2)
    wear = norm(fbm(5, 5, 232, 4))
    h = norm(dents * 0.7 + wear * 0.3)
    c = ramp(np.clip(wear * 0.55 + dents * 0.45, 0, 1), (0.1, "#9a9aa0"), (0.9, "#f0f0f2"))
    return c, h, 0.42 + 0.22 * wear, 0 * h, 3


# --- Ground of the outer sky. The land shader only takes light and dark from "savanna" and "salt": the isle says the hue. ---

def savanna():
    """Dry turf: long pale stalks lying over each other, bare spots between the tussocks."""
    warp = fbm(4, 4, 301, 3) * 0.07
    a = norm(fbm(40, 6, 302, 3, x=(X + warp) % 1))
    b = norm(fbm(7, 46, 303, 3, y=(Y + warp) % 1))
    tussock = norm(fbm(7, 7, 304, 4))
    straw = np.where(tussock > 0.5, a * 0.75 + b * 0.35, b * 0.75 + a * 0.35)
    bare = step(0.36, 0.22, tussock)
    h = norm(norm(straw) * 0.75 + tussock * 0.45 - bare * 0.35)
    c = ramp(h * 0.8 + tussock * 0.2, (0.1, "#2c6660"), (0.42, "#3f8d7c"), (0.7, "#5fb391"), (0.95, "#a9e0b4"))
    return c, h, 0.94 - 0.1 * h, 0 * h, 5


def salt():
    """A crust of salt that dried into six-sided plates with a raised, crumbly seam."""
    wx, wy = fbm(5, 5, 311, 3) * 0.012, fbm(5, 5, 312, 3) * 0.012
    px, py = ((X + wx) % 1) * 4, ((Y + wy) % 1) * 4  # 4 plates across; the lattice is squeezed a little so that it repeats
    best, second = np.full((N, N), 9.0), np.full((N, N), 9.0)
    tone = np.zeros((N, N))
    rng = np.random.default_rng(313)
    tones = rng.random((4, 4))
    for oy in range(-1, 6):
        for ox in range(-1, 6):
            cx, cy = ox + 0.5 * (oy % 2) + 0.25, oy + 0.5
            d = np.hypot(px - cx, (py - cy) * 0.94)
            near = d < best
            second = np.where(near, best, np.minimum(second, d))
            tone = np.where(near, tones[oy % 4, ox % 4], tone)
            best = np.minimum(best, d)
    seam = second - best
    ridge = np.exp(-(seam / 0.075) ** 2)
    crack = step(0.022, 0.0, seam) * step(-0.1, 0.2, fbm(6, 6, 314, 3))
    grain = norm(fbm(44, 44, 315, 4, 0.65))
    broad = norm(fbm(5, 5, 316, 4))
    h = norm(0.35 + ridge * 0.55 + grain * 0.22 + broad * 0.15 + tone * 0.06 - crack * 0.5)
    t = np.clip(0.52 + ridge * 0.34 + grain * 0.16 + tone * 0.08 - crack * 0.75 - step(0.26, 0.10, seam) * (1 - ridge) * 0.18, 0, 1)
    c = ramp(t, (0.0, "#5f6f80"), (0.4, "#a9b6bf"), (0.7, "#d5dde0"), (1.0, "#ffffff"))
    return c, h, 0.80 - 0.15 * ridge, 0 * h, 5


def bone():
    """Weathered bone: smooth and pale, with fine pores, long hairlines and a few flaked spots."""
    wx, wy = fbm(4, 4, 321, 3) * 0.05, fbm(4, 4, 322, 3) * 0.05
    broad = norm(fbm(3, 3, 323, 4))
    streak = norm(fbm(26, 5, 324, 4, x=(X + wx) % 1))
    pores = norm(fbm(60, 60, 325, 2))
    pit = step(0.30, 0.16, pores) * step(0.45, 0.7, norm(fbm(6, 6, 326, 3)))
    d1, d2, _ = worley(3, 327, (X + wx * 2) % 1, (Y * 1.0 + wy * 2) % 1)
    hair = step(0.028, 0.0, d2 - d1) * step(0.5, 0.75, norm(fbm(4, 4, 328, 3)))
    flake = step(0.60, 0.72, norm(fbm(7, 7, 329, 4)))
    h = norm(0.6 + broad * 0.22 + streak * 0.20 - pit * 0.25 - hair * 0.45 - flake * 0.16)
    t = np.clip(0.42 + broad * 0.26 + streak * 0.26 - flake * 0.16 - pit * 0.22 - hair * 0.40, 0, 1)
    c = ramp(t, (0.0, "#8a7562"), (0.35, "#c4b294"), (0.65, "#e2d6bb"), (1.0, "#fbf5e6"))
    return c, h, 0.72 + 0.12 * flake, 0 * h, 5


# --- Grounds of the outer isles: only albedo and normal, as the land needs no more. The colour comes from the isle ---

def sand():
    """Wind ripples that fork and end, with fine grain. The height already holds their light side, as the land has no bumps there."""
    bend = fbm(2, 2, 301, 2) * 0.075 + fbm(7, 5, 302, 2) * 0.010
    t = (Y * 15 + X * 3 + bend * 15) % 1
    ripple = np.where(t < 0.68, step(0, 0.68, t), 1 - step(0.68, 1.0, t))
    calm = step(0.30, 0.62, norm(fbm(3, 4, 303, 3)))
    grain = norm(fbm(90, 90, 304, 2))
    broad = norm(fbm(4, 4, 305, 4))
    h = norm(ripple * mix_(0.10, 0.50, calm) + grain * 0.22 + broad * 0.30)
    c = ramp(h, (0.05, "#a07a50"), (0.5, "#cfa671"), (0.95, "#f0d3a0"))
    return c, h, 0.95 - 0.05 * h, 0 * h, 4


def clay():
    """Dried mud: plates that curl up at their edges, with fine cracks inside them."""
    wx, wy = fbm(6, 6, 311, 3) * 0.035, fbm(6, 6, 312, 3) * 0.035
    d1, d2, cid = worley(7, 313, (X + wx) % 1, (Y + wy) % 1)
    e1, e2, _ = worley(19, 314, (X + wx) % 1, (Y + wy) % 1)
    crack = step(0.015, 0.075, d2 - d1)
    small = step(0.0, 0.05, e2 - e1)
    curl = step(0.40, 0.06, d2 - d1) * crack
    grain = norm(fbm(30, 30, 315, 4))
    h = norm((0.5 + cid * 0.18 + curl * 0.22 + grain * 0.16) * (0.25 + 0.75 * crack) * (0.86 + 0.14 * small))
    c = ramp(h, (0.05, "#5a3d2c"), (0.5, "#b08a66"), (0.95, "#d8b990"))
    return c, h, 0.93 - 0.05 * h, 0 * h, 6


def strata():
    """Sandstone in layers, each of its own hardness: some stand out, some are worn away, with fine lines inside them."""
    bend = fbm(2, 2, 371, 3) * 0.045 + fbm(6, 9, 372, 3) * 0.008
    y = (Y + bend) % 1
    rng = np.random.default_rng(373)
    edges = np.sort((np.arange(11) + rng.uniform(-0.38, 0.38, 11)) / 11) % 1
    tone, hard = rng.random(11), rng.random(11)
    index = np.searchsorted(np.sort(edges), y) % 11
    away = np.abs((y[..., None] - edges + 0.5) % 1 - 0.5).min(-1)
    joint = step(0.0, 0.012, away)
    lines = norm(perlin(3, 64, 374, X, y) + 0.8 * perlin(5, 128, 375, X, y))
    pits = norm(fbm(14, 30, 376, 4))
    face = norm(fbm(5, 4, 377, 4))
    down = norm(fbm(26, 3, 378, 3))  # where water has run down
    h = norm((0.30 + hard[index] * 0.34 + lines * 0.20 + pits * 0.16 + face * 0.16) * (0.35 + 0.65 * joint) - 0.10 * step(0.62, 0.9, down))
    t = np.clip(tone[index] * 0.55 + lines * 0.25 + face * 0.25, 0, 1) * (0.55 + 0.45 * joint)
    c = ramp(t, (0.0, "#5b2f28"), (0.35, "#9a5540"), (0.65, "#c07a56"), (1.0, "#e4b58a"))
    return c * (0.80 + 0.32 * h)[..., None], h, 0.93 - 0.05 * h, 0 * h, 7


def snow():
    """Soft drifts with small hollows and a grain of crystals."""
    soft = norm(fbm(4, 4, 321, 3))
    drift = norm(fbm(5, 11, 322, 3, x=(X + fbm(3, 3, 323, 2) * 0.10) % 1))
    grain = norm(fbm(80, 80, 324, 2))
    p1, _, pid = worley(30, 325)
    glint = step(0.16, 0.05, p1) * (pid > 0.90)
    h = norm(soft * 0.45 + drift * 0.42 + grain * 0.10 + glint * 0.20)
    c = ramp(h, (0.0, "#c4d2e6"), (0.5, "#e6edf6"), (1.0, "#ffffff"))
    return c, h, 0.8 - 0.1 * h, 0 * h, 3


def ice():
    """Old blue ice: layers with bubbles, long cracks, polished in between."""
    wx, wy = fbm(4, 4, 331, 4) * 0.07, fbm(4, 4, 332, 4) * 0.07
    d1, d2, cid = worley(4, 333, (X + wx) % 1, (Y + wy) % 1)
    crack = step(0.035, 0.0, d2 - d1)
    e1, e2, _ = worley(11, 334, (X + wx * 0.6) % 1, (Y + wy * 0.6) % 1)
    hair = step(0.030, 0.0, e2 - e1) * step(0.42, 0.62, norm(fbm(4, 4, 335, 3)))
    layers = norm(np.sin((Y * 9 + fbm(3, 3, 336, 4) * 0.9) * 2 * np.pi) + 0.8 * fbm(3, 22, 337, 3))
    cloud = norm(fbm(6, 6, 338, 5))
    h = norm(layers * 0.40 + cloud * 0.35 + cid * 0.25 + crack * 0.30 + hair * 0.16)
    c = ramp(h, (0.05, "#3f7fae"), (0.4, "#79b6d8"), (0.75, "#b4dcee"), (1.0, "#f2fbff"))
    return c, h, 0.25 + 0.3 * cloud, 0 * h, 5


def ash():
    """Loose black ash with cinders of several sizes."""
    broad = norm(fbm(5, 5, 341, 5))
    grain = norm(fbm(60, 60, 342, 3, 0.6))
    d1, _, cid = worley(17, 343, (X + fbm(8, 8, 345, 2) * 0.02) % 1, Y)
    e1, _, eid = worley(38, 344)
    lumps = step(1.0, 0.35, d1 / (0.16 + 0.26 * cid)) * (cid > 0.62)
    small = step(1.0, 0.3, e1 / (0.2 + 0.25 * eid)) * (eid > 0.70)
    h = norm(broad * 0.42 + grain * 0.24 + lumps * 0.40 + small * 0.22)
    c = ramp(h, (0.0, "#1d1a20"), (0.5, "#4a444c"), (0.95, "#8d858c"))
    return c, h, 0.95 - 0.1 * h, 0 * h, 7


def crust():
    """Cooled lava: ropy plates with open cracks between them. Where the height is low it can glow, see land.gdshaderinc."""
    wx, wy = fbm(5, 5, 351, 4) * 0.05, fbm(5, 5, 352, 4) * 0.05
    d1, d2, cid = worley(5, 358, (X + wx) % 1, (Y + wy) % 1)
    e1, e2, eid = worley(13, 354, (X + wx) % 1, (Y + wy) % 1)
    gap = d2 - d1
    open_ = np.minimum(step(0.0, 0.17, gap), 0.35 + 0.65 * step(0.0, 0.12, e2 - e1))
    ropes = 0.5 + 0.5 * np.sin((d1 * 9 + fbm(6, 6, 355, 3) * 1.6) * 2 * np.pi)
    grain = norm(fbm(34, 34, 356, 4))
    h = norm(open_ * (0.55 + ropes * 0.16 + grain * 0.16 + cid * 0.12))
    c = ramp(h, (0.0, "#141014"), (0.5, "#3a3338"), (1.0, "#7a7076"))
    return c, h, 0.75 + 0.1 * grain, 0 * h, 7


def basalt():
    """Columns seen from the side: upright joints, each column with its own shade and breaks across."""
    count = 7
    bend = fbm(2, 3, 361, 3) * 0.014
    rng = np.random.default_rng(362)
    edges = (np.arange(count) + rng.uniform(-0.22, 0.22, count)) / count
    tone = rng.random(count)
    x = (X + bend) % 1
    away = np.abs((x[..., None] - edges + 0.5) % 1 - 0.5)
    joint = step(0.0, 0.012, away.min(-1))
    column = (np.searchsorted(np.sort(edges % 1), x) % count).astype(int)
    shift = rng.random(count)[column]
    across = (Y * 4 + shift + fbm(8, 5, 363, 2) * 0.06) % 1
    breaks = step(0.0, 0.030, np.minimum(across, 1 - across))
    grain = norm(fbm(24, 24, 364, 5, 0.6))
    face = norm(fbm(9, 3, 365, 3))
    h = norm((0.45 + tone[column] * 0.20 + face * 0.18 + grain * 0.22) * (0.62 + 0.38 * joint) * (0.84 + 0.16 * breaks))
    c = ramp(h, (0.0, "#2a262e"), (0.45, "#4b454f"), (0.8, "#736b76"), (1.0, "#a39ba4"))
    return c, h, 0.86 - 0.1 * h, 0 * h, 7


def mix_(a, b, t):
    return a + (b - a) * t


GROUNDS = [sand, clay, strata, snow, ice, ash, crust, basalt]

LAYERS = [timber, ashlar, slate, forged]
SURFACES = [grass, moss, dirt, rock, stone_block, wood_planks, bark, leaves, crystal, fabric, metal, reefsand, reefrock, mycel, karst]
SURFACES = [grass, moss, dirt, rock, stone_block, wood_planks, bark, leaves, crystal, fabric, metal]
SURFACES += [savanna, salt, bone]
GROUND = [savanna, salt]  # only for the land shader, which needs no orm

IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=2
compress/high_quality=false
compress/normal_map={normal}
mipmaps/generate=true
detect_3d/compress_to=0
"""


IMPORT_ARRAY = """[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"

[params]

compress/mode=2
compress/high_quality={fine}
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
slices/horizontal=1
slices/vertical={layers}
"""


def save(name, kind, rgb):
    path = OUT / f"{name}_{kind}.png"
    Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8)).save(path)
    meta = path.with_suffix(".png.import")
    if not meta.exists():
        meta.write_text(IMPORT.format(normal=1 if kind == "normal" else 2))


def maps(surface):
    """(albedo, height, normal, ambient occlusion, roughness, metallic) of one surface."""
    albedo, h, rough, metal_map, strength = surface()
    h = norm(h)
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.stack([-dx, dy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    ao = np.clip(1 - np.clip(blur(h, 7) - h, 0, 1) * 1.8 - np.clip(blur(h, 2) - h, 0, 1) * 1.2, 0, 1)
    return albedo, h, n, ao, np.clip(rough, 0, 1) * np.ones_like(h), metal_map * np.ones_like(h)


def build(index):
    surface = SURFACES[index]
    albedo, h, n, ao, rough, metal_map = maps(surface)
    save(surface.__name__, "albedo", np.dstack([albedo, h]))
    save(surface.__name__, "normal", n * 0.5 + 0.5)
    if surface not in GROUND:
        save(surface.__name__, "orm", np.stack([ao, rough, metal_map], -1))
    return surface.__name__


def build_ground(index):
    surface = GROUNDS[index]
    albedo, h, n, *_ = maps(surface)
    save(surface.__name__, "albedo", np.dstack([albedo, h]))
    save(surface.__name__, "normal", n * 0.5 + 0.5)
    return surface.__name__


def build_layers():
    """The building parts: all layers in two pictures."""
    albedos, details = [], []
    for layer in LAYERS:
        albedo, h, n, ao, rough, _ = maps(layer)
        albedos.append(np.dstack([albedo, h]))
        details.append(np.dstack([n[..., 0] * 0.5 + 0.5, n[..., 1] * 0.5 + 0.5, rough, ao]))
    for kind, layers in (("albedo", albedos), ("detail", details)):
        path = OUT / f"build_{kind}.png"
        Image.fromarray((np.clip(np.concatenate(layers), 0, 1) * 255 + 0.5).astype(np.uint8)).save(path)
        meta = path.with_suffix(".png.import")
        if not meta.exists():
            meta.write_text(IMPORT_ARRAY.format(fine="true" if kind == "detail" else "false", layers=len(LAYERS)))


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    wanted = [i for i, s in enumerate(SURFACES) if len(sys.argv) < 2 or s.__name__ in sys.argv[1:]]
    with ProcessPoolExecutor(max_workers=6) as pool:
        print("made:", ", ".join(pool.map(build, wanted)))
        print("made:", ", ".join(pool.map(build_ground, [i for i, s in enumerate(GROUNDS) if len(sys.argv) < 2 or s.__name__ in sys.argv[1:]])))
    if len(sys.argv) < 2 or "build" in sys.argv[1:]:
        build_layers()
        print("made: build (%s)" % ", ".join(layer.__name__ for layer in LAYERS))
