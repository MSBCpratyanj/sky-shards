"""Obsidian Warden, a golem of single boulders that a glowing heart holds together."""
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


def boulder(at, half, seed=0, turn=None, taper=1.0, jitter=.15, cut=.62, bevel=.0, peak=0.0):
    """Hewn boulder: a block whose corners are struck off, so that broad planes meet in bright edges. taper = size of the top against the foot."""
    r = np.random.default_rng(seed); h, p = V(half), []
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                q = V(x, y, z) * (1 + r.uniform(-jitter, jitter * .35, 3)); c = r.uniform(.25, 1.35, 3) * cut
                for a in range(3): d = q.copy(); d[a] *= 1 - c[a]; p.append(d)
    for a in range(3):
        for s in (-1, 1): q = r.uniform(-.35, .35, 3); q[a] = s * (1.06 + r.uniform(0, .12)); p.append(q)
    if peak: p.append(V(r.uniform(-.3, .3), r.uniform(-.2, .2), 1 + peak))
    p = np.array(p); g = 1 + (taper - 1) * (p[:, 2:] + 1) / 2; p[:, :2] *= g; p = p * h
    if turn is not None: p = p @ (rot(*turn) if isinstance(turn, tuple) else turn).T
    return big(p + V(at), bevel)

def big(p, bevel=.0, angle=.16):
    """Hull with broad planes: slight bends are taken out before the edges are cut."""
    m = hull(p, 0)
    def work(bm):
        bmesh.ops.dissolve_limit(bm, angle_limit=angle, verts=bm.verts, edges=bm.edges)
        if bevel: bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, profile=.5, affect='EDGES', clamp_overlap=True); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return planes(kit._bm(m, work), .085, int(abs(m.v[0] @ V(311, 73, 917))) % 9999)

def shatter(m, seeds, gap=.03, bevel=.02):
    """Breaks a convex body into blocks with gaps: one piece per seed point."""
    seeds = [V(s) for s in seeds]; out = []; r_ = np.random.default_rng(3)
    for i, a in enumerate(seeds):
        def work(bm):
            for j, b in enumerate(seeds):
                if i == j or not bm.verts: continue
                n = unit(b - a); bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), plane_co=tuple((a + b) / 2 - n * gap / 2), plane_no=tuple(n), clear_outer=True)
        q = kit._bm(m, work).v
        if len(q) > 5: g = V(q.mean(0)) - m.v.mean(0); out.append(big(q + g * r_.uniform(-.02, .075) + r_.uniform(-.012, .012, 3), bevel))
    return out

STONE = ('#35293e', '#604e67', '#a38c98'); PALE = ('#403246', '#715d73', '#b59ca4'); DARKST = ('#2a2032', '#4a3b51', '#7b6778'); BROWNST = ('#4c3d40', '#84706a', '#b3998a')
ROSY, DUSKY, PINK, VIOLET = '#ad7a72', '#8b718c', '#ff3fc4', '#bb4be2'
SEAT, HULL = '#83363f', '#5c3a3c'

def build(k):
    k.texture = 2048; k.warm = .2; k.zoom = 1.05
    k.guide = dict(size=(720, 598), turn=72, high=3, at=(0, .1, 1.88), wide=5.75, lens=110)
    k.bone('root', (0, 0, 0)); k.bone('body', (0, 0, 1.95), 'root', (0, 0, 2.5)); k.bone('neck1', (0, .30, 2.86), 'body'); k.bone('head', (0, .46, 2.96), 'neck1', (0, .8, 3.0)); k.bone('eye_l', (-.13, .86, 2.97), 'head')
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], [(-.47, .0, 1.62), (-.60, .06, 1.10), (-.66, .0, .16), (-.66, .42, .06)], 'body')
    k.chain(['arm_l_a', 'arm_l_b', 'arm_l_c'], [(-1.0, .0, 2.72), (-1.36, .06, 2.24), (-1.66, .14, 1.84), (-1.78, .22, .85)], 'body')
    r = np.random.default_rng(2)
    def put(m, c=STONE, bone='body', fit=False, mirror=False, vary=.07):
        g = 1 + r.uniform(-vary, vary); m, c_ = facets(m, lit2(*c), .16, len(k.parts)); k.add(m, c_ * g, 'boulder', bone, smooth=False, fit=fit, mirror=mirror)
    core = '#2a2033'

    # Dark core in the joints
    k.add(tube([(0, 0, 1.40), (0, 0, 1.75), (0, .0, 2.2), (0, -.02, 2.7), (0, -.05, 3.0)], [.24, .27, .46, .66, .50], 10, 10, .70, up=(0, 1, 0)), core, 'carved', 'body', smooth=False, fit=True)
    for sx, s in ((-1, 'l'), (1, 'r')):
        P = lambda n: k.bones[n.replace('_l_', '_%s_' % s)]['at']
        k.add(tube([P('arm_l_a') + V(-sx * .3, 0, 0), P('arm_l_a'), P('arm_l_b'), P('arm_l_c')], [.24, .20, .15, .18], 8, 8), core, 'carved', ['arm_%s_a' % s, 'arm_%s_b' % s, 'arm_%s_c' % s], smooth=False, power=8)
        k.add(tube([P('leg1_l_a') + V(0, 0, .1), P('leg1_l_a'), P('leg1_l_b'), P('leg1_l_c')], [.20, .21, .18, .26], 8, 8), core, 'carved', ['leg1_%s_a' % s, 'leg1_%s_b' % s], smooth=False, power=8)

    # Trunk: its right side (+x) and its left side (-x) are built differently, like the picture --
    put(boulder((.55, .28, 2.52), (.27, .30, .46), 11, ('y', -20)), PALE, fit=True)                          # slab beside the heart
    put(boulder((.60, -.02, 3.10), (.40, .38, .20), 12, ('y', 14)), STONE, fit=True)                       # hump behind it
    put(big([V(x, y, z) for x, y, z in ((.10, .62, 2.62), (-.30, .66, 2.70), (-.62, .60, 2.60), (-1.02, .34, 2.74), (.02, .60, 2.80), (-.34, .54, 3.12), (-.96, .42, 3.12), (-.30, .10, 3.26), (-.98, .02, 3.26), (-.28, -.24, 3.12), (-1.0, -.20, 3.10), (-1.04, -.1, 2.62), (-.40, -.1, 2.50), (-.66, .44, 2.52), (-.10, .40, 2.50))], 0), PALE, fit=True)   # the great slab of the left shoulder
    put(boulder((-.42, .32, 2.32), (.27, .28, .27), 14, ('y', 10)), STONE, fit=True)
    put(boulder((-.34, .12, 2.10), (.30, .30, .18), 15, ('y', 16)), DARKST, fit=True); put(boulder((.30, .14, 2.12), (.32, .30, .16), 16, ('y', -16)), DARKST, fit=True)
    for sx in (-1, 1): put(big([V(sx * x, y, z) for x, y, z in ((.02, .60, 1.94), (.02, .55, 1.72), (.48, .46, 2.16), (.54, .40, 1.96), (.44, .10, 1.72), (.10, .34, 1.64), (.10, .28, 1.98), (.48, -.24, 2.04), (.02, -.28, 1.98), (.44, -.24, 1.74), (.02, -.28, 1.64))], 0), STONE, fit=True)   # belt of the hip, bent in the middle
    put(big([(-.26, .24, 1.80), (.26, .24, 1.80), (-.24, .22, 1.58), (.24, .22, 1.58), (0, .46, 1.68), (-.10, .22, 1.34), (.10, .22, 1.34), (0, .36, 1.38), (-.28, -.24, 1.74), (.28, -.24, 1.74), (-.1, -.18, 1.36), (.1, -.18, 1.36)], 0), DARKST, fit=True)
    # the heart: a cut crystal in a hollow of glowing rock
    k.add(boulder((0, .33, 2.28), (.42, .17, .32), 17), lambda v, n: mix('#55305c', '#e346c2', smooth(.42, .12, np.hypot(v[:, 0], (v[:, 2] - 2.24) * .8))), 'carved', 'body', smooth=False, fit=True, glow=lambda v, n: 0.30 * smooth(.42, .10, np.hypot(v[:, 0], (v[:, 2] - 2.24) * .8)))
    H = V(0, .54, 2.25); o = [(math.cos(a) * w, .0, math.sin(a) * h) for a, w, h in zip(np.radians([90, 25, -25, -90, 205, 155]), (0, .145, .145, 0, .145, .145), (.27, .16, .16, .30, .16, .16))]
    v = [H + V(q) for q in o] + [H + V(q) * .42 + V(0, .10, .0) for q in o] + [H - V(0, .15, 0)]
    k.add(M(v, [(i, i + 6, (i + 1) % 6 + 6, (i + 1) % 6) for i in range(6)] + [tuple(range(6, 12))[::-1]] + [((i + 1) % 6, 12, i) for i in range(6)]).bend(lambda q: q), lambda v, n: mix('#ee3cc0', '#ffa6ec', smooth(.02, .10, v[:, 1] - H[1])), 'gem', 'body', smooth=False, glow=.45)
    # back
    put(boulder((-.42, -.32, 2.62), (.42, .28, .40), 27, ('y', -8)), STONE, fit=True); put(boulder((.42, -.32, 2.62), (.38, .28, .42), 18, ('y', 10)), PALE, fit=True)
    put(boulder((0, -.32, 2.10), (.40, .20, .26), 19), DARKST, fit=True); put(boulder((0, -.36, 3.02), (.36, .26, .20), 20), STONE, fit=True)
    for p, w, L, rad, i in (((-.40, -.56, 2.74), (-.2, -1, .65), .50, .11, 31), ((-.56, -.50, 2.62), (-.7, -1, .35), .30, .075, 32), ((.38, -.54, 2.50), (.3, -1, .5), .36, .09, 33)): gemstone(k, p, w, L, rad, VIOLET, glow=.16, seed=i, pale='#f0b0f6', tip=.42)

    # Shoulders ----------------------------------------------------------------
    put(boulder((1.24, .06, 2.92), (.29, .32, .33), 23, ('y', 8), jitter=.08), PALE, 'arm_r_a'); put(boulder((-1.24, -.10, 2.88), (.26, .34, .30), 22, ('y', -14)), STONE, 'arm_l_a')
    def shard_(at, w, L, rad, c, seed, bone): gemstone(k, at, w, L, rad, c, bone, 0, seed, lighter(c, 1.35), 6, .50)
    for at, w, L, rad, i in (((-1.06, -.12, 3.10), (-.12, -.05, 1), 1.0, .26, 1), ((-.78, -.04, 3.16), (.16, .05, 1), .56, .12, 2), ((-1.32, -.06, 3.04), (-.65, .1, 1), .58, .13, 3), ((-1.12, -.32, 3.02), (-.3, -.9, .9), .50, .12, 4)): gemstone(k, at, w, L, rad, VIOLET, 'arm_l_a', .17, i, '#f2b2f6', 6, .42)
    shard_((.98, -.16, 3.10), (-.14, -.1, 1), .86, .21, ROSY, 5, 'arm_r_a'); shard_((1.16, .04, 3.08), (.08, .1, 1), .52, .16, DUSKY, 6, 'arm_r_a')

    # Arms: brown upper arms, dark elbows, enormous fists -------------------------
    put(boulder((1.22, .06, 2.42), (.23, .25, .27), 32, ('y', 24)), BROWNST, 'arm_r_a'); put(boulder((1.42, .08, 2.12), (.18, .20, .16), 34, ('y', 24)), DARKST, 'arm_r_b')
    put(boulder((-1.16, .06, 2.52), (.36, .25, .24), 33, ('y', -28)), BROWNST, 'arm_l_a'); put(boulder((-1.50, .10, 2.26), (.20, .22, .18), 35, ('y', -28)), DARKST, 'arm_l_b')
    def side(px, py, y=0.0): return V(-px / 188, y, -py / 188)                     # offsets measured in the drawing (its right = -x)
    c = V(-1.90, .20, 1.66)                                                          # its left, split by glowing cracks
    f = hull([c + side(x, y, d) for x, y, d in ((-150, 0, .22), (-60, -170, .25), (20, -205, .20), (105, -150, .15), (150, -30, .15), (130, 120, .20), (60, 185, .22), (-60, 190, .25), (-140, 120, .20), (-110, -90, .48), (20, -120, .62), (100, 10, .56), (0, 60, .68), (-60, 150, .52), (80, 130, .48), (-120, 40, .45),
                                                 (-120, 0, -.30), (-40, -150, -.40), (70, -140, -.42), (120, 20, -.38), (80, 140, -.36), (-60, 150, -.38), (0, 0, -.62))])
    seeds = [c + side(x, y, d) for x, y, d in ((-55, -80, .36), (64, -112, .34), (116, 30, .32), (-8, 84, .42), (-128, 70, .24), (-122, 135, .22), (0, -60, -.42), (40, 95, -.42), (-70, 40, -.42))]
    for i, m in enumerate(shatter(f, seeds, .055, .012)): put(m, (STONE, PALE, STONE, STONE, PALE, STONE, STONE, PALE, DARKST)[i], 'arm_l_c')
    k.add(M(c + (f.v - c) * .93, f.f), '#ff3cc4', 'glow', 'arm_l_c', smooth=False, glow=.7)
    c = V(1.74, .20, 1.52)                                                            # its right, whole, with finger blocks and brown shards
    f = big([c + side(x * 1.18, y * 1.10, d * 1.12) for x, y, d in ((20, -165, .10), (50, -130, .26), (-10, -100, .40), (100, -60, .10), (105, 50, .18), (40, 40, .52), (-20, 10, .58), (-118, -40, .10), (-125, 20, .16), (-70, 60, .44), (-70, 140, .20), (-20, 130, .36), (60, 110, .22), (-95, 90, .10),
                                              (20, -140, -.24), (90, 0, -.40), (-100, 10, -.36), (-60, 120, -.30), (50, 100, -.34), (0, -20, -.54))], 0, .12)
    put(f, PALE, 'arm_r_c')
    for x, y, d, h, i in ((112, -42, .12, (.23, .28, .33), 41), (56, 78, .50, (.23, .20, .22), 42), (6, 134, .46, (.27, .22, .22), 43), (100, 66, -.10, (.19, .26, .26), 44)): put(boulder(c + side(x, y, d), h, i, ('y', 12)), PALE if i != 44 else STONE, 'arm_r_c')
    shard_(c + side(-50, -84, .12), (.12, .0, 1), .74, .20, ROSY, 7, 'arm_r_c'); shard_(c + side(-92, -34, .14), (.12, .1, 1), .62, .18, DUSKY, 8, 'arm_r_c'); shard_(c + side(-124, 20, .12), (.30, .1, 1), .46, .15, DUSKY, 9, 'arm_r_c')

    # Legs ------------------------------------------------------------------------
    put(boulder((.52, .06, 1.58), (.36, .34, .36), 51, ('y', -20)), BROWNST, 'leg1_r_a'); put(boulder((.62, .12, 1.22), (.25, .28, .17), 52, ('y', 6)), BROWNST, 'leg1_r_a')
    put(boulder((-.50, .06, 1.50), (.29, .33, .46), 53, ('y', 12)), BROWNST, 'leg1_l_a'); put(boulder((-.60, .12, 1.14), (.20, .24, .14), 54), DARKST, 'leg1_l_b')
    put(boulder((.68, -.02, .60), (.50, .44, .61), 56, taper=.56, jitter=.10, cut=.50), STONE, 'leg1_r_b'); put(boulder((-.68, -.02, .56), (.44, .42, .57), 58, taper=.62, jitter=.10, cut=.50), STONE, 'leg1_l_b')
    def foot(x, y, h, seed, bone, c=PALE, peak=.25): m = boulder((x, y, h[2] * .42), h, seed, None, .50, .12, .5, 0, peak); m.v[:, 2] = np.maximum(m.v[:, 2], .0); put(m, c, bone)
    foot(.70, .42, (.50, .34, .40), 61, 'leg1_r_c'); foot(1.02, .32, (.26, .26, .24), 62, 'leg1_r_c', ('#4c3d40', '#8c7270', '#b89c92')); foot(-.86, .42, (.42, .32, .31), 63, 'leg1_l_c'); foot(-.44, .36, (.22, .22, .17), 64, 'leg1_l_c', STONE)
    foot(.66, -.36, (.40, .26, .24), 65, 'leg1_r_c', STONE); foot(-.68, -.36, (.38, .26, .22), 66, 'leg1_l_c', STONE)

    # Head: a helmet with a long chin, sunk between the shoulders ---------------------
    h = V(0, .68, 3.07); hd = lambda pts, bev=.012: hull([h + V(sx * x, y, z) for x, y, z in pts for sx in (-1, 1)], bev)
    put(hd([(.31, .13, .13), (.36, -.06, .13), (.0, .345, .035), (.02, .30, .13), (.17, .245, .085), (.20, .10, .32), (.02, .14, .40), (.25, -.28, .36), (.06, -.34, .46), (.33, -.30, .10), (.12, -.30, -.12)]), PALE, 'head')
    put(hd([(.04, .255, -.02), (.21, .15, .02), (.035, .18, -.40), (.12, .13, -.26), (.05, -.05, -.28), (.23, -.02, -.10), (.035, .275, -.15)]), PALE, 'head')
    e = h + V(-.130, .215, .000); k.bones['eye_l']['at'] = e; k.bones['eye_r']['at'] = e * V(-1, 1, 1); fr = frame(e, (-.32, 1, -.05), (-.30, 0, 1))
    k.add(hull([(x, y, z) for x, y in ((-.105, .012), (-.02, .046), (.085, .024), (.11, -.012), (.02, -.050), (-.065, -.040)) for z in (-.03, .010)], .004).at(fr), '#301a38', 'velvet', 'head', smooth=False, mirror=True)
    k.add(hull([(x, y, z) for x, y in ((-.078, .008), (-.02, .026), (.060, .014), (.078, -.008), (.02, -.030), (-.045, -.024)) for z in (-.03, .024)], .004).at(fr), PINK, 'glow', 'eye_l', smooth=False, glow=.75, mirror=True)
    k.add(ball((0, 0, .022), (.024, .009, .006), 2).at(fr), '#ffb4ec', 'eye', 'eye_l', glow=.8, mirror=True)

    # Saddle: a pilot's seat on the shoulders ---------------------------------------
    top = V(0, -.30, 3.70); red = SEAT
    k.sockets(top, top + V(-.17, .43, .22), top + V(-.25, .38, -.46), 'body', h + V(0, .42, -.28), 'head', h + V(0, -.1, .72))
    k.layer = 'saddle'
    k.seat(top, .62, .56, .66, red, HULL, GOLD, 'metal', red, emblem=None, caps=None, lean=11)
    for z in (.20, .40):
        for x in (-.14, .0, .14): k.add(box(top + V(x, -.325 - (z - .02) * .19, z), (.062, .030, .085), .022, ('x', 11), 1), lighter(red, 1.15), 'leather', 'seat', smooth=True)
    k.add(box(top + V(0, 0, -.16), (.34, .36, .055), .015, segments=1), HULL, 'wood', 'seat')
    for sx in (-1, 1):
        k.add(tube([top + V(sx * .30, -.34, -.16), top + V(sx * .33, .0, -.13), top + V(sx * .33, .30, -.14), top + V(sx * .36, .46, -.30), top + V(sx * .38, .50, -.52)], .040, 7, 14, 1.2), GOLD, 'metal', 'seat', smooth=True)
        k.add(tube([top + V(sx * .31, -.30, -.16), top + V(sx * .36, -.38, -.36), top + V(sx * .36, -.38, -.62)], .038, 7, 7), GOLD, 'metal', 'seat', smooth=True)
        k.add(tube([top + V(sx * .33, -.30, .26), top + V(sx * .335, .02, .26), top + V(sx * .335, .10, .22), top + V(sx * .33, .12, -.10)], .028, 6, 12, 1.2), HULL, 'leather', 'seat', smooth=True)
        k.add(box(top + V(sx * .25, .38, -.50), (.09, .13, .018), .006, segments=1), GOLD, 'metal', 'seat'); k.add(tube([top + V(sx * .25, .30, -.50), top + V(sx * .29, .20, -.30), top + V(sx * .31, .16, -.15)], .018, 6, 6), GOLD, 'metal', 'seat', smooth=True)
    grip(k, top + V(-.18, .44, -.18), top + V(.18, .44, -.18), .42, (0, 0, 1), .026)
    k.add(tube([top + V(-.34, .42, -.22), top + V(.34, .42, -.22)], .024, 6, 2), GOLD, 'metal', 'seat', smooth=True)
    for sx in (-1, 1):   # shoulder straps down to the belt
        ax = unit(V(1.45, 0, sx * .52)); cc = V(sx * .24, 0, 2.45)
        P, O = k.loop(cc, ax, 100, 246, 26, .022); k.strap(P, O, .125, .020, '#6e4638'); i = 13; k.buckle(P[i] + O[i] * .02, O[i], P[i] - P[i + 1], .095)
        P, O = k.loop(cc, ax, 90, -66, 18, .022); k.strap(P, O, .125, .020, '#6e4638')
    k.girth((0, 0, 1.79), (0, .03, 1), 0, 360, .135, .018, 34, color='#6e4638', buckles=(200, 340))
    P, O = k.loop((0, 0, 1.79), (0, .03, 1), 269, 271, 3, .05); belt = P[1]

    k.layer = 'reinforced'
    fr = frame(belt + V(0, 0, -.01), (0, 1, 0), (0, 0, 1)); q = [(-.17, .10), (-.10, .16), (.10, .16), (.17, .10), (.13, -.08), (0, -.20), (-.13, -.08)]
    k.add(slab(q, .035, .008).at(fr), GOLD, 'metal', 'body'); k.add(slab([(x * .72, y * .72) for x, y in q], .046, .004).at(fr), HULL, 'leather', 'body')
    for sx in (-1, 1):
        for y in (-.22, .18): k.buckle(top + V(sx * .372, y, -.13), (sx, 0, 0), (0, 0, 1), .055, GOLD, 'seat')
        k.add(tube([top + V(sx * .43, -.10, -.52), top + V(sx * .43, -.10, .30)], .036, 7, 4), '#6a4436', 'wood', 'seat', smooth=True)
        for z in (-.50, .0, .30): k.add(ring(top + V(sx * .43, -.10, z), (0, 0, 1), .040, .016, 8, 4), GOLD, 'metal', 'seat', smooth=True)
        k.add(tube([top + V(sx * .43, -.10, .30), top + V(sx * .43, -.10, .40)], [.045, .075], 7, 3), '#6a4436', 'wood', 'seat')
        k.add(tube([top + V(sx * .43, -.10, -.16), top + V(sx * .30, -.10, -.16)], .024, 6, 2), GOLD, 'metal', 'seat', smooth=True)
        P, O = k.loop(V(sx * .24, 0, 2.45), unit(V(1.45, 0, sx * .52)), 128, 226, 7, .044); rivets(k, P, O, .020)
    k.layer = 'advanced'
    k.gem(belt + V(0, .035, -.01), (0, 1, 0), (0, 0, 1), .085, PINK)
    for sx in (-1, 1):
        c = top + V(sx * .43, -.10, .40); m = crystal(c - V(0, 0, .02), (0, 0, 1), .26, .075, 6, .55, .5); k.add(m, mix(PINK, '#ffc4f2', m.t), 'crystal', 'seat', smooth=False, glow=.75)
        k.gem(top + V(sx * .30, .46, -.05), (sx * .3, 1, 0), (0, 0, 1), .04, PINK, 'seat')
    k.gem(top + V(0, -.40, .66), (0, 1, -.2), (0, 0, 1), .055, PINK, 'seat')
    k.layer = 'armor'
    for sx, s in ((-1, 'l'), (1, 'r')):
        shield(k, (sx * .58, .425, .66), (0, 1, .10), (0, 0, -1), (.20, .24), '#6d6478', bone='leg1_%s_b' % s, thick=.035, gem=PINK)
        shield(k, V(sx * 1.16, .485, 2.80) if sx < 0 else V(1.14, .46, 2.80), (sx * .2, 1, .15), (0, 0, -1), (.20, .22), '#6d6478', bone='arm_%s_a' % s, thick=.04)
        shield(k, V(sx * .50, .435, 1.42), (sx * .1, 1, .1), (0, 0, -1), (.17, .19), '#6d6478', bone='leg1_%s_a' % s, thick=.035)
    k.layer = 'bags'
    P, O = k.loop((0, 0, 1.79), (0, .03, 1), 221, 223, 3, .03); k.bag(P[1] + V(0, 0, -.02), O[1], (0, 0, 1), (.36, .28, .20), '#6e4638', 'body')
    P, O = k.loop((0, 0, 1.79), (0, .03, 1), 60, 62, 3, .03); k.bag(P[1] + V(0, 0, -.02), O[1], (0, 0, 1), (.30, .24, .16), '#6e4638', 'body')
    k.roll(top + V(-.30, -.52, -.16), top + V(.30, -.52, -.16), .095, '#6b5a86', 'seat')
    k.layer = 'decor'
    P, O = k.loop((0, 0, 1.79), (0, .03, 1), 193, 195, 3, .12); k.lantern(P[1] + V(0, 0, .02), .085, '#ff7ae0', 'body')
    k.banner((0, .435, 1.70), (0, 1, .1), (0, 0, 1), (.26, .44), '#6e3a78', bone='body')
    for sx in (-1, 1): k.banner(top + V(sx * .43, -.10, .27) + V(sx * .045, 0, 0), (sx, 0, 0), (0, 0, 1), (.20, .38), '#6e3a78', bone='seat')
