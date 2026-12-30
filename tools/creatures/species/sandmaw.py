"""Sandmaw, the Dune That Hunts: a burrowing eel in plates of baked sand, with sails and a mouth of three parts.
A boss: no saddle. It lies stretched along Y around z = 0; the game bends its spine along a curve (scripts/bosses/spine_rig.gd),
so the bones s1..s18 are a row from the head to the tail, 0.62 m apart."""
from kit import *
from riftclaw import lit, chip, limb, shard, blade, kit_bm

STEP, COUNT, FRONT = .62, 18, 1.0
SAND, PALE, DEEP, DUSK = '#a8703c', '#f6dfae', '#4a2b2c', '#2a1a28'
TEAL, CORAL, GUM = '#1f8f93', '#f07a4c', '#5b1f3c'
CYAN = '#5ff3ea'
RS = [(-10.4, .03), (-9.6, .12), (-8.2, .30), (-6.4, .55), (-4.4, .80), (-2.4, .98), (-.9, 1.02), (.2, .92), (1.0, .80)]
def rad(y): return float(np.interp(y, [q[0] for q in RS], [q[1] for q in RS]))
def off(a): a = math.radians(a); return V(math.sin(a), 0, math.cos(a))          # 0 = up, 90 = right, 180 = down
def around(m, a): return m.turn('y', a)


def jaw(k, turn, bone):
    """One of the three parts of the mouth: modelled pointing up from the axis, then turned around it."""
    hinge = V(0, .95, .56)
    put = lambda m: around(m, turn)
    # The shell: three overlapping plates with a hooked beak at the end.
    spine = [(0, .70, .80), (0, 1.25, 1.02), (0, 1.95, .98), (0, 2.65, .66), (0, 3.10, .16)]
    c = curve(spine, 14); v, cols = [], []
    n = 9
    for i, p in enumerate(c):
        t = i / 13; half = np.interp(t, [0, .2, .5, .8, 1], [.80, .98, .86, .50, .04])
        for j in range(n):
            x = (j / (n - 1)) * 2 - 1
            z = p[2] - (abs(x) ** 2.1) * half * .78
            v.append((x * half, p[1] - abs(x) * .16 * (1 - t), z + (.05 if j == n // 2 else 0)))
    P = np.array(v).reshape(14, n, 3); nor = np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0)); nor /= np.maximum(np.linalg.norm(nor, axis=2), 1e-6)[:, :, None]
    if nor[4, n // 2, 2] < 0: nor = -nor
    inner = [tuple(q) for q in (P - nor * np.linspace(.13, .04, 14)[:, None, None]).reshape(-1, 3)]
    N = len(v); f = []
    for i in range(13):
        for j in range(n - 1):
            a, b = i * n + j, (i + 1) * n + j
            f += [(a, a + 1, b + 1, b), (N + a, N + b, N + b + 1, N + a + 1)]
    rim = [j for j in range(n)] + [i * n + n - 1 for i in range(1, 14)] + [13 * n + j for j in range(n - 2, -1, -1)] + [i * n for i in range(12, 0, -1)]
    for i in range(len(rim)):
        a, b = rim[i], rim[(i + 1) % len(rim)]; f.append((b, a, a + N, b + N))
    shell = kit_bm(M(v + inner, f))
    idx = np.arange(len(shell.v))
    col = np.where((idx < N)[:, None], mix(SAND, PALE, smooth(.4, 2.9, shell.v[:, 1])), rgb(GUM))
    k.add(put(shell), col, 'chitin', bone, smooth=35)
    # Plates on top of it, like roof tiles, and a keel of thorns.
    for i, (y, z, w, l) in enumerate(((.62, .93, 1.05, 1.05), (1.25, 1.10, .92, .98), (1.86, 1.08, .70, .86), (2.40, .86, .46, .72))):
        for sx in (-1, 0, 1):
            at = V(sx * w * .56, y - abs(sx) * .10, z - abs(sx) * .24)
            up = V(sx * .62, -.05, .9)
            k.add(put(shard(at, (sx * .10, 1, -.16 - .12 * i), up, l * (1 if sx == 0 else .86), w * .74, .17, 40 + i * 5 + sx, .02, 1.0, .12)), lit(DEEP, SAND, -.9, .5), 'chitin', bone, vary=.12)
        k.add(put(cone((0, y + .34, z - .10), (0, y - .06, z + .58 - i * .07), .13 - .014 * i, (0, .05, .02), 6, 6)), along(put(M([(0, y + .3, z + .1)], [])).v[0], put(M([(0, y, z + .5)], [])).v[0], (0, DEEP), (.5, SAND), (1, PALE)), 'bone', bone)
    k.add(put(blade([(0, 2.72, .66), (0, 3.18, .34), (0, 3.36, -.12)], [.20, .15, .02], [.15, .10, .01], (1, 0, 0), 9)), along(put(M([(0, 2.7, .66)], [])).v[0], put(M([(0, 3.36, -.1)], [])).v[0], (0, SAND), (.6, PALE), (1, '#fff6dc')), 'claw', bone)
    # Gums and two rows of crystal teeth along each edge, pointing into the mouth.
    r = np.random.default_rng(int(turn) + 207)
    for sx in (-1, 1):
        edge = [V(sx * np.interp(t, [0, .2, .5, .8, 1], [.80, .98, .86, .50, .06]) * .80, np.interp(t, [0, 1], [.95, 2.95]), np.interp(t, [0, .3, .6, .85, 1], [.14, .20, .27, .27, .10])) for t in np.linspace(0, 1, 9)]
        k.add(put(tube(edge, [.10, .13, .13, .12, .11, .10, .09, .07, .04], 7, 18)), '#8a2f4e', 'skin', bone)
        for i in range(8):
            t = (i + .4) / 8; p = curve(edge, 40)[int(t * 39)]
            size = .52 * (1 - .45 * t) * (1.25 if i % 3 == 1 else .8)
            way = V(-sx * .55, .28, -.80)
            k.add(put(crystal(p, way + r.uniform(-.12, .12, 3), size, size * .17, 6, .55, .9)), mix('#1b8f9a', '#d9fffb', np.array([0] * 6 + [.55] * 6 + [1.])), 'crystal', bone, glow=np.array([.10] * 6 + [.35] * 6 + [.8]))
    for i in range(5):
        k.add(put(crystal((0, 1.15 + i * .36, .72 + (.06 if i < 3 else -.10 * (i - 2))), (r.uniform(-.1, .1), .3, -1), .34 - .03 * i, .055, 6, .6, .9)), '#7ff5ee', 'crystal', bone, glow=.35)


def build(k):
    k.texture = 2048; k.view = 'right'; k.zoom = 1.5
    k.preview = {'s%d' % i: (a, 0, 0) for i, a in {2: 16, 3: 18, 4: 14, 5: 6, 6: -10, 7: -20, 8: -24, 9: -22, 10: -12}.items()}
    k.preview['s1'] = (10, 0, 0); k.preview.update(maw_t=(34, 0, 0), maw_l=(-17, 0, 29), maw_r=(-17, 0, -29), hood1_l_a=(0, 14, 0), hood1_r_a=(0, -14, 0))
    k.preview_low, k.preview_from = 1.0, -5.5
    large(1.6)
    k.bone('root', (0, 0, 0)); k.bone('body', (0, FRONT, 0), 'root', (0, FRONT - .05, 0))
    row = ['s%d' % (i + 1) for i in range(COUNT)]
    k.chain(row, [V(0, FRONT - i * STEP, 0) for i in range(COUNT + 1)], 'body')
    k.bone('head', (0, FRONT, 0), 's1', (0, 1.6, 0))
    k.bone('maw_t', (0, .95, .56), 'head', (0, 3.0, .5))
    for side, turn in (('l', -120), ('r', 120)):
        p = around(M([(0, .95, .56), (0, 3.0, .5)], []), turn).v
        k.bones['maw_' + side] = dict(at=p[0], parent='head', tail=p[1], radius=0.0)
    for i, (y, w) in enumerate(((-.55, 3.3), (-3.1, 1.9))):
        s = 's%d' % (1 + int(round((FRONT - y) / STEP)))
        k.bone('hood%d_l_a' % (i + 1), (-rad(y) * .8, y, .12), s, (-rad(y) - w * .45, y, .2))
        k.bone('hood%d_l_b' % (i + 1), (-rad(y) - w * .45, y - .12, .2), 'hood%d_l_a' % (i + 1), (-rad(y) - w, y - .5, .1))
    def bone_at(y): return row[int(np.clip(round((FRONT - y) / STEP - .5), 0, COUNT - 1))]
    def near(y): i = int(np.clip((FRONT - y) / STEP - .5, 0, COUNT - 2)); return row[i:i + 2]

    # What is under the plates: dark hide, with amber heat in the gaps.
    ys = np.linspace(1.05, -10.35, 60)
    k.add(tube([(0, y, 0) for y in ys], [rad(y) * .86 for y in ys], 14, 60), lambda v, n: mix(DEEP, DUSK, smooth(-.4, .6, n[:, 2])), 'skin', row, power=6)
    r = np.random.default_rng(3)
    # Rings of plates, each over the next one. Broad and high on the back, small below.
    for j in range(COUNT)[::-1]:
        y = FRONT - .05 - j * STEP; R = rad(y - .3); b = row[j]
        if R < .10: continue
        ln = STEP * 1.62
        for a, w in ((0, 1.02), (46, .86), (-46, .86), (92, .84), (-92, .84), (136, .74), (-136, .74), (180, .80)):
            d = off(a); up = abs(a) < 100
            at = V(0, y, 0) + d * R * .90
            m = shard(at, V(0, -1, 0) + d * .20, d, ln * (1.10 if a == 0 else 1.0) * r.uniform(.94, 1.06), R * w * 1.02, (.20 if up else .12) * min(1, R / .7 + .2), j * 9 + a, .022 * min(1, R + .2), 1.0, .16)
            edge = (m.v - at) @ unit(V(0, -1, 0) + d * .2) / ln
            c = mix(mix(DEEP, SAND, smooth(-.05, .30, edge)), PALE, smooth(.62, 1.02, edge) * .85)
            if not up: c = mix(c, '#e6cfa2', .45)
            k.add(m, c * r.uniform(.88, 1.12), 'chitin', b)
        if j < COUNT - 1: # the glowing seam between two rings
            q = y - STEP * .98
            k.add(ring((0, q, 0), (0, 1, 0), rad(q) * .885, .030 * min(1, R + .1), 20, 5), '#ffb14a', 'glow', near(q), glow=.55, group='seams')
        for sx in (-1, 1): # side thorns
            if 2 < j < 16:
                p = V(0, y - .10, 0) + off(sx * 70) * R * 1.02
                k.add(cone(p, p + (off(sx * 74) * .62 + V(0, -.55, 0)) * R * .72, R * .14, (0, 0, .03), 6, 6), along(p, p + off(sx * 74) * R * .5 + V(0, -.4, 0) * R, (0, DEEP), (.6, SAND), (1, PALE)), 'bone', b)

    # The sail on its back: long bent rays with a skin between them, torn at the edge.
    def height(j): return float(np.interp(j, [0, 1, 3, 5, 7, 8, 10, 12, 15, 17], [.55, 1.15, 1.95, 1.75, .95, .85, 1.35, 1.15, .60, .20]))
    rays = []
    for j in range(COUNT):
        y = FRONT - .32 - j * STEP; R = rad(y); h = height(j)
        ray = [V(0, y, R * .92), V(0, y - h * .20, R + h * .45), V(0, y - h * .62, R + h * .85), V(0, y - h * 1.05, R + h)]
        rays.append(ray)
        k.add(tube(ray, [.075 * (.5 + R * .5), .055 * (.5 + R * .5), .035, .008], 6, 9), along(ray[0], ray[-1], (0, DEEP), (.5, SAND), (1, PALE)), 'bone', row[j], smooth=True)
    for j in range(COUNT - 1):
        a, b = rays[j], rays[j + 1]
        A, B = curve(a, 12)[:11], curve(b, 12)[:11]
        dip = (A + B) / 2 - V(0, 0, 1) * np.linspace(0, .26 * height(j), 11)[:, None] + V(0, .10, 0) * np.linspace(0, 1, 11)[:, None]
        m = sheet([A, dip, B], 4, 9)
        k.add(m, mix(mix(DUSK, TEAL, smooth(.0, .35, m.t)), CORAL, smooth(.55, 1.0, m.t)), 'membrane', [row[j], row[j + 1]], glow=smooth(.35, 1.0, m.t) * .30, power=5)

    # The hood: two great sails behind the head, and smaller ones further back.
    for i, (y, w, l) in enumerate(((-.55, 3.3, 1.15), (-3.1, 1.9, .85))):
        R = rad(y); a_, b_ = 'hood%d_l_a' % (i + 1), 'hood%d_l_b' % (i + 1)
        root = V(-R * .80, y, .12); fingers = []
        for q, (ang, ln, lift) in enumerate(((68, .92, .30), (92, 1.08, .34), (116, 1.05, .22), (142, .86, .04), (166, .62, -.12))):
            aa = math.radians(ang); way = V(-math.sin(aa), math.cos(aa), 0)
            tip = root + way * w * ln + V(0, -.25 * w * ln, lift)
            ray = [root + V(0, .16 - q * .09, 0), root + way * w * ln * .42 + V(0, 0, lift * .8 + .10), root + way * w * ln * .78 + V(0, -.10 * w, lift + .06), tip]
            fingers.append(ray)
            k.add(tube(ray, [.10 * l, .068 * l, .040 * l, .010], 6, 10), along(ray[0], tip, (0, DEEP), (.45, SAND), (1, PALE)), 'bone', [a_, b_], smooth=True, mirror=True, power=6)
        for A, B in zip(fingers[:-1], fingers[1:]):
            A, B = curve(A, 12), curve(B, 12); t = np.linspace(0, 1, 12)[:, None]
            dip = (A + B) / 2 * (1 - .16 * t) + root * .16 * t - V(0, 0, .05) * t
            m = sheet([A[:11], dip[:11], B[:11]], 4, 9)
            k.add(m, mix(mix(DUSK, TEAL, smooth(.05, .40, m.t)), CORAL, smooth(.58, 1.0, m.t)), 'membrane', [a_, b_], glow=smooth(.3, 1.0, m.t) * .32, mirror=True, power=6)
        k.add(shard(root + V(.10, .42, .10), (-.55, -.75, .1), (-.5, 0, .9), 1.15 * l, .62 * l, .18, 71 + i, .02), lit(DEEP, SAND, -.6, .7), 'chitin', a_, mirror=True)

    # The head: collar, eyes, the three jaws, and the light in its throat.
    for a in range(0, 360, 40):
        d = off(a + 20); at = V(0, .62, 0) + d * .74
        k.add(shard(at, V(0, -1, 0) + d * .42, d, 1.05, .62, .20, 200 + a, .022, 1.1, .10), lambda v, n, at=at: mix(SAND, PALE, smooth(.4, 1.1, np.linalg.norm(v - at, axis=1))), 'chitin', 'head', vary=.10)
    k.add(tube([(0, .55, 0), (0, .95, 0), (0, 1.25, 0)], [.70, .80, .74], 16, 6, cap=False), GUM, 'skin', 'head', smooth=True)
    for i, (rr, y) in enumerate(((.66, 1.16), (.52, .98), (.40, .80))):
        k.add(ring((0, y, 0), (0, 1, 0), rr, .075, 20, 6), '#a63a56', 'skin', 'head')
        for a in range(0, 360, 30):
            d = off(a + 15 * i)
            k.add(crystal(V(0, y, 0) + d * rr, -d + V(0, .55, 0), .20, .034, 5, .6, .9), '#bafff8', 'crystal', 'head', glow=.4)
    k.add(ball((0, .74, 0), (.46, .30, .46), 3), CYAN, 'glow', 'head', glow=1.0, group='weak')
    for a in range(0, 360, 60):
        d = off(a)
        k.add(tube([V(0, .80, 0) + d * .20, V(0, .98, 0) + d * .42, V(0, 1.20, 0) + d * .60, V(0, 1.55, 0) + d * .58], [.05, .045, .03, .008], 5, 9), CYAN, 'glow', 'head', glow=.9, group='weak')
    for t, bone in ((0, 'maw_t'), (-120, 'maw_l'), (120, 'maw_r')): jaw(k, t, bone)
    for sx, up in ((-1, 0), ):
        for i, (a, y, s) in enumerate(((56, .72, .135), (76, .55, .105), (40, .50, .085))):
            d = off(-a); at = V(0, y, 0) + d * .95
            o = unit(d + V(0, .45, 0)); fr = frame(at, o, (0, 1, 0))
            k.add(ball((0, 0, -.03), (s * .95, s * 1.7, s * .85), 3).at(fr), '#ffb02e', 'eye', 'head', glow=.55, mirror=True, group='eyes')
            k.add(ball((0, .0, -.03 + s * .22), (s * .24, s * 1.40, s * .80), 3).at(fr), '#170a12', 'eye', 'head', mirror=True, group='eyes')
            for q in (-1, 1): # heavy lids
                k.add(shard(at + fr[:3, 0] * q * s * 1.15 - fr[:3, 1] * s * 2.0 - o * .05, fr[:3, 1], o + fr[:3, 0] * q * .5, s * 4.1, s * 1.5, s * 1.1, 90 + i * 2 + q, .012, 1.0, .1), lit(DUSK, SAND, -.5, .9), 'chitin', 'head', mirror=True)
    k.bone('mouth', (0, 1.8, 0), 'head'); k.bone('top', (0, .4, 1.6), 'head')
