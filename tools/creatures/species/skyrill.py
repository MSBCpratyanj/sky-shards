from sculpt import *
import kit, sculpt

# short fur in broad soft strokes, and gliding skin with a few long veins
PAINT['down'] = dict(PAINT['coat'], lay=.75, cell=.15, tone=.055, facet=.07, line=.0, thin=.05, lip=.03, fade=.6, stroke=.13, bump=.0030, mottle=.12, fine=36)
PAINT['web'] = dict(PAINT['fin'], cell=.16, tone=.07, facet=.05, mottle=.14, vein=.42, veins=4, rim=.0, stroke=.07, stretch=(1, 1, 1), rough=.72, tint=(.70, .80, .78), ao=.5)
for _k in ('down', 'web'): kit.PAINTED[_k] = sculpt._painted(_k)

FUR, SHADE, PALE, BACK, BACK2, CORAL, PEACH, CLAW = '#dab8a0', '#b58b79', '#efd3be', '#8d6d60', '#b08e7b', '#ea6f60', '#f3c9a2', '#66393a'
PLUM, PINK, LEATHER = '#6b4256', '#b56a72', '#553a3c'

HC = V(0, 1.0, 1.78)
T_ = rot('x', 20)
def H(*p): return HC + T_ @ (V(*p) - HC)      # the head looks up

EB, EW = H(-.135, .94, 2.045), unit(V(-.42, -.78, .40))      # foot and way of the left ear
LOCK_ = (.42, .80, 1.0, .96, .72, .38, .02)

def sharp(m, start=.50):
    """The arch of a plume runs out towards its tip, so that it ends in a point."""
    t, c = m.q[:, 0], m.q[:, 1] * 2 - 1; rows = np.unique(np.round(t, 4)); ends = lambda r: [m.v[(np.abs(t - r) < 1e-3) & (c * e > .99)].mean(0) for e in (-1, 1)]
    s = unit(np.subtract(*ends(rows[len(rows) // 2]))); o = m.v.copy()
    for r in rows[rows > start]:
        k_ = np.abs(t - r) < 1e-3; mid = np.mean(ends(r), axis=0); d = m.v[k_] - mid; o[k_] = m.v[k_] - (d - np.outer(d @ s, s)) * smooth(start, 1, r) * .92
    m.v = o; return m

def build(k):
    k.texture = 2048; k.warm = True
    k.guide = dict(size=(720, 598), turn=46, high=7, at=(0, -.32, 1.36), wide=4.45, lens=110)
    k.guide_pose = {'wing_l_a': (0, 0, 14), 'wing_r_a': (0, 4, 10)}
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.25, .94), 'root', (0, .25, 1.04)); k.bone('chest', (0, .35, 1.15), 'body', (0, .6, 1.33))
    k.bone('neck1', (0, .62, 1.39), 'chest'); k.bone('neck2', (0, .78, 1.58), 'neck1'); k.bone('head', (0, .94, 1.76), 'neck2', H(0, 1.45, 1.92))
    k.bone('jaw', H(0, 1.12, 1.74), 'head', H(0, 1.45, 1.82)); k.bone('eye_l', (-.25, 1.24, 1.88), 'head')
    k.bone('ear_l', EB, 'head', EB + EW * .66)
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], [(-.22, .42, .96), (-.29, .50, .52), (-.31, .42, .11), (-.32, .62, .05)], 'chest')
    k.chain(['leg2_l_a', 'leg2_l_b', 'leg2_l_c'], [(-.22, -.66, .88), (-.33, -.50, .52), (-.36, -.82, .11), (-.37, -.60, .05)], 'body')
    arm = [V(-.20, .50, 1.31), V(-.78, .46, 1.30), V(-1.30, .40, 1.11), V(-1.56, .44, 1.01)]
    k.chain(['wing_l_a', 'wing_l_b', 'wing_l_c'], arm, 'chest')
    TAIL = [V(-.10, -.88, 1.02), V(-.24, -1.18, 1.16), V(-.40, -1.42, 1.50), V(-.52, -1.66, 1.92), V(-.66, -2.02, 2.30)]
    k.chain(['tail_l_1', 'tail_l_2', 'tail_l_3', 'tail_l_4'], TAIL, 'body')

    # One skin: a proud chest, a long neck, slim limbs -----------------------------
    c, FIT = Clay(.018), Clay(.03)
    for q in (c, FIT):
        q.ball((0, -.62, .89), (.270, .37, .280)); q.ball((0, -.16, .97), (.300, .50, .295), .12); q.ball((0, .32, 1.15), (.325, .37, .40), .14)
        q.limb([(0, .40, 1.27), (0, .64, 1.52), (0, .86, 1.75)], [.310, .240, .195], .12, 'neck')
        if q is c:
            q.ball(H(0, 1.04, 1.905), (.252, .290, .230), .08, turn=T_, tag='head'); q.limb([H(0, 1.14, 1.885), H(0, 1.30, 1.900), H(0, 1.455, 1.930)], [.175, .118, .066], .09, 'head')
            q.limb([H(0, 1.02, 1.80), H(0, 1.20, 1.805), H(0, 1.36, 1.862)], [.150, .105, .055], .07, 'head'); q.ball(H(-.135, 1.00, 1.83), (.10, .17, .12), .07, turn=T_)
            q.limb([H(-.085, 1.30, 1.985), H(-.165, 1.18, 2.050), H(-.175, 1.02, 2.060)], [.028, .044, .040], .06, 'head'); q.ball(H(-.245, 1.165, 1.955), (.045, .085, .072), .05, cut=True)
            q.limb([(-.17, .42, 1.06), (-.25, .47, .78), (-.29, .49, .52), (-.30, .45, .30), (-.31, .42, .11)], [.190, .138, .096, .073, .076], .06, 'leg', count=12); q.ball((-.315, .50, .070), (.105, .150, .068), .04, tag='foot')
            q.ball((-.22, -.62, .82), (.17, .27, .28), .06, tag='leg'); q.limb([(-.24, -.62, .80), (-.33, -.50, .54), (-.35, -.68, .32), (-.36, -.82, .13)], [.205, .125, .080, .078], .05, 'leg', count=12); q.ball((-.365, -.72, .070), (.105, .160, .068), .04, tag='foot')
            q.limb([V(-.14, .47, 1.31), arm[0] * .55 + arm[1] * .45 + V(0, 0, .02), arm[1], arm[2], V(-1.42, .41, 1.06)], [.180, .130, .098, .072, .068], .07, 'arm', count=14); q.ball((-1.42, .42, 1.055), (.120, .100, .055), .03, turn=('y', -20), tag='arm')
    c.floor(0, .02)
    body = c.mesh(9500); fit = FIT.mesh(2600)
    def fur(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]; a = mix(SHADE, FUR, smooth(-.9, .35, n[:, 2] + .55 * n[:, 1])); a = mix(a, PALE, .7 * smooth(.2, 1, n[:, 2] + .5 * n[:, 1]) * smooth(.9, 1.5, z))
        return mix(a, '#c9a58d', .5 * smooth(.55, .15, z))
    def spine(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]; half = np.interp(y, [-.95, -.6, -.1, .3, .6, .9, 1.0, 1.1], [.02, .16, .20, .19, .17, .15, .10, -.05]); return np.minimum(half - x, .25 * (n[:, 2] - .8 * n[:, 1] - .18))
    bones = ['body', 'chest', 'neck1', 'neck2', 'head'] + [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc'] + [f'wing_{s}_{p}' for s in 'lr' for p in 'abc']
    k.add(body, fur, 'down', bones, fit=True, smooth=True, over=(lambda v, n: mix(BACK, BACK2, smooth(-.2, .6, v[:, 1])), spine, .018)); skin_of(k, body)

    # Tufts that follow the body -----------------------------------------------------
    r = np.random.default_rng(3); TR = ['body', 'chest', 'neck1', 'neck2', 'head']
    def clump(at, d, way, L, W, bone, col=None, group=None, mirror=True, tip=.007):          # a painted lock that lies on the coat; its foot has the colour of the skin
        p, n = k.on_body(at, d); w = unit(V(way) - n * (V(way) @ n)); w = rot(n, r.uniform(-9, 9)) @ w; L *= r.uniform(.88, 1.14); m = sharp(plume(p - w * L * .3, w, n, L, W, LOCK_, .02, 0, 6, 4, 0)); m = hug(k, m, p, n, .006, .12); m.v += np.outer(tip * m.t ** 2 - .010 * (1 - m.t) ** 3, n)
        base = fur(p[None], n[None])[0] if col is None else rgb(col); k.add(m, mix(base, np.clip(base * 1.11, 0, 1), smooth(.25, 1, m.t)), 'down', bone, smooth=True, mirror=mirror, group=group)
    for y, z, L in ((.93, 1.72, .22), (.94, 1.80, .25), (.95, 1.88, .24), (1.05, 1.73, .27), (1.06, 1.81, .29), (1.07, 1.89, .24)):      # cheeks: flat locks that end in points over the neck
        clump(H(-2, y, z), (1, 0, 0), T_ @ V(0, -1, -.75 + (z - 1.7) * 1.6), L, .115, ['head', 'neck2'], tip=.030)
    for i, (z, xs) in enumerate(((.92, (.0, .13)), (1.02, (.07, .20)), (1.13, (.0, .15)), (1.25, (.08, .22)), (1.37, (.0, .16)), (1.49, (.09,)))):          # breast
        for x in xs: clump((-x, 3, z), (0, -1, 0), (-x * .8, 0, -1), .30, .20, TR)
    for y, z in ((-.50, 1.02), (-.68, 1.04), (-.58, .88), (-.76, .90), (-.52, .74), (-.70, .74), (-.84, 1.0)): clump((-2, y, z), (1, 0, 0), (0, -.6, -.8), .30, .19, ['body', 'leg2_l_a'])
    for i, y in enumerate((.93, .80, .66, .52, .38, .24, .08, -.10, -.28, -.46, -.64)):                                                          # brown ridge
        for x in ((-.09, .09) if i % 2 else (-.02,)): clump((x, y, 3), (0, 0, -1), (x * 1.2, -1, -.1), .30, .17, TR, BACK if (i + (x > 0)) % 3 else BACK2, 'bare' if y < .30 else None, False)

    # Face ------------------------------------------------------------------------------
    p, n = k.on_body(H(-1, 1.165, 1.962), (1, 0, 0), .010); k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1); o = unit(V(-1, .40, .16)); q = .082
    fr = frame(p, o, (0, 0, 1)); k.add(ring((0, 0, -q * .02), (0, 0, 1), q * 1.10, q * .15, 20, 5).at(fr), '#8a6a5c', 'hide', 'eye_l', mirror=True, smooth=True); k.add(orb((0, 0, -q * .02), (q * 1.04, q * 1.04, q * .60), 18, 11).at(fr), lambda v, n: mix('#345f66', '#6fb0aa', smooth(.0, -1, ((v - p) @ fr[:3, 1]) / q)), 'eye', 'eye_l', mirror=True)
    k.add(orb((0, q * .06, q * .05), (q * 1.0, q * 1.0, q * .60), 18, 11).at(fr), lambda v, n: mix('#0d0c12', '#343c50', .5 * smooth(.1, -.9, ((v - p) @ fr[:3, 1]) / q)), 'eye', 'eye_l', mirror=True)
    for x, y, w, g in ((-.14, .42, .17, .55), (.32, -.30, .08, .15)): k.add(orb((q * x, q * y, q * (.05 + .60 * math.sqrt(1 - x * x - y * y))), (q * w, q * w * .85, q * .04), 10, 5).at(fr), '#f8fbff', 'eye', 'eye_l', glow=g, mirror=True)
    p, n = k.on_body(H(0, 2, 1.950), T_ @ V(0, -1, 0)); nose = Clay(.008); nose.ball(p + V(0, -.004, .006), (.040, .030, .026), .02); nose.ball(p + V(0, -.002, -.020), (.016, .020, .018), .02); k.add(nose.mesh(420), '#cf5f66', 'smooth', 'head', smooth=True)
    way = lambda a: V(math.sin(math.radians(a)), math.cos(math.radians(a)), 0); pts = []
    for a in np.linspace(-54, 54, 17): d = way(a); s = V(0, 1.24, 0) + d * 2; z = 1.886 - .034 * math.sin(math.radians(min(abs(a) * 2.6, 180))) + .020 * smooth(34, 54, abs(a)); pts.append((HC + T_ @ (V(s[0], s[1], z) - HC), T_ @ -d))
    line(k, pts, .0065, '#7d5247', rings=38); a, b = k.on_body(H(0, 2, 1.925), T_ @ V(0, -1, 0))[0], k.on_body(H(0, 2, 1.887), T_ @ V(0, -1, 0))[0]; k.add(tube([a, b], .006, 5, 3), '#7d5247', 'hide', 'head')
    for a, b in ((.03, .12), (0, -.01), (-.03, -.12)): s = k.on_body(H(-.9, 1.39, 1.918 + a * .7), T_ @ V(1, -.1, 0))[0]; k.add(tube([s, s + V(-.10, .06, b * .8), s + V(-.19, .05, b * 1.3 - .03)], [.0045, .0035, .001], 4, 6), '#fbf4ea', 'horn2', 'head', mirror=True)

    # Ears: large soft cups, coral inside -----------------------------------------------
    b, w, face = EB, EW, V(-.86, .44, .12); EAR = (.66, .90, 1.0, .97, .82, .50, .05)
    m = sharp(plume(b - w * .05, w, -face, .66, .37, EAR, .20, -.12, 9, 6, .04), .35); m.q[:, 2] = .3; k.add(m, along(b, b + w * .66, (0, '#d9bfa4'), (.4, '#b8957f'), (1, '#e0b096')), 'plume', ['head', 'ear_l'], mirror=True, smooth=True)
    m = sharp(plume(b + unit(face) * .012 + w * .02, w, -face, .585, .335, EAR, .20, -.12, 9, 6, 0), .35); M_flip(m); x_ = np.abs(m.q[:, 1] * 2 - 1); m.q[:, 2] = .8
    col = mix('#7f5f63', '#e57468', smooth(.10, .75, m.t * .75 + .55 * m.q[:, 1])); k.add(m, mix(col, '#f6b49c', smooth(.74, .96, np.maximum(x_, smooth(.80, 1, m.t)))), 'petal2', ['head', 'ear_l'], mirror=True, smooth=True)


    # Paws with round dark nails -----------------------------------------------------------
    def digits(at, way, spread, L, bone, side=(0, 0, 1)):
        for a in spread:
            w = rot(side, a) @ unit(way); s = V(at); e = s + w * L
            k.add(tube([s, s + w * L * .55 + V(0, 0, .012), e], [.052, .050, .040], 8, 5), lambda v, n: mix(SHADE, FUR, smooth(-.6, .5, n[:, 2])), 'down', bone, mirror=True, smooth=True)
            k.add(orb((0, 0, 0), (.042, .084, .040), 10, 8).at(frame(e + w * .030 - V(0, 0, .006), V(0, 0, 1), w)), grad('z', (0, CLAW), (.09, '#8d5a54')) if side[2] == 1 else CLAW, 'horn2', bone, mirror=True, smooth=True)
    digits((-.317, .56, .052), (-.05, 1, -.02), (-34, 0, 34), .125, 'leg1_l_c'); digits((-.367, -.63, .052), (-.05, 1, -.02), (-34, 0, 34), .125, 'leg2_l_c')
    digits((-1.46, .42, 1.040), (-1, .06, -.36), (-50, -18, 13, 44), .125, 'wing_l_c', tuple(unit(V(-.34, 0, .94))))

    # Gliding skin from the arm down to the knee --------------------------------------------
    knee = V(-.37, .44, .50); hand = arm[2] + V(-.06, -.02, -.055); A = curve([V(-.20, .40, 1.24), arm[1] + V(.05, -.03, -.05), hand], 25); B = curve([V(-.22, .36, 1.05), V(-.29, .42, .78), knee], 25)
    nu, nv = 20, 10; v, q, f = [], [], []                 # u: from the body to the hand and the knee, v: from the arm to the leg
    for i in range(nu + 1):
        u = i / nu; a, b = A[0] + 0, B[0] + 0; pa = np.array([np.interp(u * 24, range(25), A[:, j]) for j in range(3)]); pb = np.array([np.interp(u * 24, range(25), B[:, j]) for j in range(3)])
        for j in range(nv + 1):
            t = j / nv; p = pa + (pb - pa) * t; e = 4 * t * (1 - t) * u ** 2; p = p + (V(-.26, .40, 1.10) - p) * .20 * e; p = p + V(0, -.05, 0) * 4 * t * (1 - t) * u; v.append(p); q.append((u, t))
    n_ = nv + 1; m = M(v, [(i * n_ + j, i * n_ + n_ + j, i * n_ + n_ + j + 1, i * n_ + j + 1) for i in range(nu) for j in range(nv)]); q = np.array(q); sculpt._place(m, q[:, 0], q[:, 1] * 2 - 1)
    WB = ['chest', 'wing_l_a', 'wing_l_b', 'wing_l_c', 'leg1_l_a', 'leg1_l_b']; col = mix(mix('#4c8674', '#74ab93', smooth(.1, .8, q[:, 0])), '#9accac', .7 * smooth(.75, 1, q[:, 0]))
    k.add(m, col, 'web', WB, mirror=True, smooth=True, group='membrane', glow=.03); W_ = np.array(v).reshape(nu + 1, n_, 3)
    k.add(tube(W_[-1], .0125, 5, 24), '#e6d3a4', 'smooth', WB, mirror=True, smooth=True)
    for j, r_ in ((3, .010), (6, .010)): k.add(tube(W_[2:, j][::2], [r_ * 1.2] + [r_ * .8] * (len(W_[2:, j][::2]) - 1), 5, 14), '#7db394', 'smooth', WB, mirror=True, smooth=True)

    # Tails: long feathered brushes, cream at the foot, coral at the end ------------------------
    tb = [f'tail_l_{i}' for i in range(1, 5)]; c_ = curve(TAIL, 41); ways = np.gradient(c_, axis=0); at = lambda t, C: np.array([np.interp(t * 40, range(41), C[:, a]) for a in range(3)])
    thick = lambda t: np.interp(t, [0, .12, .35, .62, .82, 1, 1.12], [.09, .15, .28, .38, .36, .22, .10]); way_ = unit(ways[-1]); at_ = lambda t: at(min(t, 1), c_) + way_ * max(t - 1, 0) * 1.95
    stops = [0, .16, .32, .48, .66, 1]; cols = np.array([rgb(x) for x in ('#ead2b5', '#f4dab8', '#f7cba4', '#f5aa8c', '#f08b75', '#ea7362')]); shade = lambda t: np.stack([np.interp(t, stops, cols[:, i]) for i in range(3)], -1)
    k.add(tube([at_(i * .1) for i in range(12)], [thick(i * .1) * .86 for i in range(12)], 12, 18), lambda v, n: shade(np.clip((v[:, 2] - 1.02) / 1.45, 0, 1)), 'down', tb, mirror=True, smooth=True)
    BR = (.50, .82, .98, 1.0, .82, .46, .02); rows = 12
    for i in range(rows):
        t = .03 + 1.05 * i / (rows - 1); w = unit(at(min(t, 1), ways)); s = unit(np.cross(w, V(1, 0, 0))); o = np.cross(s, w); cnt = int(np.interp(t, [0, .3, .65, .9, 1.08], [5, 7, 8, 7, 4])); slope = (thick(t + .06) - thick(t - .06 if t > .06 else 0)) / (.12 * 1.95)
        for a in range(cnt):
            g = 2 * math.pi * (a + .5 * (i % 2)) / cnt + r.uniform(-.12, .12); d = s * math.cos(g) + o * math.sin(g); L = np.interp(t, [0, .3, .6, 1.08], [.42, .60, .64, .52]) * r.uniform(.9, 1.12); out = slope * .55 + np.interp(t, [0, .5, .8, 1.08], [.05, .15, .16, .10])
            m = sharp(plume(at_(t) + d * thick(t) * .82, unit(w + d * out), d, L, L * .50, BR, .09, .06, 4, 3, .025, .03, twist=r.uniform(-7, 7))); low = -.10 * (d @ unit(V(0, .6, .8)))
            k.add(m, shade(np.clip(t * .92 + .16 * m.t - .03 + low * smooth(.3, .6, t) + r.uniform(-.04, .04), 0, 1)) * (.94 + .12 * m.t[:, None]), 'quill', tb, mirror=True, smooth=60)

    # Gliding harness ------------------------------------------------------
    k._bvh = None; trunk(k, inflate(fit, .014))
    seat = V(0, -.27, 1.40)
    k.sockets(seat, seat + V(-.17, .44, .20), (-.42, -.10, .80), 'body', H(0, 1.70, 1.88), 'head', (0, 1.00, 2.4))
    k.layer = 'saddle'
    k.seat(seat, .56, .42, .34, color=PLUM, shell='#4d3038', rim=GOLD, rim_kind='metal', panel=PLUM, emblem=None, caps=GOLD, sag=.07)
    k.add(hull([seat + V(x, y, z) for x, y, z in ((-.16, .26, -.12), (.16, .26, -.12), (-.16, -.26, -.12), (.16, -.26, -.12), (-.13, .22, -.24), (.13, .22, -.24), (-.13, -.24, -.24), (.13, -.24, -.24))], .02), '#4d3038', 'leather', 'body')
    k.handle(seat + V(-.16, .37, -.08), seat + V(.16, .37, -.08), .25, (0, .12, 1), .024)
    for sx in (-1, 1):   # side flaps that lie on the flanks
        flap = []
        P, O = k.loop((0, -.27, .92), (0, 1, 0), 90 - sx * 28, 90 - sx * 74, 6, .012); rows_ = np.linspace(-1, 1, 7)
        v = [p + V(0, y * .25 * (1 - .28 * i / 5), 0) + o * .012 for i, (p, o) in enumerate(zip(P, O)) for y in rows_]
        v += [p + V(0, y * .25 * (1 - .28 * i / 5), 0) - o * .006 for i, (p, o) in enumerate(zip(P, O)) for y in rows_]
        f = [(i * 7 + j, i * 7 + j + 1, i * 7 + j + 8, i * 7 + j + 7) for i in range(5) for j in range(6)]
        f += [tuple(a + 42 for a in q[::-1]) for q in f]
        k.add(M(v, f if sx < 0 else [q[::-1] for q in f]), PINK, 'leather', 'skin', smooth=True)
        rim = [v[i * 7] for i in range(6)] + [v[35 + j] for j in range(1, 7)] + [v[i * 7 + 6] for i in range(4, -1, -1)]
        k.add(tube(rim, .014, 5, 18), GOLD, 'metal', 'skin', smooth=True)
    k.girth((0, -.12, .92), (0, 1, 0), 60, 480, .075, .008, 30, buckles=(190, 350))
    k.girth((0, .16, .98), (0, 1, .12), 52, 488, .07, .008, 28)
    k.stirrup((-.365, -.10, 1.02), .15, 'body', size=.062); k.stirrup((.365, -.10, 1.02), .15, 'body', side=1, size=.062)
    # breast collar: over the shoulders and down to the gem, then between the forelegs to the girth
    def lay(points, n, lift=.010):
        q = [k._fit().find_nearest(Vector(tuple(p))) for p in curve([V(p) for p in points], n)]; O = np.array([tuple(h[1]) for h in q])
        for _ in range(3): O[1:-1] = (O[:-2] + O[1:-1] * 2 + O[2:]) / 4
        P = np.array([tuple(h[0]) for h in q]); P[1:-1] = (P[:-2] + P[1:-1] * 2 + P[2:]) / 4
        O /= np.linalg.norm(O, axis=1)[:, None]; return P + O * lift, O
    for sx in (-1, 1):
        P, O = lay([(sx * .15, .14, 1.42), (sx * .24, .36, 1.49), (sx * .28, .60, 1.45), (sx * .20, .80, 1.26), (sx * .05, .85, 1.06)], 15); k.strap(P, O, .075)
        k.buckle(P[11] + O[11] * .014, O[11], P[12] - P[10], .048)
    P, O = lay([(0, .84, 1.04), (0, .74, .84), (0, .45, .64), (0, .15, .60)], 9); k.strap(P, O, .075)
    # crupper: from the seat around the rump, below the tails
    P, O = lay([(-.17, -.48, 1.25), (-.30, -.72, 1.12), (-.24, -.95, .92), (0, -1.05, .82), (.24, -.95, .92), (.30, -.72, 1.12), (.17, -.48, 1.25)], 23, .012); k.strap(P, O, .065)

    k.layer = 'reinforced'
    for sx in (-1, 1):
        k.add(tube([seat + V(sx * .235, .26, -.05), seat + V(sx * .255, 0, -.10), seat + V(sx * .235, -.26, -.04)], .017, 5, 8), GOLD, 'metal', 'seat', smooth=True)
        k.add(tube([seat + V(sx * .16, .37, -.08), seat + V(sx * .235, .33, -.13), seat + V(sx * .235, .20, -.10)], .020, 6, 10), GOLD, 'metal', 'seat', smooth=True)
        P, O = k.loop((0, .16, .98), (0, 1, .12), 199 if sx < 0 else -21, 201 if sx < 0 else -19, 3, .02); k.buckle(P[1], O[1], (0, 0, 1), .052)
        q = lay([(sx * .29, -.70, 1.13), (sx * .295, -.75, 1.10), (sx * .29, -.80, 1.06)], 3, .024); k.buckle(q[0][1], q[1][1], (0, 1, .6), .045, emblem=True)
    k.layer = 'advanced'
    p, n = k.on_body((0, 3, 1.04), (0, -1, 0), .03); k.gem(p, n, (0, 0, 1), .085, '#b77df2')
    for sx in (-1, 1): k.gem(seat + V(sx * .195, .36, .0), (sx, .3, 0), (0, 0, 1), .034, '#b77df2', 'seat')
    k.gem(seat + V(0, -.345, .372), (0, .95, .31), (0, 0, 1), .034, '#b77df2', 'seat')
    k.layer = 'armor'
    for i, y in enumerate((.46, .56, .66, .76)):   # neck guard: plates that overlap like tiles
        for x in (-.15, 0, .15):
            p, n = k.on_body((x, y, 3), (0, -.25, -1)); k.add(plate(p + n * (.030 + .004 * (3 - i)), n + V(x, .1, .15), (0, -1, -.3), (.090, .095), .026, i, 6, 0, .5), '#8d7a86' if x else '#a58d92', 'metal', ['chest', 'neck1', 'neck2'])
            if not x: k.add(ball(p + n * .062, .016, 1), GOLD, 'metal', ['chest', 'neck1', 'neck2'])
    k.layer = 'bags'; skin_of(k, body)
    k.roll(seat + V(-.27, -.43, -.165), seat + V(.27, -.43, -.165), .068, '#7d8f72', 'body')
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.56, 1.03), (-sx, 0, 0), .004); k.bag(p, n, (0, 0, 1), (.21, .18, .11), bone='body', buckle=False)
    k.layer = 'decor'; trunk(k, inflate(fit, .014))
    for sx in (-1, 1):
        k.rein([seat + V(sx * .13, .40, .10), (sx * .31, .50, 1.51), (sx * .25, .86, 1.62), H(sx * .135, 1.20, 1.79)], .009, bone=['seat', 'chest', 'neck1', 'neck2', 'head'])
        s = seat + V(sx * .16, .40, .02); m = join([leaf(s, (sx * .6, .1 * a, -.9), (sx, 0, .3), .20, .055, .1, .1, .008, 4) for a in (-3, 0, 3)]); k.add(m, along(s, s + V(sx * .1, 0, -.18), (0, '#eac7a0'), (1, CORAL)), 'feather', 'seat')
    P, O = k.loop(V(0, .80, 1.66), (0, .75, .66), 150, 390, 30, .012); k.strap(P, O, .034, .010, bone='head')
