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


NIGHT, DUSK, SLATE, MAUVE, FACE = '#46306c', '#634a92', '#6d66a0', '#946482', '#f0e2da'
EYE, GEM, SEAT = '#ffd21c', '#c84df0', '#83404b'

def feather(k, base, way, up, length, width, c0, c1, bone, tip=0, droop=.08, ridge=.22, mirror=True, rows=4, prof=(.35, .8, 1, .82, .02), thick=.014):
    """Wing or tail feather, with a glowing end (tip = its share of the length)."""
    m = blade(base, way, up, length, width, ridge, droop, prof, rows, thick)
    k.add(m, blade_color(m, c0, c1), 'feather', bone, smooth=20, mirror=mirror)
    if tip:
        w = unit(way); n = unit(V(up) - w * (V(up) @ w)); a = 1 - tip
        at = V(base) + w * length * a - n * droop * length * a * a + n * ridge * width * .02
        q = blade(at, w - n * droop * 1.6, n, length * tip * 1.14, width * 1.10, ridge * 1.15, .03, (.80, .98, .70, .02), 3, thick * 1.8, notch=.26)
        k.add(q, blade_color(q, '#f3ab2c', '#ffe45e', 1.12), 'glow', bone, glow=q.t * .35 + .22, smooth=20, mirror=mirror)

def build(k):
    k.view = 'right'; k.zoom = 1.25
    # Bones
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.08, 1.2), 'root', (0, .3, 1.4))
    k.bone('neck1', (0, .46, 1.46), 'body'); k.bone('neck2', (0, .74, 1.58), 'neck1'); k.bone('head', (0, .96, 1.63), 'neck2', (0, 1.35, 1.63))
    k.bone('jaw', (0, 1.14, 1.53), 'head', (0, 1.45, 1.28)); k.bone('eye_l', (-.22, 1.2, 1.7), 'head'); k.bone('crest1', (0, 1.0, 1.84), 'head', (0, .6, 2.05))
    k.chain(['tail1', 'tail2'], [(0, -.60, .96), (0, -.92, .90), (0, -1.6, .84)], 'body')
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], [(-.23, .0, 1.02), (-.27, -.10, .52), (-.29, .04, .12), (-.29, .26, .05)], 'body')
    S, E, W, H = V(-.26, .06, 1.44), V(-.82, -.10, 1.72), V(-1.42, .20, 1.93), V(-1.88, .13, 2.0)
    k.chain(['wing_l_a', 'wing_l_b', 'wing_l_c'], [S, E, W, H], 'body')

    # Trunk, neck and head under the feathers
    body = blend([ball((0, -.04, 1.2), (.37, .66, .40), 4, ('x', 24)), ball((0, .28, 1.32), (.36, .40, .38), 3),
        tube([(0, .3, 1.40), (0, .72, 1.56), (0, 1.0, 1.62)], [.34, .27, .23], 14, 10), ball((0, 1.06, 1.64), (.235, .32, .235), 4), ball((0, 1.24, 1.66), (.16, .16, .15), 3),
        tube([(0, -.45, 1.0), (0, -.72, .94), (0, -.95, .90)], [.24, .13, .07], 10, 6)], .03, 4, 1500)
    k.add(body, grad('y', (.70, NIGHT), (.86, FACE)), 'feather', ['body', 'neck1', 'neck2', 'head', 'tail1'], fit=True, smooth=30)
    ax = V(0, .88, .42)
    dark = lambda d, r: (NIGHT, DUSK) if r.random() < .75 else (NIGHT, '#6d5688')
    trunk = ['body', 'neck1', 'neck2', 'tail1']
    for i, (y, z) in enumerate([(-.56, .98), (-.44, 1.03), (-.31, 1.08), (-.18, 1.14), (-.05, 1.20), (.08, 1.26), (.21, 1.32), (.34, 1.38), (.47, 1.44), (.59, 1.50), (.70, 1.54)]):
        coat(k, (0, y, z), ax, (10, 11, 13, 13, 14, 14, 14, 14, 13, 13, 12)[i], i % 2 * .5, .34, .235, dark, trunk, V(0, -1, -.42), .13, seed=i)
    pale = lambda d, r: (('#d9c2c0', FACE) if d[2] > -.35 else ('#b49aa6', '#dcc6c4'))
    for i, (y, z, n, l) in enumerate([(.80, 1.58, 13, .44), (.90, 1.60, 12, .40), (1.0, 1.62, 11, .34), (1.09, 1.64, 10, .26)]):
        coat(k, (0, y, z), (0, 1, .12), n, i % 2 * .5, l, .155, pale, 'head', V(0, -1, -.16), (.30, .24, .2, .2)[i], ridge=.45, prof=(.5, 1, .75, .02), seed=30 + i, skip=(lambda d: d[2] > .93) if i > 1 else None)
    coat_done(k)
    # white and rose feathers beside the root of the tail
    for x, z, a in ((-.10, 1.12, 6), (-.17, 1.03, 14), (-.20, .93, 20)):
        feather(k, (x, -.46, z), rot('z', -a) @ V(0, -1, -.05), (-.8, 0, .8), .46, .17, '#c9a5ac', '#ecd3cc', 'tail1')

    # Face: angry brows, yellow eyes in dark patches
    p, n = k.on_body((-2, 1.19, 1.695), (1, -.10, 0), .0); k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    o = unit(n + V(-.1, .25, .05)); fr = frame(p, o, (0, 0, 1))
    k.add(hull([(x, y, z) for x, y in ((-.15, -.02), (-.05, .05), (.08, .085), (.17, .055), (.07, -.062), (-.07, -.055)) for z in (-.03, .018)], .006).at(fr), '#33264a', 'feather', 'head', smooth=False, mirror=True)
    k.add(ball((.012, -.004, .012), (.050, .044, .024), 3).at(fr), EYE, 'eye', 'eye_l', glow=.75, mirror=True)
    k.add(ball((.020, -.004, .030), (.017, .021, .010), 2).at(fr), '#1c1024', 'eye', 'eye_l', mirror=True)
    k.add(hull([(x, y, z) for x, y in ((-.14, -.012), (.0, .020), (.12, .052), (.14, .105), (.0, .085), (-.13, .035)) for z in (.0, .050)], .008).at(fr), '#3b2a55', 'feather', 'head', smooth=False, mirror=True)
    k.add(ball((.006, .002, .036), (.008, .008, .005), 1).at(fr), '#ffffff', 'eye', 'eye_l', glow=.5, mirror=True)
    for b, w, l, wd in (((-.105, 1.35, 1.735), (-.42, -1, .22), .34, .13), ((-.05, 1.33, 1.79), (-.22, -1, .20), .34, .13)):
        m = blade(b, w, (-.45, .1, 1), l, wd, .5, .05, (.35, .9, 1, .7, .02), 4, .03); k.add(m, blade_color(m, '#d8c0c0', '#f7ebe4'), 'feather', 'head', smooth=20, mirror=True)
    for b, w, l in (((-.17, 1.25, 1.60), (-.35, -1, -.10), .32), ((-.165, 1.20, 1.52), (-.30, -1, -.28), .30), ((-.10, 1.16, 1.45), (-.2, -1, -.42), .28)):
        m = blade(b, w, (-1, .1, 0), l, .15, .4, .02, (.4, .95, 1, .7, .02), 4, .02); k.add(m, blade_color(m, '#c3a9b0', FACE), 'feather', 'head', smooth=20, mirror=True)

    # Beak
    k.add(tube([(0, 1.22, 1.68), (0, 1.36, 1.69), (0, 1.48, 1.65), (0, 1.555, 1.56), (0, 1.56, 1.43)], [.128, .115, .085, .048, .004], 8, 9, [1.0, 1.0, 1.05, 1.0, 1.0], up=(0, .3, 1)), along((0, 1.24, 1.7), (0, 1.67, 1.45), (0, '#f08a68'), (.6, '#ee6a58'), (1, '#d94a50')), 'claw', 'head', smooth=25)
    k.add(tube([(0, 1.10, 1.52), (0, 1.23, 1.42), (0, 1.32, 1.30), (0, 1.36, 1.17)], [.125, .10, .066, .004], 8, 7, .42, up=(0, .6, 1)), along((0, 1.1, 1.5), (0, 1.47, 1.2), (0, '#ec7a62'), (1, '#e2555a')), 'claw', 'jaw', smooth=25)
    k.add(ball((0, 1.20, 1.575), (.115, .15, .085), 3), '#7c2036', 'skin', 'head')
    k.add(tube([(0, 1.16, 1.53), (0, 1.26, 1.47), (0, 1.33, 1.37)], [.055, .055, .01], 7, 6, .4, up=(0, .5, 1)), '#c33f58', 'skin', 'jaw')
    k.add(ball((-.088, 1.39, 1.715), (.012, .026, .013), 1), '#7a2b36', 'skin', 'head', mirror=True)

    # Coral crest
    for x, y, z, w, l, wd in ((0, 1.26, 1.83, (0, -1, .32), .42, .13), (0, 1.12, 1.88, (0, -1, .40), .50, .15), (0, .98, 1.88, (0, -1, .30), .54, .16)):
        m = blade((x, y, z), w, (0, .3, 1), l, wd, .7, -.05, (.4, .9, 1, .75, .02), 4, .06); k.add(m, blade_color(m, '#d84a5e', '#f98a86', 1.15), 'feather', ['head', 'crest1'], smooth=20)
    for x, y, z, w, l, wd in ((-.075, 1.20, 1.83, (-.16, -1, .16), .40, .13), (-.10, 1.06, 1.85, (-.24, -1, .16), .48, .15), (-.12, .92, 1.82, (-.26, -1, .04), .46, .15)):
        m = blade((x, y, z), w, (-.6, .2, 1), l, wd, .5, -.05, (.4, .9, 1, .75, .02), 4, .04); k.add(m, blade_color(m, '#d84a5e', '#f98a86', 1.15), 'feather', ['head', 'crest1'], smooth=20, mirror=True)

    # Legs: feathered thigh, scaly shank, toes with talons
    hip, heel, foot = [k.bones['leg1_l_' + x]['at'] for x in 'abc']
    k.add(tube([hip + V(.04, .02, .04), hip * .5 + heel * .5, heel + V(0, 0, .04)], [.22, .17, .075], 10, 7), NIGHT, 'feather', 'leg1_l_a', smooth=30, mirror=True)
    r = np.random.default_rng(5)
    for j, (t, c, l, rad) in enumerate(((.05, 7, .36, .20), (.30, 7, .34, .18), (.55, 6, .30, .13))):
        for i in range(c):
            a = 2 * math.pi * (i + j * .5) / c; d = V(math.cos(a), math.sin(a), 0)
            if d[0] > .75 and j == 0: continue
            m = blade(hip + (heel - hip) * t + d * rad, unit(V(d[0] * .10, d[1] * .10 - .30, -1)), d, l * r.uniform(.9, 1.1), .19, .4, .05, (.5, 1, .9, .03), 3)
            k.add(m, blade_color(m, NIGHT, DUSK) * r.uniform(.9, 1.15), 'feather', 'leg1_l_a', smooth=20, mirror=True)
    leg = '#d9913f'
    k.add(tube([heel + V(0, -.01, .06), heel, (heel + foot) / 2, foot + V(0, 0, .02)], [.055, .066, .055, .07], 8, 7), grad('z', (.05, '#e3a04e'), (.5, '#b87038')), 'chitin', ['leg1_l_b', 'leg1_l_c'], smooth=20, mirror=True)
    for z in (.2, .29, .38): k.add(ring(foot + (heel - foot) * ((z - .12) / .40), heel - foot, .055, .014, 8, 4), '#e2a04c', 'chitin', 'leg1_l_b', smooth=False, mirror=True)
    k.add(rock(foot + V(0, .02, .0), (.10, .12, .085), 4, 14, .012), leg, 'chitin', 'leg1_l_c', mirror=True)
    for a, l in ((28, .27), (-4, .31), (-36, .27), (178, .20)):
        d = rot('z', a) @ V(0, 1, 0); f = V(foot[0], foot[1] + .02, 0)
        pts = [f + d * .05 + V(0, 0, .10), f + d * l * .55 + V(0, 0, .105), f + d * l + V(0, 0, .075)]
        k.add(tube(pts, [.060, .055, .050], 7, 5), leg, 'chitin', 'leg1_l_c', smooth=20, mirror=True)
        for t in (.62, 1.0): k.add(rock(f + d * l * t + V(0, 0, .098 if t < 1 else .082), (.062, .062, .056), int(l * 100 + t * 10), 12, .008), '#e6a651', 'chitin', 'leg1_l_c', mirror=True)
        k.add(tube([f + d * l + V(0, 0, .08), f + d * (l + .10) + V(0, 0, .095), f + d * (l + .17) + V(0, 0, .055), f + d * (l + .195) + V(0, 0, .002)], [.046, .042, .026, .003], 7, 7), along(f + d * l, f + d * (l + .2), (0, '#4c3a5e'), (1, '#241a34')), 'claw', 'leg1_l_c', smooth=30, mirror=True)

    # Wings
    arm = lambda u: curve([S + V(.06, 0, 0), E, W, H], 60)[int(np.clip(u, 0, 1) * 59)]
    k.add(tube([S + V(.10, .0, -.03), S, E, W, H, H + V(-.12, -.02, .01)], [.18, .165, .105, .095, .055, .01], 8, 15, [1, .9, .8, .8, .7, .7]), NIGHT, 'feather', ['wing_l_a', 'wing_l_b', 'wing_l_c'], smooth=20, mirror=True, power=6)
    k.add(rock(W + V(0, .015, .0), (.115, .10, .085), 9, 14, .015), DUSK, 'feather', 'wing_l_b', smooth=False, mirror=True)
    seg = lambda x: 'wing_l_a' if x > E[0] else 'wing_l_b' if x > W[0] else 'wing_l_c'
    def fan(count, u0, u1, angles, lengths, width, up, off, tint, tip=lambda i, u: 0, back=.02, ridge=.22, roll=9, droop=.07, prof=(.35, .8, 1, .82, .02)):
        for i in range(count):
            u = i / (count - 1); b = arm(u0 + (u1 - u0) * u); a = math.radians(np.interp(u, [0, .45, .75, 1], angles)); l = np.interp(u, [0, .3, .6, .85, 1], lengths)
            w = unit(V(-math.sin(a), -math.cos(a), .16 * math.sin(a) + .02)); n = rot(tuple(w), roll) @ V(.12, 0, up)
            c0, c1 = tint(i, u); feather(k, b + V(0, -back, off + (.004 * (i % 2))), w, n, l, width if np.ndim(width) == 0 else np.interp(u, [0, 1], width), c0, c1, seg(b[0]), tip(i, u), droop * up, ridge, prof=prof)
    fan(15, .14, 1.0, (-6, 8, 42, 84), (.66, .86, 1.12, 1.12, .84), (.24, .26), 1, 0, lambda i, u: ('#54497a', SLATE) if u < .55 else (NIGHT, DUSK), lambda i, u: .42 if u > .52 else (.26 if u > .42 else 0))
    fan(12, .16, .97, (-4, 10, 44, 82), (.42, .52, .66, .62, .48), (.21, .23), 1, .045, lambda i, u: (NIGHT, '#5c4a85'))
    fan(11, .08, .92, (0, 12, 44, 78), (.26, .32, .38, .36, .30), (.20, .20), 1, .085, lambda i, u: ('#3d2f58', '#6a5594'), back=-.02, ridge=.35)
    fan(11, .16, .90, (-4, 10, 42, 74), (.40, .46, .52, .48, .40), (.21, .21), -1, -.045, lambda i, u: (('#a78a88', '#c9aca2') if u < .45 else (MAUVE, '#a07a90')) if i % 3 else ('#7b5a78', MAUVE), roll=-9)
    fan(9, .08, .88, (0, 12, 42, 70), (.22, .26, .28, .26, .22), (.19, .19), -1, -.085, lambda i, u: (NIGHT, '#5c4a85'), back=-.02, ridge=.35, roll=-9)

    # Tail
    for i, a in enumerate((0, 9, 19, 30)):
        for sx in ((1,) if a == 0 else (1, -1)):
            d = rot('z', a * sx) @ V(0, -1, -.06)
            feather(k, V(0, -.80, .92 + .016 * (3 - i)) + V(-.028 * i * sx * -1, 0, 0), d + V(0, 0, .03 - .05 * i), (0.12 * sx, 0, 1), 1.42 - .10 * i, .27, NIGHT, DUSK, ['tail1', 'tail2'], .44, .05, mirror=False)
    for a in (-24, -8, 8, 24):
        d = rot('z', a) @ V(0, -1, .0); feather(k, V(a * .003, -.66, 1.0), d, (0, 0, 1), .78, .24, NIGHT, '#6a5594', 'tail1', 0, .08, mirror=False, ridge=.4)
        d = rot('z', a) @ V(0, -1, -.12); feather(k, V(a * .003, -.66, .86), d, (0, 0, -1), .72, .23, MAUVE, '#a98a98', 'tail1', 0, .0, mirror=False, ridge=.3)

    # A longer, leaner bird: head forward and down, hips back
    def lean(v):
        y = v[:, 1].copy(); v[:, 1] += .20 * smooth(.25, .9, y) - .14 * smooth(.05, .6, -y); v[:, 2] -= .10 * smooth(.35, 1.0, y); return v
    for q in k.parts:
        if not any('wing' in b or 'leg' in b for b in q['weights']): q['mesh'] = q['mesh'].bend(lean)
    for n, b in k.bones.items():
        if 'wing' not in n and 'leg' not in n and n != 'root':
            b['at'] = lean(b['at'][None].copy())[0]
            if b['tail'] is not None: b['tail'] = lean(b['tail'][None].copy())[0]
    k._bvh = k._kd = None

    # Saddle -----------------------------------------------------------------
    top = V(0, -.02, 1.83)
    k.sockets(top + V(0, 0, .0), top + V(-.15, .40, .20), (-.40, .42, 1.40), 'body', (0, 1.80, 1.36), 'head', (0, 1.25, 1.98))
    k.layer = 'saddle'
    red = '#5d3540'
    k.seat(top, .60, .44, .27, SEAT, red, GOLD, 'metal', SEAT, tilt=3, emblem=None, caps=None)
    k.add(hull([(x * a, y, z) for x in (-1, 1) for a, y, z in ((.20, -.30, 1.78), (.20, .28, 1.80), (.17, .42, 1.74), (.25, -.26, 1.50), (.27, .30, 1.58), (.16, .42, 1.62))], .02), red, 'leather', 'seat', smooth=30)
    grip(k, top + V(-.145, .36, -.05), top + V(.145, .36, -.05), .24, (0, .10, 1))
    grip(k, top + V(-.13, -.34, .10), top + V(.13, -.34, .10), .30, (0, -.30, 1))
    axf, axb = V(0, .94, .34), V(0, .97, .25)
    wrap(k, [((0, .27, 1.33), axf), ((0, .36, 1.36), axf), ((0, .45, 1.39), axf)], -90, 270, 33, .014, .016, red, piping='#8d5c48', pipe=.012, pipe_kind='leather')
    k.girth((0, -.20, 1.16), axb, 0, 360, .085, .014, 34, buckles=(215, 325))
    chest, cout = k.on_body((0, .95, 1.02), (0, -1, .12), .035); chest = V(0, chest[1], chest[2]); cout = unit(V(0, 1, -.30))
    for sx in (-1, 1):   # from the seat over the shoulder to the chest
        P, O = lay(k, [(sx * .27, .16, 1.72), (sx * .42, .38, 1.45), (sx * .30, .56, 1.24), chest + V(sx * .07, 0, 0)], .046, 20)
        k.strap(P, O, .085, .016); k.buckle(P[9] + O[9] * .016, O[9], P[10] - P[9], .062)
    fs = [k.on_body((sx * 2, .30, 1.56), (-sx, 0, 0), .07) for sx in (-1, 1)]
    for sx, (p, n) in zip((-1, 1), fs): f = wide_stirrup(k, p + V(sx * .02, 0, .10), .12, sx, .08); 
    k.bones['foot_l']['at'] = V(-abs(f[0]) - .02, f[1], f[2]); k.bones['foot_r']['at'] = V(abs(f[0]) + .02, f[1], f[2])

    k.layer = 'reinforced'
    for sx in (-1, 1):
        k.add(tube([top + V(sx * .13, .43, -.03), top + V(sx * .24, .32, -.07), top + V(sx * .255, .05, -.14), top + V(sx * .245, -.25, -.06), top + V(sx * .13, -.36, .02)], .022, 7, 18), GOLD, 'metal', 'seat', smooth=True)
        P, O = k.loop((0, .36, 1.36), axf, 90 + sx * -35, 90 + sx * -125, 7, .036); rivets(k, P + O * .008, O, .017)
        Q, W2 = k.loop((0, -.20, 1.16), axb, 90 - sx * 40, 90 - sx * 85, 2, .03); wide_stirrup(k, Q[1] + W2[1] * .01, .13, sx, .065, width=.04)
    k.add(slab([(-.12, .10), (-.12, -.06), (0, -.15), (.12, -.06), (.12, .10), (0, .14)], .03, .008).at(frame(chest, cout, (0, .3, 1))), red, 'leather', 'skin')
    k.add(ring(chest + cout * .032, cout, .085, .012, 4, 5, up=(0, .3, 1)), GOLD, 'metal', 'skin')
    k.layer = 'advanced'
    k.gem(chest + cout * .03, cout, (0, .3, 1), .072, GEM)
    for sx in (-1, 1):
        k.gem(top + V(sx * .262, .10, -.12), (sx, 0, .1), (0, 0, 1), .040, GEM, 'seat')
        P, O = k.loop((0, .36, 1.36), axf, 90 - sx * 62, 90 - sx * 64, 2, .03); k.gem(P[0], O[0], (0, .3, 1), .036, GEM)
    k.layer = 'armor'
    for i, (y, z, w) in enumerate(((.66, 1.50, .13), (.84, 1.48, .12))):
        for a in ((62, 118, 20, 160), (40, 140, 90))[i]:
            P, O = k.loop((0, y, z), (0, .9, .35), a - 1, a + 1, 3, .03)
            shield(k, P[1], unit(O[1] + V(0, .12, 0)), (0, -1, -.3), (.095 - i * .012, w), '#6b5f86')
    k.layer = 'bags'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.33, 1.30), (-sx, 0, 0), .02)
        k.bag(p, unit(n * V(1, .2, .4)), (0, .2, 1), (.24, .19, .13), bone='body')
    k.roll(top + V(-.23, -.44, -.17), top + V(.23, -.44, -.17), .07, '#6b5a86', 'seat')
    k.layer = 'decor'
    for sx in (-1, 1):
        P, O = k.loop((0, .10, 1.28), V(0, .92, .4), 90 - sx * 78, 90 - sx * 80, 2, .05); 
        q, m_ = k.on_body((sx * 2, .53, 1.42), (-sx, 0, 0), .035); k.banner(q, unit(V(sx, .1, -.1)), (0, .1, 1), (.13, .26), '#6e3a78')
        k.rein([top + V(sx * .13, .37, .16), top + V(sx * .24, .55, -.04), V(sx * .26, 1.0, 1.60)], .010, BROWN, ['seat', 'neck1', 'neck2'])
