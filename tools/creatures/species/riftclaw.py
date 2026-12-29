"""Riftclaw, a mantis of dark chitin. The faceted helpers at the top are also used by the other hostile species."""
from kit import *
from kit import _bm

# ---------------------------------------------------------------- faceted helpers

def lit(dark, light, lo=-.6, hi=.8):
    """Colour by how much a surface looks up."""
    return lambda v, n: mix(dark, light, smooth(lo, hi, n[:, 2]))

def chip(m, amount=.01, seed=0):
    """Small random dents, so that flat faces catch the light differently."""
    r = np.random.default_rng(int(seed) % 99991); o = m.copy(); o.v = o.v + r.uniform(-amount, amount, o.v.shape); return o

def limb(points, radii, sides=6, rings=None, dent=.008, seed=0, **kw):
    return chip(tube(points, radii, sides, rings or len(points) * 2, **kw), dent, seed)

def shard(at, way, up, length, width, thick=.05, seed=0, bevel=.006, ridge=1.0, blunt=0.0):
    """Pointed scale with a ridge: starts at `at`, points along `way`, its outer side looks along `up`."""
    r = np.random.default_rng(int(seed) % 99991); w, l = width / 2, length; j = lambda a: a * r.uniform(.9, 1.1)
    p = [(-w * j(.62), 0, 0), (w * j(.62), 0, 0), (-w * j(1), l * j(.36), 0), (w * j(1), l * j(.36), 0),
         (-w * j(.66), l * j(.72), 0), (w * j(.66), l * j(.72), 0), (w * r.uniform(-.1, .1) - w * blunt, l, 0), (w * blunt, l, .001),
         (0, l * .02, thick * .7), (w * r.uniform(-.15, .15), l * j(.42), thick * ridge), (w * r.uniform(-.1, .1), l * .75, thick * ridge * .7),
         (-w * .5, l * .10, -thick * .5), (w * .5, l * .10, -thick * .5), (0, l * .6, -thick * .5)]
    y = unit(way); z = unit(V(up) - y * (V(up) @ y)); fr = np.eye(4)
    fr[:3, 0], fr[:3, 1], fr[:3, 2], fr[:3, 3] = np.cross(y, z), y, z, V(at)
    return hull(p, bevel).at(fr)

def blade(points, widths, thicks, across, rings=10, dent=0.0, seed=0, ridge=.15):
    """Curved blade, horn or fin with a sharp front and back edge. widths = half widths along `across`. M.t 0..1."""
    c = curve([np.concatenate([V(p), [w, t]]) for p, w, t in zip(points, widths, thicks)], rings)
    pos, way = c[:, :3], np.gradient(c[:, :3], axis=0); v, f, t = [], [], []
    for i in range(rings):
        d = unit(way[i]); a = unit(V(across) - d * (V(across) @ d)); s = np.cross(d, a); w, h = max(c[i, 3], .001), max(c[i, 4], .001)
        for x, y in ((1, 0), (ridge, 1), (-1, 0), (ridge, -1)): v.append(pos[i] + a * w * x + s * h * y); t.append(i / (rings - 1))
    for i in range(rings - 1):
        for s in range(4):
            a, b = i * 4 + s, i * 4 + (s + 1) % 4; f.append((a, a + 4, b + 4, b))
    f += [(0, 1, 2, 3), tuple(range((rings - 1) * 4, rings * 4))[::-1]]
    m = M(v, f); m.t = np.array(t)
    return chip(m, dent, seed) if dent else m

def outward(m):
    """Faces turned so that they look outwards."""
    return kit_bm(m)

def kit_bm(m):
    def work(bm): bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    t = m.t; o = _bm(m, work); o.t = t
    return o

def crack(k, points, width=.022, color='#45f0ee', bone='body', seed=0, jag=.03, glow=1.0, lift=.004, step=.07):
    """Glowing crack that lies on the fit=True parts near the given points."""
    r = np.random.default_rng(int(seed) % 99991); q = []
    for a, b in zip(points[:-1], points[1:]):
        a, b = V(a), V(b); n = max(2, int(np.linalg.norm(b - a) / step))
        for i in range(n): q.append(a + (b - a) * i / n + (r.uniform(-jag, jag, 3) if len(q) else 0))
    q.append(V(points[-1])); near = [k.nearest(p) for p in q]
    P = np.array([p + n * lift for p, n in near]); N = np.array([k_nor(k, p) for p in q]); T = np.gradient(P, axis=0); v, f = [], []
    for i in range(len(P)):
        a = unit(np.cross(unit(T[i]), N[i])); w = width * (.35 + .65 * math.sin(math.pi * min(.97, max(.12, i / (len(P) - 1))))) * r.uniform(.8, 1.2)
        for x, z in ((-1, -.012), (-.6, .004), (.6, .004), (1, -.012)): v.append(P[i] + a * x * w * .5 + N[i] * z)
    for i in range(len(P) - 1):
        for s in range(3): f.append((i * 4 + s, i * 4 + s + 1, i * 4 + s + 5, i * 4 + s + 4))
    k.add(M(v, f), color, 'glow', bone, smooth=True, glow=glow)

def skin(k, center, d, lift=0.0):
    """Where the body's surface is, seen from a point inside it in direction d."""
    d = unit(d); return k.on_body(V(center) + d * 1.2, -d, lift)

def k_nor(k, p):
    hit, n, _, _ = k._fit().find_nearest(Vector(tuple(V(p)))); n = V(tuple(n)); d = V(p) - V(tuple(hit))
    return -n if n @ d < 0 and np.linalg.norm(d) > .003 else n

def almond(at, out, along_, length, height, bulge=.03, pinch=1.0, detail=3):
    """Lens-shaped eye with two pointed corners."""
    o = unit(out); fr = frame(at, o, along_)
    m = ball((0, 0, 0), (1, 1, 1), detail)
    v = m.v; v = np.stack([v[:, 0] * height / 2 * (1 - np.abs(v[:, 1]) ** 2 * .55 * pinch), v[:, 1] * length / 2, v[:, 2] * bulge], 1)
    return M(v, m.f).at(fr)

def shield(k, at, out, up, w, h, bone, gem='#4ff0ee', body='#6b5a52', rim=GOLD, thick=.05, layer2='advanced'):
    """Pointed shield with a golden rim and a crystal star."""
    fr = frame(at, out, up); q = [(-.55 * w, h * .8), (0, h), (.55 * w, h * .8), (w, h * .1), (.5 * w, -h * .72), (0, -h), (-.5 * w, -h * .72), (-w, h * .1)]
    k.add(hull([(x, y, 0) for x, y in q] + [(x * .8, y * .84, thick) for x, y in q], .006).at(fr), rim, 'metal', bone)
    k.add(hull([(x * .74, y * .78, thick * .9) for x, y in q] + [(x * .45, y * .5, thick * 1.5) for x, y in q], .005).at(fr), body, 'metal', bone)
    old = k.layer; k.layer = layer2 or old
    k.gem((fr @ V(0, 0, thick * 1.45, 1))[:3], out, up, min(w, h) * .42, gem, bone); k.layer = old


# ---------------------------------------------------------------- the creature

DARK_, MID, LIGHT, CYAN = '#452c50', '#6a4176', '#93588f', '#3fe9ea'

def build(k):
    k.zoom = .95
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.05, 1.50), 'root', (0, .30, 1.55))
    k.chain(['neck1', 'neck2', 'head'], [(0, .42, 1.66), (0, .66, 2.08), (0, .86, 2.46), (0, 1.25, 2.52)], 'body')
    k.bone('jaw', (0, 1.02, 2.38), 'head', (0, 1.24, 2.26)); k.bone('eye_l', (-.20, 1.10, 2.56), 'head')
    k.chain(['tail1', 'tail2', 'tail3'], [(0, -.55, 1.52), (0, -.98, 1.52), (0, -1.36, 1.40), (0, -1.98, 1.08)], 'body')
    S, E, W = V(-.20, .56, 2.00), V(-.46, .74, 1.40), V(-.62, 1.24, 2.02)
    scy = [W + V(.01, -.05, -.05), V(-.66, 1.50, 1.92), V(-.70, 1.68, 1.52), V(-.70, 1.70, .98), V(-.66, 1.42, .20)]
    k.chain(['arm_l_a', 'arm_l_b', 'arm_l_c'], [S, E, W, scy[4]], 'neck1')
    legs = {'leg1': (V(-.20, .26, 1.36), V(-.42, .40, 1.14), V(-.88, .72, 1.52), V(-1.06, .98, 0)),
            'leg2': (V(-.20, -.26, 1.36), V(-.46, -.42, 1.16), V(-.92, -.74, 1.58), V(-1.22, -1.12, 0))}
    for n, (h, d, e, f) in legs.items(): k.chain([n + '_l_a', n + '_l_b', n + '_l_c'], [h, e, e + (f - e) * .90, f], 'body')
    ant = [V(-.07, 1.06, 2.76), V(-.13, 1.04, 3.08), V(-.22, .78, 3.38), V(-.32, .36, 3.50), V(-.42, -.12, 3.34)]
    k.chain(['ant_l_1', 'ant_l_2', 'ant_l_3', 'ant_l_4'], ant, 'head')

    # Trunk: chest, waist and abdomen in one faceted piece ------------------
    trunk = blend([ball((0, .12, 1.50), (.31, .46, .29), 4), ball((0, -.32, 1.52), (.30, .40, .27), 4), ball((0, .40, 1.62), (.23, .24, .28), 3),
        tube([(0, .36, 1.60), (0, .56, 1.98), (0, .74, 2.28), (0, .88, 2.46)], [.23, .185, .15, .13], 12, 14),
        tube([(0, -.40, 1.52), (0, -.80, 1.52), (0, -1.15, 1.47), (0, -1.50, 1.33), (0, -1.85, 1.14)], [.27, .38, .32, .17, .03], 14, 16, .86)], .045, 5, 1500)
    k.add(trunk, lambda v, n: mix('#38243f', mix('#4e3158', '#653f70', smooth(1.5, 2.3, v[:, 2])), smooth(-.5, .7, n[:, 2])), 'chitin',
          ['body', 'neck1', 'neck2', 'head', 'tail1', 'tail2', 'tail3'], smooth=False, fit=True)

    # Abdomen: overlapping plates, from the end forwards --------------------
    r = np.random.default_rng(3)
    rows = [(-1.58, .56, .22, 3, 66, 'tail3'), (-1.30, .62, .32, 3, 84, 'tail3'), (-.98, .66, .44, 5, 118, 'tail2'), (-.70, .68, .46, 5, 122, 'tail1'), (-.46, .60, .42, 4, 104, 'tail1')]
    for i, (y, L, w, count, fan, b) in enumerate(rows):
        cz = np.interp(-y, [.4, .8, 1.15, 1.5, 1.8], [1.52, 1.52, 1.47, 1.33, 1.16])
        for j in sorted(range(count), key=lambda j: -abs(j - (count - 1) / 2)):
            side = abs(j - (count - 1) / 2); a = math.radians((j - (count - 1) / 2) * fan / (count - 1) * 1.5 + r.uniform(-3, 3)); d = V(math.sin(a), 0, math.cos(a))
            p, n = k.on_body(V(0, y + .16, cz) + d * 1.2, -d, .010)
            way = V(-d[0] * .22, -1, -.12 - .07 * (4 - i) + .16 * (side < 1.2))       # tips stand off the body
            m = shard(p, way, n + V(0, .2, 0), L * (1 - .10 * side), w * r.uniform(.98, 1.1), .10, i * 9 + j, .010, blunt=.05)
            k.add(m, lit('#55335f', LIGHT if side < 1.2 else '#7c4b80'), 'chitin', b, smooth=False, vary=.12)
    k.add(blade([(0, -1.50, 1.36), (0, -1.86, 1.17), (0, -2.18, .92)], [.12, .085, .004], [.12, .075, .004], (0, 0, 1), 5), lit('#452c50', '#7c4b80'), 'chitin', 'tail3', smooth=False)
    # glowing seams below the abdomen
    for i, (y, z) in enumerate(((-.66, 1.24), (-.90, 1.21), (-1.14, 1.20), (-1.36, 1.22))):
        for sx in (-1, 1):
            p, n = k.on_body((sx * 1.2, y, z + .06), (-sx, 0, .10), .0)
            k.add(shard(p + V(0, .05, .02), (0, -1, -.10), n + V(0, 0, -.6), .24, .15, .035, i, 0), CYAN, 'glow', ['tail1', 'tail2'][i > 1], smooth=False, glow=.9)

    # Chest plates and glowing cracks --------------------------------------
    for sx in (-1, 1):
        c = lambda *p: [(sx * x, y, z) for x, y, z in p]
        crack(k, c((.34, .34, 1.72), (.40, .16, 1.60), (.40, .02, 1.50)), .034, CYAN, 'body', 1, .02)
        crack(k, c((.40, .02, 1.50), (.36, .10, 1.34), (.28, .20, 1.24)), .030, CYAN, 'body', 2, .02)
        crack(k, c((.40, .02, 1.50), (.40, -.18, 1.46), (.38, -.36, 1.34), (.30, -.44, 1.24)), .034, CYAN, 'body', 3, .02)
        crack(k, c((.40, -.18, 1.46), (.38, -.24, 1.60), (.34, -.30, 1.70)), .022, CYAN, 'body', 4, .015)
        crack(k, c((.24, .50, 1.86), (.30, .42, 1.76), (.34, .34, 1.72)), .024, CYAN, 'body', 5, .012)
        for i, (y, z, L) in enumerate(((.62, 1.92, .34), (.50, 1.70, .36))):    # throat side
            p, n = k.on_body((sx * 1.0, y, z), (-sx, -.25, 0), .008)
            k.add(shard(p, (sx * .05, -.35, -1), n, L, .22, .045, 20 + i), lit(DARK_, MID), 'chitin', ['neck2', 'neck1'][i], smooth=False)
    # Neck: a comb of plates down the back
    for i, (y, z, L, w, b) in enumerate(((.46, 1.80, .40, .40, 'neck1'), (.57, 1.99, .38, .38, 'neck1'), (.68, 2.18, .34, .34, 'neck2'), (.79, 2.34, .28, .28, 'neck2'))):
        for x in (0, -.12, .12):
            p, n = skin(k, (0, y, z), (x * 6, -1, .45))
            k.add(shard(p - n * .02, (x * 1.6, -.62 if x == 0 else -.45, -.62), n, L * (1 if x == 0 else .86), w * (.8 if x == 0 else .66), .07, 30 + i * 3 + int(x * 10), .008), lit(MID, LIGHT), 'chitin', b, smooth=False, vary=.08)
    for y, z in ((.80, 2.34), (.66, 2.14), (.52, 1.90)):                         # breast
        p, n = skin(k, (0, y, z), (0, 1, -.35), .004)
        k.add(shard(p, (0, -.45, -1), n, .36, .24, .04, int(y * 100)), lit(DARK_, MID), 'chitin', 'neck2' if y > .6 else 'neck1', smooth=False)

    # Head ------------------------------------------------------------------
    H = np.eye(4); H[:3, :3] = rot('x', -16) * 1.12; H[:3, 3] = (0, .96, 2.56)
    hp = lambda *p: (H @ np.append(V(*p), 1))[:3]
    def head(m, c=lit(DARK_, LIGHT, -.4, .9), kind='chitin', b='head', **kw): k.add(m.at(H), c, kind, b, smooth=kw.pop('smooth', False), **kw)
    sk = [(.075, .38, -.10), (.05, .40, -.18), (.21, .14, .05), (.12, .02, .20), (.13, -.24, .17), (.20, -.22, .0), (.23, .02, -.08), (.12, -.18, -.14), (.09, .20, -.20)]
    head(hull([(s * x, y, z) for x, y, z in sk for s in (-1, 1)], .010))
    head(shard((0, -.20, .20), (0, 1, -.10), (0, 0, 1), .40, .24, .07, 1, .008), lit(MID, LIGHT))           # crown
    head(shard((0, .08, .185), (0, 1, -.72), (0, .7, 1), .44, .22, .07, 2, .008), lit(MID, LIGHT))           # bridge of the nose
    for sx in (-1, 1):
        head(shard((sx * .13, .33, .015), (sx * .30, -1, .20), (sx * .35, 0, 1), .86, .20, .075, 4, .009), lit(MID, LIGHT))      # brow, swept back to a horn
        head(shard((sx * .09, .10, .135), (sx * .22, -1, .20), (sx * .2, 0, 1), .44, .20, .06, 5, .008), lit(MID, LIGHT))
        head(shard((sx * .10, .34, -.17), (sx * .32, -1, .02), (sx * 1, 0, -.6), .56, .13, .05, 6, .007), lit(DARK_, MID))   # cheek
        head(shard((sx * .05, .24, .05), (sx * .06, 1, -.95), (sx * .5, .7, .4), .30, .15, .05, 7, .006), lit(MID, LIGHT))
    e = hp(-.215, .125, -.035); eo = unit(H[:3, :3] @ V(-1, .50, .05)); ea = H[:3, :3] @ V(-.45, -1, .34)
    k.bones['eye_l']['at'] = e; k.bones['eye_r']['at'] = e * V(-1, 1, 1)
    k.add(almond(e - unit(eo) * .012, eo, ea, .40, .20, .040), '#2a1830', 'chitin', 'eye_l', smooth=True, mirror=True)
    k.add(almond(e, eo, ea, .33, .150, .055), CYAN, 'glow', 'eye_l', smooth=True, glow=.75, mirror=True)
    k.add(almond(e + unit(eo) * .034 + V(0, .02, 0), eo, ea, .13, .062, .026), '#c8fffb', 'glow', 'eye_l', smooth=True, glow=1, mirror=True)
    # beak
    head(blade([(0, .30, -.08), (0, .42, -.16), (0, .44, -.30)], [.06, .055, .004], [.075, .05, .004], (0, 1, 0), 5), lit(DARK_, MID))
    for sx in (-1, 1): k.add(blade([hp(sx * .075, .20, -.17), hp(sx * .095, .33, -.24), hp(sx * .012, .40, -.30)], [.05, .042, .003], [.035, .03, .003], H[:3, :3] @ V(0, .5, -1), 6), lit('#4a2f52', MID), 'chitin', 'jaw', smooth=False)

    # Feelers
    a = tube(ant, [.040, .036, .030, .021, .003], 5, 26)
    k.add(a, mix(mix('#7c4f87', '#d8637f', smooth(.05, .30, a.t)), '#8a3f62', smooth(.80, 1, a.t)), 'chitin', [f'ant_l_{i}' for i in range(1, 5)], smooth=False, mirror=True)
    k.add(limb([ant[0] - V(0, .02, .06), ant[0] + V(-.005, 0, .09)], [.062, .040], 6, 3), MID, 'chitin', 'ant_l_1', smooth=False, mirror=True)

    # Arms with scythes ------------------------------------------------------
    def arm(m, c, b, kind='chitin', **kw): k.add(m, c, kind, b, smooth=False, mirror=True, **kw)
    arm(ball(S, (.12, .13, .14), 2), lit(DARK_, MID), 'arm_l_a')
    arm(limb([S, S + (E - S) * .45 + V(-.02, .02, 0), E], [.095, .098, .072], 6, 5, seed=1), lit(DARK_, MID), 'arm_l_a')
    arm(shard(S + V(-.09, .02, .12), E - S + V(-.05, 0, 0), (-1, .2, .3), .50, .20, .05, 11), lit(MID, LIGHT), 'arm_l_a')
    arm(ball(E, (.092, .10, .092), 2), lit(DARK_, MID), 'arm_l_b')
    mid = (E + W) / 2
    arm(limb([E, mid + V(-.01, -.03, .03), W], [.080, .115, .098], 6, 6, seed=2), lit(DARK_, MID), 'arm_l_b')
    arm(shard(E + V(-.05, -.02, .05), W - E, (-1, -.3, .4), .50, .20, .05, 12), lit(MID, LIGHT), 'arm_l_b')
    arm(shard(E + (W - E) * .42 + V(-.01, -.06, .06), W - E, (-.4, -.8, .6), .50, .21, .05, 13), lit(MID, LIGHT), 'arm_l_b')
    sc = curve(scy, 60)
    bl = kit_bm(blade(scy, [.10, .22, .215, .135, .003], [.085, .09, .07, .045, .003], (0, 1, .25), 16, .004, 3, .25))
    def ice(t): return mix(mix('#744779', '#9a80b8', smooth(.38, .56, t)), '#7df5f2', smooth(.55, .78, t))
    arm(bl, ice(bl.t), 'arm_l_c', glow=smooth(.52, .82, bl.t) * .75)
    for i, t in enumerate((.44, .32, .20, .08, -.02)):                         # plates: outer side, front edge, inner side
        j = max(0, int(t * 59)); p = sc[j]; w = unit(sc[min(j + 7, 59)] - sc[j]); wd = np.interp(t, [0, .25, .5, .75, 1], [.10, .22, .215, .135, .0]); fw = unit(V(0, 1, .25) - w * (V(0, 1, .25) @ w))
        for sd, q, up, s in ((-1, -.30, -.2, .9), (1, -.10, 0, 1), (-1, .25, .0, 1), (1, .72, .75, .95), (-1, .75, .75, 1)):
            m = shard(p + V(sd * .074 * (1 - .4 * abs(q)), 0, 0) + fw * wd * q, w + fw * (.12 * q) + V(sd * .07, 0, 0), V(sd, 0, 0) + fw * up, (.38 if i == 0 else .44) * s, .24 * s, .055, i * 5 + sd + 1, 0)
            along_t = np.clip(t + (m.v - p) @ w / 1.95, 0, 1)
            arm(m, mix(mix('#5c3768', '#a0639a', smooth(-.2, .5, (m.v - p) @ fw / wd * .5)), ice(along_t), smooth(.36, .62, along_t)), 'arm_l_c', glow=smooth(.56, .85, along_t) * .6, vary=.08)
    for i, t in enumerate((.30, .41, .52, .62)):                           # saw teeth behind
        j = int(t * 59); p = sc[j]; w = unit(sc[min(j + 5, 59)] - sc[j]); wd = np.interp(t, [0, .25, .5, .75, 1], [.10, .22, .215, .135, .0]); fw = unit(V(0, 1, .25) - w * (V(0, 1, .25) @ w))
        arm(shard(p - fw * wd * .42, w - fw * .55, (-1, 0, 0), .36 - .04 * i, .16, .036, 60 + i, .003), CYAN, 'arm_l_c', 'glow', glow=.85)

    # Walking legs -----------------------------------------------------------
    for n, (h, d, e, f) in legs.items():
        a, b, c = n + '_l_a', n + '_l_b', n + '_l_c'; out = unit(V(f[0], f[1] - h[1], 0)); g = f - e; s = 1 if n == 'leg2' else .94
        arm(limb([h + V(.06, 0, .04), d], [.12, .085], 6, 4, seed=4), lit('#4b3153', DARK_), a)
        arm(ball(d, .092, 2), lit(DARK_, MID), a)
        arm(limb([d, (d + e) / 2 + V(0, 0, .03), e], [.080, .090, .074], 6, 5, seed=5), lit(DARK_, MID), a)
        arm(shard(d + (e - d) * .12 + V(0, 0, .07), e - d, (0, 0, 1), .50, .17, .04, 14), lit(MID, LIGHT), a)
        arm(limb([e + V(0, 0, .02), e + g * .30, e + g * .62, e + g * .97, f], [.085 * s, .095 * s, .066 * s, .024, .004], 6, 10, .006, 6), lit('#553659', DARK_), [b, c])
        for i, (t, L, w) in enumerate(((.40, .40, .14), (.20, .46, .18), (-.03, .48, .20))):  # sheaths, one over the other
            for q in (0, 118, -118):
                o = rot(tuple(unit(g)), q) @ unit(out - unit(g) * (out @ unit(g)))
                arm(shard(e + g * t + o * .045 * s, g / np.linalg.norm(g) + o * .10, o, L, w * (1 if q == 0 else .82), .05, 70 + i * 3 + (q > 0), 0), lit(MID, LIGHT, -.7, .5) if q == 0 else lit(DARK_, MID, -.7, .5), b, vary=.06)
        arm(limb([e - g * .035 - out * .05, e + g * .02, e + g * .12 + out * .02], [.055, .10, .05], 6, 4, seed=7), lit(MID, LIGHT), b)

    # Saddle -------------------------------------------------------------------
    top = V(0, -.26, 1.97); LE, RIM = '#6e3f3d', '#c9a24a'
    k.sockets(top, top + V(-.17, .42, .22), (-.345, -.02, 1.43), 'body', (0, 1.52, 2.30), 'head', (0, .95, 3.02))
    k.layer = 'saddle'
    k.seat(top, .62, .44, .44, color=LE, shell='#4d2f2f', rim=RIM, rim_kind='metal', panel='#5d3537', emblem=None, caps=GOLD, lean=16)
    k.handle(top + V(-.16, .40, -.06), top + V(.16, .40, -.06), .22, (0, .10, 1), .030)
    k.add(hull([(x, y, z) for x in (-.21, .21) for y, z in ((-.02, 1.89), (.22, 1.87), (-.02, 1.80), (.20, 1.79))], .02), '#4d2f2f', 'leather', 'seat')
    k.add(hull([(x, y, z) for x in (-.20, .20) for y, z in ((-.52, 1.90), (-.10, 1.88), (-.52, 1.80), (-.10, 1.78))], .02), '#4d2f2f', 'leather', 'seat')
    k.girth((0, -.04, 1.52), (0, 1, 0), 0, 360, .10, .010, 48, buckles=(222, 318), color=LE)
    k.girth((0, -.38, 1.54), (0, 1, 0), 0, 360, .09, .010, 48, color=LE)
    k.stirrup((-.345, -.02, 1.80), .22, 'body', size=.095, width=.055); k.stirrup((.345, -.02, 1.80), .22, 'body', size=.095, width=.055, side=1)
    k.layer = 'reinforced'
    for sx in (-1, 1):
        k.add(tube([top + V(sx * .25, .38, -.09), top + V(sx * .27, .10, -.13), top + V(sx * .27, -.28, -.08), top + V(sx * .22, -.40, .02)], .026, 7, 14), GOLD, 'metal', 'seat', smooth=True)
        k.buckle(top + V(sx * .285, .06, -.12), (sx, 0, 0), (0, 0, 1), .055, GOLD, 'seat')
    k.layer = 'advanced'
    k.gem(top + V(0, .455, .02), (0, 1, .1), (0, 0, 1), .05, bone='seat')
    k.layer = 'armor'
    for sx in (-1, 1):
        bn = 'arm_l_b' if sx < 0 else 'arm_r_b'; F = V(-sx, 1, 1); q = (E + (W - E) * .42) * F; aw = unit((W - E) * F)
        o = unit(V(sx, -.10, .15) - aw * (V(sx, -.10, .15) @ aw)); up = V(0, .25, 1)
        shield(k, q + o * .16, o, up, .17, .34, bn)
        for t in (-.10, .12): k.add(ring(q + aw * t, aw, .135, .022, 10, 5), LE, 'leather', bn)
    P, O = k.loop((0, .30, 1.58), (0, 1, .55), 20, 160, 11, .02); k.strap(P, O, .16, .022, '#6b5a52', GOLD, ['body', 'neck1'], 'metal')
    k.layer = 'bags'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.56, 1.70), (-sx, 0, 0), .06); k.bag(p + V(0, 0, .06), (sx, -.1, .2), (0, 0, 1), (.28, .20, .13), bone='body')
        k.strap([p + V(sx * .02, 0, .15), V(sx * .22, -.50, 1.88), V(sx * .12, -.46, 1.90)], [(sx, 0, .4), (sx * .5, 0, 1), (0, 0, 1)], .06, .014, LE, bone='body')
    k.layer = 'decor'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.30, 1.72), (-sx, 0, 0), .035); k.banner(p + V(sx * .02, 0, .08), (sx, 0, .18), (0, 0, 1), (.22, .40), '#7b3f6b', bone='body')
        r0 = hp(sx * .13, .22, -.24); k.add(ring(r0, (sx, 0, .1), .055, .016, 12, 6), GOLD, 'metal', 'head')
        h1 = top + V(sx * .13, .44, .12)
        k.rein([r0 + V(sx * .01, -.03, -.05), V(sx * .30, .80, 2.02), V(sx * .33, .46, 1.94), h1], .012, LE, ['head', 'neck2', 'neck1', 'seat'])
    k.rein([hp(-.13, .22, -.29), hp(0, .30, -.38), hp(.13, .22, -.29)], .011, LE, ['jaw', 'head'])
