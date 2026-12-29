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


TAN, TAN2, ROSE, PURPLE, DEEP, SPIKE = '#bd897c', '#dcab98', '#a06c7c', '#6f4796', '#4c3270', '#a96c9c'
TOOTH, TOOTH2, GEM, SEAT, HULL = '#dd9f74', '#ffe6c2', '#d44cf2', '#7d3a48', '#5c3a3c'
X = V(1, 0, 0)
# calm stone without cobbles, with bright chipped edges
KINDS['slate'] = dict(cell=.42, crease=.07, jitter=.10, tilt=.09, noise=5, grain=.26, edge=.70, width=.020, rough=.80, fine=.0025)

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

def band(place, s0, s1, segs, span, zig, lift=(.01, .07, .11), seed=0, jitter=.012):
    """Armour ring that opens towards s1. place(s, phi, r) = point; zig = how far each corner reaches out beyond s1."""
    r = np.random.default_rng(seed); v, f = [], []; closed = span >= 180
    ph = np.radians(np.linspace(-span, span, segs + 1)[:segs + (0 if closed else 1)]); n = len(ph)
    for j, p in enumerate(ph):
        e = s1 + (s1 - s0) * zig[j % len(zig)]; m_ = s0 + (e - s0) * .5; w = r.normal(0, jitter, 3)
        v += [place(s0, p, lift[0]), place(m_, p, lift[1] + w[0]), place(e, p, lift[2] + w[1]), place(e, p, lift[2] - .035), place(m_, p, -.02)]
    for j in range(n if closed else n - 1):
        a, b = j * 5, (j + 1) % n * 5
        for q in range(5): c = (q + 1) % 5; f.append((a + q, a + c, b + c, b + q))
    if not closed: f += [(0, 4, 3, 2, 1), tuple((n - 1) * 5 + q for q in range(5))]
    m = M(v, f); c = m.v.mean(0)
    q = m.f[1]; nn = np.cross(m.v[q[1]] - m.v[q[0]], m.v[q[2]] - m.v[q[0]])
    if nn @ (place(s0, ph[0], .5) - place(s0, ph[0], 0)) < 0: m.f = [x[::-1] for x in m.f]
    return m

def build(k):
    k.view = 'right'; k.zoom = 1.0
    line = [(-.20, -1.2), (-.20, -.3), (-.17, .3), (.0, .85), (.32, 1.35), (.72, 1.78), (1.12, 2.13), (1.45, 2.36)]
    rad = [.66, .66, .64, .59, .53, .48, .44, .42]
    C = curve([(0, y, z, r) for (y, z), r in zip(line, rad)], 200); way = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(C[:, :3], axis=0), axis=1))]); T_ = np.gradient(C[:, :3], axis=0)
    ground = np.interp(0, C[:, 2], way)
    def spine(s):   # s = metres along the body above the ground: middle, direction, belly side, radius
        s = s + ground; c = V(*[np.interp(s, way, C[:, i]) for i in range(3)]); t = unit([np.interp(s, way, T_[:, i]) for i in range(3)]); return c, t, V(0, t[2], -t[1]), np.interp(s, way, C[:, 3])
    def skin(s, phi, lift=0.): c, t, b, r = spine(s); return c + (b * math.cos(phi) + X * math.sin(phi)) * (r + lift)
    end = way[-1] - ground

    # Bones
    k.bone('root', (0, 0, 0)); at = [spine(s)[0] for s in np.linspace(.3, end - .02, 7)]
    k.bone('body', at[0], 'root'); k.chain(['neck1', 'neck2', 'neck3', 'neck4', 'neck5'], at[1:6], 'body')
    H, mv = V(0, 1.72, 2.46), unit(V(0, .97, -.24)); up = V(0, -mv[2], mv[1])
    k.bone('head', at[6], 'neck5', H + mv * .5); k.bone('jaw', H - mv * .1 - up * .34, 'head', H + mv * .45 - up * .45); k.bone('eye_l', (-.5, 1.8, 2.6), 'head')
    necks = ['body', 'neck1', 'neck2', 'neck3', 'neck4', 'neck5', 'head']

    # Trunk: purple back, sand coloured plates in front
    trunk = tube([V(0, y, z) for y, z in line[:-1] + [(1.20, 2.19)]], rad, 18, 34, up=(0, -1, 0))
    k.add(trunk, lambda v, n: mix(PURPLE, DEEP, smooth(.8, -.2, v[:, 2])), 'chitin', necks, fit=True, smooth=20)
    r = np.random.default_rng(3); L = np.linspace(end - .10, -.16, 8)
    for i in range(7):
        s0, s1 = L[i] + .10, L[i + 1]; z = [.55, .10, .22, .02, .16, .06, .22, .04, .16, .02, .22, .10, .55]
        m = band(skin, s0, s1, 12, 90, z, (.0, .065, .125), i)
        c = np.where((np.arange(len(m.v)) % 5 == 2)[:, None], rgb(TAN2), rgb(lighter(TAN, r.uniform(.92, 1.05)))); c = np.where((np.arange(len(m.v)) % 5 == 0)[:, None], rgb(ROSE), c)
        k.add(m, c, 'slate', necks, smooth=False, fit=True)
    # Back: overlapping purple plates and a comb of spikes
    for i, s in enumerate(np.linspace(end - .06, .0, 9)):
        for a in (-24, 24):
            p = skin(s, math.radians(180 + a), .0); c, t, b, _ = spine(s); o = unit(p - c)
            k.add(plate(p, unit(o + t * .16), -t, (.20, .24), .09, i * 7 + a + 60, 7, .02), lighter(PURPLE, r.uniform(.88, 1.15)), 'slate', necks, smooth=False)
    def spike(p, o, t, length, wide, thick, seed):
        """Fin that leans towards the tail."""
        x = unit(np.cross(o, t)); q = np.random.default_rng(seed); m = hull([p + t * wide * .62 - o * .06, p - t * wide * .45 - o * .06] + [p + x * thick * i - t * wide * .02 * j - o * .05 for i in (-1, 1) for j in (0, 6)] + [p + o * length * .45 + t * wide * .28, p + o * length * .5 + x * thick * .34 - t * wide * .12, p + o * length * .5 - x * thick * .34 - t * wide * .12, p + o * length - t * length * .42 + x * q.normal(0, .012)], .012)
        return m
    for i, s in enumerate(np.linspace(end - .02, .10, 9)):
        p = skin(s, math.pi, .03); c, t, b, _ = spine(s); l = .20 if .95 < s < 1.95 else .50
        k.add(spike(p, -b, t, l, .30 + l * .36, .13, i), along(p, p - b * l, (0, PURPLE), (.35, SPIKE), (1, '#cf9cb4')), 'slate', necks, smooth=False)
        for sx in (-1, 1):
            if i % 2 == 0 and not .9 < s < 2.0:
                q = skin(s - .12, math.pi + sx * .62, .03); o = unit(q - spine(s - .12)[0]); k.add(spike(q, o, t, l * .55, .28, .08, i + 20), along(q, q + o * l * .5, (0, PURPLE), (1, SPIKE)), 'slate', necks, smooth=False)

    # Head: a hollow ring of flesh behind plates
    prof = [(-.62, .40, .40), (-.40, .52, .50), (-.10, .58, .56), (.20, .585, .56), (.36, .56, .54), (.46, .51, .49), (.47, .455, .44), (.38, .41, .40), (.18, .39, .375), (-.08, .33, .32), (-.32, .24, .23), (-.52, .10, .10)]
    st = [(H + mv * t, a, b, X, up) for t, a, b in prof]; head = lathe(st, 26)
    def reach(v):   # the upper lip juts out
        h = (v - H) @ up; t = (v - H) @ mv; return v + mv * ((.16 * smooth(0, .5, h) - .05 * smooth(0, .5, -h)) * smooth(-.3, .4, t))[:, None]
    head = head.bend(reach); ring_no = np.arange(len(head.v)) // 26
    h = (head.v - H) @ up; c = np.array([rgb(x) for x in (TAN, TAN, TAN, ROSE, '#a8747e', '#b98088', '#a85c68', '#96404f', '#7c2c40', '#5a1c34', '#3a1026', '#240818')])[ring_no]
    c = np.where(((ring_no > 1) & (ring_no < 5) & (h > .30))[:, None], rgb(PURPLE), c)
    k.add(head, c, 'skin', 'head', smooth=28)
    def jaws(v):    # how far a point follows the jaw
        return smooth(.02, .30, -((v - H) @ up)) * smooth(-.25, .15, (v - H) @ mv)
    def soften(p):
        w = jaws(p['mesh'].v); p['weights'] = {'head': 1 - w, 'jaw': w}
    soften(k.parts[-1])
    def hskin(t, phi, lift=0.):
        a, b = [np.interp(t, [q[0] for q in prof[:6]], [q[i] for q in prof[:6]]) for i in (1, 2)]
        return reach((H + mv * t + up * (b + lift) * math.cos(phi) + X * (a + lift) * math.sin(phi))[None])[0]
    zc = [.70, .0, .42, .02, .55, .0, .30, .02, .55, .0, .42, .02]
    for i, (a, b, lf) in enumerate(((-.42, -.72, (.0, .04, .08)), (-.06, -.46, (.0, .05, .10)))):
        m = band(hskin, a, b, 12, 180, zc if i else zc[1:] + zc[:1], lf, 50 + i); k.add(m, np.where((np.arange(len(m.v)) % 5 == 2)[:, None], rgb(TAN2), rgb(TAN)), 'slate', 'head', smooth=False)
    # crown and cheeks
    for t, a, s, col, sd in ((-.02, 0, (.17, .24), '#b98b8c', 1), (-.02, 36, (.18, .23), '#c0948c', 2), (-.02, -36, (.18, .23), '#c0948c', 3), (.10, 112, (.15, .20), TAN, 4), (.10, -112, (.15, .20), TAN, 5), (.06, 146, (.15, .20), TAN, 6), (.06, -146, (.15, .20), TAN, 7), (.04, 180, (.15, .20), TAN, 8)):
        p = hskin(t, math.radians(a), .005); o = unit(p - (H + mv * t)); k.add(plate(p, unit(o + mv * .12), -mv, s, .11, sd, 7, .022), col, 'slate', 'jaw' if abs(a) > 140 else 'head', smooth=False)
    for t, a, l in ((-.10, 0, .30), (-.42, 0, .38), (-.30, 30, .22), (-.30, -30, .22)):
        p = hskin(t, math.radians(a), .05); o = unit(p - (H + mv * t)); k.add(spike(p, unit(o - mv * .5), mv, l, .34, .11, int(a) + 90), along(p, p + o * l, (0, ROSE), (1, TAN2)), 'slate', 'head', smooth=False)
    # Snout with nostrils
    for sx in (-1, 1):
        p = hskin(.27, sx * .30, .01); o = unit(p - (H + mv * .27))
        k.add(plate(p, unit(o + mv * .35), mv, (.17, .15), .11, 11 + sx, 7, .02), PURPLE, 'slate', 'head', smooth=False)
        k.add(ring(p + unit(o + mv * .35) * .065 + V(sx * .01, 0, 0), unit(o + mv * .4), .055, .022, 7, 5, .55, up=X), '#5a3b80', 'slate', 'head', smooth=False); k.add(ball(p + unit(o + mv * .35) * .055 + V(sx * .01, 0, 0), .045, 2), '#1d1028', 'skin', 'head')
        k.add(plate(hskin(.24, sx * .82, .0), unit(hskin(.24, sx * .82) - (H + mv * .24)), -mv, (.16, .19), .09, 31 + sx, 7, .02), lighter(PURPLE, 1.1), 'slate', 'head', smooth=False)
    # Eyes: a purple star with a glowing orb
    p = hskin(.12, -math.radians(68), .055); o = unit(p - (H + mv * .10) + mv * .22 + up * .05); fr = frame(p, o, up); k.bones['eye_l']['at'] = p + o * .05; k.bones['eye_r']['at'] = (p + o * .05) * V(-1, 1, 1)
    star = [(math.cos(a) * q, math.sin(a) * q * .92) for a, q in zip(np.linspace(0, 2 * math.pi, 14, endpoint=False), [.26, .165, .225, .155, .20, .16, .24, .165, .25, .16, .235, .155, .21, .165])]
    v = [(x, y, -.07) for x, y in star] + [(x * .62, y * .55, .055) for x, y in star]; n = 14
    k.add(M(v, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n, 2 * n)), tuple(range(n))[::-1]]).at(fr), PURPLE, 'slate', 'head', smooth=False, mirror=True)
    k.add(ball((0, 0, .048), (.12, .070, .012), 2).at(fr), '#2a1440', 'skin', 'head', mirror=True)
    k.add(ball((0, 0, .055), (.064, .058, .034), 3).at(fr), '#d04cff', 'eye', 'eye_l', glow=.95, mirror=True); k.add(ball((0, 0, .078), (.030, .028, .018), 2).at(fr), '#ffe2ff', 'eye', 'eye_l', glow=1, mirror=True)
    for a, b in (((-.17, .015), (.02, .105)), ((.02, .105), (.17, .05)), ((-.15, -.045), (.0, -.085)), ((.0, -.085), (.16, -.02))):
        k.add(tube([(a[0], a[1], .05), ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 + .008, .072), (b[0], b[1], .05)], [.022, .032, .020], 5, 4).at(fr), '#8560ac', 'slate', 'head', smooth=False, mirror=True)
    # Teeth
    size = [1.0, .92, .62, .98, .85, .95, .80, .95, .85, .98, .62, .92]
    for i in range(11):
        a = 2 * math.pi * (i + .5) / 11; d = up * math.cos(a) + X * math.sin(a); l = .33 * size[i if i < 12 else 0]; b = hskin(.43, a, -.045)
        tip = b + mv * l * .72 - d * l * .66; m = cone(b - mv * .06, tip, .112 * (.55 + .45 * size[i]), (mv * .075 + d * .065), 7, 7, .9, up=d, power=.75)
        k.add(m, along(b, tip, (0, TOOTH), (.35, '#f4c79a'), (1, TOOTH2)), 'bone', 'jaw' if math.cos(a) < -.3 else 'head', smooth=30)
        if size[i] > .7: k.add(rock(b - mv * .05 + d * .01, (.10, .10, .085), i, 12, .012), '#a4707c', 'chitin', 'jaw' if math.cos(a) < -.3 else 'head')
    for i in range(9):   # small ones deeper in the throat
        a = 2 * math.pi * i / 9; d = up * math.cos(a) + X * math.sin(a); b = H + mv * .10 + d * .355; k.add(cone(b, b - d * .15 + mv * .05, .032, sides=5, rings=3), '#d8b088', 'bone', 'head', smooth=30)

    # Saddle: a riding capsule --------------------------------------------------
    top = V(0, -.47, 1.90)
    k.sockets(top, top + V(-.15, .42, .24), top + V(-.23, .44, -.22), 'neck2', H + mv * .75, 'head', (0, 1.6, 3.12))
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
    for s in (1.95, 2.35):
        for a in (-62, 62, -105, 105):
            p = skin(s, D(a), .115); c, t, b, _ = spine(s); shield(k, p, unit(unit(p - c) - t * .10), -t, (.135, .17), '#6d6478', bone='skin')
    p = hskin(-.12, 0, .13); shield(k, hskin(.06, 0, .10), unit(up + mv * .22), -mv, (.14, .19), '#6d6478', bone='head', gem=GEM)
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
