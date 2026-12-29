from kit import *
from petalfin import trunk, drape, trim, Wing, around, inflate, lock, hug, plates, LOCK

CREAM_, CREAM2, PLUM, PLUM2, MAUVE, DARKP, CYAN = '#c8a598', '#ecd0bf', '#5d4568', '#8a6a92', '#b48aac', '#54405c', '#7ff6ee'
LEATHER, EDGE = '#63424c', '#8f6472'

def build(k):
    k.zoom = 1.3
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.15, 1.0), 'root', (0, .45, 1.05))
    k.bone('neck1', (0, .60, 1.08), 'body'); k.bone('head', (0, .84, 1.12), 'neck1', (0, 1.3, 1.1)); k.bone('eye_l', (-.3, 1.1, 1.15), 'head')
    k.chain(['tail1', 'tail2'], [(0, -.60, .98), (0, -.92, .95), (0, -1.30, .92)], 'body')
    LEGS = (('leg1', .52), ('leg2', .02), ('leg3', -.50))
    for n, y in LEGS:
        k.chain([n + '_l_a', n + '_l_b', n + '_l_c'], [(-.30, y, .74), (-.42, y + .06, .40), (-.43, y + .02, .10), (-.43, y + .14, .04)], 'body')
    feel = [(-.13, .93, 1.42), (-.17, .90, 1.80), (-.20, .98, 2.10), (-.225, 1.18, 2.20), (-.24, 1.36, 2.08), (-.245, 1.40, 1.98)]
    k.chain(['ant_l_1', 'ant_l_2', 'ant_l_3', 'ant_l_4'], [feel[0], feel[1], feel[2], feel[4], (-.245, 1.41, 1.78)], 'head')
    k.chain(['wing_l_a', 'wing_l_b', 'wing_l_c'], [(-.16, -.30, 1.42), (-.70, -.32, 1.55), (-1.30, -.30, 1.68), (-1.92, -.18, 1.80)], 'body')
    k.chain(['wing2_l_a', 'wing2_l_b'], [(-.18, -.48, 1.32), (-.72, -.76, 1.34), (-1.36, -1.10, 1.40)], 'body')

    # Body under the fur ----------------------------------------------------
    core = blend([ball((0, .20, 1.01), (.43, .50, .44), 4), ball((0, -.55, .96), (.45, .62, .41), 4), ball((0, .56, 1.00), (.38, .30, .39), 4)], .04, 6, 1500)
    k.add(core, grad('y', (-1.1, MAUVE), (-.9, CREAM_), (-.25, CREAM_), (0, PLUM), (.35, PLUM), (.5, CREAM_)), 'feather', ['body', 'neck1', 'tail1', 'tail2'], fit=True, smooth=True)
    trunk(k, core)

    # Rows of thick locks ------------------------------------------------------
    r = np.random.default_rng(5); C, P, Q = (CREAM_, CREAM2), (PLUM, PLUM2), ('#8f6a86', '#c9a0ae')
    #        y, z of the ring, how many, length, width, stand out, hang, colours, first and last angle
    rows = [(-1.10, .95, 5, .20, .26, -.25, .10, Q), (-.96, .95, 8, .30, .32, .08, .20, Q), (-.70, .95, 11, .40, .36, .34, .30, C), (-.42, .96, 12, .44, .37, .32, .32, C), (-.16, .98, 11, .40, .36, .22, .30, P),
            (.06, 1.0, 11, .38, .35, .20, .30, P), (.26, 1.0, 12, .40, .35, .32, .40, C), (.43, 1.0, 12, .42, .34, .46, .50, C), (.60, 1.0, 12, .42, .33, .60, .65, C), (.73, 1.02, 10, .38, .30, .75, .75, C), (.80, 1.02, 7, .30, .26, .8, .8, C)]
    for j, (y, z, count, L, wd, out, hang, col) in enumerate(rows):
        for i in range(count):
            a = 360 * (i + .5 * (j % 2)) / count + 90 + r.uniform(-4, 4); top = math.sin(math.radians(a)) > .55
            if j == 10 and top: continue
            s, d = around(y, z)(a); p, n = k.on_body(s, d, .004)
            stand = out * (.35 if top and -.3 < y < .6 else 1) * r.uniform(.8, 1.2)
            w = V(0, -1, 0) + n * stand + V(0, 0, -hang * (1 - abs(math.sin(math.radians(a)))) - (hang * 1.1 if y > .5 and 200 < a % 360 < 340 else 0))
            c = Q if (j == 9 and top) else col
            b = ['body', 'neck1'] if y > .4 else (['body', 'tail1', 'tail2'] if y < -.4 else 'body')
            lock(k, p, w, n, L * r.uniform(.9, 1.12), wd * r.uniform(.92, 1.1), c, b, jitter=r.uniform(-.25, .2), twist=r.uniform(-7, 7), rows=4)
    for x, z, w in ((0, 1.06, (0, -1, .15)), (-.13, .98, (-.4, -1, -.1)), (.13, .98, (.4, -1, -.1)), (-.08, .88, (-.2, -1, -.4)), (.08, .88, (.2, -1, -.4))):
        lock(k, (x, -1.06, z), w, (x * 4, .1, z - .93), .26, .22, Q, ['tail1', 'tail2'], rows=3, curl=.2)
    # bib under the chin
    for z, count, half, L in ((.66, 5, .22, .30), (.80, 6, .28, .34), (.94, 7, .31, .36)):
        for i in range(count):
            x = half * (2 * i / (count - 1) - 1); p, n = k.on_body((x, 3, z), (0, -1, 0), .012)
            lock(k, p, V(x * 1.1 + r.uniform(-.1, .1), .26, -1), n + V(0, .5, 0), L * r.uniform(.9, 1.1), .20, C, ['body', 'neck1'], jitter=r.uniform(-.2, .2), curl=.16, rows=3)
    # long dark plumes behind the wings
    for x, y, L in ((-.12, -.22, .52), (.12, -.22, .52), (0, -.12, .50), (-.22, -.36, .46), (.22, -.36, .46), (0, -.40, .50)):
        p, n = k.on_body((x, y, 3), (0, 0, -1), .02); lock(k, p, (x * .7, -1, .26), n, L, .20, P, 'body', curl=.18, rows=5)

    # Legs: furry breeches over dark feet ---------------------------------------
    for n, y in LEGS:
        L = [n + '_l_a', n + '_l_b', n + '_l_c']
        k.add(tube([(-.26, y, .84), (-.35, y + .025, .62), (-.415, y + .055, .42), (-.42, y + .05, .30)], [.15, .165, .145, .115], 12, 9), grad('z', (.3, CREAM_), (.8, CREAM2)), 'feather', ['body'] + L[:2], mirror=True)
        k.add(tube([(-.42, y + .055, .40), (-.43, y + .04, .22), (-.435, y + .03, .07), (-.435, y + .03, .0)], [.115, .112, .088, .070], 10, 9), grad('z', (0, '#47344f'), (.35, '#74567c')), 'chitin', L[1:], mirror=True)
        for i in range(7):
            a = 2 * math.pi * (i + r.uniform(-.2, .2)) / 7; o = V(math.cos(a), math.sin(a), 0)
            lock(k, V(-.412, y + .053, .43) + o * .128, V(0, 0, -1) + o * .16, o, .19 * r.uniform(.85, 1.15), .155, C, L[:2], thick=.02, rows=2, mirror=True, shape=(.7, 1, .06))
        for i in range(5):
            a = 2 * math.pi * (i + .5 + r.uniform(-.2, .2)) / 5; o = V(math.cos(a), math.sin(a), 0)
            if o[0] > .5: continue
            lock(k, V(-.355, y + .03, .62) + o * .150, V(0, 0, -1) + o * .14, o, .27 * r.uniform(.85, 1.15), .22, C, ['body'] + L[:2], thick=.02, rows=2, mirror=True, shape=(.7, 1, .06))

    # Head ----------------------------------------------------------------------
    skull = blend([ball((0, .98, 1.14), (.35, .33, .31), 4), ball((0, 1.18, 1.06), (.285, .20, .20), 4), ball((0, 1.24, 1.10), (.20, .16, .17), 3)], .028, 5, 2000)
    def face(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]
        cap = np.interp(y, [.8, 1.0, 1.15, 1.30, 1.42], [1.34, 1.30, 1.27, 1.17, 1.08]) + .10 * smooth(.02, .22, x) * smooth(1.1, 1.35, y)
        c = mix(mix('#604867', '#7c5d84', smooth(.92, 1.15, z)), CREAM2, smooth(-.01, .012, z - cap))
        return mix(c, '#6b5073', smooth(.93, .86, z))
    k.add(skull, face, 'leaf', ['head', 'neck1'], smooth=True)
    hold = k._bvh; trunk(k, skull)
    p, n = k.on_body((-1.5, 1.115, 1.165), (1, 0, 0), -.022); k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    k.eye(p, unit(n + V(-.05, .42, .06)), .098, ring_color='#4c3856', bulge=.72)
    smile = [k.on_body((x, 2.8, .985 + 1.3 * x * x), (0, -1, 0))[0] for x in np.linspace(-.15, .15, 11)]
    k.add(tube(smile, .0075, 5, 20), '#3c2c44', 'skin', 'head')
    for x in (-.045,): q, _ = k.on_body((x, 2.8, 1.09), (0, -1, 0), -.003); k.add(ball(q, (.010, .010, .016), 2), '#3c2c44', 'skin', 'head', mirror=True)
    # cap of locks from the crown towards the nose, brows over the eyes
    def cap(x, y, fx, fy, L, wd, c, lift):
        q, n = k.on_body((x, y, 3), (0, 0, -1)); way = unit(V(fx, fy, 0) - n * (V(fx, fy, 0) @ n))
        m = hug(k, leaf(q, way, n, L, wd, 0, -.10, .024, 5, LOCK), q, n, lift)
        k.add(m, mix(c[0], c[1], np.clip(m.t * 1.3 - .15 + r.uniform(-.15, .1), 0, 1)), 'feather', ['head', 'neck1'] if y < 1 else 'head', smooth=50)
    W_ = (CREAM_, '#f1d8c8')
    for x, y, fx, L, wd, lift in ((-.21, 1.08, -.55, .24, .20, .016), (.21, 1.08, .55, .24, .20, .016), (-.12, 1.13, -.30, .26, .20, .020), (.12, 1.13, .30, .26, .20, .020), (0, 1.14, 0, .40, .25, .026),
                                  (-.25, .98, -.75, .24, .22, .028), (.25, .98, .75, .24, .22, .028), (-.14, 1.00, -.28, .28, .24, .034), (.14, 1.00, .28, .28, .24, .034), (0, .98, 0, .30, .25, .040)): cap(x, y, fx, 1, L, wd, W_, lift)
    for x, y, fx, L, wd in ((-.17, .95, -.25, .30, .24), (.17, .95, .25, .30, .24), (0, .97, 0, .30, .26)): cap(x, y, fx, -1, L, wd, C[::-1], .046)
    # cheeks
    for y, z, L, wd, c in ((.98, 1.25, .25, .20, ('#8a668c', '#bf96b4')), (.96, 1.12, .24, .20, ('#8a668c', '#c39ab0')), (.92, 1.36, .24, .20, P)):
        q, n = k.on_body((-2, y, z), (1, 0, 0), .002); lock(k, q, V(-.1, -1, .12) + n * .22, n, L, wd, c, ['head', 'neck1'], thick=.022, mirror=True)
    k._bvh = hold

    # Feelers with lamps ----------------------------------------------------------
    k.add(tube(feel, [.040, .036, .033, .031, .030, .030], 7, 18), grad('z', (1.4, PLUM), (2.2, '#7e5a7c')), 'skin', ['head', 'ant_l_1', 'ant_l_2', 'ant_l_3', 'ant_l_4'], mirror=True)
    e = V(-.245, 1.40, 1.97)
    k.add(tube([e + V(0, 0, .035), e, e - V(0, 0, .05), e - V(0, 0, .07)], [.034, .062, .070, .055], 10, 7), '#7e5a7c', 'skin', 'ant_l_4', mirror=True)
    k.add(tube([e - V(0, 0, z) for z in (.055, .09, .16, .24, .29, .315)], [.055, .098, .128, .108, .060, .004], 12, 11), grad('z', (1.66, '#ffd27a'), (1.78, '#ffe6a6'), (1.85, '#a5e8c4'), (1.92, '#35d0d6')), 'glow', 'ant_l_4', glow=.5, mirror=True, smooth=True)
    for i in range(5):
        a = 2 * math.pi * i / 5; o = V(math.cos(a), math.sin(a), 0)
        lock(k, e + o * .064 - V(0, 0, .05), V(0, 0, -1) + o * .75, o, .10, .075, ('#38cfd6', '#9af7e6'), 'ant_l_4', 'glow', curl=.65, thick=.006, rows=3, glow=.45, mirror=True)

    # Wings ---------------------------------------------------------------------
    def wing(front, back, bones, main, sub, nu, nv, camber):
        W = Wing(front, back, nu, nv, camber); m = W.mesh(); u, v = W.uv[:, 0], W.uv[:, 1]
        c = mix('#f6b48c', '#cfa0c8', smooth(.05, .55, u)); c = mix(c, '#c787c4', smooth(.5, .95, u))
        c = mix(c, '#f7b7a0', smooth(.30, .5, np.abs(v - .5)) * .85); c = mix(c, '#a5d8dc', .30 * np.exp(-((v - .5) / .16) ** 2) * smooth(.95, .3, u))
        k.add(m, c, 'membrane', ['body'] + bones, glow=.03 + .08 * np.exp(-((v - .5) / .2) ** 2) * smooth(1, .4, u), mirror=True)
        veins = [W.vein([(.0, .5), (.3, .52), (.65, .47), (.96, .5)], main, .005, 16, 5, .7)]
        for i, a in enumerate(sub):
            f = .5 + .02 * math.sin(a * 6)
            for sgn in (-1, 1):
                b = a + (.05 if sgn > 0 else 0); e1 = (min(b + .20, .95), .5 + sgn * .43); mid = (b + .085, .5 + sgn * .20)
                veins.append(W.vein([(b, f), mid, e1], main * .55 * (1 - .4 * a), .003, 7, 3))
                veins.append(W.vein([mid, (mid[0] + .10, .5 + sgn * .27), (min(mid[0] + .20, .93), .5 + sgn * .30)], main * .32, .0025, 4, 3))
        V_ = join(veins); reach = np.linalg.norm(V_.v - V(front[0]), axis=1) / np.linalg.norm(V(front[-1]) - V(front[0]))
        k.add(V_, mix('#5ff3ee', '#ffe3ee', smooth(.35, .95, reach)), 'glow', ['body'] + bones, glow=.7 - .35 * smooth(.4, 1, reach), mirror=True, smooth=True)
        rim = np.vstack([W.F, W.B[-2::-1]])[::6]; n = len(rim)
        k.add(tube(rim, [.016] * n, 4, n, .8), mix('#f3a184', '#f7b3bd', smooth(.2, 1, np.linalg.norm(np.repeat(rim, 4, 0) - V(front[0]), axis=1) / 1.6)), 'glow', ['body'] + bones, glow=.18, mirror=True, smooth=True)
    wing([(-.15, -.27, 1.44), (-.42, -.06, 1.53), (-.85, .10, 1.63), (-1.30, .13, 1.73), (-1.70, .03, 1.81), (-1.92, -.16, 1.84)],
         [(-.15, -.33, 1.42), (-.42, -.48, 1.42), (-.85, -.66, 1.45), (-1.30, -.70, 1.54), (-1.66, -.55, 1.67), (-1.86, -.32, 1.78), (-1.925, -.17, 1.84)], ['wing_l_a', 'wing_l_b', 'wing_l_c'], .020, (.12, .27, .42, .57, .71), 20, 8, .05)
    wing([(-.17, -.46, 1.33), (-.45, -.44, 1.39), (-.80, -.58, 1.43), (-1.12, -.82, 1.44), (-1.38, -1.12, 1.43)],
         [(-.17, -.52, 1.30), (-.36, -.78, 1.27), (-.66, -1.04, 1.27), (-1.00, -1.18, 1.31), (-1.25, -1.20, 1.37), (-1.385, -1.13, 1.43)], ['wing2_l_a', 'wing2_l_b'], .016, (.14, .32, .50, .66), 14, 7, .04)

    # Saddle ----------------------------------------------------------------------
    gear = inflate(core, .055); trunk(k, gear)
    zt = k.on_body((0, .12, 3), (0, 0, -1))[0][2]; top = V(0, .12, zt + .085)
    k.sockets(top, top + V(-.17, .44, .25), (-.52, .27, top[2] - .43), 'body', (0, 1.52, 1.0), 'head', (0, .95, 1.62))
    ray = around(0, 1.02)
    def pad(u_, v_):
        half = np.interp(v_, [0, .15, .30, .5, .75, .92, 1], [66, 74, 62, 76, 84, 66, 50])
        return ray(90 + (u_ * 2 - 1) * half, .56 - .83 * v_)
    def pommel(u_, v_): return ray(90 + (u_ * 2 - 1) * 70, .44 + .13 * v_ - .05 * abs(u_ * 2 - 1))
    k.layer = 'saddle'
    m, B, O, on = drape(k, pad, 12, 10, .024, .026, 2); k.add(m, LEATHER, 'leather', 'skin', smooth=50); trim(k, B, O, .015, EDGE, 'leather', sides=4)
    m, B2, O2, on2 = drape(k, pommel, 12, 3, .046, .028, 1); k.add(m, LEATHER, 'leather', 'skin', smooth=50); trim(k, B2, O2, .013, EDGE, 'leather', sides=4)
    k.seat(top, .56, .42, .34, shell=LEATHER, rim=EDGE, rim_kind='leather', panel=LEATHER, emblem='leaves', caps=None, lean=16, sag=.04)
    for sx in (-1, 1): a, b = on(.5 + sx * .40, .72); k.leaves(a, b, (0, 0, 1), .10)
    zg = on2(.5, .5)[0][2]
    k.handle((-.21, .50, zg - .05), (.21, .50, zg - .05), top[2] + .25 - zg + .05, (0, .12, 1), .026, grip=LEATHER, bone='body')
    k.girth((0, .27, 1.02), (0, 1, 0), 115, 425, .085, .010, 32, buckles=(170, 10), color=LEATHER, edge=EDGE)
    k.girth((0, .60, 1.03), (0, .80, .60), 125, 415, .080, .052, 32, buckles=(180, 0, 228, 312), color=LEATHER, edge=EDGE)
    for sx in (-1, 1):
        q = V(sx * .52, .27, top[2] - .30); g = [k.on_body(*ray(90 - sx * a, .27), .044) for a in (30, 42, 50)]
        k.strap([p for p, _ in g] + [q + V(0, 0, .02), q - V(0, 0, .02)], [n for _, n in g] + [V(sx, 0, .3), V(sx, 0, 0)], .05, bone='body', color=LEATHER, edge=EDGE); k.stirrup(q, .05, 'body', side=sx)

    k.layer = 'reinforced'
    trim(k, B, O, .018); trim(k, B2, O2, .016)
    P_, O_ = k.loop((0, .60, 1.03), (0, .80, .60), 268, 272, 3, .066); k.buckle(P_[1], O_[1], (0, .6, 1), .085)
    k.layer = 'advanced'
    k.gem(P_[1] + O_[1] * .012, O_[1], (0, .6, 1), .072)
    for sx in (-1, 1): a, b = on2(.5 + sx * .40, .5); k.gem(a, b, (0, 0, 1), .036)
    k.gem(top + V(0, -.36, .36), (0, .95, .3), (0, 0, 1), .036, bone='seat')
    k.layer = 'armor'
    cells = []
    for sx in (-1, 1):
        for a0, a1, y0, y1 in ((36, 78, .56, .78), (4, 42, .60, .80)):
            cells.append(lambda u_, v_, sx=sx, a0=a0, a1=a1, y0=y0, y1=y1: ray(90 + sx * (90 - a0 - (a1 - a0) * u_), y0 + (y1 - y0) * (v_ - .25 * abs(u_ * 2 - 1) * v_)))
    plates(k, cells, '#8b7d96', lift=.014)
    k.layer = 'bags'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.24, 1.03), (-sx, 0, 0), .02); k.bag(p, n, (0, 0, 1), (.30, .24, .14), LEATHER, 'body', buckle=False)
        a, b = on(.5 + sx * .42, .92); k.strap([a, (a + p + n * .02) / 2 + n * .03, p + n * .05 + V(0, 0, .11)], n, .05, bone='body', color=LEATHER, edge=EDGE); k.buckle(p + n * .155 + V(0, 0, -.03), n, (0, 0, 1), .032, bone='body')
    k.layer = 'decor'
    for sx in (-1, 1):
        k.lantern(V(sx * .235, .56, zg + .14), .045, '#8ff5e6', 'body', hook=.04)
        k.rein([V(sx * .20, .53, zg + .13), V(sx * .30, .70, zg + .05), V(sx * .37, .92, 1.24)], .010, LEATHER, ['body', 'head'])
        a, b = on(.5 + sx * .455, .60); k.banner(a + b * .01, b, (0, 0, 1), (.12, .22), '#7b5a8c', bone='body')
