"""Hollowjaw, an armoured worm that comes up below its prey."""
from stormshell import *

# ---- helpers of this file

def shield(k, at, out, down, size, color='#6d6677', trim=GOLD, bone='skin', point=.55, thick=.022, gem=None, bulge=.35):
    """Armour plate with a golden rim: size = half width, half height."""
    w, h = size; o = [(-.8, -1), (0, -1.12), (.8, -1), (1, -.55), (.92, .25), (0, 1 + point * .3), (-.92, .25), (-1, -.55)]
    fr = frame(at, out, down)
    k.add(slab([(x * w, y * h) for x, y in o], thick, .005).at(fr), trim, 'metal', bone)
    v = [(x * w * .84, y * h * .84, thick) for x, y in o] + [(x * w * .5, y * h * .5, thick + w * bulge * .6) for x, y in o]
    k.add(hull(v, .004).at(fr), color, 'metal', bone, smooth=False)
    if gem: k.gem((fr @ np.append(V(0, 0, thick + w * bulge * .55), 1))[:3], out, down, w * .30, gem, bone)

def lay(k, pts, lift=.03, count=16):
    """Path over the body near the given points: (points, normals), for straps that run across."""
    P = np.array([k.nearest(p, lift)[0] for p in curve(pts, count)])
    for _ in range(2): P[1:-1] = (P[:-2] + 2 * P[1:-1] + P[2:]) / 4
    N = np.array([k.nearest(p)[1] for p in P]); T = np.gradient(P, axis=0)
    return P, np.array([unit(n - unit(t) * (n @ unit(t))) for n, t in zip(N, T)])

def grip(k, a, b, height=.2, way=(0, 0, 1), thick=.024, leather='#8a5145', metal=GOLD, bone='seat', coils=5):
    """Lighter version of k.handle: metal arch with a wrapped leather grip."""
    a, b, w = V(a), V(b), unit(way)
    pts = [a, a + w * height * .75, a + (b - a) * .16 + w * height, (a + b) / 2 + w * height * 1.05, b - (b - a) * .16 + w * height, b + w * height * .75, b]
    k.add(tube(pts, thick, 6, 15), metal, 'metal', bone, smooth=True)
    c = curve(pts, 41)[13:28]; k.add(tube(c[::2], thick * 1.45, 7, 8), leather, 'leather', bone, smooth=True)
    for i in np.linspace(0, 14, coils).astype(int): k.add(ring(c[i], c[min(i + 1, 14)] - c[max(i - 1, 0)], thick * 1.45, thick * .28, 7, 3), DARK if 0 < i < 14 else metal, 'leather' if 0 < i < 14 else 'metal', bone, smooth=True)
    for p in (a, b): k.add(box(p, (thick * 1.9, thick * 1.9, thick * .9), .006, segments=1), metal, 'metal', bone)

def rivets(k, pts, outs, size=.016, color=GOLD, bone='skin'):
    k.add(join([ball(V(p) + unit(o) * size * .3, size, 1) for p, o in zip(pts, outs)]), color, 'metal', bone, smooth=True)

def wide_stirrup(k, top, length, side=-1, size=.10, color=GOLD, bone='body', width=.05):
    """Strap with a big three-cornered golden stirrup. Returns the place of the foot."""
    top = V(top); e = top - V(0, 0, length); a = size
    k.strap([top, (top + e) / 2, e], V(side, 0, 0), width, .014, bone=bone)
    k.buckle(top * .45 + e * .55 + V(side, 0, 0) * .014, (side, 0, 0), (0, 0, 1), width * .62, color, bone)
    pts = [e + V(0, y * a, z * a) for y, z in ((-.35, .05), (.35, .05), (1.05, -1.55), (.85, -1.75), (-.85, -1.75), (-1.05, -1.55), (-.35, .05))]
    for p, q in zip(pts[:-1], pts[1:]): k.add(tube([p, q], a * .15, 6, 2), color, 'metal', bone, smooth=True)
    k.add(box(e + V(0, 0, -a * 1.70), (.055, a * .85, a * .09), .006), color, 'metal', bone)
    k.add(box(e + V(0, 0, -a * 1.58), (.045, a * .72, a * .06), .004), DARK, 'leather', bone)
    return e + V(0, 0, -a * 1.5)

def lathe(stations, sides=20, close=(True, True)):
    """Body from rings (center, radius x, radius y, x way, y way) in a row."""
    v, f, t = [], [], []
    for i, (c, rx, ry, a, b) in enumerate(stations):
        for s in range(sides):
            q = 2 * math.pi * s / sides; v.append(V(c) + V(a) * rx * math.cos(q) + V(b) * ry * math.sin(q)); t.append(i / (len(stations) - 1))
    for i in range(len(stations) - 1):
        for s in range(sides): a, b = i * sides + s, i * sides + (s + 1) % sides; f.append((a, b, b + sides, a + sides))
    if close[0]: f.append(tuple(range(sides))[::-1])
    if close[1]: f.append(tuple(range((len(stations) - 1) * sides, len(stations) * sides)))
    m = M(v, f); m.t = np.array(t); return m

TAN, PURPLE, FINC = ('#8a6068', '#c4988a', '#e6bfa6'), ('#3d2a60', '#6b4890', '#8d68ae'), ('#7a4a7e', '#b07a96', '#dcacac')
EARTH, STONEC = ('#4a2f38', '#80524e', '#a87868'), ('#4b3f58', '#77657f', '#a391a6')
GEM, SEAT, HULL = '#d44cf2', '#7d3a48', '#5c3a3c'
X = V(1, 0, 0)

def build(k):
    k.texture = 2048; k.warm = True; k.view = 'right'; k.zoom = 1.0
    k.guide = dict(size=(720, 598), turn=40, high=4, at=(0, .24, 1.34), wide=4.7, lens=100)
    line = [(-.10, -1.05), (-.10, -.30), (-.14, .30), (-.22, .85), (-.18, 1.35), (.07, 1.80), (.46, 2.09), (.86, 2.17)]
    rad = [.72, .72, .685, .62, .57, .51, .45, .43]
    C = curve([(0, y, z, r) for (y, z), r in zip(line, rad)], 200); way = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(C[:, :3], axis=0), axis=1))]); T_ = np.gradient(C[:, :3], axis=0)
    ground = np.interp(0, C[:, 2], way)
    def spine(s):   # s = metres along the body above the ground: middle, direction, belly side, radius
        s = s + ground; c = V(*[np.interp(s, way, C[:, i]) for i in range(3)]); t = unit([np.interp(s, way, T_[:, i]) for i in range(3)]); return c, t, V(0, t[2], -t[1]), np.interp(s, way, C[:, 3])
    def skin(s, phi, lift=0.): c, t, b, r = spine(s); return c + (b * math.cos(phi) + X * math.sin(phi)) * (r + lift)   # phi: 0 = throat, pi = back
    end = way[-1] - ground

    # Bones
    k.bone('root', (0, 0, 0)); at = [spine(s)[0] for s in np.linspace(.3, end - .02, 7)]
    k.bone('body', at[0], 'root'); k.chain(['neck1', 'neck2', 'neck3', 'neck4', 'neck5'], at[1:6], 'body')
    H, mv = V(0, 1.14, 2.10), unit(V(0, .87, -.49)); up = V(0, -mv[2], mv[1])
    k.bone('head', at[6], 'neck5', H + mv * .5); k.bone('jaw', H - mv * .1 - up * .40, 'head', H + mv * .45 - up * .52); k.bone('eye_l', (-.5, 1.3, 2.3), 'head')
    necks = ['body', 'neck1', 'neck2', 'neck3', 'neck4', 'neck5', 'head']
    r = np.random.default_rng(3)
    def put(m, c, bone=necks, fit=False, vary=.07, **kw): g = 1 + r.uniform(-vary, vary); m, c_ = facets(m, lit2(*c), .10, len(k.parts)); k.add(m, c_ * g, 'carved', bone, smooth=False, fit=fit, **kw)

    # Trunk: one thick trunk that goes straight down into the ground, purple behind --------
    c = Clay(.024); c.limb([(0, y, z) for y, z in line], [q - .015 for q in rad], tag='all', count=22); c.ball(H + mv * .14, .62, .02, cut=True); put(carve(c.mesh(1500, 3), .22), PURPLE, fit=True, vary=0)
    edges = np.linspace(end - .20, -.12, 7)                                      # throat: broad plates, each with two long points at its sides
    phi = np.radians([-98, -90, -76, -54, -34, -16, 0, 16, 34, 54, 76, 90, 98]); drop = [.10, .02, -.17, .02, -.04, -.01, -.075, -.01, -.04, .02, -.17, .02, .10]
    for i in range(6):
        hi, lo = edges[i] + .13, edges[i + 1]; U = [skin(hi + .10 * abs(p) ** 2 / 4, p, .0) for p in phi]; L = [skin(lo + d + .10 * abs(p) ** 2 / 4, p, .0) for p, d in zip(phi, drop)]
        put(mantle(U, L, 12, .085 + .011 * i, .0, i + 3, spine((hi + lo) / 2)[0], jitter=.012, puff=.55, mid=.55, lip=.8), TAN, fit=True)
    def spike(p, o, t, length, wide, thick, seed, lean=.42):
        """Fin that leans towards the tail."""
        x = unit(np.cross(o, t)); q = np.random.default_rng(seed)
        return hull([p + t * wide * .60 - o * .08, p - t * wide * .50 - o * .08, p + x * thick - t * wide * .10 - o * .06, p - x * thick - t * wide * .10 - o * .06, p + x * thick * .8 + t * wide * .22 - o * .04, p - x * thick * .8 + t * wide * .22 - o * .04, p + o * length * .50 + t * wide * .22, p + o * length * .42 + x * thick * .55 - t * wide * .14, p + o * length * .42 - x * thick * .55 - t * wide * .14, p + o * length * .30 - t * wide * .52, p + o * length - t * length * lean + x * q.normal(0, .012)], .012)
    def fin_(p, o, t, l, w, th, seed, bone=necks, foot=PURPLE, lean=.42):
        g = lambda v, n: mix(lit2(*foot)(v, n), lit2(*FINC)(v, n), smooth(.05, .45, (v - p) @ o / l)); m, c_ = facets(spike(p, o, t, l, w, th, seed, lean), g, .10, seed); k.add(m, c_, 'carved', bone, smooth=False)
    for i, s in enumerate(np.linspace(end - .12, .16, 8)):                      # comb along the back
        q = skin(s, math.pi, -.02); _, t, b, _ = spine(s); l = (.34, .42, .46, .46, .44, .42, .40, .36)[i]; fin_(q, -b, t, l, .42, .15, i)
        for sx in (-1, 1):                                                       # lower ridges beside it
            q = skin(s - .16, math.pi + sx * .60, -.02); o = unit(q - spine(s - .16)[0]); fin_(q, o, t, l * .34, .40, .13, i + 20)

    # Where it breaks through the ground: clods and stones lean against it -----------------------
    m = tube([(0, 0, 0), (0, 0, 1)], .5, 26, 2); q = np.random.default_rng(6); v, f = [], []; N = 26
    for j in range(N):
        a = 2 * math.pi * j / N; d = V(math.cos(a), math.sin(a), 0); g = 1 + .10 * math.sin(a * 3 + 1) + q.uniform(-.06, .06)
        for rad_, z in ((.60, .10), (.78, .20 * g + q.uniform(-.03, .05)), (1.0 * g, .10 + q.uniform(-.02, .03)), (1.26 * g, -.10), (1.20, -.40)): v.append(V(0, -.12, z) + d * rad_)
    for j in range(N):
        for i in range(4): a, b = j * 5 + i, (j + 1) % N * 5 + i; f += [(a, a + 1, b + 1), (a, b + 1, b)]
    m = M(v, f); p = m.v[list(m.f[10])]; m = m if np.cross(p[1] - p[0], p[2] - p[0])[2] > 0 else M_flip(m); put(m, EARTH, 'body', vary=0)
    for j in range(30):                                                        # clods
        a = 2 * math.pi * (j + q.uniform(-.3, .3)) / 30; w = q.uniform(.80, 1.12); s = q.uniform(.075, .15); put(rock((math.cos(a) * w, -.12 + math.sin(a) * w, .21 - (w - .8) * .42), (s, s, s * .8), j, 11, .008), EARTH, 'body', vary=.16)
    for x, y, s, sd in ((.80, .72, .24, 1), (1.04, -.40, .20, 2), (-.78, .62, .19, 3), (-.98, -.52, .25, 4), (.12, -1.14, .22, 5), (-.30, 1.0, .15, 6), (.36, .98, .13, 7)): put(rock((x, y, .06), (s * 1.15, s, s * .95), sd + 40, 15, .014), STONEC, 'body')

    # Head: a hollow ring of flesh behind plates ----------------------------------------------
    prof = [(-.60, .43, .43), (-.40, .55, .54), (-.12, .64, .63), (.16, .67, .655), (.34, .655, .64), (.46, .60, .585), (.47, .525, .515), (.36, .475, .465), (.26, .485, .475), (.18, .415, .405), (.08, .43, .42), (0, .35, .34), (-.10, .365, .355), (-.18, .27, .26), (-.30, .28, .27), (-.38, .16, .15), (-.52, .10, .10)]
    SEG = 24; head = lathe([(H + mv * t, a, b, X, up) for t, a, b in prof], SEG)
    def reach(v):   # the upper lip juts out
        h = (v - H) @ up; t = (v - H) @ mv; return v + mv * ((.13 * smooth(0, .55, h) - .06 * smooth(0, .5, -h)) * smooth(-.3, .4, t))[:, None]
    ring_no = np.arange(len(head.v)) // SEG; a_ = 2 * math.pi * (np.arange(len(head.v)) % SEG) / SEG; lobes = np.where((ring_no > 3) & (ring_no < 7), .030 * np.cos(a_ * 8), 0)
    head.v = head.v + mv * lobes[:, None] + (head.v - H - np.outer((head.v - H) @ mv, mv)) * (lobes * 1.2)[:, None]; head = head.bend(reach)
    c = np.array([rgb(x) for x in ('#b98a80', '#bd8e82', '#bb8a82', '#b4808a', '#b88690', '#c0909a', '#a8606a', '#8c3f4c', '#97424f', '#5c1f30', '#7c3040', '#481626', '#602233', '#340f1c', '#44141f', '#22070f', '#180409')])[ring_no]
    k.add(head, c, 'flint', 'head', smooth=24)
    def jaws(v): return smooth(.02, .34, -((v - H) @ up)) * smooth(-.25, .15, (v - H) @ mv)     # how far a point follows the jaw
    w = jaws(k.parts[-1]['mesh'].v); k.parts[-1]['weights'] = {'head': 1 - w, 'jaw': w}
    def hskin(t, phi, lift=0.):   # phi: 0 = above
        a, b = [np.interp(t, [q[0] for q in prof[:6]], [q[i] for q in prof[:6]]) for i in (1, 2)]
        return reach((H + mv * t + up * (b + lift) * math.cos(phi) + X * (a + lift) * math.sin(phi))[None])[0]
    D = math.radians
    # Skull: the purple armour of the back comes over it as one wedge, down to the eyes and the lip -----
    rows = [(-.62, 26, -.16, -.18), (-.56, 28, .03, .0), (-.44, 30, .10, .05), (-.18, 27, .15, .08), (.02, 50, .15, .045), (.20, 53, .13, .045), (.34, 42, .09, .05), (.45, 20, .04, .01)]
    v, f = [], []; q = np.random.default_rng(9)
    for i, (t, a, m_, e) in enumerate(rows):
        for x, l in ((-1, -.12), (-1, e), (-.52, e * .35 + m_ * .65), (0, m_), (.52, e * .35 + m_ * .65), (1, e), (1, -.12)): v.append(hskin(t + (.05 * abs(x) if i in (3, 4) else 0), D(a * x), l))
    for i in range(len(rows) - 1):
        for j in range(6): a, b = i * 7 + j, i * 7 + 7 + j; f += [(a, a + 1, b + 1), (a, b + 1, b)] if (i + (j > 2)) % 2 else [(a, a + 1, b), (a + 1, b + 1, b)]
    f.append(tuple(range(len(v) - 7, len(v)))); m = M(v, f); g = m.v[list(m.f[4])]; m = m if np.cross(g[1] - g[0], g[2] - g[0]) @ up > 0 else M_flip(m); put(m, PURPLE, 'head', vary=0)
    # Cheeks: great angular plates that overlap towards the neck, each with a point below
    def plate_(s, pts, seed, bone='head'): put(planes(hull([hskin(t, D(s * a), l + d) for t, a, l in pts for d in (0, -.10)], 0), .035, seed), TAN, bone, vary=.05)
    for s in (-1, 1):
        plate_(s, ((-.30, 96, .02), (-.34, 128, .03), (-.62, 138, .09), (-.64, 104, .08), (-.50, 84, .05)), 3)
        plate_(s, ((-.02, 34, .08), (-.12, 62, .09), (-.10, 92, .07), (-.20, 104, .09), (-.60, 115, .17), (-.55, 82, .16), (-.44, 50, .13), (-.26, 31, .11)), 1)
        plate_(s, ((.18, 88, .05), (-.04, 88, .07), (-.10, 106, .10), (-.03, 146, .12), (.03, 146, .11), (.16, 112, .06)), 2)
    def swept(p, way, l, w, seed):   # spike that lies back along the skull
        w_ = unit(way); o = unit(up - w_ * (up @ w_)); m = hull([p - w_ * w * .9 - o * .05, p + X * w * .42 - w_ * w * .1 - o * .06, p - X * w * .42 - w_ * w * .1 - o * .06, p + X * w * .34 + w_ * w * .5 - o * .06, p - X * w * .34 + w_ * w * .5 - o * .06, p + o * w * .42 - w_ * w * .05, p + X * w * .17 + o * w * .30 + w_ * l * .35, p - X * w * .17 + o * w * .30 + w_ * l * .35, p + o * w * .46 + w_ * l], 0)
        m, c_ = facets(m, lambda v, n: mix(lit2(*PURPLE)(v, n), lit2(*FINC)(v, n), smooth(-.12, .30, (v - p) @ w_ / l)), .10, seed); k.add(m, c_, 'carved', 'head', smooth=False)
    for t, a, l, w, dy in ((.0, 0, .36, .30, -.9), (-.26, 0, .46, .36, -1.3), (-.52, 0, .50, .38, -1.8), (-.22, 22, .30, .24, -1.1), (-.22, -22, .30, .24, -1.1)): swept(hskin(t, D(a), .10 if t > -.5 else .03), -mv + V(0, dy, .12 * dy), l, w, int(t * -90) + a + 60)
    # Eyes: narrow almonds of light, deep in a dark angular socket under a slanting brow (x = backwards, y = up)
    p = hskin(.12, -D(61), .022); o = unit(p - (H + mv * .12) + mv * .12 + up * .05); fr = frame(p, o, rot(o, -22) @ up); k.bones['eye_l']['at'] = p + o * .02; k.bones['eye_r']['at'] = (p + o * .02) * V(-1, 1, 1)
    out_ = [(-.27, -.05), (-.17, .10), (.02, .19), (.20, .20), (.31, .06), (.20, -.09), (.10, -.25), (-.10, -.17)]; top_ = [(-.185, -.045, .10), (-.12, .035, .14), (.0, .090, .165), (.14, .115, .145), (.20, .035, .09), (.13, -.060, .075), (.05, -.125, .085), (-.09, -.100, .085)]
    hole = [(-.150, -.050, .01), (-.09, -.004, .01), (.0, .036, .01), (.105, .064, .01), (.150, .035, .01), (.09, -.028, .01), (.03, -.062, .01), (-.07, -.068, .01)]; n = 8
    v = [(x, y, -.12) for x, y in out_] + [(x * .98, y * .98, .035) for x, y in out_] + top_ + hole
    f = [t for z in (0, n, 2 * n) for i in range(n) for a, b, c_, d in [(i + z, (i + 1) % n + z, n + (i + 1) % n + z, n + i + z)] for t in ((a, b, c_), (a, c_, d))]
    m = M(v, f).at(fr); m, c_ = facets(m, lit2(*PURPLE), .12, 5); deep = np.array([q_ >= 2 * n for q_ in range(3 * n) for _ in range(2)]) if False else ((m.v - p) @ o < .03) & (np.linalg.norm(m.v - p - np.outer((m.v - p) @ o, o), axis=1) < .17); c_ = np.where(deep[:, None], rgb('#1c0d2e'), c_); k.add(m, c_, 'carved', 'head', smooth=False, mirror=True)
    k.add(M([(x * 1.1, y * 1.1, .012) for x, y, _ in hole], [tuple(range(n))]).at(fr), '#170a26', 'velvet', 'head', smooth=False, mirror=True)
    almond_ = [(-.100, -.040), (-.045, -.004), (.020, .024), (.085, .040), (.055, -.004), (.0, -.034), (-.055, -.046)]
    k.add(hull([(x, y, .005) for x, y in almond_] + [(x * .62, y * .62, .042) for x, y in almond_], 0).at(fr), '#a830ff', 'eye', 'eye_l', smooth=40, glow=.9, mirror=True)
    k.add(orb((.0, -.004, .040), (.026, .013, .008), 8, 5).at(fr), '#f3d2ff', 'eye', 'eye_l', glow=1, mirror=True)
    # Teeth: slender curved cones with flat facets, large and small in turn, out of a rim of flesh
    for i in range(16):
        a = 2 * math.pi * (i + .5) / 16; d = up * math.cos(a) + X * math.sin(a); great = i % 2 == 0; l, w = ((.48, .132) if great else (.28, .078)); l *= 1 + .08 * math.sin(i * 2.3); jaw = 'jaw' if math.cos(a) < -.3 else 'head'
        b = hskin(.43 if great else .40, a, -.075 if great else -.095); tip = b + mv * l * .66 - d * l * .60
        m = cone(b - mv * .07 + d * .02, tip, w, mv * .055 + d * .075, 6, 7, .85, up=d, power=.92); t_ = np.repeat(np.linspace(0, 1, 7), 6); m.t = t_ if len(t_) == len(m.v) else m.t
        tc = mix(mix('#bb8064', '#f3dab4', smooth(.02, .34, m.t)), '#fff0d2', smooth(.35, .9, m.t)); k.add(m, tc, 'flint', jaw, smooth=False)
        k.add(chip(orb(b - mv * .035 - d * .030, (w * 1.25, w * 1.25, w * .95), 7, 5), .006, i), '#a8626e', 'flint', jaw, smooth=30)

    # Saddle: a riding capsule --------------------------------------------------
    top = V(0, -.71, 2.17)
    k.sockets(top, top + V(-.15, .42, .24), top + V(-.23, .44, -.22), 'neck2', H + mv * .85, 'head', H + V(0, -.15, .95))
    k.layer = 'saddle'; Yv, Zv = V(0, 1, 0), V(0, 0, 1)
    def tub(z): return np.interp(z, [-.72, -.50, -.28, -.05, .14], [.18, .34, .46, .53, .54]), np.interp(z, [-.72, -.50, -.28, -.05, .14], [.18, .36, .50, .60, .61]), np.interp(z, [-.72, -.45, -.1, .14], [.20, .10, .0, -.02])
    def rim_z(y): return .17 * smooth(.10, -.50, y) - .03 * smooth(.2, .5, y)
    def edge(z, inn=0.): a, b, c = tub(z); return (top + V(0, c, z), a - inn, b - inn, X, Yv)
    outer = [edge(z) for z in (-.72, -.60, -.45, -.28, -.10, .06)] + [edge(.06, .05), edge(-.10, .05), edge(-.255, .06)]
    m = lathe(outer, 22); idx = np.arange(len(m.v)) // 22; m.v[:, 2] += np.where((idx == 5) | (idx == 6), rim_z(m.v[:, 1] - top[1]), 0) + np.where((idx == 4) | (idx == 7), rim_z(m.v[:, 1] - top[1]) * .5, 0)
    k.add(m, np.where((idx > 5)[:, None], rgb('#4a2c30'), rgb(HULL)), 'leather', 'seat', smooth=30)
    q = np.linspace(0, 2 * math.pi, 31); a, b, c0 = tub(.06)
    rim = [top + V(a * math.cos(x), c0 + b * math.sin(x), .065 + rim_z(c0 + b * math.sin(x))) for x in q]
    k.add(tube(rim, .034, 7, 31, 1.2), GOLD, 'metal', 'seat', smooth=True)
    k.seat(top + V(0, -.03, 0), .54, .46, .52, SEAT, '#4a2c30', '#6a3440', 'leather', SEAT, emblem=None, caps=None, lean=14)
    for x in (-.13, 0, .13): k.add(tube([top + V(x, -.262, .10), top + V(x, -.355, .46)], [.050, .046], 7, 4, .55), lighter(SEAT, 1.12), 'leather', 'seat', smooth=True)
    k.add(box(top + V(0, -.03, -.17), (.19, .22, .09), .02, segments=1), '#4a2c30', 'leather', 'seat')
    grip(k, top + V(-.155, .47, .02), top + V(.155, .47, .02), .24, (0, -.10, 1), .028)
    c1, t1, b1, _ = spine(.62); k.girth(c1, t1, 0, 360, .11, .012, 40, buckles=(270, 180), color='#5c3a34')
    c2, t2, b2, _ = spine(1.52); ax2 = unit(t2 + V(0, .42, -.2)); k.girth(c2, ax2, 0, 360, .11, .014, 40, buckles=(208, 332, 270), color='#5c3a34')
    for sx in (-1, 1): k.add(box(top + V(sx * .23, .45, -.245), (.06, .10, .014), .005, segments=1), GOLD, 'metal', 'seat')

    k.layer = 'reinforced'
    # Dome of golden ribs with a few panes, open in front
    zc0 = .13
    def dome(al, be, g=1.0): a, b, c = tub(.06); x, y, z = a * math.cos(be) * g, b * math.sin(be) * math.cos(al) * g, 1.10 * math.sin(be) * math.sin(al) * g; return top + V(x, c + y, zc0 + z + rim_z(c + y) * (1 - math.sin(al) * math.sin(be)) * .9)
    D = math.radians; hoops = (72, 112, 150)
    for i, al in enumerate(hoops): k.add(tube([dome(D(al), D(b)) for b in np.linspace(0, 180, 9)], [.024, .017, .017][i], 6, 17), GOLD, 'metal', 'seat', smooth=True)
    for be in (48, 90, 132): k.add(tube([dome(D(a_), D(be)) for a_ in np.linspace(72, 178, 6)], .015, 5, 9), GOLD, 'metal', 'seat', smooth=True)
    panes = [(112, 150, 48, 90), (112, 150, 90, 132), (150, 178, 48, 90), (150, 178, 90, 132), (72, 112, 52, 88), (72, 112, 92, 128)]
    for a0, a1, b0, b1_ in panes:
        k.add(sheet([[dome(D(a_), D(b), .985) for b in np.linspace(b0, b1_, 4)] for a_ in np.linspace(a0, a1, 3)], 3, 3), '#c9dcee', 'glow', 'seat', smooth=True)
    for x in np.linspace(0, 2 * math.pi, 12, endpoint=False): k.add(ball(top + V(a * 1.03 * math.cos(x), c0 + b * 1.03 * math.sin(x), .065 + rim_z(c0 + b * math.sin(x))), .024, 1), '#e2bf6a', 'metal', 'seat', smooth=True)
    for z in (-.30, -.56):
        a2, b2_, c3 = tub(z); k.add(tube([top + V((a2 + .008) * math.cos(x), c3 + (b2_ + .008) * math.sin(x), z) for x in np.linspace(math.pi * .92, math.pi * 2.08, 15)], .020, 5, 15), GOLD, 'metal', 'seat', smooth=True)

    k.layer = 'advanced'
    for sx in (-1, 1): k.gem(top + V(sx * .515, .02, -.14), (sx, .02, -.28), (0, 0, 1), .115, GEM, 'seat')
    k.gem(dome(D(72), D(90)) + V(0, .02, .0), (0, 1, .1), (0, 0, 1), .05, GEM, 'seat')

    k.layer = 'armor'
    for s, w in ((1.02, (-34, 34, -78, 78)), (1.95, (-58, 58))):
        for a in w:
            p = skin(s, D(a), .115); c, t, b, _ = spine(s); shield(k, p, unit(unit(p - c) - t * .10), -t, (.135, .17), '#6d6478', bone='skin')
    p = hskin(-.12, 0, .13); shield(k, hskin(.14, 0, .145), unit(up + mv * .16), -mv, (.11, .15), '#6d6478', bone='head', gem=GEM)
    k.layer = 'bags'
    for i, z in enumerate((-.10, -.38)):
        for sx in ((-1, 1)):
            q = D(270 + sx * 34); a3, b3, c4 = tub(z); o = unit(V(math.cos(q) * b3, math.sin(q) * a3, 0)); p = top + V(a3 * math.cos(q), c4 + b3 * math.sin(q), z)
            k.bag(p, o, (0, 0, 1), (.27, .23 if i else .18, .17), bone='seat', buckle=sx < 0 or i == 1)
    k.layer = 'decor'
    for sx in (-1, 1):
        k.banner(top + V(sx * .53, -.24, -.02), (sx, -.35, -.1), (0, 0, 1), (.17, .34), '#6e3a78', bone='seat')
        k.lantern(top + V(sx * .46, .36, .10), .055, '#e08cff', 'seat')
        e = hskin(-.30, sx * D(70), .10); k.add(ring(e, unit(e - H), .045, .012, 9, 4), GOLD, 'metal', 'head', smooth=True); k.rein([top + V(sx * .13, .47, .22), (top + V(sx * .30, .47, .1) + e) / 2 + V(sx * .06, 0, -.05), e], .012, BROWN, ['neck3', 'neck4', 'neck5', 'head'])
