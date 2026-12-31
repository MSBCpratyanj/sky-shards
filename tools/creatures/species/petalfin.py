from sculpt import *
import sculpt

VIOLET, DEEP, LILAC, BELLY, SHADE = '#7e6199', '#604a86', '#bd9acb', '#ffd0ae', '#f0bfa4'
PINK, ROSE, PEACH, PALE, CYAN = '#f58fa6', '#dd6b98', '#f6c1a2', '#ffdccb', '#59f0ea'
LEATHER, EDGE = '#6b4756', '#8f6472'

# Skin with painterly facets, and fins with fine veins
sculpt.PAINT['silk'] = dict(sculpt.PAINT['smooth'], cell=.17, line=.07, lip=.08, tone=.085, facet=.07, sky=.09, ao=.65, fade=.55, warm=.08, stroke=.07)
sculpt.PAINT['veil'] = dict(sculpt.PAINT['fin'], vein=.26, veins=6, slope=1.5, tint=(1.30, 1.26, 1.22), rim=.30, mottle=.12, warm=.07)
for _s in ('silk', 'veil'): kit.PAINTED[_s] = sculpt._painted(_s)

class Look:
    """The camera of the drawing, seen from the body that leans back in it: turns a place in docs/reference/petalfin.png
    (cut at 0, 90 and enlarged 1.5 times) into a ray, so that eyes, gills and spots sit where they are drawn."""
    def __init__(s, k):
        g = k.guide; a, e = math.radians(g['turn']), math.radians(g['high']); d = V(-math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e)); r = unit(np.cross(V(0, 0, 1), d)); u = np.cross(d, r); o = V(g['at']) + d * g['wide'] * g['lens'] / 36
        T = rot('x', k.guide_pose['body'][0]).T; J = k.bones['body']['at']; s.d, s.r, s.u, s.o, s.k = T @ d, T @ r, T @ u, J + T @ (o - J), g['lens'] / 36 * 1080
    def way(s, x, y): return unit(-s.d + s.r * (x / 1.5 - 540) / s.k - s.u * (90 + y / 1.5 - 448.5) / s.k)

def ribbon(P, width, up, shape, rows=8, cols=4, puff=.10, lip=.05, twist=0.0):
    """A long petal along a curve: P = its middle line, shape = half widths from foot to tip. It may bend sideways like a hook."""
    c = curve(P, rows + 1); W = np.gradient(c, axis=0); v, f, a_, c_ = [], [], [], []; X = [-1.0] + list(np.linspace(-1, 1, cols + 1)) + [1.0]; m_ = len(X)
    for i in range(rows + 1):
        t = i / rows; w = unit(W[i]); n = unit(V(up) - w * (V(up) @ w)); n = rot(w, twist * t) @ n if twist else n; s = np.cross(w, n); half = np.interp(t, np.linspace(0, 1, len(shape)), shape) * width * .5
        for j, x in enumerate(X):
            under = j in (0, m_ - 1); v.append(c[i] + s * half * x * (.90 if under else 1) + n * (puff * width * (1 - x * x) * math.sin(math.pi * min(t * .85 + .12, 1)) - lip * width * under * (1 - .6 * t))); a_.append(t); c_.append(x)
    for i in range(rows):
        for j in range(m_ - 1): a = i * m_ + j; f.append((a, a + m_, a + m_ + 1, a + 1))
    m = M(v, f); q = m.v[list(m.f[len(m.f) // 2])]
    if np.cross(q[1] - q[0], q[2] - q[0]) @ V(up) < 0: M_flip(m)
    return sculpt._place(m, a_, c_)

def mend(m):
    """Takes out the folded triangles (two on the same three points) that thinning leaves on the middle line of a clay skin:
    they would show as black specks."""
    n = {}
    for q in m.f: n[frozenset(q)] = n.get(frozenset(q), 0) + 1
    m.f = [q for q in m.f if n[frozenset(q)] == 1]; return m

def build(k):
    k.zoom = 1.45; k.texture = 2048; k.warm = .4; k.light = 1.2
    k.guide = dict(turn=37, high=6, at=(0, -.56, .69), wide=5.17, lens=130, floor=-.6)
    k.guide_pose = {'body': (5, 0, 0), 'wing_l_a': (18, 8, 6), 'wing_l_b': (3, 5, 3), 'wing_l_c': (0, 5, 2), 'wing_r_a': (47.8, 2.2, 39.2), 'wing_r_b': (-15.7, 2.4, -29.6), 'wing_r_c': (-23.9, -5.4, -9.3), 'tail2': (12, 0, 0), 'tail3': (8, 0, 0)}
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.15, 1.3), 'root', (0, .45, 1.32))
    k.bone('neck1', (0, .62, 1.32), 'body'); k.bone('head', (0, .82, 1.33), 'neck1', (0, 1.24, 1.30))
    k.bone('eye_l', (-.45, 1.0, 1.42), 'head')
    k.chain([f'tail{i}' for i in range(1, 6)], [(0, -.45, 1.08), (0, -.66, .74), (0, -.964, .56), (0, -1.30, .60), (0, -1.69, .68), (0, -2.9, .95)], 'body')
    k.chain(['wing_l_a', 'wing_l_b', 'wing_l_c'], [(-.42, .42, 1.32), (-1.067, .209, 1.293), (-1.908, -.025, 1.635), (-2.891, -.291, 1.734)], 'body')
    k.bone('fin1_l', (-.26, 1.05, 1.50), 'head', (-.28, 1.15, 1.74))
    for i, (y, z) in enumerate(((.58, 1.66), (.28, 1.68), (0, 1.66))): k.bone(f'crest{i + 1}', (0, y, z), 'neck1' if i == 0 else 'body', (0, y - .30, z + .38))
    k.bone('fin2', (0, -.74, 1.50), 'tail1', (0, -1.30, 2.10))
    look = Look(k); seen = lambda x, y: k.on_body(look.o, look.way(x, y))

    # Wings: their edges at rest, from the drawing -----------------------------
    F = [(-.307, .845, 1.271), (-.585, .761, 1.225), (-.852, .377, 1.281), (-1.186, .123, 1.319), (-1.552, .042, 1.492), (-2.162, -.085, 1.722), (-2.62, -.18, 1.766), (-2.905, -.271, 1.721)]
    B = [(-.36, -.247, 1.135), (-.496, -.286, 1.061), (-.615, -.363, 1.031), (-.75, -.423, 1.034), (-.868, -.377, 1.13), (-1.023, -.467, 1.104), (-1.178, -.541, 1.091), (-1.308, -.509, 1.211), (-1.586, -.691, 1.215), (-1.759, -.733, 1.247), (-1.912, -.735, 1.296), (-2.084, -.671, 1.387), (-2.412, -.569, 1.495), (-2.732, -.39, 1.61), (-2.904, -.273, 1.718)]
    LIP = [(.15, 1.25, 1.35), (0, 1.26, 1.365), (-.17, 1.21, 1.35), (-.35, 1.12, 1.30), (-.50, 1.01, 1.262), (-.58, .88, 1.255)]
    edge = curve(LIP[1:] + F[1:], 80)

    # Body: a broad flat head, a slim trunk that runs out into a long tail --------
    c = Clay(.02); FIT = Clay(.03)
    for q in (c, FIT):
        q.ball((0, .16, 1.265), (.46, .74, .455)); q.ball((0, .74, 1.29), (.51, .47, .35), .12); q.ball((0, .99, 1.315), (.50, .28, .205), .12); q.ball((0, -.36, 1.40), (.31, .56, .32), .14)
        q.limb([(0, -.30, 1.16), (0, -.425, 1.035), (0, -.558, .88), (0, -.734, .673), (0, -.967, .54), (0, -1.304, .60), (0, -1.686, .678), (0, -1.941, .742)], [.24, .20, .135, .085, .058, .042, .032, .026], .10, 'tail')
    c.limb([(-.24, .46, 1.32)] + [V(p) + V(0, -.07, .035) * (1 - i / 4) for i, p in enumerate(F[1:5])] + [V(-1.80, -.02, 1.60)], [.17, .125, .100, .066, .032, .014], .12, 'arm', ((0, 0, 1), .70), 20)
    c.limb([V(p) - V(0, .035, .035) for p in LIP], [.052, .054, .052, .050, .046, .042], .05, 'lip', count=20)
    c.ball((-.440, .985, 1.395), (.095, .115, .105), .07)
    body = mend(c.mesh(8600)); whole = FIT.mesh(3500)
    def line(v): # where the back begins: over the lip, under the eye, along the front of the wing
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]; near = np.argmin((x[:, None] + edge[:, 0]) ** 2 + (y[:, None] - edge[:, 1]) ** 2, 1); l = edge[near, 2]
        tail = np.interp(y, [-2.0, -1.69, -1.3, -.967, -.734, -.558, -.40, -.2, .2, .5], [.710, .640, .555, .48, .61, .84, 1.10, 1.26, 1.36, 1.34])
        return np.where((x > .54) | (y > .50), l, tail)
    def low(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]; a = mix(BELLY, SHADE, .70 * smooth(1.10, .80, z) * smooth(-1.0, -.4, y)); a = mix(a, '#f8d4b6', .9 * smooth(.032, .010, c.near('lip', v)))
        a = mix(a, '#d9849d', smooth(-.75, -1.4, y)); return mix(a, '#ffdcc6', smooth(.62, .85, x))
    def high(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]; a = mix(VIOLET, DEEP, .8 * smooth(.3, -.6, y)); a = mix(a, LILAC, .60 * smooth(.80, 1.20, y) + .20 * smooth(.35, .6, x))
        a = mix(a, ROSE, smooth(-.75, -1.55, y)); return mix(a, '#c486bf', smooth(1.2, 2.2, x))
    wing = ['body', 'wing_l_a', 'wing_l_b', 'wing_l_c']
    k.add(body, low, 'silk', ['body', 'neck1', 'head'] + wing[1:] + [b.replace('_l_', '_r_') for b in wing[1:]] + [f'tail{i}' for i in range(1, 6)], fit=True, smooth=True, glow=lambda v, n: .055 * smooth(.02, -.10, v[:, 2] - line(v)),
          over=(high, lambda v, n: v[:, 2] - line(v) + .015 * n[:, 2], .010))
    skin_of(k, body)

    # Face --------------------------------------------------------------------
    p, n = seen(480, 306); p = p - n * .032; k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    eye2(k, p, unit(V(-1, .50, .06)), .084, '#a27a9f', bulge=.80)
    q = [seen(*p) for p in curve([(302, 340), (335, 326), (375, 334), (420, 360), (470, 377), (496, 378)], 22)]; q = [(p, n) for p, n in q if p[0] < -.02]; f = V(-1, 1, 1)
    sculpt.line(k, [(p + n * .1, -n) for p, n in [(p * f, n * f) for p, n in q[::-1]] + q], .0060, '#b98f7c', rings=40, sink=.6)
    knob = left_half(Clay(.012).limb([(-.255, 1.05, 1.45), (-.268, 1.075, 1.565), (-.280, 1.115, 1.665), (-.283, 1.165, 1.690)], [.064, .052, .060, .066], .02).mesh(620))
    k.add(knob.mirror(), grad('z', (1.47, VIOLET), (1.58, '#a86a9c'), (1.72, '#cf7a9c')), 'silk', ['head', 'fin1_r'], smooth=True)      # one horn only, on the far side, as drawn
    for x, y, s in ((590, 418, .92), (657, 432, 1.0), (717, 457, .84)):                                   # shining gills, lying in a soft rim
        p, n = seen(x, y); up_ = look.r * .50 + look.u * .86; up_ = up_ - look.d * ((up_ @ n) / (look.d @ n)); p = p - n * .004; fr = frame(p, n, up_);  # all lean the same way in the picture
        slit = lambda v: v + np.outer(-.9 * (v[:, 1] / s) ** 2, V(1, 0, 0))
        k.add(hug(k, orb((0, 0, 0), (.066 * s, .152 * s, .012), 14, 7).bend(slit).at(fr), p, n, .003, .09), '#d8a48e', 'smooth', 'skin', mirror=True, smooth=True)
        k.add(hug(k, orb((0, 0, 0), (.055 * s, .138 * s, .022), 14, 7).bend(slit).at(fr), p, n, .007, .09), along(p - fr[:3, 1] * .13, p + fr[:3, 1] * .13, (0, '#2fc4cc'), (1, '#8dfbf0')), 'glow', 'skin', glow=.55, mirror=True, smooth=True)
    r = np.random.default_rng(3)
    for x, y, s in ((556, 243, .14), (590, 264, .12), (622, 258, .13), (655, 252, .13), (522, 262, .09), (692, 262, .10), (560, 280, .08), (630, 284, .08)):       # light spots
        p, n = seen(x, y); m = plume(p + (V(0, 1, 0) - n * n[1]) * s * .5, (r.uniform(-.2, .2), -1, 0), n, s, s * .66, 'round', .0, 0, 3, 2, 0); m = hug(k, m, p, n, .003); m.q[:, 2] = 0; k.add(m, '#a78dc8', 'smooth', 'body', smooth=True, mirror=True)

    # Wings: great petals ------------------------------------------------------
    m, W = fin([(-.70, .40, 1.27)] + F[3:], B, 52, 7, .05, .010); u, w = W.uv.T
    col = mix('#ffb99c', '#fb9cc6', smooth(.06, .34, u + .20 * (1 - w))); col = mix(col, '#d29adc', .65 * smooth(.40, .62, u) * smooth(1.05, .35, w)); col = mix(col, '#f69abc', .8 * smooth(.74, 1.0, u)); col = mix(col, '#ffbcb4', .75 * smooth(.76, 1.0, w))
    col = mix(col, '#9d7cc0', .85 * smooth(.20, .06, w + .10 * u) * smooth(.75, .35, u))
    k.add(m, col, 'veil', wing, glow=.075, mirror=True, smooth=True)
    k.add(tube(W.B, .011, 4, 70, .8), along((-.4, 0, 0), (-2.7, 0, 0), (0, '#f9d3b6'), (1, '#ffc0c4')), 'smooth', wing, glow=.10, mirror=True, smooth=True)
    k.add(tube(W.F[14:], [.030, .026, .021, .016, .012], 6, 40, .9), along((-.9, 0, 0), (-2.9, 0, 0), (0, '#f6d0b4'), (1, '#ffc2c0')), 'smooth', wing, glow=.05, mirror=True, smooth=True)

    # Back: a few large scales, the crest, the fin -------------------------------
    for y, count, size in ((-.24, 3, .30), (-.42, 4, .28), (-.58, 3, .26), (-.72, 3, .22)):
        for i in range(count):
            a = 90 + (i - (count - 1) / 2) * 44; s, d = around(y, 1.36)(a); p, n = k.on_body(s, d, .004)
            m = plume(p + (V(0, 1, 0) - n * n[1]) * .06, V(p[0] * .3, -1, -.10 if y > -.5 else -.40), n, size, size * .80, 'round', .03, .02, 5, 4, .02); m = hug(k, m, p, n, .006, .25)
            k.add(m, mix(mix(VIOLET, DEEP, r.uniform(.2, .9)), mix(LILAC, '#e0a0b4', r.uniform(0, .8)), np.clip(m.t * 1.5 - .95, 0, 1)), 'petal2', 'body' if y > -.5 else ['body', 'tail1'], smooth=60, group='bare' if y > -.7 else None)
    def petal(P, wd, up, bone, c0, c1, c2=PALE, group=None, shape=(.50, .86, 1.0, .92, .66, .30, .02), **kw):
        m = ribbon(P, wd, up, shape, **kw); m.q[:, 2] = 1; k.add(m, mix(mix(c0, c1, np.clip(m.t * 1.6, 0, 1)), c2, .85 * np.clip(m.t * 1.7 - .80, 0, 1)), 'petal2', bone, smooth=60, group=group)
    side = (-1, .20, .30); other = (1, .20, .30)
    petal([(0, .70, 1.60), (0, .62, 1.84), (0, .48, 2.05)], .31, side, 'crest1', '#8a5a90', '#b8688e', '#d98aa4', shape=(1.0, .86, .68, .46, .22, .02))
    petal([(-.02, .45, 1.64), (-.02, .37, 1.97), (-.02, .27, 2.10), (-.02, .12, 2.15)], .25, side, 'crest1', '#e08098', '#ffa8ba', shape=(.60, .90, 1.0, .92, .70, .36, .03), group='bare')
    for q, wd, up, b in (([(.03, .22, 1.62), (.03, -.04, 1.97), (.03, -.36, 2.32)], .29, side, 2), ([(-.07, .37, 1.64), (-.08, .31, 1.90), (-.08, .16, 2.06)], .17, side, 2), ([(-.05, .17, 1.64), (-.08, -.19, 1.87), (-.09, -.54, 2.12)], .27, side, 2), ([(.09, .14, 1.62), (.14, -.16, 1.85), (.18, -.44, 2.06)], .25, other, 2),
                         ([(-.07, .02, 1.66), (-.13, -.24, 1.74), (-.18, -.48, 1.74)], .20, (-.8, 0, .8), 3), ([(.07, .02, 1.66), (.13, -.24, 1.74), (.18, -.48, 1.74)], .20, (.8, 0, .8), 3)):
        petal(q, wd, up, f'crest{b}', *(('#b3608f', '#cf74a0') if b == 3 else ('#dd7090', '#ffa2b6')), group='bare')
    f, G = fin([(0, -.62, 1.62), (0, -.72, 1.80), (0, -.81, 1.95), (0, -.93, 2.13), (0, -1.11, 2.25), (0, -1.29, 2.30), (0, -1.50, 2.36)], [(0, -.90, 1.50), (0, -1.09, 1.79), (0, -1.20, 1.90), (0, -1.285, 1.985), (0, -1.255, 2.05), (0, -1.285, 2.14), (0, -1.38, 2.25), (0, -1.495, 2.355)], 22, 5, 0)
    f.v[:, 0] += .028 * np.sin(G.uv[:, 1] * math.pi) * (1 - G.uv[:, 0]); g = f.mirror(); fu, fv = G.uv.T; pic = mix(mix('#9a78bc', '#cb88c6', smooth(0, .5, fu)), '#ec8cb6', .7 * smooth(.5, 1, fu) + .35 * smooth(.6, 1, fv))
    for m in (f, g): k.add(m, pic, 'veil', ['tail1', 'fin2'], smooth=True)
    k.add(tube(G.F[::10], [.030, .026, .018, .006], 6, 14), along(G.F[0], G.F[-1], (0, DEEP), (.6, '#b070ae'), (1, '#e58fb0')), 'smooth', ['tail1', 'fin2'], smooth=True)
    k.add(tube(G.B[::5], [.012, .010, .006], 4, 24), along(G.B[0], G.B[-1], (0, VIOLET), (1, PALE)), 'smooth', ['tail1', 'fin2'], smooth=True)

    # Tail petals, belly fins ------------------------------------------------------
    LONG = (.10, .22, .48, .80, 1.0, .96, .70, .30, .02); up = V(-.80, -.10, .50)
    for q, wd, b, c0, c1, sh in (([(-.01, -1.80, .715), (-.08, -2.20, .855), (-.17, -2.59, .99), (-.27, -2.987, 1.20)], .29, 'tail5', '#cf6398', '#f08fbc', LONG), ([(-.02, -1.88, .73), (-.07, -2.27, .726), (-.15, -2.79, .727), (-.22, -3.30, .748)], .31, 'tail5', '#d9679b', '#f59cb6', LONG),
                                 ([(0, -1.60, .655), (-.02, -1.98, .614), (-.05, -2.33, .531), (-.10, -2.747, .517)], .20, ['tail4', 'tail5'], '#a85c9a', '#cf62a0', (.10, .5, .86, 1.0, .92, .70, .42, .18, .02))):
        for s_ in (1, -1): petal([V(p) + up * .006 * s_ for p in q], wd, up * s_, b, c0, c1, c2=PALE if b == 'tail5' else '#e07fae', shape=sh, rows=10, puff=.06 * s_)
    for sx in (-1, 1): petal([(sx * .16, .12, .90), (sx * .22, -.06, .82), (sx * .26, -.26, .80)], .17, (sx * .7, 0, .7), 'body', '#cf9a86', '#d9a2a0', PEACH)
    k._bvh = None; trunk(k, whole)

    # Saddle: a pad over the back ---------------------------------------------
    top = V(0, -.46, k.on_body((0, -.46, 3), (0, 0, -1))[0][2] + .080)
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
    g = V(0, .04, k.on_body((0, .04, 3), (0, 0, -1))[0][2] + .055)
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
