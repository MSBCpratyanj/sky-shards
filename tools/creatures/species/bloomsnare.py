from kit import *


# ---- helpers of this file

def blade(base, way, up, length, width, ridge=.3, droop=.1, prof=(.35, .8, 1, .8, .02), rows=4, thick=.012, notch=0.0, under=True):
    """Faceted feather, leaf or blade with a sharp middle ridge. notch: the foot edges reach back (zigzag seam)."""
    w = unit(way); n = unit(V(up) - w * (V(up) @ w)); s = np.cross(w, n); v, f, t = [], [], []; q = 4 if under else 3
    for i in range(rows + 1):
        a = i / rows; half = np.interp(a, np.linspace(0, 1, len(prof)), prof) * width * .5
        back = w * notch * length if i == 0 else 0
        mid = V(base) + w * length * a - n * droop * length * a * a
        v += [mid - s * half - back, mid + n * ridge * half, mid + s * half - back]; t += [a] * 3
        if under: v.append(mid - n * thick * (1 - .7 * a)); t.append(a)
    for i in range(rows):
        a, b = i * q, i * q + q; f += [(a, a + 1, b + 1, b), (a + 1, a + 2, b + 2, b + 1)]
        if under: f += [(a + 2, a + 3, b + 3, b + 2), (a + 3, a, b, b + 3)]
    m = M(v, f); m.t = np.array(t); m.q = q
    return m

def blade_color(m, c0, c1, rim=1.22):
    """From foot to tip c0 -> c1, lighter towards the edges."""
    c = mix(c0, c1, m.t); e = np.arange(len(m.v)) % m.q
    return np.clip(c * np.where((e == 0) | (e == 2), rim, .96)[:, None], 0, 1)

def coat(k, center, axis, count, start, length, width, colors, bone, flow, lift=.14, skip=None, seed=0, kind='feather', rows=3, turn=0, sink=.015, fit=True, prof=(.5, 1, .9, .03), ridge=.35, droop=.1, smooth=22, thick=.012):
    """One row of overlapping blades around the body."""
    r = np.random.default_rng(seed); ax = unit(axis); w = unit(V(0, 0, 1) - ax * ax[2]); u = np.cross(ax, w); ms, cs = [], []
    for i in range(count):
        a = math.radians(turn) + 2 * math.pi * (i + start) / count; d = u * math.cos(a) + w * math.sin(a)
        if skip and skip(d): continue
        try: p, n = k.on_body(V(center) + d * 3, -d)
        except AssertionError: continue
        fl = V(flow); fl = unit(fl - n * (fl @ n))
        m = blade(p - n * sink, unit(fl + n * lift + r.normal(0, .035, 3)), n, length * r.uniform(.9, 1.12), width * r.uniform(.92, 1.1), ridge, droop, prof, rows, thick)
        c0, c1 = colors(d, r) if callable(colors) else colors
        ms.append(m); cs.append(blade_color(m, c0, c1) * r.uniform(.88, 1.14))
    if ms: k_later.append((join(ms), np.vstack(cs), kind, bone, smooth, fit))

k_later = []   # rows are laid on the bare body first and added together afterwards
def coat_done(k):
    for m, c, kind, bone, smooth, fit in k_later: k.add(m, c, kind, bone, smooth=smooth, fit=fit)
    k_later.clear()

def wrap(k, stations, start, end, count=28, lift=.02, thick=.016, color=BROWN, kind='leather', piping=GOLD, pipe=.011, bone='skin', pipe_kind='metal'):
    """Blanket or cuirass around the body: stations = (center, axis) from one edge to the other."""
    L = [k.loop(c, a, start if np.ndim(start) == 0 else start[i], end if np.ndim(end) == 0 else end[i], count, lift) for i, (c, a) in enumerate(stations)]
    n = len(L); v = []
    for P, O in L: v += list(P + O * thick)
    for P, O in L: v += list(P - O * .01)
    N = n * count; f = []
    for i in range(n - 1):
        for j in range(count - 1):
            a, b = i * count + j, (i + 1) * count + j
            f += [(a, a + 1, b + 1, b), (N + a, N + b, N + b + 1, N + a + 1)]
    rim = [j for j in range(count)] + [i * count + count - 1 for i in range(1, n)] + [(n - 1) * count + j for j in range(count - 2, -1, -1)] + [i * count for i in range(n - 2, 0, -1)]
    for i in range(len(rim)): a, b = rim[i], rim[(i + 1) % len(rim)]; f.append((b, a, a + N, b + N))
    m = M(v, f); mid = V(stations[n // 2][0]); q = len(f) and m.f[0]; nn = np.cross(m.v[q[1]] - m.v[q[0]], m.v[q[3]] - m.v[q[0]])
    if nn @ (m.v[q[0]] - mid) < 0: m.f = [x[::-1] for x in m.f]
    k.add(m, color, kind, bone, smooth=50)
    if piping:
        e = m.v[rim + [rim[0]]]; k.add(tube(e, pipe, 5, len(e)), piping, pipe_kind, bone, smooth=True)
    return L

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

ROOT, ROOT2, ROOTD, LEAF, LEAF2, OLIVE, OLIVE2 = '#8a5a62', '#b07c78', '#54343f', '#2a6a62', '#58ab94', '#3f5a3e', '#6f8a55'
PETAL, PETAL2, BULB, THORN, THORN2, AMBER, TOOTH, TOOTH2 = '#a92452', '#ee6272', '#e2586c', '#a8487e', '#f0a0b4', '#ffb42c', '#e2ab94', '#fff0dc'
SEAT, VINE, VINE2, HULL = '#6d3a4c', '#7f5a3e', '#6f8246', '#5c3a34'
X = V(1, 0, 0)
KINDS['roots'] = dict(cell=.20, crease=.16, jitter=.12, tilt=.20, noise=6, grain=.34, stretch=(1, 1, .2), edge=.60, width=.014, rough=.86, fine=.003)
KINDS['petal'] = dict(cell=.35, crease=0, jitter=.08, tilt=.05, noise=6, grain=.20, edge=.55, width=.012, rough=.66, fine=.001)

def build(k):
    k.view = 'right'; k.zoom = 1.05
    # Bones
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.25, 1.12), 'root', (0, .3, 1.15)); k.bone('neck1', (0, .48, 1.22), 'body'); k.bone('head', (0, .78, 1.38), 'neck1', (0, 1.5, 1.45))
    k.chain(['tail1', 'tail2'], [(0, -.95, 1.18), (0, -1.25, 1.16), (0, -1.62, 1.02)], 'body')
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], [(-.36, .36, 1.02), (-.82, .66, .84), (-.92, .84, .16), (-.96, 1.12, .05)], 'body')
    k.chain(['leg2_l_a', 'leg2_l_b', 'leg2_l_c'], [(-.36, -.78, 1.02), (-.74, -1.02, .74), (-.84, -1.20, .16), (-.88, -1.02, .05)], 'body')
    B, mv = V(0, 1.13, 1.45), unit(V(0, 1, -.12)); up = V(0, -mv[2], mv[1])
    k.bone('jaw', B - mv * .22 - up * .16, 'head', B + mv * .35 - up * .42)
    r = np.random.default_rng(8)

    # Body: a knot of roots, wrapped in leaves
    body = blend([ball((0, -.28, 1.12), (.42, .80, .33), 4), ball((0, .30, 1.16), (.34, .40, .30), 3), tube([(0, .4, 1.18), (0, .60, 1.30), (0, .76, 1.38)], [.28, .24, .18], 12, 8), tube([(0, -.8, 1.15), (0, -1.15, 1.15), (0, -1.4, 1.10)], [.28, .16, .06], 10, 6)], .035, 4, 1100)
    k.add(body, grad('z', (.85, ROOTD), (1.15, '#2c4a44')), 'roots', ['body', 'neck1', 'head', 'tail1', 'tail2'], fit=True, smooth=30)
    green = lambda d, q: (LEAF, LEAF2) if d[2] > -.35 else (OLIVE, OLIVE2)
    for i, (y, z, n, l, w, lf) in enumerate(((-.98, 1.13, 8, .72, .40, .30), (-.72, 1.12, 9, .74, .42, .22), (-.42, 1.12, 10, .72, .42, .16), (-.12, 1.13, 10, .70, .41, .13), (.18, 1.15, 9, .62, .39, .14), (.46, 1.20, 9, .54, .35, .18))):
        coat(k, (0, y, z), (0, 1, .02), n, i % 2 * .5, l, w, green, ['body', 'neck1', 'tail1'], V(0, -1, -.50), lf, None, i, 'petal', 4, prof=(.35, .85, 1, .72, .02), ridge=.30, droop=.16, sink=.03, thick=.022)
    coat_done(k)
    # big leaves that stand out behind and at the sides
    for x, y, z, w, l, wd in ((0, -1.05, 1.36, (0, -1, .22), .72, .40), (-.16, -1.02, 1.30, (-.45, -1, .10), .74, .38), (-.24, -1.0, 1.18, (-.62, -1, -.12), .70, .36), (-.08, -1.16, 1.16, (-.20, -1, -.10), .66, .34),
            (-.36, -.72, 1.34, (-1, -.72, .10), .66, .36), (-.40, -.28, 1.30, (-1, -.55, -.10), .58, .34), (-.38, .12, 1.28, (-1, -.40, -.20), .52, .32), (-.40, .30, 1.08, (-.8, -.2, -.75), .46, .28), (-.36, -.10, .98, (-.6, -.2, -.9), .44, .28), (-.34, -.5, .98, (-.55, -.35, -.9), .46, .28)):
        c = (LEAF, LEAF2) if z > 1.1 else (OLIVE, OLIVE2); m = blade((x, y, z), w, (x * 1.2, 0, 1) if z > 1.1 else (-1, 0, .3), l, wd, .28, .34, (.25, .8, 1, .7, .02), 5, .024)
        k.add(m, blade_color(m, *c) * r.uniform(.9, 1.12), 'petal', ['tail1', 'tail2'] if y < -.95 else 'body', smooth=20, mirror=x != 0)
    for x, y, z in ((0, -.05, .80), (-.12, .22, .85), (.10, -.42, .80), (-.10, -.70, .84)): k.add(tube([(x, y, z + .06), (x * 1.3, y + .03, z - .14), (x * 1.2 + .03, y - .03, z - .32)], [.045, .032, .003], 6, 6), ROOTD, 'roots', 'body', smooth=30)
    def thorn(b, w, l, rad, bone, mirror=True, glow=0): m = cone(b, V(b) + unit(w) * l, rad, (0, 0, l * .06), 5, 4, power=.85); k.add(m, along(b, V(b) + unit(w) * l, (0, THORN), (1, THORN2 if not glow else '#ffd070')), 'claw', bone, smooth=20, mirror=mirror, glow=m.t * glow)
    for b, w, l in (((-.20, -.86, 1.42), (-.3, -.7, 1), .24), ((-.38, -.95, 1.25), (-.9, -.8, .4), .22), ((-.42, -.52, 1.36), (-1, -.3, .7), .20), ((-.30, .02, .92), (-.4, 0, -1), .18), ((-.14, .42, .92), (-.2, .1, -1), .20)): thorn(b, w, l, .048, 'body')
    thorn((0, -1.02, 1.42), (0, -.6, 1), .30, .06, 'tail1', False, .5)

    # Root legs: twisted strands that end in claws
    for n, sy in (('leg1', 1), ('leg2', -1)):
        a, b, c, e = [k.bones[n + '_l_' + q]['at'] for q in 'abc'] + [k.bones[n + '_l_c']['tail']]
        s1 = tube([a + V(.14, 0, .02), a + V(-.08, .03 * sy, .04), b + V(.06, 0, .05), b, (b + c) / 2, c + V(0, 0, .06)], [.21, .185, .150, .150, .115, .125], 10, 18)
        s2 = tube([a + V(-.02, .13, .06), a * .5 + b * .5 + V(.0, .12, -.05), b + V(-.05, .06, -.02), (b + c) / 2 + V(-.06, -.05, 0), c + V(.06, -.06, .1)], [.09, .085, .085, .075, .06], 7, 14)
        s3 = tube([a + V(-.02, -.13, .04), a * .5 + b * .5 + V(.0, -.11, .02), b + V(.02, -.10, -.02), (b + c) / 2 + V(.07, .04, 0), c + V(-.05, .06, .1)], [.09, .08, .085, .07, .06], 7, 14)
        knot = ball(b + V(-.01, 0, .02), (.165, .175, .16), 2); toes = []
        for ang, l in ((-38, .34), (8, .38), (52, .32), (165, .26)):
            d = rot('z', ang) @ unit(V(-.10, 1, 0)); f = V(c[0], c[1], 0); toes.append(tube([f + V(0, 0, .20), f + d * l * .45 + V(0, 0, .19), f + d * l * .85 + V(0, 0, .09), f + d * l * 1.12 + V(0, 0, .005)], [.095, .085, .058, .012], 7, 9))
        m = blend([s1, s2, s3, knot] + toes, .024, 2, 1250, False)
        k.add(m, lambda v, nn: mix(mix(ROOT, ROOT2, smooth(-.2, .9, nn[:, 2] + .4 * np.abs(nn[:, 0]))), ROOTD, smooth(.10, .0, v[:, 2]) * .4), 'roots', [n + '_l_a', n + '_l_b', n + '_l_c'], smooth=24, mirror=True, power=6)
        for ph, rad, col in ((.4, .050, ROOT2), (2.5, .042, ROOT), (4.4, .046, '#9c6870')):   # strands that wind around the leg
            q = []; line = curve([a + V(-.02, 0, 0), b + V(.02, 0, .02), (b + c) / 2, c + V(0, 0, .12)], 9)
            for j, p in enumerate(line): w = unit(line[min(j + 1, 8)] - line[max(j - 1, 0)]); u = unit(np.cross(w, V(0, 1, .1))); g = ph + j * .42; q.append(p + (u * math.cos(g) + np.cross(w, u) * math.sin(g)) * np.interp(j, [0, 4, 8], [.185, .165, .115]))
            k.add(tube(q, [rad * .7, rad, rad * 1.15, rad, rad, rad, rad, rad * .8, rad * .3], 6, 14), col, 'roots', [n + '_l_a', n + '_l_b', n + '_l_c'], smooth=30, mirror=True, power=6)
        for q, w in (((b + V(-.12, -.04, .08)), (-.8, -.5 * sy, .5)), (((b + c) / 2 + V(-.11, 0, .10)), (-1, -.3 * sy, .15)), ((a * .5 + b * .5 + V(0, 0, .17)), (-.1, -.5 * sy, 1))): thorn(q, w, .20, .045, n + ('_l_b' if q[2] < .95 and q is not None and q[0] < -.7 else '_l_a'))

    # Bulb: hollow, with a glowing throat --------------------------------------
    R_ = .50; prof = [(-.44, .20), (-.36, .34), (-.20, .455), (.0, .50), (.12, .49), (.22, .45), (.255, .415), (.21, .38), (.06, .395), (-.10, .36), (-.26, .24), (-.33, .05)]
    sd = 24; v, f, t = [], [], []
    for i, (q, rad) in enumerate(prof):
        for s in range(sd): a = 2 * math.pi * s / sd; v.append(B + mv * q + (up * math.cos(a) + X * math.sin(a)) * rad); t.append(i)
    for i in range(len(prof) - 1):
        for s in range(sd): a, b = i * sd + s, i * sd + (s + 1) % sd; f.append((a, a + sd, b + sd, b))
    f += [tuple(range(sd)), tuple(range((len(prof) - 1) * sd, len(prof) * sd))[::-1]]; t = np.array(t)
    def lip(v):   # the upper lip hangs over, the lower one draws back
        h = (v - B) @ up; q = (v - B) @ mv; return v + mv * ((.12 * smooth(0, .4, h) - .05 * smooth(0, .4, -h)) * smooth(-.2, .35, q))[:, None]
    m = M(v, f).bend(lip)
    if np.cross(m.v[sd] - m.v[0], m.v[1] - m.v[0]) @ (m.v[0] - B) > 0: pass
    else: m.f = [q[::-1] for q in m.f]
    cols = np.array([rgb(c) for c in (PETAL, PETAL, BULB, BULB, '#e8697a', '#f08a8c', '#e87a72', '#b4483c', '#a04a1e', '#b8601a', '#d98420', '#f0a030')])[t]
    def soften():
        q = k.parts[-1]; p = q['mesh'].v; w = smooth(.0, .22, -((p - B) @ up)) * smooth(-.30, .10, (p - B) @ mv); q['weights'] = {'head': 1 - w, 'jaw': w}
    k.add(m, cols, 'petal', 'head', smooth=26, glow=np.interp(t, [6, 7, 9, 11], [0, .12, .42, .8])); soften()
    def sk(q, a, lift=0.): rad = np.interp(q, [p[0] for p in prof[:7]], [p[1] for p in prof[:7]]); return lip((B + mv * q + (up * math.cos(a) + X * math.sin(a)) * (rad + lift))[None])[0]
    for i in range(9):   # bud leaves around the bulb
        a0 = 2 * math.pi * (i + .5) / 9; v, f, tt = [], [], []
        for j, (q, wd) in enumerate(((-.40, 14), (-.24, 22), (-.04, 24), (.12, 22), (.22, 15), (.285, 3))):
            for c, lf in ((-1, -.012), (-.62, .026), (0, .044), (.62, .026), (1, -.012)): v.append(sk(q, a0 + math.radians(wd) * c, lf)); tt.append(j / 5)
        for j in range(5):
            for c in range(4): a = j * 5 + c; f.append((a, a + 1, a + 6, a + 5))
        m = M(v, f); n0 = np.cross(m.v[6] - m.v[5], m.v[10] - m.v[5]); 
        if n0 @ (m.v[5] - B) < 0: m.f = [q[::-1] for q in m.f]
        tt = np.array(tt); k.add(m, mix(mix(PETAL, BULB, smooth(0, .5, tt)), '#f79a98', smooth(.55, 1, tt)) * r.uniform(.92, 1.08), 'petal', 'head', smooth=18); soften()
    k.add(ball(B - mv * .03 - up * .06, .165, 3), AMBER, 'glow', 'head', glow=1.0)
    for i in range(6):
        a = 2 * math.pi * (i + .3) / 6; d = up * math.cos(a) + X * math.sin(a); k.add(tube([B + mv * .16 + d * .35, B + mv * .10 + d * .22, B - mv * .02 + d * .10], [.030, .020, .034], 5, 5), '#e08a24', 'glow', 'head', glow=.45, smooth=True)
    for i in range(11):
        a = 2 * math.pi * (i + .5) / 11; d = up * math.cos(a) + X * math.sin(a); l = (.27, .22, .25, .19, .24)[i % 5] * (1.12 if math.cos(a) > .3 else 1); b = sk(.225, a, -.030); tip = b + mv * l * .62 - d * l * .74
        k.add(cone(b - mv * .05 + d * .01, tip, .070, mv * .055 + d * .045, 6, 6, power=.75), along(b, tip, (0, TOOTH), (.4, '#f3d2bc'), (1, TOOTH2)), 'bone', 'jaw' if math.cos(a) < -.2 else 'head', smooth=28)

    # Petals
    for i in range(8):
        a = 2 * math.pi * i / 8 + .20; d = up * math.cos(a) + X * math.sin(a); big = i % 2 == 0
        l = (1.0 if big else .80) * (1 if math.cos(a) > -.5 else .80); w = .66 if big else .56; b = B - mv * (.20 if big else .27) + d * .30; way = unit(d + mv * (.06 if big else -.12)); nm = 'petal%d' % (i + 1)
        k.bone(nm, b, 'head', b + way * l)
        m = blade(b, way, mv, l, w, -.24, .22, (.50, .95, 1, .74, .34, .015), 6, .035); m.v[3::4] = m.v[1::4] - mv * .028
        c = blade_color(m, PETAL, PETAL2, 1.18) * r.uniform(.92, 1.08); k.add(m, c, 'petal', nm, smooth=16)
        s = np.cross(way, mv); lines = []   # veins
        for q in (.28, .46, .62):
            for sx in (-1, 1):
                q1 = q + .13; hf = [np.interp(z, np.linspace(0, 1, 6), (.50, .95, 1, .74, .34, .015)) * w * .5 for z in (q, q1)]
                at_ = lambda z, h, u: b + way * l * z - mv * (.22 * l * z * z + .24 * h * (1 - u) - .004) + s * sx * h * u
                lines.append(tube([at_(q, hf[0], .02), at_((q + q1) / 2, (hf[0] + hf[1]) / 2, .36), at_(q1, hf[1], .70)], [.008, .006, .002], 3, 3))
        lines.append(tube([b + way * l * q - mv * (.22 * l * q * q + .24 * .5 * w * np.interp(q, np.linspace(0, 1, 6), (.50, .95, 1, .74, .34, .015)) - .004) for q in np.linspace(.12, .92, 7)], [.011, .010, .009, .008, .007, .005, .002], 3, 7)); k.add(join(lines), '#f79aa0', 'petal', nm, smooth=True)

    # Stalks with glowing drops
    def stalk(pts, names, drop=.078, mirror=True):
        k.add(tube(pts, [.045, .034, .028, .022, .016][:len(pts)], 6, 14), along(pts[0], pts[-1], (0, ROOT), (1, '#c08078')), 'roots', names, smooth=True, mirror=mirror); e = V(pts[-1]); n = names[-1]
        k.add(ball(e - V(0, 0, drop * .75), (drop, drop, drop * 1.12), 2), AMBER, 'glow', n, glow=1.0, smooth=True, mirror=mirror)
        for a in range(4): w = V(math.cos(a * 1.571), math.sin(a * 1.571), -.55); m = blade(e + V(0, 0, .030), w, (0, 0, 1), .13, .075, .3, .3, rows=3, thick=.01); k.add(m, blade_color(m, THORN, THORN2), 'petal', n, smooth=20, mirror=mirror)
        thorn(V(pts[2]), (pts[2][0] * .2, 0, 1), .14, .036, names[1], mirror, .4)
    p = [(-.22, .42, 1.40), (-.30, .46, 1.80), (-.40, .42, 2.08), (-.58, .34, 2.12), (-.70, .30, 1.98)]; k.chain(['ant_l_1', 'ant_l_2', 'ant_l_3'], [p[0], p[1], p[2], p[4]], 'body'); stalk(p, ['ant_l_1', 'ant_l_2', 'ant_l_3'])
    p = [(0, -1.10, 1.30), (0, -1.28, 1.62), (0, -1.48, 1.78), (0, -1.68, 1.74), (0, -1.76, 1.58)]; k.chain(['crest1', 'crest2', 'crest3'], [p[0], p[1], p[2], p[4]], 'body'); stalk(p, ['crest1', 'crest2', 'crest3'], mirror=False)

    # Saddle -----------------------------------------------------------------------
    top = V(0, -.30, 1.86)
    k.sockets(top, top + V(-.16, .42, .22), (-.50, -.10, 1.45), 'body', B + mv * .62 - up * .1, 'head', (0, 1.05, 2.45))
    k.layer = 'saddle'
    k.seat(top, .60, .48, .40, SEAT, HULL, VINE, 'roots', SEAT, emblem='leaves', caps=None)
    k.add(hull([(x * a, y, z) for x in (-1, 1) for a, y, z in ((.20, -.60, 1.80), (.21, .0, 1.80), (.15, .16, 1.70), (.32, -.62, 1.48), (.34, .0, 1.48), (.24, .20, 1.44))], .02), HULL, 'leather', 'body', smooth=30)
    def twist(pts, rad, turns, strands=2, color=(VINE, VINE2), bone='seat', rings=16, sides=5):
        """Vines wound around each other."""
        c = curve(pts, rings); T = np.gradient(c, axis=0); u = unit(np.cross(T[0], V(.1, .2, 1)))
        for s in range(strands):
            q = []; u_ = u
            for i in range(rings): w = unit(T[i]); u_ = unit(u_ - w * (u_ @ w)); a = 2 * math.pi * (turns * i / rings + s / strands); q.append(c[i] + (u_ * math.cos(a) + np.cross(w, u_) * math.sin(a)) * rad * .9)
            k.add(tube(q, rad if s == 0 else rad * .72, sides, rings), color[s % len(color)], 'roots', bone, smooth=True)
    for sx in (-1, 1):   # root frame around the seat and down to the body
        twist([top + V(0, -.42, -.02), top + V(sx * .24, -.36, -.09), top + V(sx * .32, -.05, -.16), top + V(sx * .25, .32, -.13), top + V(0, .44, -.09)], .036, 3)
        q = k.on_body((sx * 3, -.62, 1.34), (-sx, 0, 0), .02)[0]; twist([top + V(sx * .24, -.34, -.09), top + V(sx * .36, -.33, -.24), q + V(0, 0, .06), q - V(0, .02, .10)], .030, 1.5, rings=9)
        q = k.on_body((sx * 3, .12, 1.36), (-sx, 0, 0), .02)[0]; twist([top + V(sx * .25, .30, -.12), top + V(sx * .33, .34, -.26), q + V(0, .05, .04), q - V(0, -.06, .12)], .028, 1.5, rings=9)
    twist([top + V(-.17, .40, -.10), top + V(-.18, .43, .10), top + V(-.12, .45, .21), top + V(.12, .45, .21), top + V(.18, .43, .10), top + V(.17, .40, -.10)], .021, 3, rings=18)
    k.girth((0, -.52, 1.14), (0, 1, 0), 0, 360, .10, .014, 38, buckles=(205, 335), color='#6e4638')
    k.girth((0, .04, 1.14), (0, 1, 0), 0, 360, .10, .014, 38, buckles=(205, 335), color='#6e4638')
    for sx in (-1, 1): f = wide_stirrup(k, (sx * .50, -.12, 1.68), .09, sx, .092); 
    k.add(box((-.44, -.12, 1.67), (.10, .035, .012), .004, segments=1), BROWN, 'leather', 'body'); k.add(box((.44, -.12, 1.67), (.10, .035, .012), .004, segments=1), BROWN, 'leather', 'body')
    k.bones['foot_l']['at'] = V(-abs(f[0]), f[1], f[2]); k.bones['foot_r']['at'] = V(abs(f[0]), f[1], f[2])

    k.layer = 'reinforced'   # glass shields with a golden rim
    for sx in (-1, 1):
        p, n = k.on_body((sx * 3, .16, 1.36), (-sx, 0, 0), .10); fr = frame(p + V(0, .02, -.03), unit(V(sx, .12, .30)), (0, 0, 1)); o = [(-.20, .17), (.0, .21), (.20, .17), (.23, .0), (.17, -.16), (.0, -.23), (-.17, -.16), (-.23, .0)]
        k.add(slab([(x * .95, y * .95) for x, y in o], .020, .004).at(fr), '#cfe0dc', 'glow', 'body'); pts = [(fr @ np.append(V(x, y, .012), 1))[:3] for x, y in o]
        k.add(tube(pts + pts[:2], .021, 6, 20), GOLD, 'metal', 'body', smooth=True)
        c = (fr @ np.append(V(0, -.05, .024), 1))[:3]
        for x, y, a, l in ((0, .0, 0, .24), (-.01, -.03, 40, .16), (.01, -.03, -40, .16), (-.01, .05, 34, .13), (.01, .05, -34, .13)): m = blade((x, y, .024), rot('z', a) @ V(0, 1, 0), (0, 0, 1), l, .06, .3, 0, rows=3, under=False).at(fr); m.q = 3; k.add(m, '#6fa05a', 'leaf', 'body')
        for x, y in o[::2]: k.add(ball((fr @ np.append(V(x, y, .02), 1))[:3], .026, 1), '#e2bf6a', 'metal', 'body', smooth=True)
    k.layer = 'advanced'
    for sx in (-1, 1): k.gem(top + V(sx * .345, -.08, -.13), (sx, 0, .1), (0, 0, 1), .055, AMBER, 'seat'); k.gem(top + V(sx * .23, .36, -.05), (sx * .5, 1, .2), (0, 0, 1), .042, AMBER, 'seat')
    k.gem(top + V(0, -.375, .44), (0, .9, .2), (0, 0, 1), .05, AMBER, 'seat')
    for x, y, z in ((-.30, .10, -.10), (.30, .06, -.10), (-.28, -.28, -.05), (.29, -.26, -.05)): k.add(ball(top + V(x, y, z), .032, 2), '#ffe08a', 'glow', 'seat', glow=.9)
    k.layer = 'armor'
    for sx, s in ((-1, 'l'), (1, 'r')):
        for n, q in (('leg1', V(-.86, .74, 1.05)), ('leg2', V(-.80, -1.12, .96))): q = q * V(-sx, 1, 1); shield(k, q, (sx * .7, .4 if n == 'leg1' else -.4, .9), (sx * .5, 0, -1), (.12, .15), '#7d6a58', bone='%s_%s_b' % (n, s))
        p, n = k.on_body((sx * 3, .46, 1.24), (-sx, 0, 0), .06); shield(k, p, unit(n * V(1, 0, .5) + V(sx * .5, 0, .1)), (0, 0, -1), (.12, .17), '#7d6a58', bone='body')
    k.layer = 'bags'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 3, -.74, 1.42), (-sx, 0, 0), .05); k.bag(p + V(sx * .02, 0, 0), (sx, -.1, .15), (0, 0, 1), (.32, .26, .18), '#5f3d40', 'body')
    k.roll(top + V(-.25, -.50, -.06), top + V(.25, -.50, -.06), .08, '#6f8246', 'seat')
    k.layer = 'decor'   # canopy of leaves on two root posts
    for sx in (-1, 1): twist([top + V(sx * .24, -.42, -.05), top + V(sx * .30, -.56, .40), top + V(sx * .22, -.62, .90), top + V(sx * .10, -.50, 1.14), top + V(0, -.28, 1.22)], .028, 3, rings=14)
    c = top + V(0, -.34, 1.21)
    for a, l, w, z in ((0, 1.02, .50, .08), (40, .90, .46, .04), (-40, .90, .46, .04), (86, .72, .42, -.02), (-86, .72, .42, -.02), (180, .55, .38, -.05), (20, .74, .38, .13), (-22, .70, .38, .13), (135, .55, .36, -.04), (-135, .55, .36, -.04)):
        m = blade(c + V(0, 0, z * .5), rot('z', a) @ V(0, 1, .24), (0, 0, 1), l, w, .30, .30, (.25, .85, 1, .7, .02), 5, .02); k.add(m, blade_color(m, '#3c7a48', '#8cbc62'), 'petal', 'seat', smooth=20)
    for sx in (-1, 1):
        e = top + V(sx * .50, -.66, .92); k.add(tube([top + V(sx * .24, -.60, .80), top + V(sx * .36, -.65, .90), e + V(0, 0, .02), e + V(sx * .05, 0, -.05)], [.026, .020, .015, .005], 6, 8), VINE, 'roots', 'seat', smooth=True)
        k.lantern(e, .066, '#ffc648', 'seat', hook=.10); k.banner((k.on_body((sx * 3, -.34, 1.30), (-sx, 0, 0), .05)[0]) + V(sx * .02, 0, -.02), (sx, 0, .1), (0, 0, 1), (.16, .32), '#7d3f63', bone='body')
