"""Ashstalker, a six-legged hunter with embers under its stone skin. Most points are read off the drawing: P(px, py, X)."""
from sculpt import *
from mathutils.geometry import delaunay_2d_cdt

# Colours of the field guide
DARK_, PLUM, ROSE, BONE = '#43333f', '#604a5f', '#9a7078', '#dcb8ae'
EARTH, EARTH2, CLAW_ = '#5d4744', '#80655f', '#55382f'
RED_, FIRE, YOLK = '#f0703c', '#ff9a40', '#ffd763'

class View:
    """The camera of a drawing: turns its pixels into places on the creature, so that shapes can be traced from it."""
    def __init__(o, turn, high, scale, mid):
        """scale = pixels in a metre, mid = (px, py, z) of the point on the axis at y = 0 and the height z."""
        t, h = math.radians(turn), math.radians(high); o.c, o.s, o.se, o.ce, o.turn, o.high, o.scale, o.mid = math.cos(t), math.sin(t), math.sin(h), math.cos(h), turn, high, scale, mid; o.d = V(-o.c * o.ce, o.s * o.ce, o.se)
    def guide(o, wide=1080, high=898):
        at = o.P(wide / 2, high / 2); return dict(size=(720, round(720 * high / wide)), turn=o.turn, high=o.high, at=(0, at[1], at[2]), wide=wide / o.scale, lens=400)
    def P(o, px, py, X=0.0):
        """The point of the left side, X metres beside the middle, that is seen at this pixel."""
        y = (o.s * X - (px - o.mid[0]) / o.scale) / o.c; return V(-X, y, o.mid[2] + ((o.mid[1] - py) / o.scale + o.se * (o.c * X + o.s * y)) / o.ce)
    def seen(o, k, px, py, lift=.0, guess=.30):
        """Where the skin is hit at this pixel; the nearest place of it for a pixel just beside its edge."""
        g = o.P(px, py, guess)
        try:
            q, n = k.on_body(o.P(px, py) + o.d * 3, -o.d)
            if (g - q) @ o.d > .40: q, n = k.nearest(g)                             # went past the edge and met the other side
        except AssertionError: q, n = k.nearest(g)
        return q + unit(n + o.d * .5) * lift, n
    def panel(o, outline, inner, thick=.03, seed=0, k=None, lift=.02, rise=.04, guess=.3, back=True):
        """Stone plate of any outline. Points are (px, py, X), or (px, py) = on the skin of k: the outline `lift` above it, inner points
        `rise` above that. back = closed behind, too."""
        if k is not None: return o.slab(k, outline, thick, seed, lift, rise, guess)
        n = len(outline); p2 = [V(*q[:2]) for q in list(outline) + list(inner)]; two = [Vector(tuple(q)) for q in p2]; ring_ = [(i, (i + 1) % n) for i in range(n)]
        top = np.array([o.P(*q) if len(q) == 3 else o.seen(k, *q, lift + rise * (i >= n), guess)[0] for i, q in enumerate(list(outline) + list(inner))])
        _, _, faces, ov, _, _ = delaunay_2d_cdt(two, ring_, [], 1, 1e-4); f = [tuple(ov[i][0] for i in q) for q in faces]
        mid2 = np.mean(p2[:n], axis=0); rim = top[:n] - o.d * thick; m = n + len(inner)
        for q in f: assert max(q) < m
        turn = lambda q: q if np.cross(top[q[1]] - top[q[0]], top[q[2]] - top[q[0]]) @ o.d > 0 else q[::-1]
        f = [turn(q) for q in f]; edges = {(q[i], q[(i + 1) % len(q)]) for q in f for i in range(len(q))}
        side = [((i, m + i, m + j, j) if (i, j) in edges else (j, m + j, m + i, i)) for i, j in ring_]
        fs = f + side
        if back: _, _, bf, bo, _, _ = delaunay_2d_cdt(two[:n], ring_, [], 1, 1e-4); fs = fs + [turn(tuple(bo[i][0] for i in q))[::-1] for q in bf]; fs = f + side + [tuple(i + m for i in q) for q in fs[len(f) + n:]]
        return split(M(np.vstack([top, rim]), fs), seed)
    def slab(o, k, outline, thick, seed, lift, rise, guess, inset=7.0, flat=.65):
        """Flat stone with a bevelled rim that lies on the skin of k; outline in pixels."""
        O = [V(*q) for q in outline]; n = len(O); area = sum(O[i][0] * O[(i + 1) % n][1] - O[(i + 1) % n][0] * O[i][1] for i in range(n)); sg = 1 if area > 0 else -1; wide = math.sqrt(abs(area) / 2); inset = min(inset, wide * .16)
        for part in (1, .5, .2, .02):                                                # a narrower rim where the border would cross itself
          I = []
          for i in range(n):
            a, b = unit(O[i] - O[i - 1]), unit(O[(i + 1) % n] - O[i]); na, nb = V(-a[1], a[0]) * sg, V(-b[1], b[0]) * sg; h = unit(na + nb); I.append(O[i] + h * inset * part / max(h @ na, .55))
          _, _, F, ov, _, _ = delaunay_2d_cdt([Vector(tuple(q)) for q in I], [(i, (i + 1) % n) for i in range(n)], [], 1, 1e-5)
          if len(ov) == n: break
        g = np.random.default_rng(seed); low = np.array([o.seen(k, *q, lift, guess)[0] for q in O]); up = np.array([o.seen(k, *q, lift + rise, guess)[0] for q in I]); c = up.mean(0); nn = np.linalg.svd(up - c)[2][2]; nn = nn if nn @ o.d > 0 else -nn
        up = up - np.outer((up - c) @ nn, nn) * flat; under = low - nn * thick; v = np.vstack([low, up, under]); f = []
        def out(q, w): return q if np.cross(v[q[1]] - v[q[0]], v[q[2]] - v[q[0]]) @ w > 0 else q[::-1]
        for q in F: f.append(out(tuple(ov[i][0] + n for i in q), nn))
        tops = len(f)
        for i in range(n):
            j = (i + 1) % n; w = (low[i] + low[j]) / 2 - c; w = unit(w - nn * (w @ nn)) + nn * .6
            f += [out((i, j, n + j), w), out((i, n + j, n + i), w), out((2 * n + i, 2 * n + j, j), w), out((2 * n + i, j, i), w)]
        m = split(M(v, f), seed); t = g.uniform(.25, .75); at = 0
        for i, q in enumerate(f): m.t[at:at + 3] = t if i < tops else m.t[at + (0 if (i - tops) % 2 == 0 else -1)] * .5 + t * .5; at += 3
        return m
    def fin(o, outline, ridge, half, seed=0):
        """Closed blade with a sharp rim, of any outline [(px, py, X)...]; ridge points stand out `half` metres to both sides."""
        n = len(outline); two = [Vector(tuple(q[:2])) for q in list(outline) + list(ridge)]; _, _, faces, ov, _, _ = delaunay_2d_cdt(two, [(i, (i + 1) % n) for i in range(n)], [], 1, 1e-4)
        p = np.array([o.P(*q) for q in list(outline) + list(ridge)]); m = len(p); w = np.where(np.arange(m) < n, half * .16, half); v = np.vstack([p, p]); v[:m, 0] -= w; v[m:, 0] += w; f = []; border = {}
        for q in faces:
            q = tuple(ov[i][0] for i in q)
            if np.cross(v[q[1]] - v[q[0]], v[q[2]] - v[q[0]])[0] > 0: q = q[::-1]
            f += [q, tuple(i + m for i in q)[::-1]]
            for i in range(3): border[(q[i], q[(i + 1) % 3])] = 1
        f += [(j, i, i + m, j + m) for i, j in border if (j, i) not in border]
        return split(M(v, f), seed)
    def knob(o, k, outline, apex, lift=.0, rise=.05, thick=.05, seed=0, lean=.5, guess=.3):
        """Small convex stone, tooth or gem that sits on the skin of k: its outline and the point that stands out, in pixels."""
        q, n = o.seen(k, *np.mean(outline, axis=0), 0, guess); n = unit(n * lean + o.d * (1 - lean)); mid = np.mean(outline, axis=0); r = V(-o.s, -o.c, 0); u = unit(V(0, 0, 1) - o.d * o.d[2])
        def at(a, h): w = (r * (a[0] - mid[0]) + u * (mid[1] - a[1])) / o.scale; w = w - o.d * (w @ n) / (o.d @ n); return q + w + n * h
        return cut([at(a, lift) for a in outline] + [at(V(a) * .85 + V(mid) * .15, -thick) for a in outline] + [at(apex, lift + rise)], .003, seed)
    def ember(o, k, outline, bone, lift=.006, colors=('#ee6a34', '#ffbe4e'), glow=(.35, .62), step=9, group=None):
        """Glowing gap in the stone, drawn on the skin of k at these pixels."""
        n = len(outline); O = [V(*q) for q in outline]; edge = []
        for i in range(n): a, b = O[i], O[(i + 1) % n]; m = max(1, int(np.linalg.norm(b - a) / step)); edge += [a + (b - a) * j / m for j in range(m)]
        def inside(p):
            c = False
            for i in range(n):
                a, b = O[i], O[(i + 1) % n]
                if (a[1] > p[1]) != (b[1] > p[1]) and p[0] < (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]) + a[0]: c = not c
            return c
        def dist(p): return min(np.linalg.norm(p - O[i] - (O[(i + 1) % n] - O[i]) * np.clip((p - O[i]) @ (O[(i + 1) % n] - O[i]) / max(np.sum((O[(i + 1) % n] - O[i]) ** 2), 1e-6), 0, 1)) for i in range(n))
        lo, hi = np.min(O, 0), np.max(O, 0); ins = [V(x, y) for x in np.arange(lo[0], hi[0], step / 2) for y in np.arange(lo[1], hi[1], step / 2) if inside((x, y)) and dist(V(x, y)) > step * .24]
        p = edge + ins; m = len(edge); _, _, F, ov, _, _ = delaunay_2d_cdt([Vector(tuple(q)) for q in p], [(i, (i + 1) % m) for i in range(m)], [], 1, 1e-4)
        v = np.array([o.seen(k, *q, lift)[0] for q in p]); d = np.array([0] * m + [dist(q) for q in ins]); d = np.clip(d / max(d.max() * .85, 1), 0, 1); f = [tuple(ov[i][0] for i in q) for q in F]
        f = [q if np.cross(v[q[1]] - v[q[0]], v[q[2]] - v[q[0]]) @ o.d > 0 else q[::-1] for q in f]
        k.add(M(v, f), mix(colors[0], colors[1], d), 'glow', bone, smooth=True, glow=glow[0] + (glow[1] - glow[0]) * d, mirror=True, group=group)

E = View(30, 8, 230, (530, 449, 1.10)); P = E.P

def _dim(c, by=.80): return kit._lighter(c, by)
def lit(m, up, low, rose='#b58c90', much=.36, vary=.22, front=(-.25, .75, .55)):
    """Painted light on cut stone: `up` above, `low` below, and what looks ahead catches a warm shine; every face has its own shade."""
    def f(v, n):
        c = mix(low, up, smooth(-.55, .35, n[:, 2])); w = unit(V(front)); a = np.maximum(n @ w, (n * V(-1, 1, 1)) @ w); c = mix(c, rose, much * smooth(.45, .95, a)); return c * (1 + vary * (m.t[:, None] * 2 - 1))
    return f

def split(m, seed=0):
    """Every face on its own: flat stone facets, each with its own shade in M.t."""
    r = np.random.default_rng(seed); v, f, t = [], [], []
    for q in m.f: n = len(v); v += [m.v[i] for i in q]; f.append(tuple(range(n, n + len(q)))); t += [r.uniform(0, 1)] * len(q)
    o = M(v, f); o.t = np.array(t); return o

def chisel(m, size, seed=1, rounds=5, melt=5):
    """Cuts a clay skin into flat faces as a sculptor would do in stone. size(points) = how wide the faces are there."""
    F = [t for q in m.f for t in ((q[0], q[i], q[i + 1]) for i in range(1, len(q) - 1))]; F = np.array(F); a, b, c = m.v[F[:, 0]], m.v[F[:, 1]], m.v[F[:, 2]]
    C = (a + b + c) / 3; N = np.cross(b - a, c - a); A = np.linalg.norm(N, axis=1) + 1e-12; N = N / A[:, None]; r = np.random.default_rng(seed); S = size(C); seeds = []
    for i in r.permutation(np.nonzero(C[:, 0] < 0)[0]):
        if all(np.linalg.norm(C[i] - C[j]) > .5 * (S[i] + S[j]) for j in seeds): seeds.append(i)
    c0 = C[seeds]; n0 = N[seeds]; s0 = S[seeds]; flip = V(-1, 1, 1); B = C * np.where(C[:, :1] > 0, flip, 1); BN = N * np.where(C[:, :1] > 0, flip, 1); right = C[:, 0] > 0
    for _ in range(rounds):
        D = np.stack([(np.linalg.norm(B - q, axis=1) / z) ** 2 + 3.0 * (1 - BN @ w) for q, w, z in zip(c0, n0, s0)], 1); L = D.argmin(1)
        for i in range(len(c0)):
            on = L == i
            if on.any(): c0[i] = np.average(B[on], 0, A[on]); n0[i] = unit((BN[on] * A[on][:, None]).sum(0))
    lab = L + len(c0) * right; cc = np.vstack([c0, c0 * flip]); nn = np.vstack([n0, n0 * flip]); near = [set() for _ in m.v]
    for q, l in zip(F, lab):
        for i in q: near[i].add(int(l))
    v = m.v.copy()
    for i, ls in enumerate(near):
        if not ls: continue
        ls = list(ls); W = nn[ls]; e = .06; x = np.linalg.solve(W.T @ W + e * np.eye(3), W.T @ np.einsum('ij,ij->i', W, cc[ls]) + e * m.v[i]); d = x - m.v[i]; v[i] = m.v[i] + d * min(1, .06 / max(np.linalg.norm(d), 1e-9))
    def work(bm):
        bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(melt), verts=bm.verts, edges=bm.edges); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    return kit._bm(M(v, F), work)

def cut(points, bevel=.008, seed=0):
    """Convex piece of stone around points."""
    return split(hull(points, bevel), seed)

def bar(pts, radii, sides=6, seed=0, bevel=.008, wob=.10, up=(0, 1, 0), flat=1.0):
    """One straight piece of a limb: a cut prism, thick where radii says."""
    r = np.random.default_rng(seed); w = unit(V(pts[-1]) - V(pts[0])); fr = frame((0, 0, 0), w, up); q = []
    for p, a in zip(pts, radii):
        for i in range(sides): b = 2 * math.pi * (i + .5 + r.uniform(-.16, .16)) / sides; q.append(V(p) + fr[:3, 0] * math.cos(b) * a * flat * r.uniform(1 - wob, 1 + wob) + fr[:3, 1] * math.sin(b) * a * r.uniform(1 - wob, 1 + wob))
    return cut(q, bevel, seed)

def build(k):
    k.texture = 2048; k.warm = True
    k.guide = E.guide(); k.guide_pose = dict(leg1_r_a=(7, 0, 0), leg3_l_a=(-8, 0, 0), leg3_r_a=(10, 0, 0))
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.20, 1.36), 'root', (0, .15, 1.36)); k.bone('chest', (0, .25, 1.34), 'body', (0, .72, 1.34))
    k.chain(['neck1', 'neck2', 'head'], [(0, .78, 1.38), (0, 1.02, 1.40), (0, 1.26, 1.38), (0, 1.80, 1.20)], 'chest')
    T = [P(745, 338), P(872, 368), P(962, 345), P(997, 272), P(962, 190), P(880, 146), P(775, 130)]
    k.chain([f'tail{i}' for i in range(1, 7)], T, 'body')
    #        hip, bend of the upper part, knee, foot
    legs = {'leg1': (V(-.24, .64, 1.28), V(-.43, .46, .90), V(-.50, .64, .80), V(-.55, .98, .12), 'chest'),
            'leg2': (V(-.22, .24, 1.26), V(-.38, .12, 1.04), V(-.49, -.02, .84), V(-.55, .38, .12), 'chest'),
            'leg3': (V(-.20, -.68, 1.42), V(-.37, -.62, .99), V(-.44, -1.05, .96), V(-.50, -1.34, .12), 'body')}
    for n, (h, m, e, f, par) in legs.items(): k.chain([n + '_l_a', n + '_l_b', n + '_l_c'], [h, e, f, f + V(0, .22, -.07)], par)

    # Trunk, neck, shoulders and thighs: clay, then cut into faces -----------------
    c = Clay(.018)
    c.ball(P(430, 402), (.27, .36, .305)); c.ball(P(545, 385), (.215, .40, .205), .10); c.ball(P(655, 362), (.225, .36, .235), .10)
    c.limb([P(420, 385), P(350, 385), P(270, 392), P(225, 405)], [.27, .225, .19, .15], .08)
    c.limb([P(690, 345), P(745, 338), P(800, 350), P(850, 362)], [.20, .120, .088, .070], .06)
    c.ball(P(442, 402, .22), (.15, .245, .285), .035); c.ball(P(512, 400, .19), (.12, .19, .19), .03); c.ball(P(685, 375, .17), (.15, .23, .27), .04)
    skin = chisel(c.mesh(9000), lambda v: np.full(len(v), .19) - .07 * smooth(-.75, -1.2, v[:, 1]) - .03 * smooth(.9, 1.2, v[:, 1]), 3)
    body = split(skin, 5)
    k.add(body, lit(body, PLUM, EARTH, vary=.32), 'slate', ['body', 'chest', 'neck1', 'neck2', 'head', 'tail1', 'tail2'], smooth=False, fit=True, power=5)
    skin_of(k, body)

    def paint(m, up, low, bone, mirror=True, much=.34, **kw): k.add(m, lit(m, up, low, much=much), 'slate', bone, smooth=False, mirror=mirror, **kw)

    # Head ------------------------------------------------------------------------
    def sides(*q): return [P(*a) * V(s, 1, 1) for a in q for s in (-1, 1)]
    paint(cut(sides((121, 446, .02), (150, 396, .05), (215, 350, .09), (300, 335, .10), (205, 402, .185), (160, 440, .125), (140, 492, .05), (172, 482, .095), (236, 446, .165), (246, 415, .195), (325, 430, .17), (345, 365, .16)), .012, 1), PLUM, EARTH, 'head', False)
    paint(cut(sides((124, 440, .045), (112, 462, .012), (160, 436, .115), (142, 492, .060), (122, 502, .02), (106, 528, .004), (106, 495, .008)), .008, 2), '#5d4959', DARK_, 'head', False)
    k.bone('jaw', P(225, 440), 'head', P(160, 520))
    paint(cut(sides((150, 484, .045), (196, 466, .075), (225, 446, .08), (172, 516, .035), (150, 512, .02), (155, 545, .004)), .008, 3), DARK_, EARTH, 'jaw', False)

    # pale crest over the brow, then rows of shards that lean back
    def shard(px, X, half, bone, a, b, mirror, seed, spread=0, low=-.35, **kw):
        """px = front foot, back foot, tip, highest point of its edge."""
        f, g, t, e = px; q = [P(*f, X), P(*g, X), P(*t, X + spread), P(*e, X + spread * .5)]; o = V(1, 0, 0) * half
        lo = (V(f) * .35 + V(g) * .65); q += [P(*lo, X) + o, P(*lo, X) - o, (P(*e, X + spread * .5) + P(*t, X + spread)) / 2 + o * .30, (P(*e, X + spread * .5) + P(*t, X + spread)) / 2 - o * .30, P(*f, X) + o * .5, P(*f, X) - o * .5]
        m = cut(q, .006, seed); A0, A1 = P(*g, X), P(*t, X + spread); up = lambda v: np.clip((v - A0) @ (A1 - A0) / np.sum((A1 - A0) ** 2), 0, 1)
        k.add(m, lambda v, n: mix(mix(PLUM, mix(b, a, smooth(-.1, .6, n[:, 2] + n[:, 1] * .4)), smooth(low, low + .5, up(v))), '#8a5a66', .22 * m.t), 'slate', bone, smooth=False, mirror=mirror, **kw)
    shard(((102, 456), (205, 362), (216, 317), (152, 372)), 0, .085, 'head', BONE, '#bd928e', False, 11)
    shard(((196, 352), (250, 338), (266, 286), (218, 314)), .03, .050, 'head', BONE, ROSE, True, 13, .07)
    shard(((205, 358), (318, 332), (340, 268), (270, 315)), 0, .080, 'neck2', '#c79c98', ROSE, False, 14)
    shard(((235, 366), (330, 350), (330, 292), (275, 330)), .10, .045, 'neck2', '#a98088', PLUM, True, 15, .05, .3)
    shard(((300, 344), (368, 332), (408, 287), (350, 300)), 0, .075, 'neck1', '#bd9290', ROSE, False, 16)
    shard(((320, 356), (385, 345), (412, 312), (360, 326)), .10, .040, 'neck1', '#94727e', PLUM, True, 17, .05)
    shard(((375, 344), (425, 338), (460, 301), (410, 312)), 0, .070, 'chest', '#b48b8a', ROSE, False, 18)
    shard(((420, 344), (478, 340), (503, 312), (455, 322)), 0, .065, 'chest', '#a88288', ROSE, False, 19)
    shard(((480, 350), (535, 344), (558, 331), (515, 335)), 0, .070, 'body', '#94727e', PLUM, False, 20, group='bare')
    shard(((540, 348), (610, 330), (640, 300), (590, 318)), 0, .080, 'body', '#94727e', PLUM, False, 21, group='bare')
    shard(((715, 322), (775, 326), (795, 326), (745, 313)), 0, .070, 'tail1', ROSE, PLUM, False, 22); shard(((765, 336), (820, 345), (842, 345), (795, 330)), 0, .060, 'tail1', ROSE, PLUM, False, 23)

    # the large pale plate behind the eye
    m = E.panel([(196, 424, .200), (207, 401, .215), (247, 374, .230), (284, 376, .240), (354, 322, .335), (347, 366, .335), (326, 402, .315), (293, 431, .275), (316, 437, .315), (272, 480, .315), (198, 509, .300), (233, 448, .235), (252, 402, .235), (238, 410, .225)],
              [(280, 405, .290), (262, 440, .285), (300, 385, .310), (245, 388, .250)], .035, 6)
    k.add(m, lambda v, n: mix(mix('#b28a87', BONE, smooth(-.35, .25, n[:, 2] - n[:, 0] * .5)), '#e0bcb2', .5 * m.t), 'slate', 'head', smooth=False, mirror=True)

    # eye: an ember in a dark hollow
    head = join([p['mesh'] for p in k.parts if set(p['weights']) == {'head'}][:1]); keep = skin_of(k, head)
    k.bone('eye_l', E.seen(k, 192, 440)[0], 'head')
    E.ember(k, [(158, 462), (178, 432), (205, 412), (240, 410), (240, 436), (205, 459)], 'eye_l', .004, ('#34232c', '#2a1a20'), (0, 0))
    E.ember(k, [(163, 459), (176, 440), (190, 430), (218, 423), (212, 436), (200, 449), (184, 456)], 'eye_l', .012, ('#ee7a1c', '#ffc43c'), (.4, .7), 6)
    k._bvh = keep

    # Embers in shoulder, flank and rump -------------------------------------------
    E.ember(k, [(436, 362), (468, 372), (478, 385), (490, 402), (474, 404), (470, 414), (487, 425), (493, 436), (486, 456), (478, 455), (475, 440), (460, 420), (443, 402), (462, 405), (467, 394), (455, 376)], 'chest')
    E.ember(k, [(495, 349), (515, 352), (530, 362), (537, 370), (532, 382), (522, 370)], 'chest'); E.ember(k, [(538, 349), (550, 350), (549, 335), (562, 341), (590, 336), (606, 322), (600, 342), (580, 346), (562, 346), (577, 356), (572, 361), (556, 354)], 'body', group='bare')
    m = cut([P(648, 303, 0), P(695, 296, .0), P(748, 313, 0), P(712, 322, .10), P(685, 313, .10), P(712, 322, -.10) + V(.0, .10, 0), P(685, 313, -.10) + V(0, .10, 0), P(700, 330, 0)], .004, 9); k.add(m, mix('#ee6a34', '#ffa548', m.t), 'glow', 'body', smooth=False, glow=.28, group='bare')

    # Legs: cut pieces like armour --------------------------------------------------
    for n, (h, m, e, f, par) in legs.items():
        A, B, C = (n + '_l_' + c for c in 'abc'); w = 1.10 if n == 'leg3' else 1; g = f - e; u = unit(g); fw = V(0, 1, 0); i = int(n[3]) * 20
        up, low = '#6e565e', EARTH
        top = h + V(-.06, 0, -.02) if n != 'leg3' else h + V(-.10, .02, .06)
        paint(bar([top, top * .45 + m * .55, m + unit(m - h) * .035], [.140, .140, .098] if n != 'leg3' else [.10, .11, .098], 6, i), up, low, A)
        if n == 'leg3': paint(E.panel([(636, 350, .25), (655, 322, .24), (705, 312, .23), (722, 350, .25), (726, 440, .30), (704, 474, .36), (672, 452, .33), (644, 400, .28)], [(690, 340, .37), (675, 400, .41), (708, 430, .41)], .26, 8), '#6d5668', EARTH, A)
        paint(bar([m - unit(e - m) * .05, m * .5 + e * .5, e], [.098, .088 * w, .084], 6, i + 1), up, low, A)
        paint(bar([e - u * .085, e - u * .01, e + g * .30, e + g * .66], [.076, .114, .094, .068], 6, i + 2), PLUM, DARK_, B)
        paint(bar([e + g * .52, e + g * .62, e + g * .86], [.080, .096, .060], 6, i + 3), '#665060', DARK_, B)          # sleeve above the foot
        paint(bar([f - g * .16, f + V(0, .02, .02), f + V(0, .075, -.05)], [.052, .066, .072], 6, i + 4), '#94736a', EARTH, C)
        if n == 'leg3': p = E.panel([(648, 340, .33), (697, 356, .385), (714, 380, .40), (722, 446, .41), (706, 456, .43), (670, 410, .425), (646, 368, .36)], [(692, 402, .45), (676, 372, .42)], .06, 4); k.add(p, lambda v, n_: mix('#77636f', '#94808a', p.t), 'slate', A, smooth=False, mirror=True)
        for s in (-1, 1):                                                                 # two broad claws
            a = rot('z', 17 * s) @ V(0, 1, 0); q = f + V(s * .048, .05, -.045)
            paint(cut([q + a * y + V(sx * .040 * r, 0, z) for y, z, r in ((-.02, .06, .9), (-.02, -.065, .9), (.09, .05, 1.2), (.10, -.072, 1.25), (.19, -.005, .65), (.255, -.075, .14)) for sx in (-1, 1)], .006, i + 7 + s), '#7b5648', CLAW_, C)
        paint(cut([f + V(x, y, z) for x, y, z in ((-.03, -.03, .03), (.03, -.03, .03), (0, -.03, -.04), (0, -.085, -.085))], .004, i + 9), '#6b4a40', CLAW_, C)

    # Tail ----------------------------------------------------------------------------
    tc = curve(T[:1] + [P(810, 355)] + T[1:], 101); tw = np.gradient(tc, axis=0)
    def tb(t): return 'tail%d' % min(6, 1 + int(np.argmin([np.linalg.norm((T[i] + T[i + 1]) / 2 - tc[int(t * 100)]) for i in range(6)])))
    m = tube(tc[10::15], [.082, .070, .058, .050, .042, .032, .022], 6, 26, 1.12, (1, 0, 0)); m = split(m, 7)
    k.add(m, lambda v, n: mix(mix(DARK_, PLUM, .2 + .5 * m.t), '#76606e', smooth(.3, 1, n[:, 2]) * .6), 'slate', [f'tail{i}' for i in range(1, 7)], smooth=False, power=6)
    def flame(px0, px1, width, bone, hot0, hot1, seed, X0=0, X1=0, mirror=False, thick=.30, bow=0):
        """Blade of ember glass from one pixel to another."""
        a, b = P(*px0, X0), P(*px1, X1); w = unit(b - a); L = np.linalg.norm(b - a); s = unit(np.cross(w, V(1, 0, 0))); s = s if s[2] > 0 else -s; o = np.cross(w, s); q = []
        for t, h in ((0, .30), (.30, .95), (.55, .92), (.80, .50)): c_ = a + w * L * t + s * bow * L * math.sin(math.pi * t); q += [c_ + s * width * .5 * h, c_ - s * width * .5 * h, c_ + o * width * thick * .5 * h, c_ - o * width * thick * .5 * h]
        m = cut(q + [b], .003, seed); t = np.clip((m.v - a) @ w / L, 0, 1); hot = hot0 + (hot1 - hot0) * t
        k.add(m, mix(mix(mix('#8d5a66', '#c9706a', smooth(0, .35, hot)), '#ee8a58', smooth(.3, .65, hot)), '#f8c070', smooth(.62, 1, hot)) * (.90 + .2 * m.t[:, None]), 'gem', bone, smooth=False, glow=smooth(.35, 1, hot) * .16, mirror=mirror)
    flame((735, 128), (543, 211), .175, 'tail6', .22, 1.0, 1, bow=.07); flame((790, 128), (640, 142), .10, 'tail6', .15, .6, 2, bow=.05)
    flame((775, 132), (637, 207), .165, 'tail6', .22, .95, 3, .02, .055, True); flame((832, 142), (737, 192), .125, 'tail5', .18, .80, 4, .02, .055, True)
    flame((892, 152), (818, 168), .075, 'tail5', .15, .55, 5, .02, .055, True); flame((860, 146), (828, 122), .065, 'tail5', .02, .25, 6)
    flame((938, 172), (886, 122), .085, 'tail5', .1, .5, 7, .02, .04, True); flame((948, 184), (893, 181), .06, 'tail5', .1, .45, 8, .02, .07, True)
    flame((975, 205), (953, 155), .070, 'tail4', .05, .40, 9, .015, .035, True); flame((986, 250), (958, 222), .050, 'tail4', .1, .4, 10, .02, .06, True)
    flame((1002, 255), (996, 198), .060, 'tail4', .0, .30, 11, .015, .03, True); flame((1006, 292), (1014, 240), .050, 'tail3', .0, .25, 12, .015, .03, True)
    flame((978, 352), (996, 330), .045, 'tail3', .0, .1, 13, .01, .03, True); flame((900, 372), (945, 384), .045, 'tail2', .0, .1, 14, .01, .02, True)

    gear(k, legs)

def gear(k, legs):
    top = V(0, -.18, 1.80); LE = '#7a4a42'; SH = '#54352f'
    ring_at = P(190, 484, .16)
    k.sockets(top, top + V(-.17, .42, .27), (-.36, -.02, 1.16), 'body', P(120, 520), 'head', (0, 1.25, 2.05))
    k.layer = 'saddle'
    k.seat(top, .66, .42, .30, color=LE, shell=SH, rim='#5e3a34', rim_kind='leather', panel=LE, emblem=None, caps=None, lean=34, sag=.07)
    k.handle(top + V(-.15, .42, -.10), top + V(.15, .42, -.10), .33, (0, .12, 1), .028, metal=GOLD, wood='#5e3a34')
    k.add(hull([(x, y, z) for x, z in ((-.19, 1.71), (.19, 1.71), (-.25, 1.56), (.25, 1.56)) for y in (-.50, .26)], .03), SH, 'leather', 'seat')
    k.girth((0, -.14, 1.36), (0, 1, 0), 0, 360, .13, .012, 48, buckles=(196, 344), color=LE)
    for sx in (-1, 1): k.stirrup((sx * .34, -.02, 1.50), .20, 'body', size=.085, width=.05, side=sx)
    k.layer = 'reinforced'
    for sx in (-1, 1):                                                                # pale gold side frames with a point below
        q = [(.44, -.02), (.50, -.11), (.18, -.20), (-.02, -.33), (-.20, -.20), (-.40, -.13), (-.42, .0), (-.22, -.09), (.18, -.10)]
        fr = frame(top + V(sx * .235, 0, 0), (sx, 0, .22), (0, 0, 1))
        k.add(slab([(y * (1 if fr[1, 0] > 0 else -1), z) for y, z in q], .032, .010).at(fr), '#cdb274', 'metal', 'seat')
        for z, r in ((.12, .031), (.0, .033)): k.add(ring(top + V(sx * .15, .435, z), (0, .12, 1), r, .012, 9, 5), GOLD, 'metal', 'seat')
    k.layer = 'advanced'
    for sx in (-1, 1): k.gem(top + V(sx * .285, -.01, -.19), (sx, 0, .22), (0, 0, 1), .05, '#ffab3c', 'seat')
    k.layer = 'armor'
    for y, a in ((.98, .05), (.84, .05)):
        P_, O = k.loop((0, y, 1.38), (0, 1, a), 188, 352, 13, .016); k.strap(P_, O, .15, .022, '#a58a78', GOLD, ['chest', 'neck1'], 'metal')
    for sx in (-1, 1):
        for i, (at, L) in enumerate(((V(-.40, -.66, 1.46), .30), (V(-.445, -.68, 1.26), .26))):
            F = V(-sx, 1, 1); n = V(sx, -.05, .22); m = plank(at * F, (sx * .05, .05, -1), n, L, .26, .035, 'point', 50 + i, .10, .010)
            k.add(m, '#a58a78', 'metal', f'leg3_{"l" if sx < 0 else "r"}_a', smooth=False); k.add(ball(at * F + n * .045 + V(0, 0, -.06), .022, 1), GOLD, 'metal', f'leg3_{"l" if sx < 0 else "r"}_a')
    k.layer = 'bags'
    k.roll((-.24, -.66, 1.74), (.24, -.66, 1.74), .085, '#6e4340', 'body')
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.62, 1.52), (-sx, 0, 0), .03); k.bag(p, (sx, -.05, .12), (0, 0, 1), (.30, .22, .15), bone='body')
        k.strap([p + V(sx * .02, 0, .10), V(sx * .20, -.62, 1.68), V(0, -.62, 1.70)], [(sx, 0, .4), (sx * .6, 0, 1), (0, 0, 1)], .07, .014, LE, bone='body')
    k.layer = 'decor'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.36, 1.46), (-sx, 0, 0), .02); k.banner(p + V(sx * .025, 0, .06), (sx, 0, .06), (0, 0, 1), (.20, .42), '#7b3f5b', '#e0a56a', bone='body')
        r0 = ring_at * V(-sx, 1, 1); k.add(ring(r0, (sx, .2, 0), .062, .016, 12, 6), GOLD, 'metal', 'head')
        k.rein([r0 + V(sx * .02, -.03, -.05), (sx * .34, 1.10, 1.00), (sx * .42, .74, 1.06), (sx * .42, .34, 1.45), top + V(sx * .15, .42, .10)], .013, LE, ['head', 'neck1', 'chest', 'seat'])
