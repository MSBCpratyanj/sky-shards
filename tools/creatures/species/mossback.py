from sculpt import *
import sculpt

# Colours of the field guide
DUSK, MAUVE, SAND, NAIL = '#7f6680', '#a18a9b', '#e2b48e', '#4c3642'
SLAB, SLAB2, STONE, SEAM = '#54486a', '#6d5876', '#93839a', '#33253a'
MOSS, PETAL, ICE = ('#1c564c', '#3f8a6c', '#8cc068'), '#f28098', '#4cd0da'
HEADMOSS = '#1a5753', '#3c8776', '#74b795'  # darker than drawn: the sun of the game is bright
SKIN = ['body', 'neck1', 'neck2', 'head', 'tail1', 'tail2'] + [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc']

# Surfaces of its own: skin whose scales differ in tone, split stone, soft moss
sculpt.PAINT['tortoise'] = dict(sculpt.PAINT['hide'], cell=.150, line=.22, lip=.16, tone=.12, warm=.09, fade=.45, facet=.10, relief=.0018, stroke=.07)
sculpt.PAINT['splitrock'] = dict(sculpt.PAINT['slate'], cell=.20, line=.20, thin=.020, lip=.16, tone=.13, facet=.12, fade=.45, width=.017, edge=1.15, mottle=.14, stroke=.10)
sculpt.PAINT['frond'] = dict(sculpt.PAINT['frond'], ao=.22, vein=.10, mottle=.10); sculpt.PAINT['moss2'] = dict(sculpt.PAINT['moss2'], ao=.3, line=.12)
sculpt.PAINT['clearstone'] = dict(sculpt.PAINT['gem'], line=0, tone=.08, facet=.03, edge=3.2, width=.013, cell=.3)
for _s in ('tortoise', 'splitrock', 'clearstone', 'frond', 'moss2'): kit.PAINTED[_s] = sculpt._painted(_s)

class Look:
    """The camera of the drawing: turns a place in the picture (docs/reference/mossback.png, cut at 150, 60 and enlarged 1.8 times)
    into a ray, so that plates, moss and flowers lie where they are drawn."""
    def __init__(s, k):
        g = k.guide; a, e = math.radians(g['turn']), math.radians(g['high']); s.d = V(-math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))
        s.r = unit(np.cross(V(0, 0, 1), s.d)); s.u = np.cross(s.d, s.r); s.o = V(g['at']) + s.d * g['wide'] * g['lens'] / 36; s.k = g['lens'] / 36 * 1080
    def way(s, x, y): return unit(-s.d + s.r * (150 + x / 1.8 - 540) / s.k - s.u * (60 + y / 1.8 - 448.5) / s.k)
    def plane(s, x, y, at, n): w = s.way(x, y); return s.o + w * (((V(at) - s.o) @ n) / (w @ n))
    def egg(s, x, y, mid, ax):
        w = s.way(x, y) / ax; o = (s.o - mid) / ax; b = o @ w; D = b * b - (w @ w) * (o @ o - 1); return s.o + s.way(x, y) * ((-b - math.sqrt(max(D, 0))) / (w @ w))

def slab_of(P, Q, n, seed, dome=.045, inset=.07):
    """Split stone: P = outline of the top, Q = the same below. Flat broken faces, a bright bevelled border, a heavy side.
    Returns the mesh (M.t: -1 the side, 0 the faces, 1 the border) and cracks (pairs of points)."""
    r = np.random.default_rng(seed); c = P.mean(0); N = len(P); v, t, f = [], [], []
    def ring(X, tt): o = len(v); v.extend(X); t.extend([tt] * len(X)); return o
    top = c + (P - c) * (1 - inset * r.uniform(.8, 1.3, (N, 1))) + n * .012; inner = np.array([c + (P[i] - c) * r.uniform(.34, .60) + n * dome * r.uniform(.3, 1.1) for i in range(0, N, 2)]); K = len(inner)
    a, b = ring(top, r.uniform(0, .10)), ring(inner, .0); m = ring([c + (inner.mean(0) - c) * 1.5 + n * dome * .8], .0)
    for i in range(N):
        j = (i + 1) % N; u, w = b + i // 2, b + (j // 2 if j else 0); f.append((a + i, a + j, u)); f += [(a + j, w, u)] if u != w else []
    f += [(b + i, b + (i + 1) % K, m) for i in range(K)]
    for A, B, ta, tb in ((top, P - n * .012, .9, .75), (P - n * .012, P * .55 + Q * .45 + (P - c) * .015, -.75, -.9), (P * .55 + Q * .45 + (P - c) * .015, Q, -.95, -1.0)):
        x, y = ring(A, ta), ring(B, tb); f += [(x + i, y + i, y + (i + 1) % N, x + (i + 1) % N) for i in range(N)]
    f.append(tuple(range(y, y + N))[::-1]); m = M(v, f); q = m.v[list(m.f[0])]; m = M_flip(m) if np.cross(q[1] - q[0], q[2] - q[0]) @ n < 0 else m; m.t = np.array(t); pick = r.permutation(K)[:max(K // 2, 2)]
    return m, [(top[(2 * i) % N], inner[i], inner[(i + 1) % K]) for i in pick]

def fern(at, way, up, length, width, droop, teeth=4, bend=0.0):
    """One feathery sprig of moss: pairs of narrow leaflets swept towards the tip, hanging over."""
    w = unit(way); n = unit(V(up) - w * (V(up) @ w)); s = np.cross(w, n); v, a_, c_, f = [], [], [], []
    def spot(t, x): return V(at) + w * length * t * (1 - .15 * droop * t) + s * (x * width + bend * length * t * t) + n * (-droop * length * t * t * .8 - abs(x) ** 1.5 * width * .55 + .14 * length * math.sin(math.pi * min(t, 1)))
    g = .76 / teeth
    for i in range(teeth):
        t = i * g; half = (.46, .54, .44, .32, .2)[i]; b = i * 5
        for tt, x in ((t, 0), (t + g * .75, half * .92), (t + g * 1.55, half), (t + g * .75, -half * .92), (t + g * 1.55, -half)): v.append(spot(tt, x)); a_.append(tt * .8 + abs(x) * .5); c_.append(x * 1.4)
        f += [(b, b + 1, b + 2, b + 5), (b, b + 5, b + 4, b + 3)]
    e = 5 * teeth
    for tt, x in ((g * teeth, 0), (.90, .15), (1, 0), (.90, -.15)): v.append(spot(tt, x)); a_.append(tt); c_.append(x)
    f.append((e, e + 1, e + 2, e + 3)); m = M(v, f); p = m.v
    if np.cross(p[1] - p[0], p[5] - p[0]) @ n < 0: M_flip(m)
    return sculpt._place(m, a_, c_)

def split(m, seed, by=.14):
    """Every face on its own, each a little lighter or darker. Returns the mesh and the tone of its points."""
    r = np.random.default_rng(seed); v, f, t, g = [], [], [], []
    for q in m.f: o = len(v); v += [m.v[i] for i in q]; t += [m.t[i] for i in q]; g += [r.uniform(1 - by, 1 + by)] * len(q); f.append(range(o, o + len(q)))
    o = M(v, f); o.t = np.array(t); return o, np.array(g)[:, None]

def cushion(k, lay, count, bone='body', seed=0, size=.135, hang=.6, strands=(), colors=MOSS, thick=.05, group=None, mirror=False, pale=0.0, cover=True):
    """Fluffy moss. lay(q, a) -> (point, normal) on what is there; q = 0 in the middle, 1 at the border, a = angle in turns.
    Sprigs flow from the middle over the border and hang down there. strands = (a, length) of long tufts."""
    r = np.random.default_rng(seed + 70); down = V(0, 0, -1); ms, cs, ns = [], [], []
    if cover:
        v, f = [], []; rings, seg = 4, 14
        for i in range(rings + 1):
            for j in range(seg): p, n = lay(i / rings * .86 + .001, j / seg); v.append(p + n * (thick * 1.1 * (1 - (i / rings) ** 2.5) - .012 * (i == rings)))
        for i in range(rings):
            for j in range(seg): a, b = i * seg + j, i * seg + (j + 1) % seg; f.append((a, a + seg, b + seg, b))
        m = M(v, f); p = m.v[list(m.f[seg])]; m = M_flip(m) if np.cross(p[1] - p[0], p[2] - p[0]) @ lay(.2, 0)[1] < 0 else m
        k.add(m, mix(colors[0], colors[1], .45), 'moss2', bone, smooth=True, group=group, mirror=mirror)
    def put(p, w, n, L, wd, droop, tone, soft, teeth=4):
        m = fern(p, w, n, L, wd, droop, teeth, r.uniform(-.25, .25)); ms.append(m); t = m.t
        cs.append(mix(mix(colors[0], colors[1], np.clip(.10 + .50 * tone + t * .70, 0, 1)), colors[2], np.clip(t * .9 - .25, 0, 1) * np.clip(tone + pale, 0, 1))); ns.append(np.tile(unit(soft), (len(m.v), 1)) + r.normal(0, .06, 3))
    count = round(count * 1.3)
    for i in range(count):
        q = math.sqrt((count - i - .5) / count); a = (i * .381966 + r.uniform(-.03, .03)) % 1; p, n = lay(q, a); o, _ = lay(min(q + .10, 1.08), a); w = o - p; w = unit(w - n * (w @ n)) if np.linalg.norm(w) < .30 else down
        w = unit(w * (1.1 - .3 * q) + (down - n * (down @ n)) * hang * (.4 + .8 * q) + V(*r.uniform(-.28, .28, 3))); L = size * r.uniform(.75, 1.30) * (.85 + .35 * q)
        tone = np.clip(.40 + .5 * n[2] * (1 - q) + .28 * math.sin(a * 31 + seed) * q + r.uniform(-.24, .30), 0, 1); put(p + n * (thick * 1.15 * (1 - q ** 2.2) + .010) - w * L * .25, w, n + down * -.15, L, L * r.uniform(.66, .86), .22 + .30 * q, tone, n * 1.6 + V(0, 0, .55) + w * .2, 3)
    for a, L in strands:
        for j in range(3):
            p, n = lay(.93, a + r.uniform(-.012, .012)); out = unit(n * V(1, 1, .1)); p = p + out * (.022 + .01 * j)
            for s_ in range(3): z = (s_ + .15 * j) / 3.3; put(p + down * L * z + out * .006 * (3 - s_), down + out * .06 + V(*r.uniform(-.10, .10, 3)), out, L * .46, L * .30 * (1 - .62 * z), .05, .35 + .2 * j, out + V(0, 0, .5), 4)
    ms = join(ms); ms.n = np.vstack(ns); ms.n /= np.linalg.norm(ms.n, axis=1)[:, None]; k.add(ms, np.vstack(cs), 'frond', bone, smooth=50, group=group, mirror=mirror)

def drawn_area(k, L, outline, heart):
    """lay() for cushion(): the area inside an outline of the drawing."""
    P = V(outline); A = np.arctan2(P[:, 1] - heart[1], P[:, 0] - heart[0]) % (2 * math.pi); o = np.argsort(A); A, D = A[o], np.hypot(*(P[o] - V(heart)).T); last = [V(-.4, -.8, 1)]
    def lay(q, a):
        a = (a % 1) * 2 * math.pi; d = np.interp(a, A, D, period=2 * math.pi) * q; x, y = heart[0] + d * math.cos(a), heart[1] + d * math.sin(a)
        hit, n, _, _ = k._fit().ray_cast(Vector(tuple(L.o)), Vector(tuple(L.way(x, y))))
        if hit is None: hit, n, _, _ = k._fit().find_nearest(Vector(tuple(L.plane(x, y, last[0], L.d))))
        n = V(tuple(n)); n = n if n @ L.d > 0 else -n; last[0] = V(tuple(hit)); return last[0], n
    return lay

def round_area(k, at, way, rx, ry, seed=0):
    """lay() for cushion(): a round area on the body, seen along `way`."""
    p0, n0 = k.on_body(at, way); n0 = -unit(way); fr = frame(p0, n0, (0, 1, .2)); r = np.random.default_rng(seed + 3); e = 1 + r.uniform(-.14, .14, 12)
    def lay(q, a):
        b = (a % 1) * 2 * math.pi; q = q * np.interp((a % 1) * 12, range(12), e, period=12); s = p0 + fr[:3, 0] * rx * q * math.cos(b) + fr[:3, 1] * ry * q * math.sin(b)
        hit, n, _, _ = k._fit().ray_cast(Vector(tuple(s + n0 * .6)), Vector(tuple(-n0)), 1.3)
        if hit is None: hit, n, _, _ = k._fit().find_nearest(Vector(tuple(s)))
        n = V(tuple(n)); return V(tuple(hit)), n if n @ n0 > 0 else -n
    return lay

def flower(k, at, head, size, face, seed=0, leaves=1, bud=None, group=None, mirror=False, stem=.016):
    """Five thick, round, separate petals on a bent stem. at = foot, head = middle of the flower."""
    r = np.random.default_rng(seed + 5); at, head, f_ = V(at), V(head), unit(face); mid = (at + head) / 2 + V(*r.uniform(-.03, .03, 3)); kw = dict(group=group, mirror=mirror)
    c = curve([at - V(0, 0, .04), mid, head - f_ * .01], 5); k.add(tube(c, [stem, stem, stem * .95, stem * .9, stem * .8], 5, 5), along(at, head, (0, '#3c7a58'), (1, '#7ba564')), 'leaf2', 'body', smooth=True, **kw)
    for i in range(leaves):
        o = V(.66, .75, 0) * (-1) ** (i + seed) + V(0, 0, r.uniform(.5, .9)); m = plume(c[1], o, V(-.75, .66, .8), size * r.uniform(.95, 1.25), size * .52, 'leaf', .1, .45, 4, 2, 0); k.add(m, mix('#35755f', '#7ab47e', m.t), 'leaf2', 'body', smooth=50, **kw)
    if bud is not None:
        b = V(bud); k.add(tube([mid, (mid + b) / 2 - V(0, 0, .02), b], stem * .6, 4, 4), '#4c8058', 'leaf2', 'body', smooth=True, **kw); w = unit(b - mid + V(0, 0, .02)); k.add(orb((0, 0, 0), (size * .20, size * .20, size * .34), 7, 6).at(frame(b, w)), along(b - w * size * .3, b + w * size * .3, (0, '#b8506a'), (1, PETAL)), 'petal2', 'body', smooth=True, **kw)
    fr = frame(head, f_, (.3, .2, 1)); ms = []; off = r.uniform(0, 70)
    for i in range(5):
        d = rot('z', 72 * i + off + r.uniform(-6, 6)) @ V(0, 1, r.uniform(.08, .26)); ms.append(plume(unit(d) * size * .10, d, (0, 0, 1), size * r.uniform(.86, .98), size * .86, (.36, .66, .94, 1.0, .92, .58), .13, .10, 5, 2, .04))
    m = join(ms).at(fr); k.add(m, mix('#d9607c', '#f394a6', np.clip(m.t * 1.5, 0, 1)), 'petal2', 'body', smooth=True, **kw)
    k.add(ball((0, 0, size * .10), (size * .15, size * .15, size * .10), 1).at(fr), '#f0a45c', 'petal2', 'body', smooth=True, **kw)

def point(k, at, way, length, radius, seed, color=ICE, glow=.13, group='bare', pale='#d8fffb', tip=.42, mirror=False):
    """Crystal with a long point: a prism of five or six sides that all run into one tip."""
    r = np.random.default_rng(seed + 9); w = unit(way); p = []; sides = 6
    for i in range(sides):
        a = 2 * math.pi * (i + r.uniform(-.10, .10)) / sides; q = r.uniform(.92, 1.06)
        for rad, z in ((.84, 0), (1.0, 1 - tip * r.uniform(.88, 1.10))): p.append((math.cos(a) * q * rad * radius, math.sin(a) * q * rad * radius, z * length))
    p.append((radius * r.uniform(-.10, .10), radius * r.uniform(-.10, .10), length)); m = hull(p, min(radius * .06, .008)); t = np.clip(m.v[:, 2] / length, 0, 1); m = m.at(frame(at, w, (.3, 1, .2))); m.t = t; m, g = split(m, seed, .16); t = m.t
    k.add(m, mix(mix(lighter(color, .55), color, np.clip(t * 1.5, 0, 1)), pale, smooth(.45, 1.0, t) * .36) * g, 'clearstone', 'body', smooth=False, glow=glow * (.6 + .4 * t), group=group, mirror=mirror)

def mend(m):
    """Takes out the folded triangles (two on the same three points) that thinning leaves on the middle line of a clay skin:
    they would show as black specks."""
    n = {}
    for q in m.f: n[frozenset(q)] = n.get(frozenset(q), 0) + 1
    m.f = [q for q in m.f if n[frozenset(q)] == 1]; return m

def build(k):
    k.texture = 2048; k.warm = .8; k.green = 1; k.light = 1.2
    k.guide = dict(turn=41.5, high=4.7, at=(0, .155, .865), wide=4.016, lens=130)
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.15, .82), 'root', (0, .35, .84), radius=.12)
    k.bone('neck1', (0, .62, .86), 'body', radius=.05); k.bone('neck2', (0, .94, .92), 'neck1', radius=.05); k.bone('head', (0, 1.13, 1.09), 'neck2', (0, 1.53, 1.15), radius=.10)
    k.bone('jaw', (0, 1.33, 1.01), 'head', (0, 1.61, 1.03)); k.bone('eye_l', (-.3, 1.48, 1.29), 'head')
    k.chain(['tail1', 'tail2'], [(0, -.86, .70), (0, -1.06, .60), (0, -1.26, .48)], 'body')
    for n, y in (('leg1', .66), ('leg2', -.68)):
        k.chain([n + '_l_a', n + '_l_b', n + '_l_c'], [(-.49, y, .65), (-.585, y + .05, .37), (-.60, y + .02, .13), (-.60, y + .22, .06)], 'body')

    # Body: everything in one piece of clay --------------------------------
    c = Clay(.02)
    c.ball((0, -.06, .70), (.66, .94, .46), tag='trunk')
    c.limb([(0, .45, .72), (0, .82, .77), (0, 1.04, .94), (0, 1.16, 1.13)], [.42, .375, .32, .295], .14, 'neck', count=12)
    c.ball((0, 1.22, 1.235), (.325, .345, .295), .10, tag='head'); c.ball((0, 1.475, 1.165), (.285, .26, .195), .12, tag='head')
    c.ball((0, 1.39, 1.075), (.285, .30, .165), .08, tag='head'); c.ball((-.205, 1.33, 1.315), (.10, .18, .095), .08, tag='head')
    c.ball((-.250, 1.45, 1.335), (.070, .115, .045), .07, ('x', -10), 'head')                      # brow
    c.ball((-.310, 1.475, 1.270), (.075, .11, .092), .06, cut=True)       # hollow of the eye
    for y in (.66, -.68):
        c.limb([(-.49, y, .53), (-.565, y + .01, .40), (-.60, y + .02, .24), (-.605, y + .03, .02)], [.275, .305, .300, .308], .05, 'leg', count=10)
        for a in (-66, -33, 3, 42, 78): d = rot('z', a + 8) @ V(0, 1, 0); c.ball(V(-.605, y + .02, .055) + d * .262, (.088, .074, .130), .04, ('z', a + 8), 'leg')
    c.limb([(0, -.80, .72), (0, -1.05, .61), (0, -1.28, .47)], [.20, .12, .03], .08, 'tail')
    c.floor(); body = mend(c.mesh(7100))
    def hide(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1] + .07 * smooth(.7, 1.1, v[:, 1]), v[:, 2] + .09 * smooth(.7, 1.1, v[:, 1]); leg, trunk, neck, head = (c.near(t, v) for t in ('leg', 'trunk', 'neck', 'head'))
        legs = mix(mix(SAND, MAUVE, smooth(.16, .46, z)), DUSK, smooth(.40, .70, z))
        rest = mix(mix('#ffcfa6', SAND, smooth(.20, .60, z)), MAUVE, smooth(.62, .84, z + .10 * n[:, 2]))
        thro = mix(SAND, mix(MAUVE, DUSK, .5), smooth(.04, .42, -n[:, 1] * .35 + n[:, 2] * .55 + (x - .20) * 1.1))
        t = (z - 1.165) - .15 * smooth(1.70, 1.2, y); face = mix(SAND, mix(MAUVE, DUSK, .30 + .60 * smooth(1.28, 1.60, z)), smooth(-.10, .07, t + .05 * n[:, 2]))
        out = mix(rest, thro, smooth(.05, -.05, neck - trunk)); out = mix(out, face, smooth(.06, -.06, head - neck)); return mix(out, legs, smooth(.05, -.02, leg - np.minimum(trunk, neck)))
    k.add(body, hide, 'tortoise', SKIN, fit=True, smooth=True)
    skin_of(k, body)

    # Face: a calm smile, small nostrils, dark glossy eyes -----------------
    look = Look(k); seen = lambda x, y: k.on_body(look.o, look.way(x, y))
    q = [seen(*p) for p in curve([(56, 583), (64, 592), (84, 601), (112, 604), (145, 597), (180, 581), (207, 556)], 26)]; f = V(-1, 1, 1); q = [(p, n) for p, n in q if p[1] > 1.25 and p[2] > .97]; q = [(p * f, n * f) for p, n in q[::-1] if p[0] < -.012] + [(p, n) for p, n in q if p[0] < -.012]
    line(k, [(p + n * .1, -n) for p, n in q], .0080, '#5b4757', rings=48)
    p, n = k.on_body((-1.5, 1.45, 1.272), (1, 0, 0), -.018); k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    eye2(k, p, unit(V(-1, .42, .06)), .088, '#55434f')
    p, n = seen(135, 527); k.add(ball((0, 0, 0), (.009, .024, .009), 2).at(frame(p, n, (.35, 0, 1))), '#4a3a4c', 'hide', 'head', mirror=True)
    for leg, y in (('leg1', .66), ('leg2', -.68)):                         # nails, set into the toes
        for a in (-66, -33, 3, 42, 78):
            d = rot('z', a + 8) @ V(0, 1, 0); m = orb((0, 0, 0), (.084, .062, .118), 10, 7).turn('x', -14).turn('z', a + 8).move(V(-.605, y + .02, .060) + d * .300)
            m.v[:, 2] = np.maximum(m.v[:, 2], .002); k.add(m, grad('z', (0, '#5f4b59'), (.10, NAIL), (.16, '#776070')), 'horn2', leg + '_l_c', mirror=True, smooth=True)

    # Shell: a wide dome under split slabs, each where the drawing has it --------
    mid, ax = V(0, -.16, .74), V(.82, 1.02, .86)
    k.add(Clay(.03).ball(mid, ax * .86).floor(.62, .06).mesh(500), SEAM, 'slate', 'body', fit=True, smooth=True)
    def stone(P, Q, n, seed, tone, mirror=True, color=None):
        m, cracks = slab_of(P, Q, n, seed); m, g = split(m, seed); g = np.where((m.t < .5)[:, None], g ** 1.4, g ** .6); base = mix(SLAB, SLAB2, tone) if color is None else rgb(color)
        k.add(m, mix(mix(base, '#c09aaf', .85 * np.maximum(m.t, 0) ** 1.5), '#644a5e', .80 * smooth(-.6, -1, m.t)) * g * 1.03, 'splitrock', 'body', fit=True, smooth=False, mirror=mirror)
        for q in cracks: k.add(tube(q, [.005, .006, .003], 3, 3), mix(base, '#2c1c2c', .7), 'slate', 'body', smooth=True, mirror=mirror)
    def drawn(P, scale, lip, thick, tilt, seed, tone=.5, at=None, n=None, color=None):   # lip = how far its side shows in the drawing
        P = V(P); c = P.mean(0); p = look.egg(*c, mid, ax * scale) if at is None else look.plane(*c, at, V(1, 0, 0)); n = unit(unit((p - mid) / ax ** 2) + V(0, 0, tilt)) if n is None else unit(n)
        Q = np.array([look.plane(x, y + lip, p - n * thick, n) for x, y in c + (P - c) * .96]); stone(np.array([look.plane(*q, p, n) for q in P]), Q, n, seed, tone, True, color)
    def slab(az, lat, size, thick, seed, flare=.4, lift=.0, spin=0):
        a, b = math.radians(az), math.radians(lat); d = V(-math.sin(a) * math.cos(b), math.cos(a) * math.cos(b), math.sin(b)); at = mid + d * (ax + lift); o = unit(unit(d / ax) + V(0, 0, flare)); r = np.random.default_rng(seed + 60)
        fr = frame(at, o, rot(o, spin) @ -V(d[0], d[1], -1.5)); s = 10; A = [2 * math.pi * (i + r.uniform(-.2, .2)) / s for i in range(s)]; bow = lambda x: math.copysign(abs(x) ** .8, x)
        P = np.array([fr[:3, 3] + fr[:3, 0] * size[0] * bow(math.cos(q)) + fr[:3, 1] * size[1] * bow(math.sin(q)) for q in A]); stone(P, at + (P - at) * .95 - o * thick, o, seed, r.uniform(0, 1), False)
    drawn([(645, 612), (662, 575), (690, 552), (760, 562), (840, 598), (880, 645), (905, 690), (912, 722), (880, 742), (800, 750), (725, 715), (655, 655)], .97, 34, .15, .45, 1, .5)
    drawn([(862, 780), (900, 725), (930, 660), (1040, 640), (1120, 650), (1150, 735), (1145, 765), (1095, 800), (1000, 820), (900, 812)], .97, 44, .15, .45, 2, .1)
    drawn([(1090, 592), (1140, 560), (1200, 545), (1255, 590), (1300, 665), (1335, 735), (1325, 765), (1240, 775), (1160, 742), (1115, 665)], .98, 42, .17, .40, 3, .2)
    drawn([(512, 462), (540, 415), (625, 330), (735, 330), (700, 370), (640, 418), (602, 480), (560, 484)], 1.0, 18, .14, .30, 4, .9)
    drawn([(605, 470), (640, 425), (735, 340), (880, 345), (950, 425), (967, 490), (940, 515), (840, 540), (770, 538), (680, 508)], 1.04, 44, .16, .45, 5, .45)
    drawn([(960, 430), (1010, 390), (1130, 400), (1205, 465), (1210, 495), (1130, 520), (1060, 500), (985, 462)], 1.03, 62, .18, .45, 6, .1)
    drawn([(1255, 590), (1300, 597), (1365, 670), (1390, 742), (1376, 775), (1335, 775), (1300, 700)], 1, 30, .15, 0, 9, .1, at=(-.30, 0, 0), n=(-.85, -.30, .50))
    for az, lat, w, h, th, s, l in ((180, 4, .36, .26, .16, 50, .04), (156, 2, .36, .26, .15, 53, .05), (-156, 2, .36, .26, .15, 54, .05), (180, 40, .42, .32, .17, 51, 0)): slab(az, lat, (w, h), th, s, .4, l)
    for az, lat in ((55, 70), (-55, 70), (125, 72), (-125, 72), (0, 50)): slab(az, lat, (.36, .30), .14, 60 + az % 7 + lat % 5, .1, -.04)
    drawn([(455, 545), (490, 498), (555, 495), (628, 508), (600, 540), (545, 568), (500, 574)], 1, 20, .10, 0, 7, at=(-.42, 0, 0), n=(-.45, .45, .80), color=STONE)      # grey stones beside the neck
    drawn([(530, 615), (550, 565), (600, 520), (660, 560), (645, 605), (634, 640), (592, 642)], 1, 24, .12, 0, 8, at=(-.52, 0, 0), n=(-.75, .55, .30), color='#927e96')

    # Moss, flowers, crystals ------------------------------------------------
    k._bvh = None                                                         # from here on things lie on shell and skin
    area = lambda P, h: drawn_area(k, look, P, h)
    cushion(k, round_area(k, (0, -.34, 3), (0, 0, -1), .33, .46, 1), 135, seed=1, hang=.5, thick=.08)
    cushion(k, area([(705, 360), (760, 300), (860, 290), (960, 320), (1000, 345), (990, 410), (955, 430), (900, 400), (850, 405), (820, 440), (790, 420), (765, 420)], (870, 330)), 135, seed=2, mirror=True, strands=((.27, .10), (.20, .09)))
    cushion(k, area([(975, 380), (1000, 340), (1090, 350), (1160, 405), (1190, 485), (1150, 470), (1100, 480), (1040, 450), (985, 425)], (1070, 390)), 95, seed=3, mirror=True, strands=((.24, .10),))
    cushion(k, area([(808, 632), (840, 595), (960, 580), (1070, 610), (1140, 680), (1142, 735), (1090, 735), (1020, 740), (960, 720), (880, 700), (850, 675)], (970, 640)), 155, seed=4, mirror=True, strands=((.235, .28), (.20, .16), (.12, .10)))
    cushion(k, area([(1200, 545), (1230, 530), (1330, 590), (1385, 650), (1390, 700), (1350, 700), (1290, 660), (1230, 600)], (1300, 610)), 90, seed=5, mirror=True, strands=((.05, .22), (.12, .18)), pale=.35)
    cushion(k, round_area(k, (0, .70, 3), (0, 0, -1), .25, .14, 6), 60, seed=6, hang=.5)
    skin_of(k, body)
    cushion(k, round_area(k, (0, 1.02, 3), (0, 0, -1), .27, .24, 7), 110, ['neck2', 'neck1', 'head'], 7, .14, .5, thick=.035, colors=HEADMOSS); cushion(k, round_area(k, (0, 1.20, 3), (0, 0, -1), .20, .12, 8), 60, 'head', 8, .11, .4, thick=.018, colors=HEADMOSS)
    k._bvh = None
    def foot(x, y):
        hit, _, _, _ = k._fit().ray_cast(Vector(tuple(look.o)), Vector(tuple(look.way(x, y)))); return V(tuple(k._fit().find_nearest(Vector(tuple(look.plane(x, y, (-.3, -.5, 1.2), look.d))))[0] if hit is None else hit))
    def at(x, y, p): return look.plane(x, y, p, look.d)
    crys = V(0, -.40, 1.60); c1 = at(892, 310, crys)
    point(k, c1, at(928, 52, crys) - c1, np.linalg.norm(at(928, 52, crys) - c1), .135, 1, tip=.36); a, b = at(985, 315, crys), at(1016, 210, crys); point(k, a, b - a, np.linalg.norm(b - a), .072, 2, tip=.45)
    for x0, y0, x1, y1, s, rad in ((800, 330, 800, 198, 3, .115), (842, 330, 836, 240, 4, .08), (1050, 330, 1034, 272, 5, .09), (755, 330, 760, 245, 6, .08)):
        a, b = at(x0, y0, crys + look.d * -.10), at(x1, y1, crys + look.d * -.10); point(k, a, b - a, np.linalg.norm(b - a), rad, s, '#7a6590', 0, pale='#a890b4', tip=.8)
    f2 = foot(1030, 655); p = f2 - V(0, 0, .02); a, b = at(1022, 668, p), at(1045, 520, p); point(k, a, b - a, np.linalg.norm(b - a), .098, 7, group=None, tip=.42, mirror=True); a, b = at(990, 650, p), at(975, 590, p); point(k, a, b - a, np.linalg.norm(b - a), .04, 8, group=None, tip=.5, mirror=True)
    for i, (x0, y0, x1, y1, size, face, bud, bare) in enumerate((
        (530, 372, 498, 275, .135, (-.35, .55, .9), (475, 347), 0), (545, 370, 562, 258, .125, (.1, .45, 1), (570, 300), 0), (685, 320, 697, 178, .170, (-.35, .40, .95), (716, 215), 1),
        (1062, 300, 1107, 190, .125, (-.1, .4, .9), (1040, 250), 1), (1092, 415, 1135, 345, .150, (-.55, .50, .75), None, 0), (1215, 540, 1238, 440, .110, (-.3, .2, 1), None, 0), (1252, 560, 1292, 468, .130, (-.55, .45, .75), None, 0))):
        p = foot(x0, y0); flower(k, p, at(x1, y1, p), size, face, i, 2, None if bud is None else at(*bud, p), 'bare' if bare else None)
    k._bvh = None; top = lambda x, y: k.on_body((x, y, 3.4), (0, 0, -1), -.03)[0]
    for i, (x, y, h, size, face, bud) in enumerate(((.64, .30, .20, .14, (.6, .4, 1), 1), (.66, -.28, .22, .15, (.8, .2, 1), 1), (.30, -.98, .22, .14, (.4, -.7, 1), 1), (.46, -.92, .16, .12, (.7, -.3, 1), 0), (-.10, -1.02, .20, .14, (0, -.8, .8), 0))):
        p = top(x, y); h = p + V(face) * V(.25, .25, 1) * h; flower(k, p, h, size, face, 20 + i, 2, h + V(.10, -.06, -.06) if bud else None)

    if os.environ.get('TALLY'):
        for g in sorted({p['kind'] for p in k.parts}): print('REPORT', g, sum(len(q) - 2 for p in k.parts if p['kind'] == g for q in p['mesh'].f))
    # Saddle: a platform behind the crystal ----------------------------------
    seat = V(0, -.26, 1.76)
    k.sockets(seat + V(0, .02, 0), seat + V(-.17, .48, .20), (-.55, .20, 1.40), 'body', (0, 1.88, 1.16), 'head', (0, 1.30, 1.70))
    gear(k, seat, body)

def gear(k, top, body):
    k.layer = 'saddle'
    k.seat(top, .74, .56, .42, emblem='leaves')
    k.handle(top + V(-.27, .50, -.10), top + V(.27, .50, -.10), .26, (0, .10, 1), .030, wood=GOLD)
    for x in (-.24, .24):
        for y in (-.30, .30):
            p, n = k.on_body((x, top[1] + y, top[2] - .08), (0, 0, -1), -.03)
            k.add(tube([p, V(x, top[1] + y, top[2] - .06)], .040, 8, 3), WOOD, 'wood', 'seat'); k.add(ring((x, top[1] + y, top[2] - .11), (0, 0, 1), .042, .013, 10, 5), GOLD, 'metal', 'seat')
    c, w = (0, -.05, 1.0), (0, 1, 0)
    k.girth(c, w, 72, 468, .13, .032, 64, buckles=(200, 340), color=BROWN)
    for sx in (-1, 1): k.stirrup((sx * .70, .14, 1.46), .16, 'body', side=sx)
    k.layer = 'reinforced'
    for sx in (-1, 1):
        k.add(tube([top + V(sx * .31, .46, -.075), top + V(sx * .33, 0, -.105), top + V(sx * .31, -.44, -.05)], .022, 7, 16), GOLD, 'metal', 'seat', smooth=True)
        for y in (-.2, .15): k.buckle(top + V(sx * .335, y, -.09), (sx, 0, 0), (0, 0, 1), .040, GOLD, 'seat')
        P, O = k.loop(c, w, 180 if sx < 0 else 0, 181 if sx < 0 else 1, 3, .028); k.buckle(P[1], O[1], (0, 0, 1), .10, GOLD, 'skin', emblem=True)
    k.layer = 'advanced'
    for sx in (-1, 1): k.gem(top + V(sx * .30, .51, .02), (sx * .8, .5, 0), (0, 0, 1), .058, bone='seat')
    k.gem(top + V(0, -.45, .43), (0, .9, .3), (0, 0, 1), .045, bone='seat')
    k.layer = 'bags'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 3, -.66, 1.36), (-sx, 0, 0), .0)
        k.bag(p + V(sx * .01, 0, -.02), (sx, -.22, .10), (0, 0, 1), (.44, .32, .20), bone='body'); k.roll(p + V(sx * .10, -.22, .25), p + V(sx * .13, .22, .25), .085)
    k.layer = 'armor'; keep = skin_of(k, body)
    for i, (y, z) in enumerate(((.92, .90), (1.07, 1.03))):
        P, O = k.loop((0, y, z), (0, 1, .75), 20, 160, 11, .05); k.strap(P, O, .17, .025, '#7f7a86', GOLD, ['neck1', 'neck2', 'body'], 'metal')
    k._bvh = keep
    k.layer = 'decor'
    for sx in (-1, 1): p, n = k.on_body((sx * 3, .06, 1.34), (-sx, 0, 0), .03); k.banner(p + V(sx * .03, 0, .10), (sx, 0, .25), (0, 0, 1), (.24, .42), bone='body')
    k.lantern(top + V(-.30, .58, .06), .06, bone='seat')
