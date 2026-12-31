from sculpt import *
import sculpt

# Colours of the field guide
TAN, TAN2, GREEN, GREEN2, OLIVE, SAND = '#b68c76', '#d8ae96', '#54785a', '#93a876', '#cbb97e', '#c9a183'
WOODS = ('#ae6d5b', '#bb7b67', '#a06354', '#c1846e')
LEAF, LEAF2, BERRY, LEATHER, EDGE, BEAM = '#4f8343', '#a2b25c', '#da4d66', '#63403a', '#8f5f4a', '#9a6440'
SKIN = ['body', 'neck1', 'head', 'tail1', 'tail2', 'tail3'] + [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc']
PAINT['scale'] = dict(PAINT['leaf2'], vein=.12, veins=0, rim=-1.2, edge=.0, mottle=.12, stroke=.06, fine=60)
kit.PAINTED['scale'] = sculpt._painted('scale')
PAINT['board'] = dict(PAINT['timber'], grain=.41, mottle=.10, edge=1.0, width=.014, sky=.10)
kit.PAINTED['board'] = sculpt._painted('board')
PAINT['softscale'] = dict(PAINT['leafscale'], cell=.15, line=.16, lip=.14, tone=.05, facet=.05, relief=.002, jag=.035)     # large faint scales below the leafy ones
kit.PAINTED['softscale'] = sculpt._painted('softscale')

def lie_on(k, start, way, lift):
    hit, n, _, _ = k._fit().ray_cast(Vector(tuple(start)), Vector(tuple(way)))
    if hit is None: hit, n, _, _ = k._fit().find_nearest(Vector(tuple(start + way * (np.linalg.norm(start) - .2))))
    n = V(tuple(n)); n = n if n @ way < 0 else -n; return V(tuple(hit)) + n * lift, n

def build(k):
    k.texture = 2048; k.warm = True; k.green = 1; k.light = 1.15
    g = k.guide = dict(size=(720, 660), turn=39, high=11, at=(0, -.16, .79), wide=3.50, lens=130)
    a, e = math.radians(g['turn']), math.radians(g['high']); look = V(math.cos(a) * math.cos(e), -math.sin(a) * math.cos(e), -math.sin(e)); right = unit(np.cross(look, V(0, 0, 1))); eye_ = V(g['at']) - look * g['wide'] * g['lens'] / 36
    def ray(x, y): return unit(look + (right * (x - 360) - np.cross(right, look) * (y - 330)) / (720 * g['lens'] / 36))                    # through a point of the drawing (720 wide)
    def at_x(x, y, plane): w = ray(x, y); return eye_ + w * (plane - eye_[0]) / w[0]                                                      # the place there on the plane x = plane
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.10, .74), 'root', (0, .4, .74), radius=.1)
    k.bone('neck1', (0, .52, .70), 'body'); k.bone('head', (0, .76, .72), 'neck1', (0, 1.25, .82)); k.bone('eye_l', (-.2, 1.06, .85), 'head')
    k.bone('ear_l', (-.24, .86, .87), 'head', (-.48, .56, 1.02))
    k.chain(['tail1', 'tail2', 'tail3'], [(0, -.88, .50), (0, -1.20, .40), (0, -1.50, .37), (0, -1.95, .55)], 'body')
    for n, y in (('leg1', .44), ('leg2', -.60)):
        k.chain([n + '_l_a', n + '_l_b', n + '_l_c'], [(-.36, y, .62), (-.44, y + .035, .35), (-.45, y + .01, .10), (-.45, y + .20, .05)], 'body')

    # Body: one piece of clay ----------------------------
    r = np.random.default_rng(8); c = Clay(.02)
    c.ball((0, -.12, .62), (.48, .86, .38), tag='trunk'); c.limb([(0, .38, .62), (0, .60, .63), (0, .80, .69)], [.37, .31, .25], .12, 'neck')
    c.limb([(0, -.78, .52), (0, -1.15, .42), (0, -1.50, .37), (0, -1.68, .40)], [.30, .21, .145, .10], .10, 'tail')
    for y in (.44, -.60):
        c.limb([(-.30, y, .62), (-.37, y + .01, .44), (-.42, y + .02, .24), (-.45, y + .03, .02)], [.23, .235, .225, .222], .05, 'leg', count=9)
        for q in (-54, -18, 18, 54): d = rot('z', q + 12) @ V(0, 1, 0); c.ball(V(-.45, y + .02, .05) + d * .18, (.070, .062, .095), .035, ('z', q + 12), 'leg')
    c.floor(); body = c.mesh(6400)
    def hide(v, n): return mix('#38573f', '#4c6d4c', smooth(.3, .9, n[:, 2] * .5 + .5))
    def pale(v, n): return mix(mix(OLIVE, '#8d8152', smooth(.20, .04, v[:, 2])), SAND, smooth(.03, .09, c.near('leg', v)) if len(v) else 0)
    def where(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]; leg = c.near('leg', v); belly = np.minimum(.46 - z + .16 * smooth(.35, .80, y) + .30 * np.maximum(.17 - x, 0) * smooth(.5, .7, y) - .10 * smooth(-.8, -1.1, y), leg - .04)
        return np.maximum(belly, .30 - z)
    k.add(body, hide, 'softscale', SKIN, fit=True, smooth=True, over=(pale, where, .010))
    skin_of(k, body)
    def scale(p, n, w, L, W, tone=0, lift=.004, mirror=True):              # one leaf-shaped scale pressed onto the skin
        w = unit(V(w) - n * (V(w) @ n)); m = plume(p - w * L * .4, w, n, L, W, (.70, 1.0, 1.0, .93, .66, .06), .07, .02, 4, 2, .06, .03); m = hug(k, m, p, n, lift, .14); m.v += np.outer(.016 * np.clip(m.t, 0, 1), n)
        k.add(m, mix(mix(GREEN, GREEN2, np.clip(tone + .15 * m.t + r.uniform(-.14, .14), 0, 1)), '#3d5c45', .35 * smooth(.62, .30, m.t)), 'scale', SKIN, mirror=mirror, smooth=50)
    for y in (.44, -.60):                                                   # rows round the upper legs; the lowest one ends in points over the pale foot
        for j, z in enumerate((.33, .43, .53, .63, .72)):
            for i in range(9):
                q = math.radians(-168 + 336 * (i + .5 * (j % 2)) / 9 + r.uniform(-3, 3)); d = V(-math.cos(q), math.sin(q), .25 * (j > 3)); o = V(-.41, y + .015, z)
                hit, n, _, _ = k._fit().ray_cast(Vector(tuple(o + d * .55)), Vector(tuple(-unit(d))), .55)
                if hit is None or hit[0] > -.10 or c.near('leg', V(tuple(hit))[None])[0] > .03: continue
                scale(V(tuple(hit)), V(tuple(n)), (0, -.15, -1), .20, .172, (.72, .42, .22, .12, .06)[j] + r.uniform(-.05, .08))
    for j, y in enumerate((.40, .52, .64, .76)):                            # neck and shoulders
        for i in range(7):
            q = math.radians(2 + 20 * (i + .5 * (j % 2)) - (8 if j > 1 else 0)); d = V(-math.cos(q), 0, math.sin(q)); p, n = k.on_body(V(0, y, .66) + d * 2, -d)
            if where(p[None], n)[0] < .02: scale(p, n, V(0, -.75, -.8 * abs(n[0])), .20, .172, .08 + .12 * r.uniform())
    for j, y in enumerate((-1.42, -1.28, -1.14, -1.0)):                      # below the tail
        for i in range(4):
            q = math.radians(10 - 26 * (i + .5 * (j % 2))); d = V(-math.cos(q), 0, math.sin(q)); p, n = k.on_body(V(0, y, .40) + d * 2, -d); scale(p, n, V(0, -1, -.2), .20, .17, .30 + .18 * i)
    for leg, y in (('leg1', .44), ('leg2', -.60)):                          # round nails
        for q in (-54, -18, 18, 54):
            d = rot('z', q + 12) @ V(0, 1, 0); m = orb((0, 0, 0), (.072, .062, .092), 10, 7).turn('x', -14).turn('z', q + 12).move(V(-.45, y + .02, .068) + d * .215); m.v[:, 2] = np.maximum(m.v[:, 2], .002)
            k.add(m, grad('z', (0, '#7a4d40'), (.06, '#a56c56'), (.14, '#c28a70')), 'horn2', leg + '_l_c', mirror=True, smooth=True)

    # Head: round cheeks, a long snout that points up a little ------------------------------
    h = Clay(.015); h.ball((0, .93, .700), (.300, .270, .235)); h.limb([(0, .96, .74), (0, 1.12, .790), (0, 1.27, .835)], [.225, .165, .098], .10)
    skull = h.mesh(2600)
    k.add(skull, lambda v, n: mix(mix(TAN, TAN2, smooth(-.5, .8, n[:, 2] * .7 + n[:, 1] * .4)), '#cf9a86', .5 * smooth(1.15, 1.35, v[:, 1])), 'velvet', ['head', 'neck1'], smooth=True)
    hold = skin_of(k, skull); f = unit(V(0, 1, .20)); o = V(0, 1.335, .855)
    m = tube([o - f * .05, o - f * .01, o + f * .035, o + f * .065, o + f * .078], [.082, .103, .096, .062, .02], 18, 11, .90); k.add(m, along(o - f * .03, o + f * .08, (0, '#7d5265'), (.7, '#986a80'), (1, '#a67589')), 'smooth', 'head', smooth=True)
    k.add(orb((0, 0, 0), (.012, .017, .008), 8, 5).at(frame(o + f * .070 + V(-.042, 0, .016), f + V(-.35, 0, .1), (0, 0, 1))), '#4d2b3b', 'hide', 'head', mirror=True, smooth=True)
    p, n = k.on_body(eye_, ray(173, 356), -.016); k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    eye2(k, p, unit(V(-1, .52, .08)), .056, '#a97a64')
    for sx in (1, -1): line(k, [(eye_ * V(sx, 1, 1), ray(x, y) * V(sx, 1, 1)) for x, y in ((107, 369), (113, 372), (120, 375), (127, 377), (134, 377), (139, 375))], .0065, '#7d4c40', rings=14)
    # cap of scales on the crown, a sprout in the middle
    for i, (x, y, fx, fy) in enumerate(((0, 1.04, 0, 1), (-.10, 1.02, -.4, 1), (.10, 1.02, .4, 1), (-.15, .93, -1, .5), (.15, .93, 1, .5), (-.18, .82, -1, -.1), (.18, .82, 1, -.1), (-.06, .95, -.2, 1), (.06, .95, .2, 1), (-.14, .90, -.8, .5), (.14, .90, .8, .5), (-.16, .80, -.8, -.6), (.16, .80, .8, -.6), (0, .86, 0, 1), (0, .77, 0, -1))):
        q, n = k.on_body((x, y, 3), (0, 0, -1), .006); w = V(fx, fy, 0); m = plume(q - unit(w) * .06, w, (0, 0, 1), .19, .165, 'leaf', .02, .0, 3, 3, 0); m = hug(k, m, q, (0, 0, 1), .008 + .004 * (i > 6)); k.add(m, mix('#55805a', mix(GREEN2, '#9dba78', r.uniform(0, .6)), m.t), 'leaf2', 'head', smooth=50)
    k.bone('crest1', (0, .87, .94), 'head', (0, .82, 1.22))
    BROAD = (.13, .48, .84, 1.0, .95, .70, .05)
    def leaf_(at, tip, up, W, bone, bend=.25, tone=0.0, group=None, back=True, face=.8):
        """Broad soft leaf from its foot to its tip, arched towards `up` on the way."""
        at, tip = V(at), V(tip); L = np.linalg.norm(tip - at); w0 = (tip - at) / L; n = unit(V(up) - w0 * (V(up) @ w0)); bow = n; n = n * .55 + V(-.70, .57, .30) * face; n = unit(n - w0 * (n @ w0)); m = plume(at, w0, n, L, W, BROAD, .05, 0, 7, 4, 0, -.14, back=back); m.v += np.outer(np.sin(np.clip(m.t, 0, 1) * math.pi) * bend * L, bow)
        q = np.abs(m.q[:, 1] * 2 - 1); k.add(m, mix(mix(LEAF, LEAF2, np.clip(.25 + tone + .40 * m.t + .22 * q, 0, 1)), '#c6cf86', .30 * smooth(.75, 1, m.t)), 'leaf2', bone, smooth=60, group=group)
    s0 = (0, .87, .93)
    for tip, W, up in (((192, 249, .03), .15, (.2, -.9, 0)), ((153, 277, .16), .12, (0, .3, 1)), ((213, 282, -.10), .13, (0, -.3, 1)), ((168, 262, .20), .10, (.6, 0, .8)), ((186, 285, -.22), .11, (-.6, 0, .8))): leaf_(s0, at_x(*tip), up, W, ['head', 'crest1'], .16, .16)
    # ears: bark outside, rosy inside; the right one listens
    EAR = (.50, .84, 1.0, .97, .76, .44, .04)
    for side, base, tip, face in (('l', V(-.245, .88, .860), V(-.51, .60, .99), V(-.52, .74, .30)), ('r', V(.205, .90, .890), V(.34, .86, 1.17), V(.95, .15, -.25))):
        way = tip - base; L = np.linalg.norm(way); bn = ['head', 'ear_' + side]
        m = plume(base, way, -face, L, .27, EAR, .16, -.08, 7, 5, .04); m.q[:, 2] = 0; k.add(m, along(base, tip, (0, '#c29077'), (.5, '#a2705c'), (1, '#8d5c4d')), 'smooth', bn, smooth=True)
        m = plume(base + unit(face) * .012, way, -face, L * .98, .25, EAR, .16, -.08, 7, 5, 0); M_flip(m); m.q[:, 2] = .8; x_ = np.abs(m.q[:, 1] * 2 - 1); k.add(m, mix(mix('#b8604f', '#d28a75', np.clip(m.t * 1.1, 0, 1)), '#c99578', smooth(.68, .98, np.maximum(x_, smooth(.8, 1, m.t)))), 'petal2', bn, smooth=True)

    # Roof: rows of short thick shingles over a long low dome ------------------------------------------------
    dome = Clay(.03).ball((0, .12, .58), (.55, .66, .57)).ball((0, -.48, .58), (.55, .66, .52), .3).floor(.48, .06).mesh(900); k._bvh = hold
    k.add(dome, '#4a2f28', 'timber', 'body', fit=True, smooth=True); count = [0]
    v, f_ = [], []                                                          # where the shingles lie: the dome, and a skirt that hangs down from its rim
    for j in range(17):
        b = math.radians(max(90 - 9 * j, 0)); z = .58 + .585 * math.sin(b) if j <= 10 else .58 - .07 * (j - 10)
        for i in range(48): q = 2 * math.pi * i / 48; s_ = lambda x: math.copysign(abs(x) ** .72, x); v.append((.60 * math.cos(b) ** .85 * s_(math.cos(q)), -.18 + .98 * math.cos(b) ** .85 * s_(math.sin(q)), z))
    skin_of(k, M(v, [(j * 48 + i, j * 48 + 48 + i, j * 48 + 48 + (i + 1) % 48, j * 48 + (i + 1) % 48) for j in range(16) for i in range(48)]))
    lying = k._bvh
    def lie(q, lift):
        k._bvh = lying
        if len(q) == 2:
            hit, n, _, _ = k._fit().ray_cast(Vector(tuple(eye_)), Vector(tuple(ray(*q))))
            if hit is None: p, n = k.nearest(at_x(*q, -.12)); return p + n * lift, n
        else: hit, n, _, _ = k._fit().find_nearest(Vector(tuple(V(q))))
        n = V(tuple(n)); n = n if n @ (V(tuple(hit)) - V(0, -.18, .5)) > 0 else -n; return V(tuple(hit)) + n * lift, n
    def shingle(a, b, W, tip, la, lb, tone=0.0, thick=.060, mirror=True):  # a, b = its two ends: points of the drawing, or places
        count[0] += 1; (p, n0), (q, n1) = lie(a, la), lie(b, lb); w = q - p; L = np.linalg.norm(w)
        m = plank(p, w, n0 * .4 + n1, L, W, thick, tip, count[0] + 3, .04, .010, .90); c0 = mix(WOODS[count[0] % 4], '#5e3a34', tone)
        m.q[:, 2] = .62; k.add(m, mix(c0, '#d09a80', .22 * np.clip(m.t, 0, 1)), 'board', 'body', smooth=False, mirror=mirror, fit=True)
    for a, b, W, tip, la, lb, tone in (
            # lowest row: only its points show
            ((402, 380), (412, 457), .32, 'point', .01, .06, .35), ((452, 370), (440, 438), .26, 'point', .0, .04, .5), ((500, 380), (497, 424), .22, 'point', .0, .03, .5),
            # second row
            ((382, 286), (374, 404), .54, 'flat', .045, .13, 0), ((418, 292), (478, 406), .38, 'point', .035, .09, .05), ((466, 312), (530, 411), .34, 'point', .025, .075, 0), ((510, 325), (565, 402), .30, 'point', .02, .07, .1),
            # third row
            ((452, 285), (500, 352), .34, 'point', .085, .125, .05), ((284, 346), (390, 300), .37, 'slant', .05, .15, -.0), ((470, 270), (552, 326), .30, 'slant', .09, .135, 0),
            # top row
            ((188, 326), (314, 242), .31, 'slant', .05, .16, 0), ((455, 262), (520, 290), .22, 'slant', .13, .15, .1)): shingle(a, b, W, tip, la, lb, tone)
    for a, b, W, tip, la, lb in (((0, .70, .85), (0, .16, 1.2), .32, 'slant', .03, .09), ((-.28, -.84, 1.0), (-.52, -1.02, .60), .40, 'point', .05, .10), ((-.16, -.98, .80), (-.26, -1.16, .42), .36, 'point', .02, .07), ((.28, -.84, 1.0), (.52, -1.02, .60), .40, 'point', .05, .10), ((.16, -.98, .80), (.26, -1.16, .42), .36, 'point', .02, .07), ((0, -.60, 1.1), (0, -1.02, .85), .34, 'point', .10, .12), ((0, -.86, .9), (0, -1.20, .60), .36, 'point', .04, .10)): shingle(a, b, W, tip, la, lb, .05, mirror=False)
    # tail: shingles around it, a bud of wooden petals at its end
    path = curve([(0, -.90, .54), (0, -1.15, .46), (0, -1.40, .41), (0, -1.60, .41)], 4)
    for j, (o, rad, L) in enumerate(zip(path[:3], (.25, .20, .145), (.36, .34, .32))):
        way = unit(path[j + 1] - o); s0 = V(1, 0, 0); u0 = np.cross(s0, way); u0 = u0 if u0[2] > 0 else -u0; reach = (150, 170, 200)[j]; cnt = (5, 5, 5)[j]
        for i in range(cnt):
            q = math.radians(90 - reach / 2 + reach * (i + (.5 if j % 2 else 0)) / (cnt - (0 if j % 2 else 1))); d = s0 * math.cos(q) + u0 * math.sin(q); count[0] += 1
            m = plank(o + d * rad * .92, way + d * .06, d, L, rad * 1.15, .045, 'point', count[0], .08, .008, .85); k.add(m, mix(WOODS[count[0] % 4], '#d09a80', .25 * np.clip(m.t, 0, 1)), 'board', ['body', 'tail1', 'tail2'] if j == 0 else ['tail1', 'tail2', 'tail3'], smooth=False)
    end = V(0, -1.64, .41); w0 = unit(V(0, -.88, .47)); s0 = V(1, 0, 0); u0 = np.cross(w0, s0) * -1
    k.add(orb(end, (.11, .15, .11), 10, 7), WOODS[2], 'timber', 'tail3', smooth=True)
    for ring_, L, W, cnt, off in ((.60, .36, .24, 5, -18), (.12, .40, .19, 1, 90)):
        for i in range(cnt):
            q = math.radians(360 / cnt * i + off); d = s0 * math.cos(q) + u0 * math.sin(q); count[0] += 1
            m = plank(end + d * .06, w0 + d * ring_, d - w0 * .3, L, W, .062, 'point', count[0], .06, .009, .62); k.add(m, mix(WOODS[count[0] % 4], '#d6a48e', .35 * np.clip(m.t, 0, 1)), 'board', 'tail3', smooth=False)
    foot = at_x(576, 371, -.12)
    for tip, up in (((571, 334, -.10), (0, .8, .3)), ((603, 350, -.17), (0, -.5, 1)), ((614, 379, -.24), (-.5, 0, 1))): tip = at_x(*tip); leaf_(foot, tip, up, .12, 'tail3', .15, .12); leaf_(foot * V(-1, 1, 1), tip * V(-1, 1, 1), V(up) * V(-1, 1, 1), .11, 'tail3', .15, .12)

    # Garden on the back ------------------------------------------------------------
    k._bvh = None; spot = lambda x, y, lift=0.0: k.on_body((x, y, 3), (0, 0, -1), lift)
    k.bone('crest2', (0, .34, 1.24), 'body', (0, .40, 1.50)); k.bone('crest3', (0, -.72, 1.12), 'body', (0, -.84, 1.36))
    for i, (x, y, s) in enumerate(((0, .16, .15), (0, -.08, .20), (0, -.38, .18))): moss(k, (x, y, 3), (0, 0, -1), s, ('#47743f', '#7aa650', '#b5d57c'), count=22, hang=.7, seed=30 + i, jump=.12, tuft=.11, thick=.035)
    top_, _ = spot(0, -.05)
    # leaves that lie on the roof around the berries: (foot, tip) in the drawing, on which plane x
    for a, b, W, bare, lift in (((350, 250), (322, 281), .24, 0, .15), ((372, 250), (404, 287), .20, 0, .16), ((392, 252), (447, 330), .25, 0, .17), ((405, 248), (487, 307), .20, 0, .18)):
        p, n = at_x(*a, -.12), V(-.2, 0, .9); q, m_ = lie_on(k, eye_, ray(*b), .10)
        p[0], q[0] = min(p[0], -.05), min(q[0], -.05)
        for sx in (1, -1): f = V(sx, 1, 1); leaf_(p * f, q * f, (n + m_) * f, W, 'body', .24, .02 + .08 * r.uniform(), 'bare' if bare else None, face=0)
    def sprout(foot, tips, bone, group=None):
        for tip, W, up, bend in tips: leaf_(foot, at_x(*tip), up, W, bone, bend, .10, group, face=2.0)
    sprout(spot(0, .38, -.02)[0], (((209, 226, .05), .15, (0, .3, 1), .28), ((299, 212, -.05), .15, (0, .3, 1), .34), ((262, 205, .22), .13, (.4, 0, 1), .25)), ['body', 'crest2'])
    sprout(spot(0, -.02, .0)[0], (((273, 150, .06), .19, (0, -.8, .6), .20), ((421, 180, -.06), .25, (0, .5, 1), .26), ((352, 172, .34), .20, (.7, 0, .7), .22)), 'body', 'bare')
    sprout(spot(0, -.70, -.01)[0], (((458, 204, .10), .16, (0, .9, .5), .20), ((514, 246, -.04), .15, (0, -.2, 1), .28), ((480, 212, .28), .14, (.6, 0, .8), .25)), ['body', 'crest3'])
    for x, y, pl, s, b in ((310, 215, .02, .066, 0), (316, 226, .10, .050, 0), (356, 227, -.06, .070, 1), (374, 241, -.13, .072, 1), (402, 242, -.13, .068, 1), (391, 221, -.04, .074, 1), (369, 215, .07, .064, 1), (411, 216, .05, .066, 1), (425, 236, -.05, .064, 1), (436, 232, .06, .064, 1), (385, 232, .10, .070, 1), (404, 228, .16, .066, 1), (372, 226, .19, .066, 1), (456, 258, -.10, .058, 0), (471, 254, -.04, .054, 0), (460, 250, .12, .056, 0)):
        q = at_x(x, y, pl - .10 * b); bn = 'body' if b else ['body', 'crest2' if y < 230 and x < 330 else 'crest3']; gr = 'bare' if b else None
        if x < 330: k.add(tube([q - V(0, .0, s), q - V(0, .03, s + .10)], .012, 5, 3), LEAF, 'leaf2', bn, smooth=True)
        k.add(orb(q, s, 11, 7), grad('z', (q[2] - s, '#9a2a45'), (q[2], BERRY), (q[2] + s, '#e4717f')), 'gem', bn, smooth=True, group=gr, glow=.03)
        k.add(orb(q + unit(V(-.62, .38, .55)) * s * .97, s * .15, 5, 4), '#6d1c33', 'hide', bn, group=gr)
    k._bvh = None

    # Saddle: a wooden frame ----------------------------------------------------------
    top = V(0, -.17, 1.41)
    k.sockets(top, top + V(-.17, .42, .23), (-.68, -.06, .97), 'body', (0, 1.45, .74), 'head', (0, .87, 1.28))
    k.layer = 'saddle'
    k.seat(top, .60, .44, .40, shell=LEATHER, rim=BEAM, panel=LEATHER, emblem='leaves', caps=GOLD, lean=17)
    zf = top[2] - .125
    for sx in (-1, 1):
        k.add(box((sx * .255, -.17, zf), (.030, .43, .032), .008, segments=1), BEAM, 'wood', 'body')
        for y in (.26, -.60): k.add(box((sx * .255, y, zf), (.040, .045, .042), .010, segments=1), GOLD if y > 0 else lighter(BEAM, 1.15), 'metal' if y > 0 else 'wood', 'body')
        for y in (.10, -.44):
            p, n = k.on_body((sx * .24, y, 3), (0, 0, -1), -.03); k.add(tube([p, V(sx * .25, y, zf)], .034, 7, 3), BEAM, 'wood', 'body')
    for y in (.18, -.50): k.add(box((0, y, zf - .005), (.25, .028, .026), .008, segments=1), BEAM, 'wood', 'body')
    k.handle((-.235, .25, zf + .03), (.235, .25, zf + .03), .27, (0, .10, 1), .028, grip=LEATHER, wood=BEAM, bone='body')
    P, O = k.loop((0, -.12, .72), (0, 1, 0), 62, 478, 44, .045)
    k.strap(P, O, .125, .016, LEATHER, EDGE)
    for a in (22, 158): Q, W_ = k.loop((0, -.12, .72), (0, 1, 0), a - 1, a + 1, 3, .03); k.buckle(Q[1], W_[1], np.cross(W_[1], V(0, 1, 0)), .075)
    for sx in (-1, 1):
        q = V(sx * .76, -.06, 1.08); g, n = k.on_body(*around(-.06, .72)(90 - sx * 38), .03)
        k.strap([g, (g + q) / 2 + V(sx * .01, 0, .02), q + V(0, 0, .01), q - V(0, 0, .02)], [n, n, V(sx, 0, .3), V(sx, 0, 0)], .05, bone='body', color=LEATHER, edge=EDGE); k.stirrup(q, .05, 'body', side=sx)

    k.layer = 'reinforced'
    for sx in (-1, 1):
        k.add(box((sx * .255, -.60, zf), (.044, .030, .046), .008, segments=1), GOLD, 'metal', 'body')
        for y in (.03, -.32): k.add(box((sx * .258, y, zf), (.036, .035, .038), .006, segments=1), GOLD, 'metal', 'body')
        Q, W_ = k.loop((0, -.12, .72), (0, 1, 0), 206 if sx < 0 else 334, 207 if sx < 0 else 335, 3, .026); k.buckle(Q[1], W_[1], np.cross(W_[1], V(0, 1, 0)), .072, emblem=True)
    k.add(tube([top + V(-.12, -.40, .40), top + V(0, -.41, .435), top + V(.12, -.40, .40)], .036, 7, 7), GOLD, 'metal', 'seat', smooth=True)
    k.layer = 'advanced'
    for sx in (-1, 1): k.gem((sx * .297, .26, zf), (sx, 0, 0), (0, 0, 1), .030, '#8df06a', 'body'); k.gem((sx * .294, -.32, zf), (sx, 0, 0), (0, 0, 1), .026, '#8df06a', 'body')
    k.gem(top + V(0, -.375, .425), (0, .9, .3), (0, 0, 1), .040, '#8df06a', 'seat')

    k.layer = 'armor'
    ray = around(0, .66); cells = []
    for sx in (-1, 1):
        for a0, a1, y0, y1 in ((-14, 24, .40, .58),):
            cells.append(lambda u, v, sx=sx, a0=a0, a1=a1, y0=y0, y1=y1: ray(90 - sx * (90 - a0 - (a1 - a0) * u), y0 + (y1 - y0) * (v - .25 * abs(u * 2 - 1) * v)))
    plates(k, cells, '#8d8578', lift=.105, bone=['body', 'neck1'])

    k.layer = 'bags'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.52, .84), (-sx, 0, 0), .05); o = unit(V(sx, -.10, .06)); p = V(sx * max(abs(p[0]), .50), -.52, .86)
        k.bag(p, o, (0, 0, 1), (.28, .30, .15), LEATHER, 'body', buckle=False); k.buckle(p + o * .165 + V(0, 0, -.02), o, (0, 0, 1), .032, bone='body'); k.leaves(p + o * .155 + V(0, 0, -.10), o, (0, 0, 1), .06, 'body')
        k.strap([V(sx * .27, -.52, zf), V(sx * .40, -.52, zf - .06), p + o * .06 + V(0, 0, .15)], [V(0, 0, 1), V(sx * .6, 0, .8), V(sx, 0, .5)], .06, bone='body', color=LEATHER, edge=EDGE)
    # axe on the left, rope on both sides
    a, b = V(-.850, -.27, .64), V(-.735, -.31, 1.07); w = unit(b - a); o = V(-1, 0, .05)
    k.add(tube([a, (a + b) / 2 + V(-.008, 0, 0), b], [.026, .021, .023], 8, 7), BEAM, 'wood', 'body', smooth=True)
    k.add(tube([a + w * .03, a + w * .16], .029, 8, 4), LEATHER, 'leather', 'body', smooth=True); k.add(ring(a + w * .17, w, .027, .009, 9, 4), GOLD, 'metal', 'body'); k.add(ring(a + w * .02, w, .027, .009, 9, 4), GOLD, 'metal', 'body')
    blade = [(-.045, -.050, .024), (-.045, .045, .024), (.05, -.045, .022), (.05, .045, .022), (.155, -.105, .003), (.170, .0, .003), (.155, .095, .003), (.09, -.055, .014), (.09, .055, .014)]
    fr = np.eye(4); fr[:3, 0], fr[:3, 1], fr[:3, 2], fr[:3, 3] = V(0, 1, 0) - w * w[1], w, o, b - w * .045
    k.add(hull([(x, y, z * s) for x, y, z in blade for s in (-1, 1)], .003).at(fr), lambda v, n: mix('#6f7278', '#d5dbe0', smooth(-.30 + .06, -.30 + .15, v[:, 1])), 'metal', 'body', smooth=25)
    k.strap([V(-.27, -.29, zf), V(-.42, -.29, zf - .04), a + w * .27 + o * .03], [V(0, 0, 1), V(-.6, 0, .8), V(-1, 0, .3)], .045, bone='body', color=LEATHER, edge=EDGE); k.add(ring(a + w * .26, w, .032, .010, 9, 4), LEATHER, 'leather', 'body')
    for sx, y in ((-1, -.385), (1, -.30)):
        for i in range(2):
            c = V(sx * (.845 + .012 * i), y + .012 * i, .84 - .012 * i); k.add(ring(c, (sx, .10 * (i - 1), .05), .062 + .006 * i, .012, 16, 5, 1.75, (0, 0, 1)), ('#cfa468', '#bf9257', '#d8b27a')[i], 'rope', 'body', smooth=True)
        k.add(tube([V(sx * .66, y, 1.02), V(sx * .855, y, .97), V(sx * .875, y, .93), V(sx * .83, y, .91)], .012, 5, 8), LEATHER, 'leather', 'body')
    k.roll((-.27, -.665, zf + .10), (.27, -.665, zf + .10), .085, '#6f8257'); 
    for sx in (-1, 1): k.strap([V(sx * .20, -.57, zf + .02), V(sx * .20, -.60, zf + .03), V(sx * .20, -.655, zf + .012)], V(0, 0, 1), .045, bone='body', color=LEATHER, edge=EDGE)
    k.layer = 'decor'
    for sx in (-1, 1):
        k.lantern((sx * .30, .27, zf + .02), .042, '#ffd56a', 'body', hook=.03)
        P, O = k.loop((0, .16, .72), (0, 1, 0), 156 if sx < 0 else 24, 157 if sx < 0 else 25, 3, .03); k.banner(P[1], O[1], (0, 0, 1), (.13, .24), '#5d7f45', bone='body')
        k.rein([V(sx * .21, .29, zf + .20), V(sx * .21, .52, 1.15), V(sx * .150, .74, .99), V(sx * .13, .84, .93)], .010, LEATHER, ['body', 'neck1', 'head'])
