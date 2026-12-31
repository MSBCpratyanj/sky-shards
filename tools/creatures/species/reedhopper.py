from sculpt import *
import kit, sculpt

# angular scales as a painter sets them: flat strokes, soft lines, no net
PAINT['frog'] = dict(cell=.115, line=.055, thin=.035, lip=.15, tone=.12, warm=.06, fade=.10, relief=.0006, facet=.19, mottle=.13, stroke=.09, stretch=(1, 1, 1), fine=48, edge=.18, rough=.78, sky=.20, bump=.0006, jag=.006)
PAINT['pouch'] = dict(PAINT['frog'], cell=.15, line=.02, tone=.13, lip=.20, fade=0, facet=.22)
for _k in ('frog', 'pouch'): kit.PAINTED[_k] = sculpt._painted(_k)

GREEN, DEEP, LIGHT, SAND, SAND2, TOE, SPOT = '#53907d', '#265c60', '#90bda2', '#e9cdb0', '#cca58e', '#f2b09a', '#8df5dc'
WINE, FLAP, LEATHER = '#6e3c4c', '#5c4450', '#553a3c'

T_ = rot('x', 12); HC = V(0, .70, 1.23)
def H(*p): return HC + T_ @ (V(*p) - HC)      # the head looks up a little

def bigeye(k, at, out, q, iris=('#dd8a5c', '#f8cfa4'), rim='#3a3f45', lid=GREEN, pupil=.83, bone='eye_l', head='head'):
    """Large round eye with a coloured ring, a dark edge and a heavy lid above."""
    o = unit(out); fr = frame(at, o, (0, 0, 1)); kw = dict(mirror=True); up = fr[:3, 1]
    k.add(ring((0, 0, -q * .02), (0, 0, 1), q * 1.02, q * .10, 22, 6).at(fr), rim, 'hide', bone, smooth=True, **kw)
    k.add(orb((0, 0, 0), (q, q, q * .62), 22, 13).at(fr), lambda v, n: mix(iris[1], iris[0], smooth(-.35, .75, ((v - V(at)) @ up) / q + .25 * ((v - V(at)) @ fr[:3, 0]) / q)), 'eye', bone, glow=.05, **kw)
    k.add(orb((0, 0, q * .10), (q * pupil, q * pupil, q * .60), 20, 13).at(fr), lambda v, n: mix('#0c0b11', '#3a3f55', .5 * smooth(.1, -.9, ((v - V(at)) @ up) / q)), 'eye', bone, **kw)
    for x, y, w, g, c in ((-.10, .34, .15, .55, '#f8fbff'), (.26, -.26, .07, .15, '#7f8cab')):
        z = q * .10 + q * .60 * math.sqrt(1 - (x * x + y * y) / pupil ** 2); k.add(orb((q * x, q * y, z), (q * w, q * w * .85, q * .035), 10, 5).at(fr), c, 'eye', bone, glow=g, **kw)
    a = [V(at) + (fr[:3, 0] * math.cos(t) + up * math.sin(t)) * q * 1.12 + o * q * .02 for t in np.radians(np.linspace(-28, 208, 11))]
    k.add(tube(a, [q * w for w in (.05, .10, .135, .16, .175, .18, .175, .16, .135, .10, .05)], 8, 24), lid, 'smooth', head, mirror=True, smooth=True)

def sharp(m, start=.50):
    """The arch of a plume runs out towards its tip, so that it ends in a point."""
    t, c = m.q[:, 0], m.q[:, 1] * 2 - 1; rows = np.unique(np.round(t, 4)); ends = lambda r: [m.v[(np.abs(t - r) < 1e-3) & (c * e > .99)].mean(0) for e in (-1, 1)]
    s = unit(np.subtract(*ends(rows[len(rows) // 2]))); o = m.v.copy()
    for r in rows[rows > start]:
        k_ = np.abs(t - r) < 1e-3; mid = np.mean(ends(r), axis=0); d = m.v[k_] - mid; o[k_] = m.v[k_] - (d - np.outer(d @ s, s)) * smooth(start, 1, r) * .92
    m.v = o; return m

def build(k):
    k.texture = 2048; k.warm = True; k.green = 1
    k.guide = dict(size=(720, 660), turn=36, high=8, at=(0, -.12, .80), wide=3.62, lens=110)
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.25, .87), 'root', (0, .15, .93)); k.bone('chest', (0, .22, .95), 'body', (0, .45, 1.05))
    k.bone('head', (0, .50, 1.15), 'chest', (0, 1.0, 1.31)); k.bone('jaw', (0, .62, 1.13), 'head', (0, 1.10, 1.17)); k.bone('eye_l', (-.34, .80, 1.50), 'head')
    L1 = [V(-.31, .42, .85), V(-.58, .22, .58), V(-.54, .56, .14)]; L2 = [V(-.28, -.60, .93), V(-.60, -.16, .63), V(-.64, -.64, .17)]
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], L1 + [V(-.57, .84, .05)], 'chest'); k.chain(['leg2_l_a', 'leg2_l_b', 'leg2_l_c'], L2 + [V(-.68, -.30, .05)], 'body')

    # One plump skin -------------------------------------------------------
    c, FIT = Clay(.018), Clay(.03)
    for q in (c, FIT):
        q.ball((0, -.02, 0.930), (.435, .60, .395)); q.ball((0, .40, 0.970), (.435, .42, .42), .14); q.ball((0, .74, 1.050), (.385, .34, .30), .14); q.ball((0, -.56, 0.910), (.335, .38, .30), .12)
        q.ball(H(0, .70, 1.310), (.415, .38, .235), .10, turn=T_)
        if q is c:
            q.ball(H(0, .94, 1.275), (.36, .28, .180), .08, turn=T_); q.ball(H(0, 1.09, 1.285), (.25, .16, .125), .07, turn=T_); q.ball(H(0, .92, 1.130), (.37, .30, .19), .08, turn=T_)
            q.ball(H(-.280, .70, 1.480), (.170, .195, .170), .05); q.limb([H(-.09, 1.12, 1.350), H(-.20, 1.00, 1.375)], [.05, .06], .06)
            a, b, e = L1; q.limb([a, (a + b) / 2 + V(-.02, .02, .04), b, (b + e) / 2 + V(-.02, .01, 0), e], [.168, .158, .132, .102, .084], .055, 'leg', count=12)
            a, b, e = L2; q.ball((-.46, -.46, .93), (.205, .335, .265), .06, turn=('x', 32), tag='leg'); q.limb([(-.42, -.60, .99), (-.55, -.34, .80), b], [.215, .210, .150], .05, 'leg'); q.limb([b, (-.625, -.42, .53), (-.645, -.70, .45)], [.146, .122, .088], .04, 'leg'); q.limb([(-.645, -.71, .45), (-.645, -.68, .29), (-.64, -.60, .12)], [.090, .080, .080], .03, 'leg')
            for s, turn, toes in ((V(-.545, .62, .075), 10, ((-52, .30), (-8, .37), (32, .34), (78, .22))), (V(-.645, -.52, .075), 8, ((-46, .34), (-6, .44), (32, .40), (74, .24)))):
                q.ball(s, (.095, .125, .058), .05, tag='foot')
                for a_, L in toes:
                    w = rot('z', a_ + turn) @ V(0, 1, 0); t = s + w * L; t[2] = .060
                    q.limb([s + w * .05, s + w * L * .55 + V(0, 0, .014), t], [.062, .048, .044], .022, 'foot', count=5); q.ball(t, (.078, .092, .062), .016, turn=rot('z', a_ + turn), tag='foot')
    c.floor(0, .02)
    body = c.mesh(13500); fit = FIT.mesh(2600)
    def upper(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]; leg = smooth(.07, .0, c.near('leg', v)); back = smooth(-.3, .5, n[:, 2]) * smooth(.62, .36, y) * (1 - leg)
        a = mix(GREEN, DEEP, np.clip(.95 * back + .35 * leg * smooth(.2, -.8, n[:, 2]), 0, 1)); a = mix(a, LIGHT, .50 * smooth(.75, 1.2, y) * smooth(.1, .9, n[:, 2]) + .52 * leg * smooth(.0, .9, n[:, 2]))
        foot = np.maximum(smooth(.27, .10, z) * smooth(.40, .48, x) * .8, smooth(.07, .015, c.near('foot', v)) * smooth(.26, .12, z)); return mix(a, mix(TOE, '#e0a392', smooth(.0, -.9, n[:, 2])), foot)
    lower = lambda v, n: mix(mix(SAND, SAND2, .55 * smooth(1.0, .60, v[:, 2])), '#ecd4b8', smooth(1.05, 1.32, v[:, 2]))
    LIP = 1.255
    def under(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]; l = (v - HC) @ T_ + HC; lip = LIP - .065 * smooth(.08, .34, x) - .02 * smooth(.95, .6, l[:, 1])
        h = np.interp(y, [-1.0, -.6, -.2, .15, .35, .48, .60], [.5, .68, .74, .80, .91, 1.05, 1.17]); d = np.where(l[:, 1] > .60, lip - l[:, 2], h - z); d = np.where(y < -.95, -1, d)
        return np.minimum(d, np.minimum(c.near('leg', v) - .030, c.near('foot', v) - .06))
    k.add(body, upper, 'frog', ['body', 'chest', 'head'] + [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc'], fit=True, smooth=True, over=(lower, under, .012)); skin_of(k, body)

    # Face ------------------------------------------------------------------
    o = unit(V(-.80, .58, .10)); p = H(-.280, .70, 1.475) + o * .102; k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1); bigeye(k, p, o, .150, ('#dc9270', '#f6d0a8'), '#8c3f45', '#4f9079')
    way = lambda a: V(math.sin(math.radians(a)), math.cos(math.radians(a)), 0); pts = []
    for a in np.linspace(-96, 96, 25):
        d = way(a); q = V(0, .72, 0) + d * 2; z = LIP - .065 * smooth(13, 56, abs(a)) - .012 * smooth(60, 96, abs(a)); pts.append((HC + T_ @ (V(q[0], q[1], z) - HC), T_ @ -d))
    line(k, pts, .0100, '#4a4540', rings=44)
    p, n = k.on_body(H(-.085, 3, 1.350), T_ @ V(0, -1, 0)); k.add(orb((0, 0, 0), (.026, .015, .010), 9, 5).at(frame(p, n, (.4, 0, 1))), '#1e4543', 'hide', 'head', mirror=True, smooth=True)
    p, n = k.on_body((-2, .70, 1.150), (1, 0, 0)); n = unit(V(-1, .24, .02))                    # coral cheek pouches
    k.add(orb((0, 0, 0), (.215, .185, .150), 24, 15).at(frame(V(p[0] + .030, .70, 1.150), n, (0, .25, 1))), lambda v, n: mix('#d9606a', '#f28f84', smooth(-.7, .8, n[:, 2])), 'pouch', 'head', mirror=True, smooth=True)

    # Shining spots -----------------------------------------------------------
    r = np.random.default_rng(5)
    for y, up, s in ((.26, 58, .066), (.05, 40, .034), (.14, 40, .058), (-.02, 62, .078), (-.10, 36, .040), (-.22, 60, .060), (-.22, 32, .046), (.28, 34, .030), (-.06, 24, .026), (.16, 72, .040)):
        u = math.radians(up); d = V(-math.cos(u), 0, math.sin(u)); p, n = k.on_body(V(0, y, .92) + d * 2, -d); m = orb((0, 0, 0), (s, s * r.uniform(.70, .9), .009), 12, 5).at(frame(p, n, (.25, -1, .3)))
        k.add(hug(k, m, p, n, .002, .1), SPOT, 'glow', ['body', 'chest'], glow=.24, mirror=True, smooth=True)

    # Mane of long reed leaves --------------------------------------------------
    REED = (.16, .50, .80, .97, 1.0, .88, .64, .34, .02)
    def blade(b, w, L, W, curl, bone, gold=1.0, up=None, group=None, twist=0):
        sag = curl * .95; L *= 1.36; W *= .70; w = unit(unit(w) + V(0, 0, sag * 1.15)); curl *= .25; up = V(0, .5, 1) if up is None else V(up); m = sharp(plume(b, w, up, L, W, REED, -.10, curl, 12, 4, .02, .10, twist)); m2 = M(m.v - unit(up - w * (up @ w)) * .010, [q[::-1] for q in m.f]); m2.t, m2.q = m.t, m.q; m = m + m2; m.v[:, 2] -= sag * L * m.t ** 2.1; t, q = m.t, np.abs(m.q[:, 1] * 2 - 1)
        a = mix(mix('#1f5a48', '#4f8f5b', smooth(.02, .50, t)), '#93b06a', .8 * smooth(.35, .62, t) * gold); a = mix(a, '#e6bd68', smooth(.50, .88, t + .10 * q) * gold); k.add(m, a * (1 - .10 * (1 - q))[:, None], 'leaf2', bone, smooth=60, group=group)
    leaves = ((V(-.02, -.56, 1.12), V(-.05, -.90, .62), 1.22, .46, .56, (-.75, .2, .7)), (V(-.12, -.46, 1.13), V(-.36, -.92, .62), 1.26, .44, .58, (-.75, .2, .8)), (V(.12, -.46, 1.13), V(.36, -.92, .62), 1.26, .44, .58, (.75, .2, .8)),
              (V(-.17, -.52, 1.09), V(-.62, -.86, .22), 1.00, .38, .46, (-.7, .1, .8)), (V(.17, -.52, 1.09), V(.62, -.86, .22), 1.00, .38, .46, (.7, .1, .8)))
    for i, (b, w, L, W, curl, face) in enumerate(leaves): name = 'crest%d' % (i + 1); k.bone(name, b, 'body', b + unit(w) * L * .8); blade(b, w, L, W, curl, name, 1.0 if i < 3 else .45, face)
    for sx in (-1, 1):
        blade(V(sx * .07, -.52, 1.14), V(sx * .22, -.88, .52), .84, .33, .36, 'crest1', .1, (sx * .8, .2, .8)); blade(V(sx * .15, -.50, 1.11), V(sx * .62, -.80, .46), .76, .30, .36, 'crest2' if sx < 0 else 'crest3', .15, (sx * .7, .1, .8))
        blade(V(sx * .10, .20, 1.29), V(sx * .22, -.18, .95), .54, .25, .12, 'body', .1, (sx * .8, .7, .2), 'bare'); blade(V(sx * .05, .04, 1.30), V(sx * .14, -.60, .88), 1.05, .38, .50, 'body', .9, (sx * .8, .3, .5), 'bare'); blade(V(sx * .16, -.12, 1.26), V(sx * .50, -.82, .52), .80, .32, .38, 'body', .1, (sx * .7, .2, .8), 'bare')
    for i in range(12):
        a = 2 * math.pi * i / 12; p, n = k.on_body((math.sin(a) * .20, -.46 + .10 * math.cos(a), 3), (0, 0, -1)); blade(p - n * .02, V(math.sin(a) * .9, math.cos(a) * .5 - .55, .55), .26, .12, .25, 'body', 0)

    # Saddle on springs ------------------------------------------------------
    k._bvh = None; trunk(k, inflate(fit, .012))
    seat = V(0, -.08, 1.46)
    k.sockets(seat, seat + V(-.17, .42, .27), (-.50, .05, .86), 'body', H(0, 1.37, 1.21), 'head', (0, .74, 1.86))
    k.layer = 'saddle'
    k.seat(seat, .56, .44, .34, color=WINE, shell='#46292f', rim=GOLD, rim_kind='metal', panel=WINE, emblem=None, caps=GOLD, sag=.07)
    ys, angles = np.linspace(.22, -.40, 6), np.linspace(140, 40, 9); at = np.linspace(0, 354, 60); rows = [k.loop((0, y, .85), (0, 1, 0), 0, 354, 60, .016)[0] for y in ys]     # leather pad on the back
    pad = [np.array([np.interp(a, at, P[:, c]) for c in range(3)]) for P in rows for a in angles]; n = len(angles); v = pad + [p + V(0, 0, .022) for p in pad]
    f = [(i * n + j, i * n + n + j, i * n + n + j + 1, i * n + j + 1) for i in range(5) for j in range(n - 1)]; f = f + [tuple(a + 6 * n for a in q[::-1]) for q in f]
    rim = [i * n for i in range(6)] + [5 * n + j for j in range(1, n)] + [i * n + n - 1 for i in range(4, -1, -1)] + [j for j in range(n - 2, 0, -1)]
    k.add(M(v, f), '#4a2f36', 'leather', 'skin', smooth=True); k.add(tube([v[i] + V(0, 0, .012) for i in rim + [0]], .016, 5, 44), GOLD, 'metal', 'skin', smooth=True)
    for sx in (-1, 1):
        for y in (.13, -.30):                                                      # coil springs
            p, nn = k.on_body((sx * .19, y, 3), (0, 0, -1), .03); z1 = seat[2] - .085; turns = 3
            k.add(tube([(sx * .19 + .047 * math.cos(a), y + .047 * math.sin(a), p[2] + (z1 - p[2]) * a / (turns * 2 * math.pi)) for a in np.linspace(0, turns * 2 * math.pi, 25)], .0115, 4, 28), '#d9b45c', 'metal', 'seat', smooth=True)
            k.add(tube([(sx * .19, y, p[2] - .02), (sx * .19, y, z1)], .020, 6, 2), IRON, 'metal', 'seat', smooth=True); k.add(tube([(sx * .19, y, p[2] - .03), (sx * .19, y, p[2] + .012)], .066, 9, 2), GOLD, 'metal', 'body')
        _flap(k, (0, -.08, .85), sx, 48, 88, .17, FLAP)
        k.strap([(sx * .20, .30, 1.30), (sx * .27, .335, 1.26), (sx * .35, .345, 1.18)], V(sx, 0, .4), .05, .012, bone='body')
    k.handle(seat + V(-.165, .33, -.09), seat + V(.165, .33, -.09), .43, (0, .14, 1), .028, grip='#7d4f3c')
    k.girth((0, .07, .85), (0, 1, 0), 60, 480, .080, .008, 32)
    k.stirrup((-.485, .05, 1.03), .14, 'body', size=.064); k.stirrup((.485, .05, 1.03), .14, 'body', side=1, size=.064)
    for sx in (-1, 1):
        P, O = _lay(k, [(sx * .24, .16, 1.23), (sx * .40, .30, 1.15), (sx * .46, .46, 0.99), (sx * .36, .80, 0.85), (sx * .16, .98, 0.81), (0, 1.00, 0.80)], 14); k.strap(P, O, .080)
        k.buckle(P[5] + O[5] * .014, O[5], P[6] - P[4], .056)
        P, O = _lay(k, [(sx * .44, .40, 1.01), (sx * .46, .24, 0.91), (sx * .42, .10, 0.81)], 7); k.strap(P, O, .060)
        P, O = _lay(k, [(sx * .20, -.38, 1.17), (sx * .40, -.62, 1.15), (sx * .34, -.86, 0.97), (0, -1.05, 0.81)], 10, .012); k.strap(P, O, .070)     # around the rump
    q = [k.on_body(V(0, .45, .97) + V(0, math.cos(math.radians(a)), math.sin(math.radians(a))) * 2, -V(0, math.cos(math.radians(a)), math.sin(math.radians(a))), .010) for a in np.linspace(-18, -90, 12)] + [k.on_body((0, y, -1), (0, 0, 1), .010) for y in np.linspace(.36, .06, 4)]
    k.strap([a for a, _ in q], [b for _, b in q], .070)

    k.layer = 'reinforced'
    for sx in (-1, 1):
        k.add(tube([seat + V(sx * .165, .33, -.09), seat + V(sx * .235, .29, -.12), seat + V(sx * .252, .05, -.11), seat + V(sx * .235, -.26, -.05)], .019, 5, 14), GOLD, 'metal', 'seat', smooth=True)
        for i in range(4): k.add(ring((sx * .492, .05, 1.005 - i * .024), (0, 0, 1), .028, .010, 8, 4), GOLD, 'metal', 'body', smooth=True)
        P, O = _lay(k, [(sx * .4, -.08, 1.07), (sx * .4, -.08, 1.02), (sx * .4, -.08, 0.97)], 3, .026); k.leaves(P[1], O[1], (0, 0, 1), .105, 'skin', '#a7d9a8')
        for z in (.16, .30): k.add(ring(seat + V(sx * .160, .33 + z * .14, z - .09 + .02), (0, .14, 1), .040, .012, 9, 5), GOLD, 'metal', 'seat', smooth=True)
    P, O = _lay(k, [(-.05, 1.0, 0.81), (0, 1.0, 0.81), (.05, 1.0, 0.81)], 3, .018); g, gn = P[1], O[1]
    k.add(slab([(x * .085, y * .115) for x, y in ((0, 1), (.75, .6), (.85, 0), (.75, -.6), (0, -1), (-.75, -.6), (-.85, 0), (-.75, .6))], .018, .006).at(frame(g, gn, (0, 0, 1))), GOLD, 'metal', 'skin')
    k.layer = 'advanced'
    k.gem(g + gn * .018, gn, (0, 0, 1), .058, '#5feee0')
    for sx in (-1, 1): k.gem(seat + V(sx * .20, .33, -.02), (sx, .4, 0), (0, 0, 1), .034, '#5feee0', 'seat')
    k.gem(seat + V(0, -.345, .372), (0, .95, .31), (0, 0, 1), .034, '#5feee0', 'seat')
    k.layer = 'armor'; skin_of(k, body)
    for sx in (-1, 1):                                                              # plates over the thighs
        for i, (x, y, z) in enumerate(((.54, -.70, 1.09), (.64, -.56, 1.07), (.72, -.42, .99))):
            p, n_ = _lay(k, [(sx * x, y - .01, z), (sx * x, y, z), (sx * x, y + .01, z)], 3, .004 + .010 * i); k.add(plate(p[1], n_[1] + V(0, -.12, .1), (0, 1, -.55), (.125, .125), .028, i, 6, 0, .5), '#6f8a86', 'metal', ['leg2_%s_a' % ('l' if sx < 0 else 'r')]); k.add(ball(p[1] + n_[1] * .030, .016, 1), GOLD, 'metal', ['leg2_%s_a' % ('l' if sx < 0 else 'r')])
    for x in (-.13, .13):
        p, n_ = k.on_body((x, .40, 3), (0, 0, -1)); k.add(plate(p + n_ * .014, n_ + V(x, -.1, .2), (x, -1, 0), (.125, .11), .028, 9, 6, 0, .5), '#6f8a86', 'metal', ['chest', 'head'])
    k.layer = 'bags'
    k.roll(seat + V(-.24, -.42, -.195), seat + V(.24, -.42, -.195), .058, '#a5895c', 'body')
    for sx in (-1, 1):
        k.bag(seat + V(sx * .245, -.17, -.12), (sx, 0, .15), (0, 0, 1), (.20, .17, .10), bone='body', buckle=False)
    k.layer = 'decor'
    for sx in (-1, 1): k.rein([seat + V(sx * .165, .37, .16), (sx * .38, .42, 1.46), (sx * .47, .66, 1.375), (sx * .42, .88, 1.27)], .009, bone=['seat', 'chest', 'head'])
    k.lantern(seat + V(-.225, .36, .06), .046, '#c8ffe8', 'seat', hook=.05)
    for sx in (-1, 1):
        for a in (-.5, 0, .5): m = leaf(seat + V(sx * .20, -.30, .20), unit(V(sx * .7, -.4, .5 + a)), (0, 0, 1), .17, .045, .3, .2, .008, 3); k.add(m, mix('#5fa35c', '#f0c767', m.t), 'leaf', 'seat')

def _lay(k, points, n, lift=.010):
    """Path on the body near the given points: (points, normals), softly evened out."""
    q = [k._fit().find_nearest(Vector(tuple(p))) for p in curve([V(p) for p in points], n)]; O = np.array([tuple(h[1]) for h in q]); P = np.array([tuple(h[0]) for h in q])
    for _ in range(3): O[1:-1] = (O[:-2] + O[1:-1] * 2 + O[2:]) / 4
    P[1:-1] = (P[:-2] + P[1:-1] * 2 + P[2:]) / 4
    O /= np.linalg.norm(O, axis=1)[:, None]; return P + O * lift, O

def _flap(k, center, sx, a, b, half, color):
    """Leather flap with a gold edge, lying on the flank, narrower below."""
    P, O = k.loop(center, (0, 1, 0), 90 - sx * a, 90 - sx * b, 6, .016); cols = np.linspace(-1, 1, 7); w = lambda i: half * (1, 1, .97, .85, .60, .28)[i]
    v = [p + V(0, y * w(i), 0) + o * .014 for i, (p, o) in enumerate(zip(P, O)) for y in cols] + [p + V(0, y * w(i), 0) - o * .010 for i, (p, o) in enumerate(zip(P, O)) for y in cols]
    f = [(i * 7 + j, i * 7 + j + 1, i * 7 + j + 8, i * 7 + j + 7) for i in range(5) for j in range(6)]; f += [tuple(q + 42 for q in g[::-1]) for g in f]
    k.add(M(v, f if sx < 0 else [q[::-1] for q in f]), color, 'leather', 'skin', smooth=True)
    k.add(tube([v[i * 7] for i in range(6)] + [v[35 + j] for j in range(1, 7)] + [v[i * 7 + 6] for i in range(4, -1, -1)], .013, 5, 22), GOLD, 'metal', 'skin', smooth=True)
