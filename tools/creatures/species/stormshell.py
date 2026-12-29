"""Stormshell, a heavy horned snail-tortoise that keeps lightning in its shell."""
from kit import *
from riftclaw import lit, chip, limb, shard, skin, almond, crack

KINDS['storm'] = dict(cell=.38, crease=.09, jitter=.10, tilt=.13, noise=5, grain=.30, edge=.70, width=.020, rough=.80, fine=.0028)
SKIN0, SKIN1, SKIN2 = '#54405f', '#83648f', '#a985aa'
SAND0, SAND1 = '#a5866f', '#dcbd98'
TEAL0, TEAL1, TEAL2, ROSE = '#1f4342', '#38706a', '#5f958a', '#b3808d'
VOLT, LEA, LEA2, COPPER = '#6fe9ff', '#5e3b38', '#472c2c', '#d08a3e'
C = V(0, -.72, 1.55)                                                            # middle of the coil


def ring_of(half):
    """Closed row of points from the left half (front middle ... rear middle)."""
    half = [V(p) for p in half]
    return half + [p * V(-1, 1, 1) for p in half[-2:0:-1]] + [half[0]]

def skirt(upper, lower, n, thick, seed, drop=.10, middle=(0, -.3, 1.2), bevel=.014, uneven=.05):
    """Row of rough stone slabs between two curves, their lower edges pointed. Gives a list of meshes."""
    r = np.random.default_rng(seed); U, L = curve(upper, n + 1), curve(lower, n + 1); out = []
    for i in range(n):
        a, b, c, d = U[i], U[i + 1], L[i], L[i + 1]; m = (a + b + c + d) / 4; e = unit(b - a + d - c)
        w = unit(c + d - a - b); N = unit(np.cross(e, w)); N = N if N @ (m - V(middle)) > 0 else -N
        s = np.linalg.norm(d - c) * .04; up = N * r.uniform(0, uneven); t = thick * r.uniform(.85, 1.15)
        tip = c + (d - c) * r.uniform(.3, .7) + w * drop * r.uniform(.6, 1.3)
        c2, d2 = c - w * r.uniform(0, drop * .4) - e * s, d - w * r.uniform(0, drop * .4) + e * s
        p = [a - e * s, b + e * s, c2, d2, tip]
        q = [x - N * t * .5 for x in p] + [x + N * t * .35 for x in (a, b)] + [x + N * t * .35 for x in (c2, d2, tip)]
        q += [m + (c + d - a - b) * r.uniform(-.05, .22) + e * r.uniform(-.25, .25) * np.linalg.norm(d - c) + N * t * 1.0, (a + b) / 2 + w * .04 + N * t * .8]
        out.append(hull([x + up for x in q], bevel))
    return out

def on_shell(phi, beta, lift=0.0):
    """Point of the crown: phi in the side view (0 = front, 90 = up, 180 = behind), beta sideways (0 = ridge)."""
    f, b = math.radians(phi), math.radians(beta)
    R = np.interp(phi, [-40, 0, 45, 90, 135, 180, 230], [.84, .93, .99, 1.02, 1.00, .92, .82]) + lift
    return C + V(-(.74 + lift) * math.sin(b), R * math.cos(b) ** .45 * math.cos(f), R * math.cos(b) ** .45 * math.sin(f))

def coil(phi):
    """Outer radius of the snail coil on the side."""
    return 1.08 * math.exp(-.155 * math.radians(phi))

def bolt(size):
    return [(x * size, y * size) for x, y in ((.10, 1), (-.42, -.08), (-.06, -.08), (-.22, -1), (.42, .20), (.06, .20), (.34, 1))]


def build(k):
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.1, 1.0), 'root', (0, .55, 1.0))
    k.chain(['neck1', 'neck2', 'head'], [(0, .95, .98), (0, 1.22, 1.04), (0, 1.46, 1.08), (0, 1.95, 1.08)], 'body')
    k.bone('jaw', (0, 1.48, .86), 'head', (0, 1.92, .76)); k.bone('eye_l', (-.33, 1.86, 1.1), 'head')
    ant = [V(-.17, 1.66, 1.28), V(-.25, 1.72, 1.52), V(-.37, 1.81, 1.72), V(-.53, 1.92, 1.88)]
    k.chain(['ant_l_1', 'ant_l_2', 'ant_l_3'], ant, 'head')
    k.chain(['tail1', 'tail2'], [(0, -1.15, .72), (0, -1.42, .62), (0, -1.72, .52)], 'body')
    legs = {'leg1': (V(-.56, .60, .86), V(-.80, .70, .50), V(-.83, .66, .14), V(-.86, .98, .05)),
            'leg2': (V(-.54, -.72, .82), V(-.79, -.60, .48), V(-.82, -.70, .14), V(-.85, -.38, .05))}
    for n, p in legs.items(): k.chain([n + '_l_a', n + '_l_b', n + '_l_c'], p, 'body')
    limbs = [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc']

    # Flesh in one piece ----------------------------------------------------
    parts = [ball((0, -.25, .92), (.70, 1.10, .50), 4), ball((0, .62, .90), (.66, .62, .56), 4), ball((0, 1.0, .80), (.52, .52, .48), 3), ball((0, 1.36, .84), (.40, .40, .32), 3),
             tube([(0, .75, 1.05), (0, 1.15, 1.06), (0, 1.55, 1.04)], [.62, .46, .33], 14, 10),
             tube([(0, -1.0, .78), (0, -1.42, .62), (0, -1.74, .50)], [.38, .22, .04], 10, 8)]
    for n, (h, b, c, t) in legs.items():
        s = 1 if n == 'leg1' else .96
        for sx in (1, -1):
            F = V(sx, 1, 1)
            parts.append(tube([(h + V(.22, 0, .05)) * F, (h * .45 + b * .55 + V(0, 0, .06)) * F, b * F, (b * .4 + c * .6) * F, (c + V(0, .05, -.14)) * F], [.32 * s, .36 * s, .325 * s, .29 * s, .305 * s], 12, 14))
    body = blend(parts, .042, 4, 2500)
    def hide(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]
        base = mix(mix(SKIN0, SKIN1, smooth(-.7, .3, n[:, 2])), SKIN2, smooth(.3, .95, n[:, 2]) * .7)
        low = (1 - smooth(.66, .88, z - .16 * smooth(1.0, 1.5, y))) * (1 - smooth(.42, .56, x)) * smooth(-.9, .1, y)
        return mix(base, mix(SAND0, SAND1, smooth(-.9, .2, n[:, 2] + .9 * n[:, 1])), low)
    k.add(body, hide, 'stone', ['body', 'neck1', 'neck2', 'head', 'tail1', 'tail2'] + limbs, smooth=False, fit=True)

    # Head --------------------------------------------------------------------
    r = np.random.default_rng(3); H = lit(SKIN0, SKIN2, -.6, .9)
    def two(p): return [(s * x, y, z) for x, y, z in p for s in (-1, 1)]
    k.add(hull(two([(.15, 2.05, 1.00), (.18, 2.02, 1.15), (.35, 1.86, 1.21), (.41, 1.76, 1.02), (.47, 1.44, 1.10), (.42, 1.38, 1.25), (.15, 1.80, 1.31), (.20, 1.40, 1.37), (.10, 2.04, .92), (.36, 1.80, .95), (.40, 1.46, .94)]), .018), H, 'stone', 'head', smooth=False, fit=True)
    k.add(hull([(0, 2.13, 1.08), (-.13, 2.07, 1.16), (.13, 2.07, 1.16), (-.10, 2.09, .97), (.10, 2.09, .97), (-.08, 1.95, 1.24), (.08, 1.95, 1.24), (0, 2.02, .9)], .012), H, 'stone', 'head', smooth=False)
    k.add(hull([(0, 2.11, .80), (-.07, 2.10, .98), (.07, 2.10, .98), (-.05, 2.00, .98), (.05, 2.00, .98), (0, 2.13, .92)], .008), lit('#6b4550', '#a37a80'), 'stone', 'head', smooth=False)   # beak
    for i, (at, way, up, L, w) in enumerate((((-.13, 1.98, 1.20), (-.85, -.62, .03), (-.15, .55, 1), .44, .17), ((-.36, 1.70, 1.17), (-.45, -1, -.10), (-.7, 0, 1), .46, .26), ((-.10, 1.84, 1.27), (-.25, -1, .10), (-.2, .1, 1), .44, .24),
                                             ((-.33, 1.92, 1.02), (-.35, -.9, -.12), (-1, .2, .1), .46, .20))):
        k.add(shard(at, way, up, L, w, .07, 60 + i, .008, blunt=.12), H, 'stone', 'head', smooth=False, mirror=True, vary=.12)       # brows, cheeks, crown
    k.add(hull(two([(.28, 1.94, .97), (.36, 1.5, .97), (.20, 1.86, .84), (.33, 1.48, .78), (.10, 2.02, .95), (.08, 1.92, .84)])), '#4a1f2b', 'skin', 'head', smooth=False)
    k.add(hull(two([(.09, 1.92, .84), (.20, 1.85, .85), (.33, 1.56, .89), (.37, 1.40, .86), (.10, 1.84, .70), (.24, 1.66, .62), (.32, 1.38, .54)]), .016), lit(SAND0, SAND1, -.7, .4), 'stone', 'jaw', smooth=False, fit=True)
    k.add(chip(tube([(0, 1.55, .86), (0, 1.74, .89), (0, 1.88, .87)], [.13, .13, .05], 7, 6, .35), .004), '#a14a5a', 'skin', 'jaw', smooth=False)
    tooth = grad('z', (.70, '#f4e6c8'), (1.0, '#bb9a78'))
    for a, b, w in (((-.20, 2.03, .98), (-.22, 2.08, .79), .055), ((-.36, 1.83, .99), (-.39, 1.88, .74), .072), ((-.39, 1.62, .96), (-.41, 1.64, .81), .045)):
        k.add(cone(a, b, w, (-.012, .015, 0), 5, 5), tooth, 'bone', 'head', smooth=False, mirror=True)
    e, o, al = V(-.325, 1.895, 1.095), unit(V(-.70, .80, .10)), V(.62, .55, -.42)
    k.bones['eye_l']['at'] = e; k.bones['eye_r']['at'] = e * V(-1, 1, 1)
    k.add(almond(e - o * .015, o, al, .185, .11, .045), '#2a1a38', 'skin', 'eye_l', mirror=True)
    k.add(almond(e + o * .006, o, al, .125, .068, .045), '#7fdcff', 'eye', 'eye_l', glow=.8, mirror=True)
    k.add(ball(e + o * .048 + V(0, 0, .012), .014, 1), '#ffffff', 'eye', 'eye_l', glow=1, mirror=True)

    def under(y, R, z, half=68): return [V(R * math.sin(a), y, z - R * math.cos(a)) for a in np.radians(np.linspace(-half, half, 9))]
    for up, low, n, b in ((under(1.18, .47, .92), under(.72, .56, .98), 5, ['body', 'neck1']), (under(1.60, .33, .92), under(1.10, .53, .95), 5, ['neck1', 'neck2', 'head'])):
        for m in skirt(up, low, n, .09, 50 + n, .05, (0, 1.2, 1.0), .010, .02): k.add(m, lambda v, n_: mix(SAND0, SAND1, smooth(-1.0, .1, n_[:, 2] + .8 * n_[:, 1])), 'stone', b, smooth=False, vary=.07, fit=True)

    # Feelers with charged balls, and the spark between them
    for sx in (-1, 1):
        s = 'l' if sx < 0 else 'r'; q = [p * V(-sx, 1, 1) for p in [ant[0] + V(.02, -.04, -.10)] + ant]
        k.add(limb(q, [.115, .088, .066, .056, .050], 7, 11, .005, 5 + sx), grad('z', (1.25, SKIN0), (1.5, SKIN1), (1.7, SKIN2)), 'stone', ['head'] + [f'ant_{s}_{i}' for i in (1, 2, 3)], smooth=False)
        k.add(chip(ball(q[-1] + V(sx * .03, .02, .06), .115, 2), .008, 9), lit('#a98fb0', '#eac8cf', -.7, .6), 'stone', f'ant_{s}_3', smooth=False, glow=.10)
    a = ant[3] + V(-.03, .02, .17); b = a * V(-1, 1, 1)
    def spark(pts, w, bones):
        k.add(tube(pts, [w * .5] + [w] * (len(pts) - 2) + [w * .3], 4, len(pts)), VOLT, 'glow', bones, smooth=True, glow=1.0)
    both_ = ['ant_l_3', 'ant_r_3']
    jag = [a, a + V(-.03, .02, .11), a + V(.05, .0, .13), a + V(.13, .03, .28), a + V(.22, -.01, .24), a + V(.36, .03, .29), a + V(.46, 0, .24), a + V(.55, .02, .27), a + V(.62, -.02, .14), a + V(.76, .02, .10), a + V(.86, 0, .11), b]
    k.add(M(*_polyline(jag, .013)), VOLT, 'glow', both_, smooth=True, glow=1.0)
    k.add(M(*_polyline([b, b + V(.07, -.02, .08), b + V(.05, 0, .14), b + V(.13, 0, .21), b + V(.12, .01, .26), b + V(.20, 0, .29)], .010)), VOLT, 'glow', 'ant_r_3', smooth=True, glow=1.0)

    # Cape of skin plates on neck and shoulders ------------------------------
    def cape(up, low, n, th, seed, drop, bone):
        for m in skirt(up, low, n, th, seed, drop, (0, 1.0, .7), .010, .035): k.add(m, lit(SKIN0, SKIN2, -.5, 1), 'stone', bone, smooth=False, fit=True, vary=.10)
    def arch(q): return [V(p) for p in q] + [V(p) * V(-1, 1, 1) for p in q[-2::-1]]
    cape(arch([(-.62, .55, 1.12), (-.52, .66, 1.38), (-.26, .75, 1.54), (0, .78, 1.58)]), arch([(-.98, .66, .92), (-.76, .98, 1.10), (-.40, 1.16, 1.34), (0, 1.22, 1.42)]), 7, .10, 21, .07, 'body')
    cape(arch([(-.56, .92, 1.08), (-.42, 1.02, 1.26), (-.2, 1.08, 1.36), (0, 1.10, 1.40)]), arch([(-.80, 1.04, .88), (-.62, 1.28, 1.02), (-.32, 1.42, 1.23), (0, 1.46, 1.30)]), 5, .10, 31, .08, ['body', 'neck1', 'neck2'])
    for i, (at, way, up, L, w) in enumerate((((-.52, 1.18, 1.14), (-.55, -.75, -.45), (-1, .1, .7), .46, .34), ((-.66, .92, .98), (-.45, -.9, -.35), (-1, .2, .5), .50, .30))):
        k.add(shard(at, way, up, L, w, .08, 80 + i, .010, blunt=.1), H, 'stone', ['body', 'neck1'], smooth=False, mirror=True, vary=.1)

    # Legs: big plates and pale nails ------------------------------------------
    for n, (h, b, c, t) in legs.items():
        A, B, Cc = n + '_l_a', n + '_l_b', n + '_l_c'; s = 1 if n == 'leg1' else .95
        def ls(m, col, bone, kind='stone', **kw): k.add(m, col, kind, bone, smooth=False, mirror=True, vary=.09, **kw)
        path = curve([h, b, c], 40); mid = lambda z: path[np.argmin(np.abs(path[:, 2] - z))] * V(1, 1, 0) + V(0, 0, z)
        for i, (z0, r0, z1, r1, q, m_) in enumerate(((.90, .28, .56, .425, A, 6), (.60, .33, .30, .385, B, 7))):   # overlapping bands of plates
            up, low = ([mid(z) + s * R_ * V(math.sin(t_), math.cos(t_) * 1.02, 0) + V(0, 0, o_ * math.sin(t_)) for t_ in np.linspace(0, 2 * math.pi, 13)] for z, R_, o_ in ((z0, r0, 0), (z1, r1, .04)))
            for m in skirt(up, low, m_, .085, 70 + i + len(n) * 3 + int(n[3]), .06, mid((z0 + z1) / 2), 0, .02): ls(m, lit(SKIN0, SKIN2, -.6, .9), q)
        f = V(c[0], c[1] + .05, 0)
        for i, (a, w) in enumerate(((88, .15), (46, .175), (4, .175), (-38, .15))):
            d = rot('z', a) @ V(0, 1, 0); e2 = V(-d[1], d[0], 0); g = f + d * .25 * s
            ls(hull([g + e2 * w * .72 + V(0, 0, .0), g - e2 * w * .72, g + d * .13 + e2 * w * .40, g + d * .13 - e2 * w * .40, g + d * .09 + e2 * w * .55 + V(0, 0, .09), g + d * .09 - e2 * w * .55 + V(0, 0, .09),
                     g + d * .035 + V(0, 0, .25), g - d * .06 + V(0, 0, .22), g + d * .115 + V(0, 0, .11)], .008), grad('z', (0, SAND0), (.1, SAND1), (.26, '#f0dcbc')), Cc, 'bone')

    # Shell: a dark core, the crown of slabs, the coils on both sides, the skirt ------------
    k.add(ball(C, (.66, .90, .97), 4), '#16302f', 'storm', 'body', fit=True, smooth=True)
    def stone_(v, n):
        far = np.linalg.norm((v - C)[:, 1:], axis=1)
        base = mix(mix(TEAL0, TEAL1, smooth(-.7, .2, n[:, 2])), TEAL2, smooth(.25, 1, n[:, 2]) * .75)
        return mix(base, ROSE, smooth(1.06, 1.32, far) * .85 * smooth(1.9, 2.1, v[:, 2] + .6 * smooth(-1.2, -1.5, v[:, 1])))
    r = np.random.default_rng(12)
    rows = [(-30, 30, 0), (28, 64, 9)]
    cuts = [-24, 8, 38, 66, 94, 122, 150, 178, 206]
    for lo, hi, off in rows:
        for i in range(len(cuts) - 1):
            p0, p1 = cuts[i] - 1.5 + r.uniform(-3, 3) + off, cuts[i + 1] + 1.5 + r.uniform(-3, 3) + off; t = r.uniform(.03, .085)
            pts = [on_shell(p, b, q) for p in (p0, p1) for b in (lo - 1, hi + 1) for q in (-.10, t)]
            pts += [on_shell(p0 + (p1 - p0) * r.uniform(.25, .75), lo + (hi - lo) * r.uniform(.3, .7), t + .075), on_shell(p0 + (p1 - p0) * .5, lo - 2, t + .03), on_shell(p0 + (p1 - p0) * .5, hi + 2, t + .03)]
            m = hull(pts, .016)
            k.add(m, stone_, 'storm', 'body', smooth=False, fit=True, vary=.12, mirror=lo > 0)
    # peaks along the ridge, leaning back
    for i, (phi, h, w, l, lean) in enumerate(((74, .39, .36, .38, 8), (100, .20, .24, .24, 18), (120, .40, .31, .33, 30), (147, .38, .28, .29, 26), (174, .36, .26, .28, 24), (200, .28, .22, .22, 22))):
        dp = math.degrees(l); tip = on_shell(phi + lean * .6, 0, h)
        pts = [on_shell(phi + s * dp * .62, b, q) for s in (-1, 1) for b, q in ((-math.degrees(w) * .9, -.06), (math.degrees(w) * .9, -.06))]
        pts += [on_shell(phi - dp * .30, -8, h * .50), on_shell(phi + dp * .60, 7, h * .45), on_shell(phi, 15, h * .46), on_shell(phi + 6, -16, h * .42), tip, tip + V(.03, -.05, -.05)]
        k.add(hull(pts, .014), stone_, 'storm', 'body', smooth=False, vary=.08, fit=True)
    for phi, b, h, s in ((52, 38, .20, .20), (100, 40, .20, .20), (142, 38, .20, .19), (178, 40, .18, .18)):                         # lower knobs beside it
        dp = math.degrees(s); pts = [on_shell(phi + x * dp * .8, b + y * 13, -.05) for x in (-1, 1) for y in (-1, 1)] + [on_shell(phi + dp * .4, b - 2, h), on_shell(phi - dp * .3, b + 4, h * .62), on_shell(phi, b - 8, h * .6)]
        k.add(hull(pts, .012), stone_, 'storm', 'body', smooth=False, vary=.1, mirror=True)

    def whorl(phi, out=0.0, part=.73):
        """Point on the coil (left side): part = place between the middle (0) and the outer edge (1)."""
        R = coil(phi); a = math.radians(phi); return V(-(.60 + .20 * (1 - R / 1.08) + out), C[1] + R * part * math.cos(a), C[2] - .03 + R * part * math.sin(a))
    v, f, col = [], [], []; sides = 8; phi = -32.0; seg = []
    while phi < 900:
        step = 27 if phi < 300 else (34 if phi < 600 else 45); seg.append((phi, phi + step)); phi += step
    r = np.random.default_rng(8); count = 0
    for a0, a1 in seg:
        big = r.uniform(.99, 1.05) * (.88 if a0 < -30 else 1)
        for j, (q, s) in enumerate(((a0, 1.05 * big), (a0 * .35 + a1 * .65, 1.03 * big), (a1 - .6, .955 * big))):
            R = coil(q); a = math.radians(q); mid = whorl(q); rad = V(0, math.cos(a), math.sin(a))
            for i in range(sides):
                b = 2 * math.pi * (i + .5) / sides; w = V(-1, 0, 0) * math.sin(b) * R * .30 * s + rad * math.cos(b) * R * .285 * s
                v.append(mid + w + r.uniform(-.012, .012, 3) * min(1, R * 2)); edge = max(0, math.cos(b)) ** 2 * 1.1 + .45 * smooth(200, 560, q)
                col.append(mix(mix(TEAL1, TEAL2, max(0, math.sin(b)) * .35 + .35 * (count % 2)), ROSE, min(1, edge) * .80))
        count += 1
    n = len(v) // sides
    for i in range(n - 1):
        for s in range(sides): a, b = i * sides + s, i * sides + (s + 1) % sides; f.append((a, b, b + sides, a + sides))
    f += [tuple(range(sides))[::-1], tuple(range((n - 1) * sides, n * sides))]
    k.add(M(v, f), np.array(col), 'storm', 'body', smooth=False, mirror=True); coils = k.parts[-2:]
    k.add(chip(ball(whorl(860) + V(-.01, 0, 0), .07, 1), .008, 3), ROSE, 'storm', 'body', smooth=False, mirror=True)
    # light in the groove between the turns
    q = np.linspace(-42, 480, 40); r = np.random.default_rng(5)
    g = [whorl(p, coil(p) * .30 * .62 + .03, .40 + r.uniform(-.012, .012)) for p in q]
    k.add(tube(g, [(.008 if i in (0, 39) else .027 * (.45 + .55 * coil(p) / 1.08)) for i, p in enumerate(q)], 5, 52), VOLT, 'glow', 'body', smooth=True, glow=1.0, mirror=True)

    # the skirt hangs over the shoulders and runs down to the tail
    upper = [(0, .28, 1.92), (-.36, .24, 1.89), (-.62, .10, 1.72), (-.72, -.06, 1.38), (-.74, -.45, 1.13), (-.68, -.95, 1.02), (-.42, -1.36, .98), (0, -1.50, .98)]
    lower = [(0, 1.02, 1.62), (-.44, .94, 1.54), (-.80, .64, 1.28), (-1.0, .22, 1.02), (-1.08, -.30, .92), (-.95, -.86, .86), (-.62, -1.38, .76), (0, -1.70, .70)]
    for m in skirt(ring_of(upper), ring_of(lower), 17, .17, 7, .16): k.add(m, stone_, 'storm', 'body', smooth=False, fit=True, vary=.14)
    # Lightning in the cracks, crystals ------------------------------------------
    for m in coils: m['fit'] = True                                             # the lightning lies on the coils, straps do not
    k._bvh = None
    for sx in (-1, 1):
        def lay(q, w):
            P = [(p0 + (p1 - p0) * t, x0 + (x1 - x0) * t) for (p0, x0), (p1, x1) in zip(q[:-1], q[1:]) for t in (0, .2, .4, .6, .8)] + [q[-1]]; out = []
            for p, x in P:
                a = math.radians(p); d = unit(V(sx * .75, math.cos(a), math.sin(a))); out.append(k.on_body(V(sx * x, C[1] + .55 * math.cos(a), C[2] + .55 * math.sin(a)) + d * 1.6, -d, .012)[0])
            out = np.array(out); out[1:-1] = (out[:-2] + 4 * out[1:-1] + out[2:]) / 6
            k.add(M(*_polyline(out, w)), VOLT, 'glow', 'body', smooth=True, glow=1.0)
        lay([(-14, .66), (2, .52), (12, .66), (30, .46), (50, .44), (62, .30), (80, .32), (94, .20), (110, .22), (118, .10)], .030)
        lay([(30, .46), (28, .30), (36, .18)], .017); lay([(80, .32), (84, .12), (92, .04)], .017)
    for m in coils: m['fit'] = False
    k._bvh = None
    def gemrock(at, way, L, rad, seed):
        m = chip(crystal(at, way, L, rad, 6, .40, .70), rad * .07, seed); m.t = crystal(at, way, L, rad, 6, .40, .70).t
        k.add(m, mix('#7a3cb4', '#dd9cf8', m.t), 'crystal', 'body', smooth=False, glow=.08 + .22 * m.t)
    for i, (at, way, L, rad) in enumerate((((.62, .22, 1.58), (.10, .12, 1), .78, .175), ((.52, -.10, 1.80), (.06, .02, 1), .84, .165), ((.72, .00, 1.55), (.35, .1, 1), .44, .11),
                                           ((-.36, -1.42, .98), (-.42, -1, .62), .72, .16), ((-.46, -1.40, .88), (-.55, -1, .18), .50, .105), ((-.18, -1.52, 1.00), (-.05, -1, .9), .44, .09))):
        gemrock(at, way, L, rad, i)

    saddle(k)


def _polyline(pts, w):
    """Square wire with sharp corners."""
    v, f = [], []; pts = [V(p) for p in pts]
    for i, p in enumerate(pts):
        t = unit(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]); a = unit(np.cross(t, V(0, 1, .01))); b = np.cross(t, a); q = w * (.45 if i in (0, len(pts) - 1) else 1)
        for x, y in ((1, 0), (0, 1), (-1, 0), (0, -1)): v.append(p + a * x * q + b * y * q)
    for i in range(len(pts) - 1):
        for s in range(4): a, b = i * 4 + s, i * 4 + (s + 1) % 4; f.append((a, b, b + 4, a + 4))
    f += [(3, 2, 1, 0), tuple(range(len(v) - 4, len(v)))]
    return v, f


def cloth(k, stations, start, end, count, lift, color):
    """Leather blanket over the shoulders, with its rim as a list of points: (points, rim)."""
    L = [k.loop(c, a, s, e, count, lift) for (c, a), s, e in zip(stations, start, end)]; n = len(L)
    P = np.array([p for p, o in L]); O = np.array([o for p, o in L])
    v = np.vstack([(P + O * .018).reshape(-1, 3), (P - O * .02).reshape(-1, 3)]); N = n * count; f = []
    for i in range(n - 1):
        for j in range(count - 1):
            a, b = i * count + j, (i + 1) * count + j; f += [(a, a + 1, b + 1, b), (N + a, N + b, N + b + 1, N + a + 1)]
    rim = list(range(count)) + [i * count + count - 1 for i in range(1, n)] + [(n - 1) * count + j for j in range(count - 2, -1, -1)] + [i * count for i in range(n - 2, 0, -1)]
    for a, b in zip(rim, rim[1:] + rim[:1]): f.append((b, a, a + N, b + N))
    q = f[0]; nn = np.cross(v[q[1]] - v[q[0]], v[q[3]] - v[q[0]])
    if nn @ O[0][0] < 0: f = [x[::-1] for x in f]
    k.add(M(v, f), color, 'leather', 'body', smooth=50)
    return P, O, v[rim + rim[:1]]


def saddle(k):
    top = V(0, .52, 2.18); RED, BRASS = '#7a3a40', '#c39546'
    T = lambda x, y, z: top + V(x, y, z)
    k.sockets(top, T(-.225, .355, .205), T(-.47, .30, -.36), 'body', (0, 2.25, .92), 'head', (0, 1.62, 2.12))

    k.buckle = lambda at, out, up, size=.06, color=GOLD, bone='skin', emblem=False: small_buckle(k, at, out, up, size, color, bone)
    k.layer = 'saddle'
    P, O, rim = cloth(k, [((0, .30, 1.2), (0, 1, 0)), ((0, .52, 1.2), (0, 1, 0)), ((0, .76, 1.15), (0, 1, .1)), ((0, .98, 1.1), (0, 1, .2))], [22, 20, 24, 32], [158, 160, 156, 148], 25, .02, LEA)
    # platform
    def deck(z0, z1, g): return hull([T(x * g, y, z) for x, y in ((-.36, -.36), (.36, -.36), (-.40, .10), (.40, .10), (-.33, .48), (.33, .48), (-.15, .56), (.15, .56)) for z in (z0, z1)], .012)
    k.add(deck(-.15, -.07, 1), LEA2, 'leather', 'seat'); k.add(deck(-.24, -.15, .9), WOOD, 'wood', 'seat')
    k.seat(top, .62, .54, .54, color=RED, shell=LEA2, rim='#6b4338', rim_kind='leather', panel=RED, emblem=None, caps=None, lean=15)
    for q in ([(-.22, .20), (.22, .20)], [(-.21, .36), (.21, .36)], [(-.08, .03), (-.08, .48)], [(.08, .03), (.08, .48)]):              # quilting
        k.add(tube([rot('x', 15) @ V(x, .027, z) + T(0, -.304, .029) for x, z in q], .008, 4, 2), '#4f2429', 'leather', 'seat')
    k.add(hull([rot('x', 15) @ V(x, y, z) + T(0, -.304, .029) for x, z in ((-.25, -.10), (.25, -.10), (-.26, .25), (.26, .25), (-.15, .50), (.15, .50)) for y in (-.03, -.10)], .012), LEA2, 'leather', 'seat')
    # fleece around the back and the front of the cushion
    B = rot('x', 15); foot = T(0, -.304, .029); r = np.random.default_rng(2)
    arch = curve([B @ V(x, .015, z) + foot for x, z in ((-.27, -.02), (-.275, .27), (-.21, .48), (0, .585), (.21, .48), (.275, .27), (.27, -.02))], 27)
    k.add(join([chip(ball(p, V(.075, .075, .068) * r.uniform(.9, 1.15), 1), .008, i) for i, p in enumerate(arch)]), '#e8d8b8', 'fur', 'seat', smooth=True)
    front = curve([T(-.27, -.12, -.04), T(-.275, .16, -.03), T(-.20, .315, -.02), T(0, .335, -.02), T(.20, .315, -.02), T(.275, .16, -.03), T(.27, -.12, -.04)], 16)
    k.add(join([chip(ball(p, V(.066, .066, .046) * r.uniform(.9, 1.15), 1), .006, i) for i, p in enumerate(front)]), '#e8d8b8', 'fur', 'seat', smooth=True)
    for sx in (-1, 1):                                                          # bent grips, wrapped in leather
        q = [T(sx * .30, .50, -.10), T(sx * .33, .57, .02), T(sx * .32, .59, .15), T(sx * .28, .51, .215), T(sx * .235, .39, .215), T(sx * .22, .32, .20)]
        k.add(tube(q, .024, 7, 18), BRASS, 'metal', 'seat', smooth=True); w = curve(q, 41)[14:39]
        k.add(tube(w[::3], .036, 8, 10), LEA, 'leather', 'seat', smooth=True)
        for i in range(4, 24, 5): k.add(ring(w[i], w[min(i + 1, 24)] - w[i - 1], .036, .007, 8, 3), DARK, 'leather', 'seat', smooth=True)
        for i in (0, 24): k.add(ring(w[i], w[min(i + 1, 24)] - w[max(i - 1, 0)], .035, .012, 9, 4), GOLD, 'metal', 'seat', smooth=True)
    # belts: two around the belly, one around the chest
    k.girth((0, .28, .95), (0, 1, 0), 146, 394, .11, .012, 24, buckles=(196, 344), color=LEA)
    k.girth((0, -.10, .92), (0, 1, 0), 172, 368, .10, .012, 20, buckles=(), color=LEA2)
    P2, O2 = k.loop((0, .90, .98), (0, 1, .55), 150, 390, 26, .015); k.strap(P2, O2, .15, .024, LEA, bone='skin')
    for sx in (-1, 1):
        at = T(sx * .47, .30, -.135); k.strap([T(sx * .36, .20, -.12), at], V(0, 0, 1), .07, .014, LEA, bone='body')
        k.stirrup(at + V(0, 0, .0), .07, 'body', size=.095, width=.055, side=sx)

    k.layer = 'reinforced'
    k.add(tube(rim, .018, 4, len(rim)), GOLD, 'metal', 'body', smooth=True)
    band = [T(x, y, -.11) for x, y in ((-.37, -.36), (-.415, .10), (-.345, .49), (-.15, .575), (.15, .575), (.345, .49), (.415, .10), (.37, -.36))]
    k.add(tube(band, .046, 6, 26, 1.45), BRASS, 'metal', 'seat', smooth=True)
    for sx in (-1, 1):                                                          # arm rests of brass
        q = [T(sx * .345, .12, -.10), T(sx * .35, .15, .10), T(sx * .345, .10, .205), T(sx * .335, -.10, .215), T(sx * .30, -.34, .22)]
        for a, b in zip(q[:-1], q[1:]): k.add(hull([p + V(x, y, z) for p in (a, b) for x in (-.034, .034) for y in (-.026, .026) for z in (-.026, .026)], .008), BRASS, 'metal', 'seat')
        k.buckle(T(sx * .415, .05, -.11), (sx, 0, 0), (0, 0, 1), .050, GOLD, 'seat')
    for u in (222, 317): Q, W = k.loop((0, .90, .98), (0, 1, .55), u, u + 1, 3, .035); k.buckle(Q[1], W[1], np.cross(W[1], unit(V(0, 1, .55))), .095, GOLD, 'skin')
    Q, W = k.loop((0, .90, .98), (0, 1, .55), 200, 340, 22, .030)
    for s in (-1, 1): k.add(tube(Q + np.cross(np.gradient(Q, axis=0) / np.linalg.norm(np.gradient(Q, axis=0), axis=1)[:, None], W) * s * .075, .012, 4, 18), GOLD, 'metal', 'skin', smooth=True)

    k.layer = 'advanced'
    for sx in (-1, 1):
        k.gem(T(sx * .19, .60, -.10), (sx * .35, 1, 0), (0, 0, 1), .050, VOLT, 'seat')
        # insulators: stacked porcelain discs that carry copper from the shell to the ground straps
        at = T(sx * .36, -.42, -.10)
        for i, w in enumerate((.060, .046, .060, .046, .060)): k.add(tube([at + V(0, 0, i * .045), at + V(0, 0, i * .045 + .036)], w, 9, 2), '#efe6d8' if i % 2 == 0 else BRASS, 'bone' if i % 2 == 0 else 'metal', 'seat')
        k.add(ball(at + V(0, 0, .27), .045, 2), VOLT, 'glow', 'seat', glow=1.0)
        for j in range(3):
            q = [V(sx * x, y, z) for x, y, z in ((1.0, .36, 1.28 - j * .05), (1.07 + j * .01, .22, 1.11 - j * .035), (1.12 + j * .008, .02, 1.00 - j * .045), (1.16, -.26, .94 - j * .045))]
            k.add(tube(q, .026, 5, 8), COPPER, 'metal', 'body', smooth=True)
        k.add(tube([V(sx * 1.16, -.24, .895), V(sx * 1.14, -.55, .855), V(sx * 1.05, -.88, .81)], .078, 9, 7), LEA, 'leather', 'body', smooth=50)
        for p, d in ((V(sx * 1.16, -.26, .893), V(0, -1, -.1)), (V(sx * 1.14, -.55, .855), V(0, -1, -.1)), (V(sx * 1.05, -.88, .81), V(-sx * .2, -1, -.1))): k.add(ring(p, d, .078, .019, 8, 3), GOLD, 'metal', 'body', smooth=True)
        k.add(ball((sx * 1.045, -.90, .808), .055, 2), VOLT, 'glow', 'body', glow=.9)

    k.layer = 'armor'
    armor(k)

    k.layer = 'bags'
    for sx in (-1, 1):
        bedroll(k, V(sx * .62, .46, 1.80), V(sx * 1.03, .44, 1.72), .11, '#6f4a44')
        k.bag(V(sx * .88, .40, 1.40), (sx, .30, .15), (0, 0, 1), (.24, .24, .13), LEA2, 'body')

    k.layer = 'decor'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 3, .80, 1.60), (-sx, 0, 0), .05); fr_out = V(sx, .15, .30); at = V(sx * max(abs(p[0]) + .02, .70), .78, 1.76)
        w, h = .17, .56; fr = frame(at, fr_out, (0, 0, 1))
        k.add(slab([(-w, 0), (-w, -h * .72), (0, -h), (w, -h * .72), (w, 0)], .012, .003).at(fr), GOLD, 'metal', 'body')
        k.add(slab([(-w * .82, -.02), (-w * .82, -h * .68), (0, -h * .9), (w * .82, -h * .68), (w * .82, -.02)], .020, .003).at(fr), '#74406f', 'cloth', 'body')
        k.add(slab([(x, y - h * .42) for x, y in bolt(.10)], .028, .003).at(fr), '#f0c860', 'metal', 'body', glow=.25)
        k.lantern(V(sx * 1.09, .43, 1.62), .095, VOLT, 'body', GOLD, .05)


def small_buckle(k, at, out, up, size, color, bone):
    fr = frame(at, out, up); h = size
    for x, y, w, l, z in ((-h, 0, .22, 1.2, .012), (h, 0, .22, 1.2, .012), (0, -h, 1.0, .22, .012), (0, h, 1.0, .22, .012), (0, 0, .10, 1.0, .024)):
        k.add(box((x, y, z), (w * h, l * h, .014), 0).at(fr), color, 'metal', bone)

def bedroll(k, a, b, radius, color):
    w = unit(b - a); k.add(tube([a, (a + b) / 2, b], radius, 10, 3), color, 'cloth', 'body', smooth=50)
    for t in (.22, .78): p = a + (b - a) * t; k.add(tube([p - w * .02, p + w * .02], radius * 1.08, 10, 2), LEA2, 'leather', 'body', smooth=50); k.add(box(p + V(0, .02, radius * 1.08), (.022, .03, .012), .004, segments=1), GOLD, 'metal', 'body')
    for q in (.74, .40): k.add(ring(b + w * .004, w, radius * q, radius * .10, 10, 3), lighter(color, .6), 'cloth', 'body')

def armor(k):
    def shield(p, d, up, q, bone):
        fr = frame(p, d, up); o = [(-.13, .10), (0, .15), (.13, .10), (.12, -.07), (0, -.17), (-.12, -.07)]
        k.add(slab([(x * q, y * q) for x, y in o], .022, .005).at(fr), GOLD, 'metal', bone)
        k.add(hull([(x * q * .82, y * q * .82, .02) for x, y in o] + [(x * q * .4, y * q * .4, .065) for x, y in o], .004).at(fr), '#776a93', 'metal', bone, smooth=False)
    for sx in (-1, 1):
        for b, y, z in (('leg1', .68, .47), ('leg2', -.63, .45)): d = unit(V(sx, .55, .12)); shield(V(sx * .81, y, z) + d * .43, d, (0, 0, 1), 1.0, b + ('_l_b' if sx < 0 else '_r_b'))
    for x, y, q in ((-.34, 1.16, 1.15), (.34, 1.16, 1.15), (0, 1.26, 1.45)):
        p, n = k.on_body((x, y, 3), (0, 0, -1), .022); shield(p, unit(n + V(0, .1, .4)), (0, -1, .3), q, ['neck1', 'neck2', 'body'])
