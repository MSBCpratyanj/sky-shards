"""Sporefang, a spider that carries a glowing mushroom."""
from kit import *
from riftclaw import lit, chip, limb, shard, blade, kit_bm, skin, almond

DEEP, MID, LIGHT = '#3d2540', '#6b4369', '#9a6792'
TAN, BONE_, TIP = '#a88377', '#b8937a', '#8a6247'

def build(k):
    k.view = 'right'
    k.bone('root', (0, 0, 0)); k.bone('body', (0, .25, 1.30), 'root', (0, .55, 1.30))
    k.bone('head', (0, .62, 1.30), 'body', (0, 1.05, 1.30)); k.bone('jaw', (0, .92, 1.16), 'head', (0, 1.10, .72)); k.bone('eye_l', (-.13, 1.02, 1.46), 'head')
    k.bone('tail1', (0, -.10, 1.38), 'body', (0, -.95, 2.05))
    legs = {}
    for i, a in enumerate((47, 77, 107, 139)):
        d = V(-math.sin(math.radians(a)), math.cos(math.radians(a)), 0); c = V(0, .36, 0); L = (1.10, 1.06, 1.04, 1.12)[i]
        p = [c + d * V(.42, .42, 0) + V(0, 0, 1.22), c + d * .72 + V(0, 0, 1.08), c + d * 1.06 * L + V(0, 0, 1.78), c + d * 1.36 * L + V(0, 0, .98), c + d * 1.50 * L]
        legs[f'leg{i + 1}'] = (p, d); f = p[4] + (p[3] - p[4]) * .10
        k.chain([f'leg{i + 1}_l_{q}' for q in 'abc'], [p[0], p[2], f, p[4]], 'body')

    # Head-breast part ---------------------------------------------------------
    trunk = blend([ball((0, .38, 1.28), (.54, .56, .32), 4), ball((0, .70, 1.31), (.46, .38, .30), 4), ball((0, .0, 1.34), (.34, .34, .27), 4)], .05, 3, 900)
    k.add(trunk, lit(DEEP, MID, -.5, .8), 'stone', 'body', smooth=False, fit=True)
    r = np.random.default_rng(6)
    first = len(k.parts)
    # carapace: broad overlapping shields, the front ones belong to the head
    for y, x, z, d, L, w, b in ((.02, .0, 1.3, (0, -.2, 1), .50, .52, 'body'), (.02, .22, 1.3, (.8, -.2, .7), .50, .42, 'body'), (.34, 0, 1.3, (0, 0, 1), .52, .48, 'body'), (.30, .22, 1.28, (.8, 0, .75), .56, .44, 'body'), (.20, .3, 1.22, (1, 0, .1), .50, .30, 'body'), (.46, .3, 1.22, (1, .1, .1), .46, .30, 'body')):
        for sx in ((1,) if x == 0 else (-1, 1)):
            dd = V(d) * V(sx, 1, 1); p, n = skin(k, (sx * x * .5, y, z), dd, .005)
            k.add(shard(p + V(0, .30, 0) * .55, V(0, -1, 0) - n * -n[1], n + V(0, .16, 0), L, w, .075, int(r.integers(9999)), .010, blunt=.16), lit(MID, LIGHT, -.2, 1), 'stone', b, smooth=False, vary=.10)
    # face mask
    hd = lambda m, c=None, b='head', kind='stone', **kw: k.add(m, c or lit(DEEP, LIGHT, -.4, .9), kind, b, smooth=False, **kw)
    hd(hull([(s * x, y, z) for x, y, z in ((.14, .62, 1.60), (.34, .60, 1.52), (.45, .70, 1.36), (.42, .92, 1.28), (.22, 1.04, 1.36), (.10, 1.07, 1.46), (.12, .92, 1.56), (.32, .88, 1.46), (.14, 1.05, 1.24), (.34, .62, 1.18)) for s in (-1, 1)], .014), lit(DEEP, MID))
    hd(hull([(s * x, y, z) for x, y, z in ((.10, .52, 1.66), (.08, .84, 1.625), (.05, 1.04, 1.53), (.07, .5, 1.58), (.09, .84, 1.56), (.03, 1.06, 1.46)) for s in (-1, 1)], .01), lit(MID, LIGHT))                        # middle ridge
    for sx in (-1, 1):
        hd(hull([(sx * x, y, z) for x, y, z in ((.12, .60, 1.64), (.40, .56, 1.54), (.50, .72, 1.42), (.43, .97, 1.425), (.25, 1.07, 1.515), (.09, 1.06, 1.515), (.10, .94, 1.59), (.42, .60, 1.44), (.41, .92, 1.38), (.2, .7, 1.5))], .012), lit(MID, LIGHT))   # brow shield
        hd(shard((sx * .30, .98, 1.33), (sx * .75, -.62, -.62), (sx * .5, .8, .1), .34, .24, .06, 21, .008), lit(DEEP, MID))        # cheek
        hd(shard((sx * .13, 1.055, 1.38), (sx * .10, .12, -1), (0, 1, .1), .27, .17, .055, 22, .008))                                 # lip
        hd(shard((sx * .05, 1.03, 1.26), (0, .05, -1), (0, 1, 0), .20, .08, .04, 23, 0), lit(DEEP, MID), 'jaw')
        # eyes: two big, two at the sides, two small
        for x, y, z, o, s, b in ((.125, 1.035, 1.475, (.25, 1, .22), .070, 'eye'), (.335, .945, 1.405, (.62, 1, .16), .052, 'head'), (.225, 1.035, 1.372, (.3, 1, .05), .036, 'head'), (.10, 1.075, 1.372, (.1, 1, .05), .022, 'head')):
            p, o = V(sx * x, y, z), unit(V(sx * o[0], o[1], o[2])); b = ('eye_l' if sx < 0 else 'eye_r') if b == 'eye' else b
            fr = frame(p, o, (sx * .75, 0, 1))
            k.add(tube([(0, 0, -.03), (0, 0, .004), (0, 0, .010)], [s * 1.35, s * 1.28, s * 1.0], 8, 3).at(fr), '#4a2a44', 'stone', 'head', smooth=False)
            k.add(ball((0, 0, 0), (s * .84, s * 1.16, s * .55), 3 if s > .05 else 2).at(fr), '#ff8a1c', 'glow', b, smooth=True, glow=.80)
            if s > .03: k.add(ball((0, 0, s * .22), (s * .50, s * .72, s * .42), 3 if s > .05 else 2).at(fr), '#ffc850', 'glow', b, smooth=True, glow=1.0)
        # fangs
        q = [V(sx * .20, .92, 1.24), V(sx * .27, 1.10, 1.14), V(sx * .285, 1.21, .94), V(sx * .23, 1.22, .70), V(sx * .13, 1.13, .47)]
        m = limb(q, [.095, .108, .084, .052, .004], 7, 9, .005, 3)
        k.add(m, mix(mix(MID, '#c4a08c', smooth(.22, .48, m.t)), '#94694c', smooth(.68, 1, m.t)), 'bone', 'jaw', smooth=False)
        hd(shard(q[0] + V(sx * .03, .10, .06), q[2] - q[0], (sx * .5, 1, .5), .30, .20, .05, 25, .008), lit(MID, LIGHT), 'jaw')
        # feelers beside the fangs
        k.add(limb([(sx * .10, 1.00, 1.18), (sx * .11, 1.13, 1.02), (sx * .10, 1.14, .84)], [.05, .042, .01], 6, 5, .004, 5), lit(DEEP, MID), 'stone', 'jaw', smooth=False)
    k.bones['eye_l']['at'] = V(-.125, 1.035, 1.475); k.bones['eye_r']['at'] = V(.125, 1.035, 1.475)
    big = 1.20; mid = V(0, .62, 1.30)                                                  # the face as a whole, a little larger
    for p in k.parts[first:]:
        if set(p['weights']) <= {'head', 'jaw', 'eye_l', 'eye_r'}: p['mesh'].v = (p['mesh'].v - mid) * big + mid + V(0, .02, .02)
    for b in ('eye_l', 'eye_r', 'jaw'): k.bones[b]['at'] = (k.bones[b]['at'] - mid) * big + mid + V(0, .02, .02)
    for i in range(4):                                                                 # below the body
        k.add(plate((0, .72 - i * .25, 1.01), (0, .10 * (1.5 - i), -1), (0, 1, 0), (.24, .17), .10, 40 + i, 7, .010), lit(DEEP, MID, -1, .4), 'stone', 'body', smooth=False)

    # The mushroom ------------------------------------------------------------------
    B, O = V(0, -.02, 1.36), V(0, -1.00, 2.10); U = unit(V(0, -.36, 1)); W0 = unit(V(0, -.85, .55)); X = V(1, 0, 0)
    def funnel(t, a, lift=0.0):
        """Point and outer direction on the gills: t 0 at the stalk, 1 at the rim; angle 90 = front."""
        n = unit(W0 * (1 - t) + U * t); e = np.cross(n, X); R = np.interp(t, [0, .25, .5, .75, 1], [.25, .30, .46, .74, 1.02]); a = math.radians(a)
        o = X * math.cos(a) + e * math.sin(a); c = B + (O - B) * t + V(0, 0, .10 * math.sin(math.pi * t) * -1)
        return c + o * (R + lift), unit(o * .8 - n * .6)
    v, f = [], []; ts = np.linspace(0, 1.0, 7); na = 22
    for t in ts:
        for i in range(na): v.append(funnel(t, 360 * i / na)[0])
    for j in range(len(ts) - 1):
        for i in range(na): a, b = j * na + i, j * na + (i + 1) % na; f.append((a, b, b + na, a + na))
    f += [tuple(range(na))[::-1], tuple(range((len(ts) - 1) * na, len(ts) * na))]
    k.add(kit_bm(chip(M(v, f), .012, 2)), lambda v, n: mix('#33203a', '#5a3654', smooth(1.4, 2.4, v[:, 2])), 'stone', 'tail1', smooth=False, fit=True)
    for i in range(18):                                                                # ribs
        a = i * 20 + r.uniform(-4, 4); pts = [funnel(t, a + 6 * math.sin(t * 4 + i), -.01)[0] for t in (.02, .3, .6, .98)]
        k.add(limb(pts, [.050, .046, .052, .075], 5, 7, .006, i), lit('#3f2743', '#744a72', -.8, .6), 'stone', 'tail1', smooth=False, vary=.12)
    for i, (a, t, L, w) in enumerate(((60, .66, .30, .15), (82, .70, .34, .17), (104, .62, .26, .13), (124, .72, .30, .15), (36, .62, .28, .15), (14, .66, .28, .14), (-8, .74, .30, .14), (-32, .70, .30, .13), (150, .64, .28, .15), (172, .68, .28, .14), (194, .74, .30, .14), (216, .70, .30, .13), (-58, .78, .26, .12), (240, .78, .26, .12), (92, .42, .17, .08), (48, .43, .17, .08), (134, .43, .17, .08), (-90, .80, .26, .12), (2, .47, .17, .08), (182, .47, .17, .08))):
        a = round((a - 10) / 20) * 20 + 10
        p, o = funnel(t, a, -.012); q0, q1 = funnel(t - .1, a)[0], funnel(t + .1, a)[0]; way = unit(q1 - q0); o = unit(np.cross(way, np.cross(o, way)))
        L, w = L * 1.2, w * 1.2; k.add(almond(p, o, way, L, w, .035, .8, 2), '#ff8f22', 'glow', 'tail1', smooth=True, glow=.85)
        k.add(almond(p + o * .016, o, way, L * .62, w * .58, .026, .8, 2), '#ffd766', 'glow', 'tail1', smooth=True, glow=1.0)
    def cap(at, up, R, H, seed, n=16, squash=1.0, stem=None):
        """Lobed cap with a thick, light rim and a hollow below."""
        rr = np.random.default_rng(seed); fr = frame(at, up, (0, 1, 0)); v, c, f = [], [], []
        lob = 1 + rr.uniform(-.07, .07, n) + .05 * np.cos(np.arange(n) * 2 * math.pi / n * 5 + seed); dz = rr.uniform(-.05, .05, n) * R
        rings = [(.30, .02 * R, '#33203a'), (.78, -.06 * R, '#4b2d4c'), (.95, -.17 * R, '#94608e'), (1.02, -.10 * R, '#d49cc6'), (.98, .02 * R, '#bd80b4'), (.80, .42 * H, '#9f5f9f'), (.52, .80 * H, '#935696'), (.22, 1.0 * H, '#a166a2')]
        for q, z, col in rings:
            for i in range(n):
                a = 2 * math.pi * (i + .5 * (q in (.80, .22))) / n; s = lob[i] if q > .6 else 1 + (lob[i] - 1) * .5
                v.append((math.cos(a) * q * R * s, math.sin(a) * q * R * s * squash, z + dz[i] * (q > .7) + rr.uniform(-.012, .012) * R * 2)); c.append(rgb(col) * rr.uniform(.90, 1.08))
        m = len(rings)
        for j in range(m - 1):
            for i in range(n): a, b = j * n + i, j * n + (i + 1) % n; f.append((a, b, b + n, a + n))
        f += [tuple(range(n))[::-1], tuple(range((m - 1) * n, m * n))]
        k.add(M(v, f).at(fr), np.array(c), 'stone', 'tail1', smooth=False)
        if stem is not None:
            k.add(limb([V(stem), (V(stem) + V(at)) / 2 + V(0, 0, -.02), V(at) + unit(up) * .02], [R * .24, R * .26, R * .46], 9, 6, .008, seed), lit('#4a2d4c', '#93566a', -.6, .5), 'stone', 'tail1', smooth=False)
            for i in range(5):
                a = i * 1.2566 + seed; o = frame(at, up)[:3, :3] @ V(math.cos(a), math.sin(a), 0); k.add(almond((V(stem) * .35 + V(at) * .65) + o * R * .30, o + V(0, 0, -.3), up, R * .34, R * .13, .02, 1, 1), '#ff9a2c', 'glow', 'tail1', smooth=True, glow=.8)
    cap(O - U * .02, U, 1.12, .42, 1, 20)
    cap(O + V(0, .10, .36), unit(V(0, -.22, 1)), .80, .34, 2, 17)
    cap(O + V(0, .02, .66), unit(V(.06, -.12, 1)), .52, .24, 3, 14)
    cap(O + V(.70, -.28, .34), unit(V(.45, -.35, 1)), .42, .17, 4, 12, 1, O + V(.42, -.22, .02)); cap(O + V(-.72, -.10, .36), unit(V(-.45, -.25, 1)), .40, .17, 5, 12, 1, O + V(-.44, -.10, .04))
    cap(O + V(.20, -1.02, -.02), unit(V(.12, -.60, 1)), .52, .20, 6, 13, 1, O + V(.12, -.66, -.14)); cap(O + V(-.42, -.80, .22), unit(V(-.35, -.55, 1)), .40, .17, 7, 12, 1, O + V(-.28, -.55, -.02))
    cap(O + V(.40, .30, .60), unit(V(.35, .10, 1)), .30, .13, 8, 11, 1, O + V(.30, .20, .36)); cap(O + V(-.30, -.46, .74), unit(V(-.2, -.35, 1)), .34, .15, 9, 11, 1, O + V(-.22, -.34, .46))

    # Legs ---------------------------------------------------------------------------
    for i, (n, (p, d)) in enumerate(legs.items()):
        A, B_, C = (n + '_l_' + q for q in 'abc'); h, e, kn, an, ft = p; s = (1, .98, .95, .98)[i]
        def leg(m, b, c, kind='stone', **kw): k.add(m, c, kind, b, smooth=False, mirror=True, **kw)
        leg(limb([h - d * .10, h * .4 + e * .6, e], [.135 * s, .125 * s, .105 * s], 7, 5, .008, i), A, lit(DEEP, MID, -.8, .8))
        leg(chip(ball(e, .112 * s, 2), .006, i), A, lit(DEEP, MID, -.8, .8))
        leg(limb([e, (e + kn) / 2 + d * .015, kn], [.095 * s, .105 * s, .085 * s], 7, 6, .008, i + 5), A, lit(DEEP, MID, -.8, .8))
        leg(shard(e + (kn - e) * .10 - unit(np.cross(V(0, 0, 1), d)) * 0 + V(0, 0, .08) - d * .05, kn - e, V(0, 0, 1) - d, .56, .17, .04, i + 60, .006), A, lit(MID, LIGHT, -.6, .8))
        m = limb([kn - (an - kn) * .06, kn + (an - kn) * .10, (kn + an) / 2, an - (an - kn) * .04, an + (ft - an) * .12, an + (ft - an) * .55, ft], [.075 * s, .118 * s, .115 * s, .128 * s, .118 * s, .066 * s, .004], 7, 17, .007, i + 9)
        rr = np.random.default_rng(i); spot = (rr.uniform(0, 1, len(m.v)) < .22) & (m.v[:, 2] > .85) & (m.v[:, 2] < 1.55)
        z = m.v[:, 2]; c = mix(mix(TIP, BONE_, smooth(.05, .55, z)), TAN, smooth(.55, .85, z)); c = mix(c, '#7c5380', smooth(.80, 1.12, z)); c = mix(c, '#a77a94', smooth(1.45, 1.85, z)); c = np.where(spot[:, None], rgb('#59385f'), c)
        leg(m, [B_, C], c, vary=.05)
        g = an - kn; o = unit(d + V(0, 0, .45))
        for t, q, L, w in ((.02, 0, .40, .20), (.30, 0, .38, .19), (.12, 75, .36, .17), (.12, -75, .36, .17), (.42, 75, .34, .16), (.42, -75, .34, .16)):   # slabs
            oo = rot(tuple(unit(g)), q) @ o; at = kn + g * t + oo * .085 * s
            leg(shard(at, g + oo * .02, oo, L, w, .045, int(t * 100) + q + 100 + i, 0, blunt=.12), B_, lambda v, nn: mix(mix('#7a4f7f', '#93658f', smooth(-.4, .8, nn[:, 2])), TAN, smooth(1.30, .92, v[:, 2])), vary=.12)
        for q in (0, 100, -100):                                                                                     # tan collar over the spike
            oo = rot(tuple(unit(g)), q) @ o; leg(shard(an - g * .10 + oo * .095 * s, (ft - an) + oo * .02, oo, .34, .17, .04, q + 200 + i, 0), B_, lit('#9c776c', '#c09c88', -.6, .8), vary=.06)

    for p in k.parts[first:]:
        if p['kind'] == 'stone' and set(p['weights']) <= {'body', 'head'}: p['fit'] = True
    k._bvh = None

    # Saddle: a frame of beams stands on the breast and carries the seat ---------------
    top = V(0, .44, 2.17); LE = '#6e3f3d'; ROPE = '#c3a57e'; Z = 2.03
    k.sockets(top, top + V(-.18, .46, .17), (-.33, .62, 1.60), 'body', (0, 1.42, 1.08), 'head', (0, -.90, 3.05))
    k.layer = 'saddle'
    k.seat(top, .60, .46, .42, color=LE, shell='#4d2f2f', rim=WOOD, rim_kind='wood', panel='#5d3537', emblem=None, caps=GOLD, lean=12)
    def beam(pts, rad=.036, c='#7a4f3a', b='seat'): k.add(limb(pts, rad, 7, max(3, len(pts) * 2), .003, 1), c, 'wood', b, smooth=35)
    def lash(p, w, rad=.052, b='seat', n=3):
        w = unit(w)
        for i in range(n): k.add(ring(V(p) + w * (i - (n - 1) / 2) * .030, w, rad, .016, 8, 3), ROPE, 'rope', b, smooth=True)
    feet = {}
    for sx in (-1, 1):
        for y0, y1 in ((.80, .84), (.08, .06)):                                     # the four curved posts
            p, n = k.on_body((sx * 2, y0, 1.30), (-sx, 0, 0), .02); feet[sx, y0] = p
            pts = [p + V(sx * .01, 0, -.10), p + V(sx * .03, 0, .10), V(sx * .47, (y0 + y1) / 2 + .02 * (1 if y0 > .4 else -1), 1.76), V(sx * .37, y1, Z)]
            beam(pts, .042); lash(p + V(sx * .025, 0, .06), pts[1] - pts[0], .055); lash(V(sx * .385, y1, Z - .06), pts[3] - pts[2], .055)
        beam([(sx * .37, -.06, Z + .02), (sx * .37, 1.00, Z + .02)], .038)
        lash((sx * .37, .84, Z + .02), (0, 1, 0), .052, n=2); lash((sx * .37, .06, Z + .02), (0, 1, 0), .052, n=2)
        for y in (.91, .46, -.02): beam([(sx * .37, y, Z), (sx * .39, y, Z + .28)] if y > .5 or y < .2 else [(sx * .37, y, Z - .01), (sx * .37, y, Z + .05)], .030)
        k.stirrup((sx * .33, .62, Z), .295, 'seat', size=.085, width=.05, side=sx)
    for y in (.10, .46, .80): beam([(-.45, y, Z - .035), (.45, y, Z - .035)], .036)
    for i in range(5): k.add(box((0, .12 + i * .165, Z + .012), (.33, .075, .014), .006), ['#8a5a3c', '#7a4f3a'][i % 2], 'wood', 'seat')
    beam([(-.39, .91, Z + .28), (.39, .91, Z + .28)], .030); k.add(tube([(-.24, .91, Z + .28), (.24, .91, Z + .28)], .040, 8, 4), LE, 'leather', 'seat', smooth=True)
    for sx in (-1, 1): lash((sx * .37, .91, Z + .28), (1, 0, 0), .045, n=2)
    k.girth((0, .10, 1.28), (0, 1, 0), 0, 360, .10, .012, 44, buckles=(222, 318), color=LE)
    k.girth((0, .62, 1.28), (0, 1, .0), 180, 360, .10, .012, 24, color=LE); k.girth((0, .62, 1.28), (0, 1, 0), -8, 188, .08, .012, 24, color=LE)
    k.layer = 'reinforced'
    for sx in (-1, 1):
        beam([(sx * .39, .91, Z + .28), (sx * .41, .50, Z + .29), (sx * .39, -.02, Z + .28)], .028); lash((sx * .39, -.02, Z + .28), (0, 1, 0), .044, n=2)
        for y in (.22, .70): k.add(hull([(sx * x, y + q, z) for x, z in ((.33, Z + .065), (.42, Z + .065), (.42, Z - .06), (.40, Z + .075)) for q in (-.045, .045)], .008), GOLD, 'metal', 'seat'); k.add(ball((sx * .425, y, Z), .018, 1), '#8f6f2e', 'metal', 'seat')
        for y0 in (.80, .08): k.add(ring(feet[sx, y0] + V(sx * .012, 0, -.055), (0, 0, 1), .052, .016, 9, 5), GOLD, 'metal', 'seat')
    k.layer = 'advanced'
    for sx in (-1, 1): k.gem((sx * .435, .46, Z + .02), (sx, 0, 0), (0, 0, 1), .055, '#ffab3c', 'seat')
    k.gem((0, .95, Z + .28), (0, 1, 0), (0, 0, 1), .045, '#ffab3c', 'seat')
    k.layer = 'armor'
    for sx in (-1, 1):                                                                  # side screens and a breast plate
        for i in range(3):
            y = .62 - i * .20; k.add(plate((sx * .415, y, Z + .16), (sx, 0, .05), (0, 0, 1), (.105, .125), .035, 50 + i, 6, .008), '#a58a78', 'metal', 'seat')
        P, O_ = k.loop((0, .46, 1.28), (0, 1, 0), 62 if sx > 0 else 118, 12 if sx > 0 else 168, 7, .02); k.strap(P, O_, .20, .022, '#a58a78', GOLD, 'body', 'metal')
    k.layer = 'bags'
    k.roll((-.24, -.02, Z + .09), (.24, -.02, Z + .09), .075, '#8a5a50', 'seat')
    for sx in (-1, 1): k.bag((sx * .40, .16, 1.86), (sx, 0, 0), (0, 0, 1), (.24, .19, .12), bone='seat')
    k.layer = 'decor'
    for sx in (-1, 1):
        beam([(sx * .36, 1.00, Z + .10), (sx * .50, 1.02, Z + .13)], .020); k.lantern((sx * .49, 1.02, Z + .13), .095, '#ffb93f', 'seat', hook=.05)
        k.banner((sx * .425, .46, Z - .04), (sx, 0, .04), (0, 0, 1), (.24, .42), '#7b3f6b', '#d9b48a', bone='seat')
