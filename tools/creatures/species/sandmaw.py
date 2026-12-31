"""Sandmaw, the Dune That Hunts: a burrowing eel in plates of baked sand, with sails and a mouth of three parts.
A boss: no saddle. It lies stretched along Y around z = 0; the game bends its spine along a curve (scripts/bosses/spine_rig.gd),
so the bones s1..s18 are a row from the head to the tail, 0.62 m apart. Own meshes: weak (the light in its throat), seams, eyes, membrane."""
from sculpt import *
import sculpt
from rimehorn import giant, solid, bent, shard

STEP, COUNT, FRONT = .62, 18, 1.0
BACK0, BACK1, SAND0, SAND1, PALE, CREAMS = '#5b3340', '#9a5c45', '#b87a4c', '#e2aa6c', '#f5d9a6', '#fff0cf'
HIDE0, HIDE1 = '#3a2136', '#6b3a4c'
TEAL0, TEAL1, CORAL, ROSE = '#3a2c4c', '#2aa39c', '#f58a5c', '#ffd0a0'
GUM0, GUM1, GUM2 = '#4a1632', '#9c3450', '#d86a6c'
CYAN = '#5ff3ea'
RS = [(-10.4, .03), (-9.6, .12), (-8.2, .30), (-6.4, .55), (-4.4, .80), (-2.4, .98), (-.9, 1.02), (.2, .92), (1.0, .80)]
def rad(y): return float(np.interp(y, [q[0] for q in RS], [q[1] for q in RS]))
def off(a): a = math.radians(a); return V(math.sin(a), 0, math.cos(a))          # 0 = up, 90 = right, 180 = down

def scute(y0, L, a, half, thick, seed=0, lift=(-.10, .10), point=.35, ridge=.0, nu=4, nv=3, waist=.86):
    """Plate that lies around the body like a scale: from y0 to the tail, `half` degrees to both sides of the angle a. M.t 0..1 along it."""
    r = np.random.default_rng(int(seed)); out, inn, ts = [], [], []
    for j in range(nv + 1):
        t = j / nv
        for i in range(nu + 1):
            u = i / nu * 2 - 1; y = y0 - L * t * (1 - point * abs(u) ** 1.4 * (.3 + .7 * t)) + r.uniform(-.02, .02) * (t > 0); R = rad(y)
            w = half * (waist + (1 - waist) * math.sin(math.pi * min(1, .15 + t * .75))); q = R * (1 + lift[0] + (lift[1] - lift[0]) * t ** .8 + ridge * (1 - abs(u)) * (.4 + .6 * t)) + r.uniform(-.012, .012); d = off(a + u * w)
            out.append(V(0, y, 0) + d * q); inn.append(V(0, y + thick * .25 * (t == 1), 0) + d * (q - thick * min(1, R + .15) * (.4 + .6 * t))); ts.append(t)
    n = nu + 1; N = len(out); f = []
    for j in range(nv):
        for i in range(nu): b = j * n + i; f += [(b, b + 1, b + n + 1, b + n), (N + b, N + b + n, N + b + n + 1, N + b + 1)]
    rim = list(range(n)) + [j * n + nu for j in range(1, nv + 1)] + [nv * n + i for i in range(nu - 1, -1, -1)] + [j * n for j in range(nv - 1, 0, -1)]
    for i in range(len(rim)): b, c = rim[i], rim[(i + 1) % len(rim)]; f.append((b, c, c + N, b + N))
    m = M(out + inn, f); m.t = np.array(ts + [-.2] * N); return solid(m)

def web(k, A, B, dip, bones, colors, tear=.0, power=5, mirror=False, n=8):
    """Skin between two rays, with a hollow edge and veins of its own."""
    m = sheet([A, dip, B], 4, n); c = np.tile(np.linspace(-1, 1, 5), n + 1); sculpt._place(m, m.t.copy(), c)
    k.add(m, mix(mix(mix(colors[0], colors[1], smooth(.04, .42, m.t)), colors[2], smooth(.50, .88, m.t)), colors[3], smooth(.88, 1.0, m.t) * .8), 'fin', bones, glow=.02 + smooth(.35, 1.0, m.t) * .26, mirror=mirror, power=power, group='membrane', smooth=True)


def jaw(k, turn, bone):
    """One of the three parts of the mouth: modelled pointing up from the axis, then turned around it."""
    def put(m): o = m.turn('y', turn); return o
    def pt(*p): return M([p], []).turn('y', turn).v[0]
    r = np.random.default_rng(int(turn) + 207)
    c = curve([(0, .70, .80), (0, 1.25, 1.02), (0, 1.95, 1.00), (0, 2.65, .70), (0, 3.12, .18)], 10); n = 9; half_ = lambda t: np.interp(t, [0, .2, .5, .8, 1], [.80, 1.0, .88, .52, .05]); v = []
    for i, p in enumerate(c):
        t = i / 9
        for j in range(n): x = j / (n - 1) * 2 - 1; v.append((x * half_(t), p[1] - abs(x) * .16 * (1 - t), p[2] - abs(x) ** 2.1 * half_(t) * .78 + (.05 if j == n // 2 else 0)))
    P = np.array(v).reshape(10, n, 3); nor = np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0)); nor /= np.maximum(np.linalg.norm(nor, axis=2), 1e-6)[:, :, None]; nor = -nor if nor[4, n // 2, 2] < 0 else nor
    inner = (P - nor * np.linspace(.17, .06, 10)[:, None, None]).reshape(-1, 3); N = len(v); f, g = [], []
    for i in range(9):
        for j in range(n - 1): a, b = i * n + j, (i + 1) * n + j; f.append((a, a + 1, b + 1, b)); g.append((a, b, b + 1, a + 1))
    rim = list(range(n)) + [i * n + n - 1 for i in range(1, 10)] + [9 * n + j for j in range(n - 2, -1, -1)] + [i * n for i in range(8, 0, -1)]
    for i in range(len(rim)): a, b = rim[i], rim[(i + 1) % len(rim)]; f.append((b, a, a + N, b + N))
    shell = solid(M(v + list(inner), f + [tuple(N + a for a in q) for q in g])); idx = np.arange(len(shell.v)) < N
    k.add(put(shell), np.where(idx[:, None], mix(HIDE1, SAND0, smooth(.6, 1.8, shell.v[:, 1])), mix(GUM1, GUM0, smooth(.9, 2.6, shell.v[:, 1]))), 'slate', bone, smooth=False)
    # Plates like roof tiles, a crest of thorns, a hooked beak
    for i, (y, z, w, L) in enumerate(((.60, .98, 1.30, 1.25), (1.30, 1.15, 1.14, 1.15), (1.98, 1.10, .86, 1.02))):
        for sx in (-1, 1): m = shard((sx * w * .56, y - .10, z - .30), (sx * .06, 1, -.20 - .14 * i), (sx * .80, -.05, .8), L * .92, w * .80, .26, 40 + i * 5 + sx, .03, 1.0, .20); k.add(put(m), np.clip(mix(mix(BACK0, SAND0, smooth(.05, .40, m.t)), PALE, .85 * smooth(.45, .95, m.t)) * r.uniform(.92, 1.08), 0, 1), 'slate', bone, smooth=False)
        m = shard((0, y, z), (0, 1, -.13 - .17 * i), (0, 0, 1), L * 1.05, w * .82, .32, 60 + i, .035, 1.0, .16); k.add(put(m), mix(mix(HIDE1, BACK0, smooth(0, .4, m.t)), SAND0, smooth(.65, 1, m.t)), 'slate', bone, smooth=False)
        t = bent([(0, y + .42, z + .02), (0, y + .20, z + .46 - i * .05), (0, y - .22, z + .84 - i * .12)], [.17 - .02 * i, .12, .012], 6, 5, 1, (0, 1, 0), .06, i); k.add(put(t), mix(mix(BACK0, SAND1, smooth(0, .5, t.t)), CREAMS, smooth(.55, 1, t.t)), 'horn2', bone, smooth=False)
    t = bent([(0, 2.45, .84), (0, 2.98, .62), (0, 3.36, .20), (0, 3.44, -.24)], [.27, .22, .14, .012], 7, 7, 1, (1, 0, 0), .05, 9); k.add(put(t), mix(mix(SAND1, PALE, smooth(0, .4, t.t)), CREAMS, smooth(.5, 1, t.t)), 'horn2', bone, smooth=False)
    # Gums, ridges of the palate, and long curved teeth: ivory below, glass at the point
    for sx in (-1, 1):
        ts = np.linspace(0, 1, 9); edge = [V(sx * half_(t) * .82, .95 + 2.0 * t, np.interp(t, [0, .3, .6, .85, 1], [.12, .18, .25, .25, .08])) for t in ts]
        g_ = tube(edge, [.12, .16, .17, .16, .15, .13, .11, .08, .04], 8, 16); k.add(put(g_), mix(GUM1, GUM2, .5 + .5 * np.sin(g_.t * 40) * .5), 'smooth', bone, smooth=True)
        C = curve(edge, 41)
        for i in range(7):
            p = C[int(1 + i * 5.7)]; s = (.42, .68, .50, .62, .42, .46, .30)[i]; w = unit(V(-sx * .50, .16, -.86) + r.uniform(-.08, .08, 3)); b = p - w * .06
            t = bent([b, b + w * s * .55 + V(sx * .05, .03, 0), b + w * s + V(-sx * .06, -.05, 0)], [s * .20, s * .155, .008], 6, 5, 1, (0, 1, 0), .06, i); k.add(put(t), mix(mix('#c99a80', CREAMS, smooth(0, .35, t.t)), '#a8fbf4', smooth(.45, .95, t.t)), 'horn2', bone, smooth=False, glow=.35 * smooth(.45, 1, t.t))
    for i in range(5):
        y = 1.10 + i * .34; w, z = float(half_((y - .8) / 2.3)) * .62, float(np.interp(y, [1.1, 1.9, 2.5], [.84, .80, .58])); q = tube([(-w, y - .05, z - .30 * w), (0, y + .08, z), (w, y - .05, z - .30 * w)], [.03, .075, .03], 6, 7); k.add(put(q), mix(GUM1, GUM2, .4), 'smooth', bone, smooth=True)


def build(k):
    giant(k, 2.4)
    k.preview = {'s%d' % i: (a, 0, 0) for i, a in {2: 16, 3: 18, 4: 14, 5: 6, 6: -10, 7: -20, 8: -24, 9: -22, 10: -12}.items()}
    k.preview['s1'] = (10, 0, 0); k.preview.update(maw_t=(34, 0, 0), maw_l=(-17, 0, 29), maw_r=(-17, 0, -29), hood1_l_a=(0, 14, 0), hood1_r_a=(0, -14, 0))
    k.preview_low, k.preview_from = 1.0, -5.5
    k.guide = dict(size=(720, 660), turn=34, high=4, at=(0, -1.2, 3.0), wide=10.5, lens=110)
    k.bone('root', (0, 0, 0)); k.bone('body', (0, FRONT, 0), 'root', (0, FRONT - .05, 0)); row = ['s%d' % (i + 1) for i in range(COUNT)]
    k.chain(row, [V(0, FRONT - i * STEP, 0) for i in range(COUNT + 1)], 'body'); k.bone('head', (0, FRONT, 0), 's1', (0, 1.6, 0)); k.bone('maw_t', (0, .95, .56), 'head', (0, 3.0, .5))
    for side, turn in (('l', -120), ('r', 120)):
        p = M([(0, .95, .56), (0, 3.0, .5)], []).turn('y', turn).v; k.bones['maw_' + side] = dict(at=p[0], parent='head', tail=p[1], radius=0.0)
    for i, (y, w) in enumerate(((-.55, 3.3), (-3.1, 1.9))):
        s = 's%d' % (1 + int(round((FRONT - y) / STEP))); k.bone('hood%d_l_a' % (i + 1), (-rad(y) * .8, y, .12), s, (-rad(y) - w * .45, y, .2)); k.bone('hood%d_l_b' % (i + 1), (-rad(y) - w * .45, y - .12, .2), 'hood%d_l_a' % (i + 1), (-rad(y) - w, y - .5, .1))
    def near(y): i = int(np.clip((FRONT - y) / STEP - .5, 0, COUNT - 2)); return row[i:i + 2]

    # Dark hide under the plates
    ys = np.linspace(.52, -10.35, 46); k.add(tube([(0, y, 0) for y in ys], [rad(y) * .90 for y in ys], 14, 46), lambda v, n: mix(HIDE0, HIDE1, smooth(-.5, .7, n[:, 2])), 'hide', row, power=6, smooth=True)
    # Armour: broad bands below, heavy plates on the flanks, a ridge above; each ring over the next one
    r = np.random.default_rng(3)
    for j in range(COUNT):
        y = FRONT - .02 - j * STEP; R = rad(y - .3); b = row[j]
        if R < .10: continue
        few = R < .4; tone = lambda: r.uniform(.90, 1.10)
        def plate_(m, lo, hi, end): k.add(m, np.clip(mix(mix(mix(HIDE0, lo, smooth(0, .25, m.t)), hi, smooth(.30, .80, m.t)), end, .75 * smooth(.80, 1.0, m.t)) * tone(), 0, 1), 'slate', b, smooth=False)
        plate_(scute(y, STEP * 1.55, 180, 62, .16, j, (-.08, .08), .22, .02, 6 if not few else 4, 3), SAND1, PALE, CREAMS)
        for sx in (-1, 1):
            plate_(scute(y + .06, STEP * 1.72, sx * 98, 36, .20, j + 40, (-.07, .16), .42, .05, 4 if not few else 2, 3), SAND0, SAND1, PALE)
            plate_(scute(y + .10, STEP * 1.78, sx * 47, 32, .22, j + 80, (-.06, .19), .45, .06, 4 if not few else 2, 3), BACK0, BACK1, SAND1)
            if 1 < j < 16:                                                                         # thorns along the flanks
                p = V(0, y - .22, 0) + off(sx * 72) * R * 1.06; q = off(sx * 78); L = R * (.95 if j % 2 == 0 else .62); m = bent([p - q * .08, p + q * L * .55 + V(0, -.18, .02) * L, p + q * L + V(0, -.75, .10) * L], [R * .19, R * .13, .008], 6, 5, 1, (0, 1, 0), .06, j); k.add(m, mix(mix(BACK0, SAND1, smooth(0, .5, m.t)), CREAMS, smooth(.55, 1, m.t)), 'horn2', b, smooth=False)
        plate_(scute(y + .13, STEP * 1.85, 0, 26, .26, j + 120, (-.04, .16), .55, .16, 4 if not few else 2, 3), HIDE1, BACK0, BACK1)
        if j < COUNT - 1: q = y - STEP * .98; k.add(ring((0, q, 0), (0, 1, 0), rad(q) * .945, .045 * min(1, R + .1), 18, 5), '#ffab3c', 'magma', near(q), glow=.55, group='seams', smooth=True)

    # The sail on its back: bent rays with a skin between them, hollow at the edge
    def height(j): return float(np.interp(j, [0, 1, 3, 5, 7, 8, 10, 12, 15, 17], [.55, 1.15, 1.95, 1.75, .95, .85, 1.35, 1.15, .60, .20]))
    rays = []; SAIL = (TEAL0, TEAL1, CORAL, ROSE)
    for j in range(COUNT):
        y = FRONT - .32 - j * STEP; R = rad(y); h = height(j); ray = [V(0, y, R * .92), V(0, y - h * .20, R + h * .45), V(0, y - h * .62, R + h * .85), V(0, y - h * 1.12, R + h * 1.02)]; rays.append(ray)
        m = bent(ray, [.115 * (.4 + R * .6), .080 * (.4 + R * .6), .048 * (.4 + R * .6), .008], 6, 7, 1.5, (0, 1, 0), .03, j); k.add(m, mix(mix(BACK0, SAND1, smooth(.05, .5, m.t)), CREAMS, smooth(.6, 1, m.t)), 'horn2', row[j], smooth=50)
    for j in range(COUNT - 1):
        A, B = curve(rays[j], 12)[:11], curve(rays[j + 1], 12)[:11]; dip = (A + B) / 2 - V(0, 0, 1) * np.linspace(0, .28 * height(j), 11)[:, None] + V(0, .10, 0) * np.linspace(0, 1, 11)[:, None]; web(k, A, B, dip, [row[j], row[j + 1]], SAIL)

    # The hood: two great sails behind the head, and smaller ones further back
    for i, (y, w, l) in enumerate(((-.55, 3.3, 1.15), (-3.1, 1.9, .85))):
        R = rad(y); a_, b_ = 'hood%d_l_a' % (i + 1), 'hood%d_l_b' % (i + 1); root = V(-R * .80, y, .12); fingers = []
        for q, (ang, ln, lift) in enumerate(((66, .92, .30), (91, 1.08, .34), (116, 1.05, .22), (142, .86, .04), (166, .62, -.12))):
            aa = math.radians(ang); way = V(-math.sin(aa), math.cos(aa), 0); tip = root + way * w * ln + V(0, -.25 * w * ln, lift); ray = [root + V(0, .18 - q * .10, 0), root + way * w * ln * .42 + V(0, 0, lift * .8 + .12), root + way * w * ln * .78 + V(0, -.10 * w, lift + .06), tip]; fingers.append(ray)
            m = bent(ray, [.16 * l, .115 * l, .066 * l, .010], 6, 9, 1, (0, 0, 1), .03, q); k.add(m, mix(mix(BACK0, SAND1, smooth(.03, .45, m.t)), CREAMS, smooth(.6, 1, m.t)), 'horn2', [a_, b_], smooth=50, mirror=True, power=6)
        for A, B in zip(fingers[:-1], fingers[1:]):
            A, B = curve(A, 12), curve(B, 12); t = np.linspace(0, 1, 12)[:, None]; dip = (A + B) / 2 * (1 - .18 * t) + root * .18 * t - V(0, 0, .07) * t; web(k, A[:11], B[:11], dip[:11], [a_, b_], SAIL, mirror=True, power=6)
        k.add(shard(root + V(.14, .55, .10), (-.60, -.75, .12), (-.5, 0, .9), 1.35 * l, .86 * l, .30, 71 + i, .035, 1, .2), lambda v, n: mix(mix(BACK0, BACK1, smooth(-.5, .4, n[:, 2])), SAND1, .6 * smooth(.5, 1, n[:, 2])), 'slate', a_, mirror=True, smooth=False)

    # The head: a collar of plates, the eyes, the three jaws, the light in its throat
    for a in range(0, 360, 45):
        d = off(a); m = shard(V(0, .78, 0) + d * .72, V(0, -1, 0) + d * .50, d, 1.35 if a % 90 else 1.55, .84, .30, 200 + a, .035, 1.1, .12); k.add(m, mix(mix(BACK0 if a in (0, 45, 315) else SAND0, BACK1 if a in (0, 45, 315) else SAND1, smooth(.15, .7, m.t)), SAND1 if a in (0, 45, 315) else CREAMS, .8 * smooth(.75, 1, m.t)), 'slate', 'head', smooth=False)
    k.add(tube([(0, .55, 0), (0, .95, 0), (0, 1.25, 0)], [.70, .82, .76], 16, 6, cap=False), GUM0, 'smooth', 'head', smooth=True)
    for i, (rr, y) in enumerate(((.68, 1.18), (.54, .98), (.42, .80))):
        k.add(ring((0, y, 0), (0, 1, 0), rr, .095, 18, 7), mix(GUM1, GUM2, .25 * i), 'smooth', 'head', smooth=True)
        for a in range(0, 360, 40): d = off(a + 20 * i); p = V(0, y, 0) + d * rr; m = bent([p, p - d * .16 + V(0, .10, 0), p - d * .26 + V(0, .24, 0)], [.060, .045, .006], 5, 4, 1, (0, 1, 0), 0, i); k.add(m, mix(CREAMS, '#a8fbf4', m.t), 'horn2', 'head', smooth=False, glow=.25 * m.t)
    k.add(orb((0, .74, 0), (.47, .32, .47), 14, 9), CYAN, 'magma', 'head', smooth=True, glow=1.0, group='weak')
    for a in range(0, 360, 60): d = off(a); k.add(tube([V(0, .80, 0) + d * .20, V(0, .98, 0) + d * .42, V(0, 1.20, 0) + d * .60, V(0, 1.55, 0) + d * .58], [.065, .055, .038, .008], 6, 9), CYAN, 'magma', 'head', smooth=True, glow=.9, group='weak')
    for t, bone in ((0, 'maw_t'), (-120, 'maw_l'), (120, 'maw_r')): jaw(k, t, bone)
    for i, (a, y, s) in enumerate(((60, .74, .27), (84, .36, .155), (38, .30, .14))):
        d = off(-a); at = V(0, y, 0) + d * (1.08 + .02 * i); o = unit(d + V(0, .40, 0)); fr = frame(at, o, (0, 1, 0))
        k.add(ball((0, 0, -s * .55), (s * 1.35, s * 1.9, s * .9), 2).at(fr), '#34182c', 'hide', 'head', mirror=True, smooth=True)
        k.add(orb((0, 0, 0), (s * .80, s * 1.25, s * .60), 14, 8).at(fr), lambda v, n: mix('#ff9a22', '#ffe28a', smooth(-s, s, (v - at) @ fr[:3, 1])), 'eye', 'head', glow=.8, mirror=True, group='eyes', smooth=True)
        k.add(orb((0, 0, s * .40), (s * .17, s * 1.02, s * .24), 8, 6).at(fr), '#170a12', 'eye', 'head', mirror=True, group='eyes', smooth=True)
        for q in (-1, 1): k.add(shard(at + fr[:3, 0] * q * s * 1.12 - fr[:3, 1] * s * 2.2 - o * s * .3, fr[:3, 1] - fr[:3, 0] * q * .12, o + fr[:3, 0] * q * .55, s * 4.6, s * 1.55, s * 1.25, 90 + i * 2 + q, .02, 1.0, .1), lambda v, n: mix(mix(BACK0, BACK1, smooth(-.5, .4, n[:, 2])), SAND1, .7 * smooth(.4, 1, n[:, 2])), 'slate', 'head', mirror=True, smooth=False)
    k.bone('mouth', (0, 1.8, 0), 'head'); k.bone('top', (0, .4, 1.6), 'head')
