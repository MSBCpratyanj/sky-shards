from sculpt import *
import kit, sculpt

# angular scales as a painter sets them: flat strokes, soft lines, no net
PAINT['gecko'] = dict(cell=.125, line=.09, thin=.035, lip=.22, tone=.14, warm=.06, fade=.10, relief=.0008, facet=.19, mottle=.13, stroke=.09, stretch=(1, 1, 1), fine=48, edge=.18, rough=.78, sky=.20, bump=.0006, jag=.006)
PAINT['prism'] = dict(PAINT['gem'], edge=.5, line=-.10, tone=.10, facet=.06)
for _k in ('gecko', 'prism'): kit.PAINTED[_k] = sculpt._painted(_k)

TEAL, DEEP, LIGHT, SAND, SAND2, LILAC, TOE, SPOT = '#4b918b', '#266870', '#8cbdac', '#e6c7ab', '#cfa690', '#ab93cd', '#f0d0b2', '#8ab3b2'
PLUM, LEATHER, FLAP = '#5e3c49', '#553a3c', '#7b5563'

T_ = rot('x', 13); HC = V(0, .90, 1.10)
def H(*p): return HC + T_ @ (V(*p) - HC)      # the head looks up a little

def patch(k, p, n, size, color, bone, seed=0, sides=7, kind='smooth', lift=.004, mirror=False):
    """Angular pale scale that lies on the skin. size = half (across, along)."""
    r = np.random.default_rng(seed); fr = frame(p, n, (0, 1, .1)); v, f = [(0, 0, .007)], []; S = sides
    for q, h in ((.55, .007), (.93, .005), (1.0, -.006)):
        r = np.random.default_rng(seed)
        for i in range(S):
            a = 2 * math.pi * (i + r.uniform(-.18, .18)) / S; w = r.uniform(.9, 1.08); v.append((math.cos(a) * size[0] * w * q, math.sin(a) * size[1] * w * q, h))
    f = [(0, 1 + i, 1 + (i + 1) % S) for i in range(S)] + [(1 + j * S + i, 1 + j * S + S + i, 1 + j * S + S + (i + 1) % S, 1 + j * S + (i + 1) % S) for j in range(2) for i in range(S)]
    k.add(hug(k, M(v, f).at(fr), p, n, lift, .12), color, kind, bone, smooth=40, mirror=mirror)

def bigeye(k, at, out, q, iris=('#dd8a5c', '#f8cfa4'), rim='#3a3f45', lid=TEAL, pupil=.83, bone='eye_l', head='head'):
    """Large round eye with a coloured ring, a dark edge and a heavy lid above."""
    o = unit(out); fr = frame(at, o, (0, 0, 1)); kw = dict(mirror=True); up = fr[:3, 1]
    k.add(ring((0, 0, -q * .02), (0, 0, 1), q * 1.02, q * .10, 22, 6).at(fr), rim, 'hide', bone, smooth=True, **kw)
    k.add(orb((0, 0, 0), (q, q, q * .62), 22, 13).at(fr), lambda v, n: mix(iris[1], iris[0], smooth(-.35, .75, ((v - V(at)) @ up) / q + .25 * ((v - V(at)) @ fr[:3, 0]) / q)), 'eye', bone, glow=.05, **kw)
    k.add(orb((0, 0, q * .10), (q * pupil, q * pupil, q * .60), 20, 13).at(fr), lambda v, n: mix('#0c0b11', '#3a3f55', .5 * smooth(.1, -.9, ((v - V(at)) @ up) / q)), 'eye', bone, **kw)
    for x, y, w, g, c in ((-.10, .34, .15, .55, '#f8fbff'), (.26, -.26, .07, .15, '#7f8cab')):
        z = q * .10 + q * .60 * math.sqrt(1 - (x * x + y * y) / pupil ** 2); k.add(orb((q * x, q * y, z), (q * w, q * w * .85, q * .035), 10, 5).at(fr), c, 'eye', bone, glow=g, **kw)
    a = [V(at) + (fr[:3, 0] * math.cos(t) + up * math.sin(t)) * q * 1.12 + o * q * .02 for t in np.radians(np.linspace(-28, 208, 11))]
    k.add(tube(a, [q * w for w in (.05, .10, .135, .16, .175, .18, .175, .16, .135, .10, .05)], 8, 24), lid, 'smooth', head, mirror=True, smooth=True)

def build(k):
    k.texture = 2048; k.warm = True; k.green = 1
    k.guide = dict(size=(720, 598), turn=36, high=9, at=(0, -.20, .98), wide=3.95, lens=110)
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.25, .62), 'root', (0, .15, .66)); k.bone('chest', (0, .22, .68), 'body', (0, .45, .76))
    k.bone('neck1', (0, .56, .84), 'chest'); k.bone('head', (0, .78, 1.06), 'neck1', H(0, 1.30, 1.20)); k.bone('jaw', H(0, .88, 1.08), 'head', H(0, 1.35, 1.10))
    k.bone('eye_l', (-.34, 1.02, 1.38), 'head')
    TAIL = [V(0, -.72, .64), V(0, -1.08, .56), V(0, -1.44, .57), V(0, -1.74, .74), V(0, -1.88, 1.00), V(0, -1.89, 1.26)]
    k.chain(['tail%d' % i for i in range(1, 6)], TAIL, 'body')
    L1 = [V(-.24, .42, .72), V(-.57, .28, .62), V(-.64, .54, .13)]; L2 = [V(-.20, -.57, .66), V(-.56, -.46, .64), V(-.66, -.74, .13)]
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], L1 + [V(-.68, .76, .05)], 'chest'); k.chain(['leg2_l_a', 'leg2_l_b', 'leg2_l_c'], L2 + [V(-.72, -.54, .05)], 'body')

    # Body, head, legs and toes: one skin ------------------------------------
    c, FIT = Clay(.018), Clay(.03)
    for q in (c, FIT):
        q.ball((0, -.12, .66), (.315, .62, .285)); q.ball((0, .36, .73), (.325, .38, .30), .12); q.ball((0, -.56, .66), (.25, .36, .235), .12)
        q.limb([(0, .46, .82), (0, .68, .98), (0, .86, 1.12)], [.285, .275, .27], .12, 'neck')
        q.limb([(0, -.55, .65)] + TAIL, [.215, .195, .165, .145, .125, .100, .060], .10, 'tail', count=20)
        if q is c:
            q.ball(H(0, .98, 1.19), (.395, .37, .245), .08, turn=T_, tag='head'); q.ball(H(0, 1.20, 1.175), (.345, .31, .195), .08, turn=T_, tag='head'); q.ball(H(0, 1.385, 1.190), (.225, .16, .135), .07, turn=T_, tag='head')
            q.ball(H(-.265, .95, 1.09), (.165, .22, .145), .07); q.ball(H(0, 1.10, 1.06), (.31, .33, .15), .08, turn=T_); q.ball(H(-.255, .975, 1.365), (.170, .205, .185), .05, tag='brow'); q.limb([H(-.08, 1.40, 1.250), H(-.17, 1.24, 1.275)], [.05, .06], .06)
            for a, b, e, r in ((*L1, (.158, .150, .124, .096, .082)), (*L2, (.205, .180, .130, .098, .082))):
                q.limb([a, (a + b) / 2 + V(0, 0, .05), b, (b + e) / 2 + V(-.01, 0, 0), e], r, .055, 'leg', count=12)
                turn = 12 if e[1] > 0 else 26; s = e + V(-.01, .06, -.055); q.ball(s, (.085, .095, .055), .045, tag='foot')
                for a_, L in ((-76, .27), (-36, .33), (2, .35), (40, .33), (78, .28)):
                    w = rot('z', a_ + turn) @ V(0, 1, 0); t = s + w * L; t[2] = .052
                    q.limb([s + w * .05, s + w * L * .55 + V(0, 0, .012), t], [.050, .036, .034], .018, 'foot', count=5); q.ball(t, (.070, .080, .054), .014, turn=rot('z', a_ + turn), tag='foot')
    for d in ((-.09, .03), (.0, -.09), (0, .10)): c.limb([TAIL[-1] + V(d[0] * .5, d[1] * .5, -.12), TAIL[-1] + V(d[0], d[1], .02), TAIL[-1] + V(d[0] * 1.2, d[1] * 1.2, .13)], [.055, .045, .008], .02)
    c.floor(0, .02)
    body = c.mesh(13500); fit = FIT.mesh(2600)
    def upper(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]; back = smooth(.1, .95, n[:, 2]) * smooth(.86, .66, y); leg = smooth(.06, .0, c.near('leg', v))
        a = mix(TEAL, DEEP, np.clip(back * .75 * (1 - .75 * leg) + .55 * smooth(-.7, -1.6, y) + .20 * smooth(.7, -.4, y), 0, 1)); a = mix(a, LIGHT, .55 * smooth(1.0, 1.4, y) * smooth(-.1, .9, n[:, 2]) + .55 * leg * smooth(.2, .9, n[:, 2]))
        a = mix(a, LILAC, .60 * smooth(.95, .82, y) * smooth(.50, .66, y) * smooth(.25, .7, n[:, 2]) * smooth(.34, .16, x))
        a = mix(a, LILAC, .45 * smooth(-.6, -1.1, y) * smooth(.45, .85, n[:, 2] + .9 * smooth(-1.6, -1.85, y) * -n[:, 1]))
        foot = np.maximum(smooth(.34, .13, z) * smooth(.42, .5, x), smooth(.07, .015, c.near('foot', v)) * smooth(.24, .12, z)); return mix(a, mix(TOE, '#dcae90', smooth(.0, -.9, n[:, 2])), foot)
    lower = lambda v, n: mix(mix(SAND, SAND2, .8 * smooth(.62, .40, v[:, 2]) * smooth(.9, .4, v[:, 1])), '#ecd4b6', smooth(.9, 1.2, v[:, 2]))
    def under(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]; l = (v - HC) @ T_ + HC; lip = 1.140 - .030 * smooth(.05, .30, x) + .045 * smooth(.98, .84, l[:, 1])       # along the mouth, then down the neck
        h = np.interp(y, [-1.9, -1.62, -1.3, -1.0, -.6, -.2, .2, .40, .52, .66, .80, .90], [.5, .58, .475, .47, .50, .55, .58, .66, .78, .93, 1.08, 1.12])
        d = np.where(l[:, 1] > .92, lip - l[:, 2], h - z); d = np.where(y < -1.62, -1, d); return np.minimum(d, np.where((y < .70) | (z < .3), np.minimum(c.near('leg', v) - .030, c.near('foot', v) - .06), 1))
    tails = ['tail%d' % i for i in range(1, 6)]
    k.add(body, upper, 'gecko', ['body', 'chest', 'neck1', 'head'] + tails + [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc'], fit=True, smooth=True, over=(lower, under, .012)); skin_of(k, body)

    # Face ------------------------------------------------------------------
    o = unit(V(-.80, .58, .12)); p = H(-.255, .975, 1.360) + o * .115; k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1); bigeye(k, p, o, .150)
    way = lambda a: V(math.sin(math.radians(a)), math.cos(math.radians(a)), 0)
    pts = []
    for a in np.linspace(-112, 112, 25):
        d = way(a); q = V(0, .98, 0) + d * 2; z = 1.140 + .045 * smooth(70, 112, abs(a)) - .030 * smooth(12, 50, abs(a)); s = HC + T_ @ (V(q[0], q[1], z) - HC); pts.append((s, T_ @ -d))
    line(k, pts, .0095, '#3b4a46', rings=44)
    p, n = k.on_body(H(-.085, 3, 1.235), T_ @ V(0, -1, 0)); k.add(orb((0, 0, 0), (.024, .015, .010), 9, 5).at(frame(p, n, (.4, 0, 1))), '#1c4447', 'hide', 'head', mirror=True, smooth=True)

    # Pale scales, lilac crest -------------------------------------------------
    soft = ['body', 'chest', 'neck1'] + tails
    for i, (y, up, s) in enumerate(((.44, 44, .062), (.27, 34, .080), (.16, 58, .088), (-.02, 34, .064), (-.10, 60, .090), (-.30, 40, .058), (-.36, 62, .070), (.40, 66, .050), (-.56, 52, .052))):
        u = math.radians(up); d = V(-math.cos(u), 0, math.sin(u)); p, n = k.on_body(V(0, y, .67) + d * 2, -d); patch(k, p, n, (s * .85, s * 1.1), SPOT, soft, i + 3, mirror=True)
    for i, y in enumerate((-.78, -.94, -1.10, -1.26, -1.42)):
        for x in (-.07, .07): p, n = k.on_body((x * (1 - .06 * i), y + .05 * (x > 0), 3), (0, 0, -1)); patch(k, p, n, (.050 - .003 * i, .062), '#a79ad0' if i % 2 else '#9fb9cd', tails + ['body'], i * 2 + int(x > 0) + 20)
    for i, z in enumerate((.74, .88, 1.02)): p, n = k.on_body((.03 * (-1) ** i, -3, z), (0, 1, 0)); patch(k, p, n, (.045, .055), '#a79ad0', tails, i + 40)
    for i, (y, h, L) in enumerate(((.55, .09, .15), (.42, .15, .19), (.23, .25, .29), (-.05, .24, .29), (-.29, .15, .22), (-.47, .10, .17), (-.61, .07, .14), (-.73, .05, .12))):
        p, n = k.on_body((0, y, 3), (0, 0, -1)); t = .036
        m = hull([(x * t, a * L, b * h) for x, a, b in ((-1, .52, -.40), (1, .52, -.40), (-1, -.50, -.40), (1, -.50, -.40), (-.62, .22, .34), (.62, .22, .34), (-.5, -.10, .68), (.5, -.10, .68), (-.55, -.52, .30), (.55, -.52, .30), (0, -.56, 1.0))], .007)
        k.add(m.at(frame(p, unit(n + V(0, 0, .5)), (0, 1, 0))), lambda v, n_, p=p, h=h: mix('#8f7bb4', '#d3b2dc', np.clip((v[:, 2] - p[2]) / h * 1.1, 0, 1)), 'horn2', soft, smooth=30, group='bare' if y > -.50 else None)

    # The prism ------------------------------------------------------------------
    end = TAIL[-1]
    for a, s, L, W in ((31, 0, 1.34, .60), (-4, 6, 1.18, .47), (58, -5, 1.10, .48), (90, 6, .76, .29), (-42, -4, .98, .44), (-6, 40, .62, .29), (-6, -40, .62, .29), (-26, 34, .52, .25), (-26, -34, .52, .25)):
        w = rot('y', s) @ V(0, math.sin(math.radians(a)), math.cos(math.radians(a))); side = unit(np.cross(w, V(1, 0, 0) if abs(s) < 10 else V(.8, .6 * np.sign(s), 0))); shard(k, end + w * .02, w, side, L * .95, W * .48, W * .17)

    # Climbing saddle ------------------------------------------------------
    k._bvh = None; trunk(k, inflate(fit, .012))
    seat = V(0, -.20, 1.05)
    k.sockets(seat, seat + V(-.17, .43, .22), (-.42, -.04, .47), 'body', H(0, 1.62, 1.12), 'head', (0, 1.0, 1.72))
    k.layer = 'saddle'
    k.seat(seat, .56, .44, .32, color=PLUM, shell='#46292f', rim=GOLD, rim_kind='metal', panel=PLUM, emblem='leaves', caps=None, sag=.07)
    k.add(hull([seat + V(x, y, z) for x, y, z in ((-.17, .27, -.12), (.17, .27, -.12), (-.17, -.27, -.12), (.17, -.27, -.12), (-.14, .24, -.22), (.14, .24, -.22), (-.14, -.25, -.22), (.14, -.25, -.22))], .02), '#46292f', 'leather', 'body')
    k.handle(seat + V(-.16, .37, -.08), seat + V(.16, .37, -.08), .27, (0, .12, 1), .026, grip='#8a5a3e')
    for sx in (-1, 1): _flap(k, (0, -.17, .60), sx, 26, 72, .20, FLAP)
    k.girth((0, .16, .61), (0, 1, 0), 60, 480, .080, .008, 32, buckles=(168, 12))
    k.girth((0, -.30, .60), (0, 1, 0), 60, 480, .075, .008, 32)
    k.stirrup((-.335, -.04, .70), .16, 'body', size=.062); k.stirrup((.335, -.04, .70), .16, 'body', side=1, size=.062)
    for sx in (-1, 1):  # breast collar
        P, O = _lay(k, [(sx * .15, .14, .98), (sx * .24, .36, 1.02), (sx * .31, .56, .96), (sx * .24, .72, .84), (sx * .05, .80, .75)], 16); k.strap(P, O, .078)
        k.buckle(P[4] + O[4] * .014, O[4], P[5] - P[3], .046)
    q = [k.on_body(V(0, .36, .80) + V(0, math.cos(math.radians(a)), math.sin(math.radians(a))) * 2, -V(0, math.cos(math.radians(a)), math.sin(math.radians(a))), .010) for a in np.linspace(-8, -90, 12)] + [k.on_body((0, y, -1), (0, 0, 1), .010) for y in np.linspace(.28, .14, 4)]
    k.strap([a for a, _ in q], [b for _, b in q], .075)

    k.layer = 'reinforced'
    for sx in (-1, 1):
        k.add(tube([seat + V(sx * .16, .37, -.08), seat + V(sx * .245, .33, -.12), seat + V(sx * .25, .16, -.10), seat + V(sx * .262, -.05, -.11), seat + V(sx * .24, -.27, -.05)], .018, 5, 14), GOLD, 'metal', 'seat', smooth=True)
        for i in range(3): k.add(ring((sx * .345, -.04, .655 - i * .026), (0, 0, 1), .026, .010, 8, 4), GOLD, 'metal', 'body', smooth=True)
        P, O = _lay(k, [(sx * .36, -.18, .80), (sx * .36, -.18, .74), (sx * .36, -.18, .70)], 3, .024); k.leaves(P[1], O[1], (0, 0, 1), .11, 'skin', '#a7d9bd')
    P, O = _lay(k, [(-.05, .87, .75), (0, .88, .75), (.05, .87, .75)], 3, .016); n = O[1]
    k.add(slab([(x * .095, y * .125) for x, y in ((0, 1), (.8, .55), (.8, -.55), (0, -1), (-.8, -.55), (-.8, .55))], .016, .005).at(frame(P[1], n, (0, 0, 1))), GOLD, 'metal', 'skin')
    k.layer = 'advanced'
    k.gem(P[1] + n * .016, n, (0, 0, 1), .058, '#b488f5')
    for sx in (-1, 1): k.gem(seat + V(sx * .20, .36, .0), (sx, .3, 0), (0, 0, 1), .034, '#b488f5', 'seat')
    k.crystals(seat + V(-.155, -.335, .13), (-.5, -.3, 1), .13, '#b06be0', 2, 'seat', .5); k.crystals(seat + V(.155, -.335, .13), (.5, -.3, 1), .13, '#b06be0', 2, 'seat', .5)
    k.layer = 'armor'
    for y in (.36, .48, .60, .72):
        for x in (-.16, 0, .16):
            p, n = k.on_body((x, y, 3), (0, 0, -1))
            if x: k.add(plate(p + n * .022, n + V(x, .1, .15), (x, -1, -.3), (.095, .092), .024, int(y * 100), 6, 0, .5), '#7f8a9a', 'metal', ['chest', 'neck1'])
    for sx in (-1, 1):
        for i, (y, z) in enumerate(((-.62, .92), (-.76, .86), (-.90, .80))):
            h = k._fit().find_nearest(Vector((sx * .22, y, z))); p, n = V(tuple(h[0])), V(tuple(h[1])); k.add(plate(p + n * .008, n, (0, -1, -.3), (.082, .095), .022, i, 6, 0, .5), '#7f8a9a', 'metal', ['body', 'tail1', 'tail2'])
    k.layer = 'bags'; skin_of(k, body)
    k.roll(seat + V(-.26, -.43, -.115), seat + V(.26, -.43, -.115), .062, '#8a9a6c', 'body')
    for sx in (-1, 1):
        h = k._fit().find_nearest(Vector((sx * .46, -.42, .92))); p, n = V(tuple(h[0])), unit(V(tuple(h[1])) * V(1, .3, 1)); p = p + n * .004; k.bag(p, n, (0, .1, 1), (.22, .19, .11), bone='body', buckle=False)
        k.buckle(p + n * .118 - V(0, 0, .01), n, (0, 0, 1), .024, GOLD, 'body')
    k.layer = 'decor'; trunk(k, inflate(fit, .012))
    P, O = k.loop((0, .64, .93), (0, .74, .67), 0, 351, 40, .014); k.strap(P, O, .040, .010, bone=['neck1', 'head', 'chest'], closed=True)
    for sx in (-1, 1):
        k.rein([seat + V(sx * .13, .40, .10), (sx * .26, .46, 1.12), (sx * .29, .66, 1.06)], .009, bone=['seat', 'chest', 'neck1'])
    k.lantern(seat + V(-.20, .40, .08), .045, '#e6c1ff', 'seat', hook=.05)

def _lay(k, points, n, lift=.010):
    """Path on the body near the given points: (points, normals), softly evened out."""
    q = [k._fit().find_nearest(Vector(tuple(p))) for p in curve([V(p) for p in points], n)]; O = np.array([tuple(h[1]) for h in q]); P = np.array([tuple(h[0]) for h in q])
    for _ in range(3): O[1:-1] = (O[:-2] + O[1:-1] * 2 + O[2:]) / 4
    P[1:-1] = (P[:-2] + P[1:-1] * 2 + P[2:]) / 4
    O /= np.linalg.norm(O, axis=1)[:, None]; return P + O * lift, O

def _flap(k, center, sx, a, b, half, color):
    """Leather flap with a gold edge, lying on the flank, narrower below."""
    P, O = k.loop(center, (0, 1, 0), 90 - sx * a, 90 - sx * b, 6, .014); cols = np.linspace(-1, 1, 7); w = lambda i: half * (1, 1, .97, .85, .60, .28)[i]
    v = [p + V(0, y * w(i), 0) + o * .014 for i, (p, o) in enumerate(zip(P, O)) for y in cols] + [p + V(0, y * w(i), 0) - o * .008 for i, (p, o) in enumerate(zip(P, O)) for y in cols]
    f = [(i * 7 + j, i * 7 + j + 1, i * 7 + j + 8, i * 7 + j + 7) for i in range(5) for j in range(6)]; f += [tuple(q + 42 for q in g[::-1]) for g in f]
    k.add(M(v, f if sx < 0 else [q[::-1] for q in f]), color, 'leather', 'skin', smooth=True)
    k.add(tube([v[i * 7] for i in range(6)] + [v[35 + j] for j in range(1, 7)] + [v[i * 7 + 6] for i in range(4, -1, -1)], .013, 5, 22), GOLD, 'metal', 'skin', smooth=True)

def shard(k, base, way, side, length, wide, thick, bone='tail5'):
    """Broad crystal blade: a ridge runs up both faces and splits where it is widest. Light runs along its edges."""
    w = unit(way); s = unit(side - w * (side @ w)); n = np.cross(s, w); P = lambda x, y, z: V(base) + w * z * length + s * x * wide + n * y * thick
    tip, L, R = P(.10, 0, 1), P(-1, 0, .66), P(1, 0, .74); b = [P(-.20, 0, 0), P(.20, 0, 0)]; v, f, t = [], [], []
    for q in (1, -1):
        node, foot = P(.05, q, .67), P(0, q * .5, 0)
        for tri, tt in (((b[0], foot, node), (0, 0, .67)), ((b[0], node, L), (0, .67, .66)), ((foot, b[1], node), (0, 0, .67)), ((b[1], R, node), (0, .74, .67)), ((L, node, tip), (.66, .67, 1)), ((node, R, tip), (.67, .74, 1))):
            # cut into smaller pieces so that the colour can change along the blade
            A, B, C = tri; N = 5; i0 = len(v)
            for i in range(N + 1):
                for j in range(N + 1 - i): x, y = i / N, j / N; v.append(A + (B - A) * x + (C - A) * y); t.append(tt[0] + (tt[1] - tt[0]) * x + (tt[2] - tt[0]) * y)
            ix = lambda i, j: i0 + sum(N + 1 - a for a in range(i)) + j; g = []
            for i in range(N):
                for j in range(N - i):
                    g.append((ix(i, j), ix(i + 1, j), ix(i, j + 1)))
                    if i + j < N - 1: g.append((ix(i + 1, j), ix(i + 1, j + 1), ix(i, j + 1)))
            if np.cross(B - A, C - A) @ n * q < 0: g = [a[::-1] for a in g]
            f += g
        for path, r in (((foot, node), .0075), ((node, tip), .0055), ((node, L), .0045), ((node, R), .0045)): k.add(tube([path[0], path[1]], r, 4, 2), '#f3cdf0', 'glow', bone, glow=.16)
    for path in ((b[0], L), (L, tip), (tip, R), (R, b[1])): k.add(tube([path[0], path[1]], .0045, 4, 2), '#dcb0e8', 'glow', bone, glow=.10)
    t = np.array(t); m = M(v, f); col = mix(mix('#fbc6e8', '#cd8cd8', smooth(0, .42, t)), '#a474c6', smooth(.38, .72, t)); k.add(m, mix(col, '#b98adb', smooth(.78, 1, t)), 'prism', bone, smooth=False, glow=.05 + .36 * (1 - smooth(0, .5, t)))
