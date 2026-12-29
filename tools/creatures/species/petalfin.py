from kit import *

# Helpers, also used by lanternmoth, bramblekin, coralstrider and honeydrift ---------------------------------------

def trunk(k, mesh):
    """Straps, on_body and drape now measure this mesh instead of all parts with fit=True."""
    k._bvh = BVHTree.FromPolygons([tuple(p) for p in mesh.v], mesh.f)

def drape(k, spot, nu=14, nv=10, lift=.010, thick=.022, soft=2):
    """Pad that lies on the body. spot(u, v) for u, v in 0..1 -> (start, way) of a ray to the body.
    Returns the mesh, its border (points, outward normals) and the function at(u, v) -> (point, normal)."""
    P, N = np.zeros((nv + 1, nu + 1, 3)), np.zeros((nv + 1, nu + 1, 3))
    for j in range(nv + 1):
        for i in range(nu + 1):
            s, w = spot(i / nu, j / nv)
            P[j, i], N[j, i] = k.on_body(s, w)
    for _ in range(soft):
        for A in (P, N):
            B = A.copy(); B[1:-1] += A[:-2] + A[2:]; B[1:-1] /= 3; A[:] = B
            B = A.copy(); B[:, 1:-1] += A[:, :-2] + A[:, 2:]; B[:, 1:-1] /= 3; A[:] = B
    N /= np.linalg.norm(N, axis=2)[:, :, None]
    P = P + N * lift
    n = nu + 1; cnt = n * (nv + 1); top = P + N * thick
    v = np.vstack([top.reshape(-1, 3), (P - N * .01).reshape(-1, 3)]); f = []
    for j in range(nv):
        for i in range(nu):
            a = j * n + i; f += [(a, a + 1, a + n + 1, a + n), (cnt + a, cnt + a + n, cnt + a + n + 1, cnt + a + 1)]
    rim = [(0, i) for i in range(nu)] + [(j, nu) for j in range(nv)] + [(nv, i) for i in range(nu, 0, -1)] + [(j, 0) for j in range(nv, 0, -1)]
    q = [j * n + i for j, i in rim]
    for a, b in zip(q, q[1:] + q[:1]): f.append((a, cnt + a, cnt + b, b))
    m = M(v, f)
    # faces must look outwards
    a, b, c = (m.v[i] for i in m.f[0][:3])
    if np.cross(b - a, c - a) @ N[0, 0] < 0: m.f = [x[::-1] for x in m.f]
    def at(u, w):
        x, y = min(u * nu, nu - 1e-6), min(w * nv, nv - 1e-6); i, j = int(x), int(y); x -= i; y -= j
        mixed = lambda A: (A[j, i] * (1 - x) + A[j, i + 1] * x) * (1 - y) + (A[j + 1, i] * (1 - x) + A[j + 1, i + 1] * x) * y
        return mixed(top), unit(mixed(N))
    return m, np.array([top[j, i] for j, i in rim]), np.array([N[j, i] for j, i in rim]), at

def trim(k, border, outs, radius=.012, color=GOLD, kind='metal', bone='skin', drop=.35, sides=5):
    """Round edge along the border of a drape."""
    p = border - outs * radius * drop
    k.add(tube(np.vstack([p, p[:1]]), radius, sides, len(p) + 1, cap=False), color, kind, bone, smooth=True)

class Wing:
    """Surface between a front and a back edge; u runs from the root to the tip, v from front to back."""
    def __init__(s, front, back, nu=26, nv=8, camber=.05):
        s.F, s.B, s.nu, s.nv, s.camber = curve(front, 101), curve(back, 101), nu, nv, camber
    def __call__(s, u, v):
        pick = lambda C: V([np.interp(u * 100, np.arange(101), C[:, i]) for i in range(3)])
        f, b = pick(s.F), pick(s.B)
        return f + (b - f) * v + V(0, 0, s.camber * 4 * v * (1 - v) * math.sin(math.pi * min(max(u, 0), 1)))
    def mesh(s):
        v = [s(i / s.nu, j / s.nv) for i in range(s.nu + 1) for j in range(s.nv + 1)]; n = s.nv + 1
        m = M(v, [(i * n + j, i * n + n + j, i * n + n + j + 1, i * n + j + 1) for i in range(s.nu) for j in range(s.nv)])
        s.uv = np.array([(i / s.nu, j / s.nv) for i in range(s.nu + 1) for j in range(s.nv + 1)])
        return m
    def vein(s, uv, r0, r1, rings=8, sides=4, flat=.6):
        c = curve([V(*q) for q in uv], rings)
        return tube([s(*q) for q in c], list(np.linspace(r0, r1, rings)), sides, rings, flat, cap=False)

def around(y, z, reach=3):
    """Ray that comes from the angle a (0 right, 90 up, 180 left) to the axis x = 0, z."""
    def ray(a, yy=None, zz=None):
        d = V(math.cos(math.radians(a)), 0, math.sin(math.radians(a)))
        return V(0, y if yy is None else yy, z if zz is None else zz) + d * reach, -d
    return ray

def inflate(m, by):
    """The mesh made fatter by `by` metres: straps then lie on top of fur and plates."""
    me = bpy.data.meshes.new('i'); me.from_pydata([tuple(p) for p in m.v], [], m.f); me.update()
    n = np.empty(len(me.vertices) * 3); me.vertex_normals.foreach_get('vector', n); bpy.data.meshes.remove(me)
    return M(m.v + n.reshape(-1, 3) * by, m.f)

LOCK = (.62, .86, .98, 1.0, .86, .50, .06)      # a lock of fur or a broad feather: wide foot, blunt point

def lock(k, at, way, up, length, width, colors, bone, kind='feather', curl=.12, dome=-.22, thick=.030, rows=4, jitter=0, shape=LOCK, twist=0, start=.0, **kw):
    """One thick lock of fur, broad feather or shingle; colors = foot, tip."""
    w = unit(way); n = unit(V(up) - w * (V(up) @ w))
    if twist: n = rot(w, twist) @ n
    m = leaf(V(at) - w * length * start, w, n, length, width, curl, dome, thick, rows, shape)
    k.add(m, mix(colors[0], colors[1], np.clip(m.t * 1.15 - .1 + jitter, 0, 1)), kind, bone, smooth=kw.pop('smooth', 55), **kw)
    return m

def orb(at, size, sides=9, rings=7, turn=None):
    """Cheap ellipsoid for berries, toes and lamps (kit's ball has 320 triangles). size = half axes."""
    z = [math.cos(math.pi * i / (rings - 1)) for i in range(rings)]
    m = tube([(0, 0, q) for q in z], [max(math.sqrt(max(1 - q * q, 0)), .02) for q in z], sides, rings)
    v = np.repeat(np.array(z), sides); r = np.sqrt(np.maximum(1 - v * v, .0004)); now = np.hypot(m.v[:, 0], m.v[:, 1])
    m.v[:, :2] *= (r / np.maximum(now, 1e-6))[:, None]; m.v[:, 2] = v
    m = m.scale(*(V(size) if np.ndim(size) else (size,) * 3))
    if turn is not None: m = m.turn(*turn)
    return m.move(at)

def hug(k, m, at, out, lift=.004):
    """Presses a flat leaf made in the plane at `at` across `out` onto the body: it follows every curve."""
    n = unit(out); at = V(at); h = (m.v - at) @ n; base = m.v - h[:, None] * n; o = m.copy()
    for i, b in enumerate(base):
        hit, q, _, _ = k._fit().ray_cast(Vector(tuple(b + n * .6)), Vector(tuple(-n)))
        if hit is None or (V(tuple(hit)) - b) @ n < -.30: hit, q, _, _ = k._fit().find_nearest(Vector(tuple(b)))
        o.v[i] = V(tuple(hit)) + n * (h[i] + lift)
    return o

def plates(k, cells, color='#8c7f98', nu=5, nv=4, lift=.02, thick=.018, bone='skin', edge=GOLD, radius=.010):
    """Armour plates lying on the body. Each cell is a ray function (u, v) -> (start, way)."""
    for i, c in enumerate(cells):
        m, B, O, _ = drape(k, c, nu, nv, lift + .008 * (i % 2), thick, 1)
        k.add(m, color, 'metal', bone, smooth=50); trim(k, B, O, radius, edge, bone=bone)

# Petalfin ----------------------------------------------------------------------------------------------------------

PURPLE, LILAC, BELLY, PINK, ROSE, CYAN = '#80679e', '#ae92c6', '#dfc3ae', '#f6a9b4', '#d8699a', '#59f0ea'
LEATHER, EDGE = '#6b4756', '#8f6472'

def build(k):
    k.zoom = 1.45
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.15, 1.3), 'root', (0, .45, 1.32))
    k.bone('neck1', (0, .62, 1.32), 'body'); k.bone('head', (0, .85, 1.33), 'neck1', (0, 1.3, 1.30))
    k.bone('eye_l', (-.4, 1.02, 1.38), 'head')
    k.chain([f'tail{i}' for i in range(1, 6)], [(0, -.80, 1.22), (0, -1.08, .99), (0, -1.32, .81), (0, -1.58, .72), (0, -1.82, .67), (0, -2.3, .64)], 'body')
    k.chain(['wing_l_a', 'wing_l_b', 'wing_l_c'], [(-.38, .40, 1.40), (-.95, .34, 1.47), (-1.58, .12, 1.52), (-2.2, -.22, 1.52)], 'body')

    # Body ----------------------------------------------------------------
    core = [ball((0, .22, 1.27), (.47, .74, .40), 4), ball((0, -.40, 1.32), (.36, .62, .29), 4), ball((0, .62, 1.28), (.46, .46, .37), 4),
        ball((0, .98, 1.38), (.45, .36, .20), 4), ball((0, 1.00, 1.24), (.37, .37, .22), 4), ball((0, 1.18, 1.35), (.33, .23, .12), 4),
        tube([(0, -.60, 1.30), (0, -.90, 1.18), (0, -1.14, .94), (0, -1.40, .77), (0, -1.68, .69), (0, -1.90, .66)], [.27, .185, .115, .078, .055, .035], 12, 22)]
    arms = [tube([(sx * .25, .44, 1.38), (sx * .52, .47, 1.42), (sx * .85, .43, 1.465), (sx * 1.2, .32, 1.50), (sx * 1.5, .19, 1.52)], [.17, .135, .09, .055, .03], 10, 16, .62) for sx in (-1, 1)]
    whole = blend(core, .035, 5, 4000); body = blend(core + arms, .028, 5, 7600)
    r = np.random.default_rng(3)
    spots = [(V(r.uniform(-.40, .40), r.uniform(-.75, 1.0), 0), r.uniform(.022, .05)) for _ in range(46)]
    def hide(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]
        # the border rises over the snout, dips under the eye and follows the wing
        line = np.interp(y, [-1.9, -1.4, -1.0, -.6, 0, .5, .85, 1.02, 1.12, 1.35], [.60, .70, 1.0, 1.22, 1.31, 1.35, 1.32, 1.30, 1.37, 1.45])
        line = np.where((x > .46) & (y > 0), 1.41 + .075 * smooth(.45, 1.4, x), line)
        up = smooth(line - .018, line + .018, z + .02 * n[:, 2])
        top = mix(PURPLE, '#6d5594', smooth(.1, -.9, y)); top = mix(top, LILAC, .55 * smooth(.95, 1.3, y))
        s = np.zeros(len(v))
        for p, q in spots: s = np.maximum(s, smooth(q * 1.3, q * .8, np.hypot((v[:, 0] - p[0]), (y - p[1]) * .7)) * (n[:, 2] > .3))
        top = mix(top, '#c4abd8', s * .9 * (x < .5))
        top = mix(top, ROSE, smooth(-1.25, -1.8, y))
        low = mix(BELLY, '#cfa79a', smooth(1.08, .92, z) * (y > -.7)); low = mix(low, '#e79aa6', smooth(-1.1, -1.8, y))
        edge = np.exp(-((z + .02 * n[:, 2] - line - .012) / .016) ** 2) * smooth(.8, 1.0, y)                 # light lip on the snout
        return mix(mix(low, top, up), '#f4dcc6', edge * .8)
    k.add(body, hide, 'leaf', ['body', 'neck1', 'head', 'wing_l_a', 'wing_l_b', 'wing_l_c', 'wing_r_a', 'wing_r_b', 'wing_r_c'] + [f'tail{i}' for i in range(1, 6)], fit=True, smooth=True)
    trunk(k, whole)

    # Face ----------------------------------------------------------------
    p, n = k.on_body((-1.5, 1.03, 1.385), (1, 0, 0), -.024); k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    k.eye(p, unit(n + V(-.1, .45, .08)), .092, bulge=.7)
    smile = [k.on_body((x, 2.8, 1.205 + .75 * x * x), (0, -1, 0))[0] for x in np.linspace(-.25, .25, 13)]
    k.add(tube(smile, .0075, 5, 26), '#8d6660', 'skin', 'head')
    k.bone('fin1_l', (-.23, .98, 1.52), 'head', (-.27, .98, 1.76))
    horn = tube([(-.21, .93, 1.48), (-.235, .95, 1.60), (-.255, 1.00, 1.70), (-.262, 1.075, 1.735)], [.055, .050, .058, .042], 10, 14, .7)
    horn = horn + ball((-.263, 1.095, 1.735), (.040, .040, .030), 2)
    k.add(horn, grad('z', (1.50, PURPLE), (1.60, '#9a6596'), (1.74, '#e08aa6')), 'skin', ['head', 'fin1_l'], mirror=True)

    # Gills: glowing slits in a dark cream rim
    for i, (y, z, s) in enumerate(((.50, 1.15, 1.25), (.25, 1.13, 1.35), (.0, 1.15, 1.15))):
        p, n = k.on_body((-2, y, z), (1, 0, -.05), -.004); fr = frame(p, n, (0, -.55, 1))
        k.add(ball((0, 0, 0), (.058 * s, .118 * s, .016), 3).at(fr), '#b98f86', 'skin', 'body', mirror=True)
        k.add(ball((0, 0, .008), (.045 * s, .103 * s, .020), 3).at(fr), along(p - fr[:3, 1] * .1, p + fr[:3, 1] * .1, (0, '#2fd0d4'), (1, '#8dfbf0')), 'glow', 'body', glow=.85, mirror=True)

    # Wings: petals with veins ----------------------------------------------
    W = Wing([(-.36, .42, 1.40), (-.85, .43, 1.465), (-1.2, .33, 1.50), (-1.55, .19, 1.53), (-1.9, .02, 1.55), (-2.14, -.12, 1.55), (-2.24, -.25, 1.54)],
             [(-.36, -.10, 1.30), (-.52, -.27, 1.23), (-.62, -.33, 1.21), (-.71, -.28, 1.24), (-.82, -.43, 1.21), (-.95, -.50, 1.20), (-1.06, -.43, 1.25), (-1.22, -.60, 1.23),
              (-1.45, -.72, 1.25), (-1.66, -.72, 1.30), (-1.82, -.66, 1.35), (-1.98, -.58, 1.41), (-2.12, -.44, 1.47), (-2.24, -.27, 1.54)], 44, 9, .05)
    skin = W.mesh(); u, w = W.uv[:, 0], W.uv[:, 1]
    c = mix('#f3c4ab', '#c58ad6', smooth(.10, .52, u + .10 * (1 - w))); c = mix(c, '#f08fb8', smooth(.62, 1.0, u)); c = mix(c, '#ffd0c4', .75 * smooth(.72, 1.0, w) * smooth(1.0, .7, u))
    wing = ['body', 'wing_l_a', 'wing_l_b', 'wing_l_c']
    k.add(skin, c, 'membrane', wing, glow=.10 + .12 * smooth(.5, 1, u), mirror=True)
    main = [W.vein([(.03, .32), (.35, .34), (.7, .40), (.97, .5)], .013, .004, 14)]
    for a, b, end in ((.12, .33, (.13, .97)), (.22, .335, (.27, .97)), (.32, .34, (.40, .97)), (.44, .35, (.54, .96)), (.56, .37, (.68, .95)), (.68, .39, (.80, .93)), (.80, .43, (.90, .88))):
        main.append(W.vein([(a, b), ((a * 1.3 + end[0]) / 2.3, (b * .8 + end[1]) / 1.8), end], .0075, .003, 9))
    for a, b, end in ((.30, .34, (.42, .07)), (.46, .355, (.58, .06)), (.60, .375, (.72, .07)), (.74, .41, (.85, .12))): main.append(W.vein([(a, b), ((a + end[0]) / 2 + .02, .2), end], .007, .003, 7))
    for a, b, end in ((.24, .62, (.21, .9)), (.36, .64, (.335, .92)), (.49, .64, (.47, .92)), (.61, .66, (.61, .92)), (.74, .68, (.75, .92))): main.append(W.vein([(a, b), end], .005, .002, 5))
    k.add(join(main), '#ffd9f2', 'glow', wing, glow=.42, mirror=True, smooth=True)
    edge = tube(W.B, [.016] * 4 + [.013] * 6 + [.010], 5, 60, .7); front = tube(W.F[30:], [.030, .024, .017, .012, .008], 6, 30, .8)
    k.add(edge, along((-.4, 0, 0), (-2.2, 0, 0), (0, '#f3cdb6'), (.5, '#f9b9b8'), (1, '#ffb3c4')), 'glow', wing, glow=.22, mirror=True, smooth=True)
    k.add(front, along((-.8, 0, 0), (-2.2, 0, 0), (0, '#e9c5b2'), (.5, '#f3b3b8'), (1, '#ffb3c4')), 'skin', wing, glow=.12, mirror=True, smooth=True)

    # Purple shingles over the back -----------------------------------------
    for row, (y, count, size) in enumerate(((.42, 6, .27), (.18, 7, .28), (-.06, 7, .28), (-.30, 6, .27), (-.52, 5, .25), (-.72, 4, .22), (-.90, 3, .19))):
        for i in range(count):
            a = 90 + (i - (count - 1) / 2) * (112 / max(count - 1, 1)) * (1 if y > -.6 else .8)
            zc = 1.24 if y > -.6 else 1.12
            s, d = around(y, zc)(a); p, n = k.on_body(s, d, .010)
            m = leaf(p + V(0, .05, 0), unit(V((p[0]) * .12, -1, -.10 if y > -.5 else -.45) + n * .10), n, size, size * .72, .10, -.16, .018, 4, 'petal')
            k.add(m, mix(mix(PURPLE, '#5f4a86', r.uniform(0, .5)), mix(LILAC, '#c48fc0', r.uniform(0, .8)), np.clip(m.t * 1.1 - .25, 0, 1)), 'feather', 'body' if y > -.7 else ['body', 'tail1'])

    # Crest of petals behind the head ----------------------------------------
    for i, (y, z) in enumerate(((.78, 1.64), (.60, 1.66), (.42, 1.66))): k.bone(f'crest{i + 1}', (0, y, z - .02), 'neck1' if i == 0 else 'body', (0, y - .28, z + .36))
    def petal(at, way, up, L, wd, bone, c0, c1, c2='#ffd0c8', droop=-.10, fold=.28):
        m = leaf(at, way, up, L, wd, droop, fold, .016, 8, (.30, .62, .88, 1.0, .92, .66, .30, .02))
        k.add(m, mix(mix(c0, c1, np.clip(m.t * 1.6, 0, 1)), c2, np.clip(m.t * 1.8 - .95, 0, 1)), 'leaf', bone, smooth=True)
    for x, y, L, wd, el, b, c0 in ((0, .93, .36, .22, 42, 1, PURPLE), (-.03, .80, .48, .30, 58, 1, '#b1568d'), (.03, .74, .52, .30, 64, 1, ROSE), (-.08, .68, .54, .29, 46, 2, ROSE), (.08, .68, .54, .29, 46, 2, ROSE),
                               (0, .60, .64, .30, 56, 2, ROSE), (-.13, .58, .48, .27, 34, 2, ROSE), (.13, .58, .48, .27, 34, 2, ROSE), (0, .50, .50, .28, 42, 3, ROSE), (-.16, .46, .38, .23, 20, 3, '#b1568d'), (.16, .46, .38, .23, 20, 3, '#b1568d')):
        p, _ = k.on_body((x, y, 3), (0, 0, -1), -.03); e = math.radians(el)
        w_ = V(x * 1.2, -math.cos(e), math.sin(e))
        petal(p, w_, unit(V((-1 if x <= 0 else 1) * .9, .45 * math.sin(e), .45 * math.cos(e))), L, wd, f'crest{b}', c0, '#f294a8' if c0 != PURPLE else '#c9709c', droop=.10)
    # Back fin
    k.bone('fin2', (0, -.98, 1.30), 'tail1', (0, -1.35, 1.78))
    F = Wing([(0, -.86, 1.30), (0, -1.00, 1.48), (0, -1.16, 1.66), (0, -1.40, 1.80), (0, -1.60, 1.86)], [(0, -1.10, 1.06), (0, -1.17, 1.30), (0, -1.23, 1.46), (0, -1.34, 1.58), (0, -1.61, 1.85)], 14, 5, 0)
    f = F.mesh(); f.v[:, 0] = .02 * np.sin(F.uv[:, 1] * 3.1) ; fu, fv = F.uv[:, 0], F.uv[:, 1]
    k.add(f + f.move(-.022, 0, 0), np.vstack([mix(mix('#77589a', '#b878bd', fu), PINK, .6 * smooth(.6, 1, fu))] * 2), 'leaf', ['tail1', 'fin2'], smooth=True)
    k.add(tube([p + V(0, 0, 0) for p in F.F[::10]], [.030, .024, .015, .006], 6, 14), along(F.F[0], F.F[-1], (0, '#77589a'), (1, PINK)), 'skin', ['tail1', 'fin2'])
    for v_ in (.35, .7): k.add(F.vein([(.05, v_), (.5, v_), (.95, .5)], .026, .006, 8, 5, .4), '#8f64a6', 'skin', ['tail1', 'fin2'])

    # Tail: three petals ----------------------------------------------------
    end = V(0, -1.82, .67)
    petal(end + V(-.01, .06, .01), (-.24, -1, .46), (-1, 0, .8), .60, .29, 'tail5', '#c55f97', '#f08fae', droop=.10, fold=.07)
    petal(end + V(.01, .05, -.01), (.24, -1, -.42), (-1, 0, 1.1), .64, .31, 'tail5', '#c55f97', '#f49aae', droop=-.08, fold=.07)
    petal(end + V(0, .30, .0), (0, -.80, -.55), (-1, 0, .4), .52, .23, ['tail4', 'tail5'], '#7d5798', '#b45c98', '#e07ba4', droop=-.12, fold=.1)
    for sx in (-1, 1): petal(V(sx * .10, -.70, 1.10), (sx * .35, -.9, -.35), (sx * .5, 0, 1), .24, .13, 'tail1', BELLY, '#cf9fb0', PINK)    # little belly fins

    # Saddle: a pad over the back ---------------------------------------------
    top = V(0, -.46, k.on_body((0, -.46, 3), (0, 0, -1))[0][2] + .100)
    k.sockets(top, top + V(-.17, .47, .27), (-.43, -.36, 1.17), 'body', (0, 1.52, 1.18), 'head', (0, .9, 2.1))
    k.layer = 'saddle'
    ray = around(0, 1.25)
    def pad(u_, v_):
        y = .13 - 1.0 * v_
        half = np.interp(v_, [0, .12, .28, .42, .55, .72, .9, 1], [62, 66, 58, 62, 84, 80, 56, 46])
        return ray(90 + (u_ * 2 - 1) * half, y)
    m, B, O, on = drape(k, pad, 12, 10, .030, .024, 2)
    k.add(m, LEATHER, 'leather', 'skin', smooth=50); trim(k, B, O, .014, EDGE, 'leather', sides=4)
    k.seat(top, .60, .40, .17, shell=LEATHER, rim=EDGE, rim_kind='leather', panel=LEATHER, emblem='', caps=None, lean=38, sag=.045)
    for sx in (-1, 1):
        k.leaves(on(.5 + sx * .43, .60)[0], on(.5 + sx * .43, .60)[1], (0, 0, 1), .085)
    # collar with the double grip
    def collar(u_, v_): return ray(90 + (u_ * 2 - 1) * 74, .10 + .15 * v_ - .06 * abs(u_ * 2 - 1))
    m, B, O, on2 = drape(k, collar, 12, 3, .048, .026, 1); k.add(m, LEATHER, 'leather', 'skin', smooth=50); trim(k, B, O, .012, EDGE, 'leather', sides=4)
    g = top + V(0, .50, 0)
    k.handle(g + V(-.23, .02, -.01), g + V(.23, .02, -.01), .26, (0, .10, 1), .024, grip=LEATHER, bone='body')
    k.add(tube([g + V(0, .02, -.03), g + V(0, .05, .27)], .024, 7, 5), GOLD, 'metal', 'body', smooth=True); k.add(ring(g + V(0, .05, .265), (1, 0, 0), .034, .012, 9, 5), GOLD, 'metal', 'body')
    # straps: in front of the wings, along the belly and up behind them
    k.girth((0, .69, 1.27), (0, 1, .22), 0, 360, .070, .012, 28, buckles=(24, 156), color=LEATHER, edge=EDGE)
    k.girth((0, -.36, 1.27), (0, 1, 0), 60, 480, .070, .012, 32, buckles=(215, 325), color=LEATHER, edge=EDGE)
    for sx in (-1, 1):
        q = [k.on_body((sx * x, y, 0), (0, 0, 1), .010) for x, y in ((.05, .70), (.11, .50), (.15, .25), (.15, 0), (.14, -.2), (.12, -.36))]
        k.strap(curve([a for a, _ in q], 16), curve([b for _, b in q], 16), .055, color=LEATHER, edge=EDGE)
        q = [on(.5 + sx * .30, .06)] + [k.on_body(*ray(90 - sx * a, y), .018) for a, y in ((46, .30), (46, .46), (46, .60), (50, .74))]
        k.strap(curve([a for a, _ in q], 12), curve([b for _, b in q], 12), .060, color=LEATHER, edge=EDGE)
        p, n = k.on_body((sx * 2, -.36, 1.44), (-sx, 0, 0), .035)
        k.stirrup((sx * .43, -.36, 1.42), .13, 'body', side=sx); k.strap([p, V(sx * .43, -.36, 1.425)], V(0, 0, 1), .05, bone='body', color=LEATHER, edge=EDGE)

    k.layer = 'reinforced'
    trim(k, *drape(k, pad, 12, 10, .030, .024, 2)[1:3], .0165); trim(k, *drape(k, collar, 12, 3, .048, .026, 1)[1:3], .015)
    p, n = k.on_body((0, .72, 0), (0, 0, 1), .012); k.buckle(p, n, (0, 1, 0), .072)
    k.layer = 'advanced'
    k.gem(p + n * .01, n, (0, 1, 0), .058)
    for sx in (-1, 1):
        a, b = on(.5 + sx * .36, .80); k.gem(a, b, (0, 0, 1), .052)
        a, b = on2(.5 + sx * .40, .5); k.gem(a, b, (0, 0, 1), .034)
    k.layer = 'armor'
    for y0, y1, w0, w1, h in ((.86, 1.04, .13, .15, .012), (1.00, 1.24, .15, .05, .026)):          # brow shield
        m, B, O, on3 = drape(k, lambda u_, v_: (V((u_ * 2 - 1) * (w0 + (w1 - w0) * v_ ** 1.6), y0 + (y1 - y0) * v_, 3), V(0, 0, -1)), 6, 4, h, .016, 1)
        k.add(m, '#8c7f98', 'metal', ['head', 'neck1'], smooth=50); trim(k, B, O, .010, bone=['head', 'neck1'])
    for y0, y1, w0, h in ((.40, .62, .20, .012), (.76, .98, .22, .012)):                               # breastplates
        m, B, O, on3 = drape(k, lambda u_, v_: (V((u_ * 2 - 1) * w0 * (1 - .35 * v_ ** 2), y0 + (y1 - y0) * v_, -1), V(0, 0, 1)), 6, 4, h, .018, 1)
        k.add(m, '#8c7f98', 'metal', 'skin', smooth=50); trim(k, B, O, .011)
    k.layer = 'bags'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.66, 1.36), (-sx, 0, 0), .012); k.bag(p, (sx, -.25, .15), (0, .12, 1), (.22, .18, .10), color=LEATHER, buckle=False)
    k.roll((-.22, -.90, 1.62), (.22, -.90, 1.62), .062, '#8f7fa8'); k.strap([(0, -.90, 1.55), (0, -.84, 1.56), (0, -.74, 1.63)], (0, .3, 1), .05, bone='body', color=LEATHER)
    k.layer = 'decor'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.36, 1.17), (-sx, 0, 0), .03); k.banner(p + V(0, .0, -.02), n, (0, 0, 1), (.13, .24), '#9a4f86', bone='body')
        k.rein([g + V(sx * .20, .06, .17), g + V(sx * .30, .30, .06), V(sx * .30, .72, 1.63), k.on_body(*ray(90 - sx * 40, .90), .01)[0]], .010, LEATHER, ['body', 'head'])
