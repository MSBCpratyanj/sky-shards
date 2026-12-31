from sculpt import *

# Colours of the field guide
CREAM_, CREAM2, PLUM, PLUM2 = '#bb9489', '#f0d0c4', '#6d4b64', '#a07a92'
LEATHER, EDGE = '#63424c', '#8f6472'
TUFT = (.58, .84, .98, 1.0, .97, .80, .10)       # broad soft leaf: round, with a small point

def lamp_surface(name):
    """The glass of the lamps: like 'glow', but it throws no shadow on the forehead below."""
    mat = kit.material('glow').copy(); mat.name = name; t = mat.node_tree; end = t.nodes['OUT']; was = end.inputs[0].links[0].from_socket
    path, clear, both_ = (t.nodes.new('ShaderNode' + n) for n in ('LightPath', 'BsdfTransparent', 'MixShader'))
    for a, b in ((path.outputs['Is Shadow Ray'], both_.inputs[0]), (was, both_.inputs[1]), (clear.outputs[0], both_.inputs[2]), (both_.outputs[0], end.inputs[0])): t.links.new(a, b)
    return mat
kit.PAINTED['lamp'] = lamp_surface

def cap_of(m, val, lift, lip):
    """The part of a skin where val > 0, lifted off it, with a clean border that is turned in: a hood of its own."""
    me = kit._to_bl(m); me.update(); nn = np.empty(len(me.vertices) * 3); me.vertex_normals.foreach_get('vector', nn); nn = nn.reshape(-1, 3); bpy.data.meshes.remove(me)
    v, f, new, cut, edge = [], [], {}, {}, {}
    def keep(i):
        if i not in new: new[i] = len(v); v.append((m.v[i], nn[i]))
        return new[i]
    def between(a, b):
        key = (min(a, b), max(a, b))
        if key not in cut: t = val[a] / (val[a] - val[b]); cut[key] = len(v); v.append((m.v[a] + (m.v[b] - m.v[a]) * t, unit(nn[a] + (nn[b] - nn[a]) * t)))
        return cut[key]
    for q in m.f:
        o = []
        for a, b in zip(q, q[1:] + q[:1]):
            if val[a] > 0: o.append(keep(a))
            if (val[a] > 0) != (val[b] > 0): o.append(between(a, b))
        if len(o) > 2: f.append(tuple(o))
    for q in f:
        for a, b in zip(q, q[1:] + q[:1]): edge[(a, b)] = edge.get((a, b), 0) + 1
    P, N = V([p for p, _ in v]), V([n for _, n in v]); top = P + N * lift; low = {}; w = [tuple(x) for x in top]
    for a, b in list(edge):
        if (b, a) in edge: continue
        for i in (a, b):
            if i not in low: low[i] = len(w); w.append(tuple(P[i] - N[i] * lip))
        f.append((b, a, low[a], low[b]))
    return M(w, f)

def build(k):
    k.zoom = 1.3; k.texture = 2048; k.warm = True; k.light = 1.45
    k.guide = dict(turn=38, high=9, at=(0, -.50, 1.02), wide=4.55, lens=130)
    k.guide_pose = {'wing_l_a': (0, 31, 26), 'wing_r_a': (0, -31, -26), 'wing2_l_a': (0, 9, 30), 'wing2_r_a': (0, -9, -30)}
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.15, 1.0), 'root', (0, .45, 1.08))
    k.bone('neck1', (0, .50, 1.18), 'body'); k.bone('head', (0, .66, 1.28), 'neck1', (0, 1.15, 1.28)); k.bone('eye_l', (-.3, .9, 1.36), 'head')
    k.chain(['tail1', 'tail2'], [(0, -.60, .92), (0, -.92, .86), (0, -1.25, .74)], 'body')
    LEGS = (('leg1', .50, .05), ('leg2', .02, .02), ('leg3', -.60, -.05))
    for n, y, f in LEGS:
        k.chain([n + '_l_a', n + '_l_b', n + '_l_c'], [(-.34, y, .68), (-.45, y + f, .38), (-.48, y + f, .10), (-.48, y + f + .10, .03)], 'body')
    feel = [(-.14, .62, 1.56), (-.155, .56, 1.86), (-.19, .62, 2.11), (-.23, .83, 2.30), (-.27, 1.05, 2.25), (-.295, 1.16, 2.11)]
    k.chain(['ant_l_1', 'ant_l_2', 'ant_l_3', 'ant_l_4'], [feel[0], feel[1], feel[2], feel[4], (-.30, 1.19, 1.85)], 'head')

    # Body under the tufts ----------------------------------------------------
    c = Clay(.024)
    c.ball((0, .46, 1.03), (.45, .49, .45)); c.ball((0, -.16, 1.00), (.44, .54, .47), .15); c.ball((0, -.84, .87), (.41, .54, .40), .15); c.ball((0, .58, 1.22), (.34, .30, .34), .12)
    core = c.mesh(2200)
    k.add(core, grad('y', (-1.2, '#8d6a7d'), (-1.0, CREAM_), (-.30, CREAM_), (-.10, PLUM), (.22, PLUM), (.34, CREAM_)), 'smooth', ['body', 'neck1', 'tail1', 'tail2'], fit=True, smooth=True)
    skin_of(k, core)

    # Few broad tufts in clear layers, each row lies over the next one behind it ------
    r = np.random.default_rng(5); C, P, Q = (CREAM_, CREAM2), (PLUM, PLUM2), ('#80597a', '#b88aa2')
    #        middle of the ring (y, z), its lean, how many, length, width, stands off, down against back, colours, reach from the top
    rows = [(-1.26, .80, 0, 6, .30, .34, .20, .8, Q, 180), (-1.10, .84, 0, 9, .38, .38, .26, 1.0, C, 180), (-.82, .88, 0, 11, .42, .40, .28, 1.2, C, 180), (-.50, .94, 0, 11, .44, .40, .28, 1.2, C, 180), (-.20, .98, 0, 11, .44, .40, .28, 1.2, C, 180),
            (.02, .98, 5, 11, .42, .37, .26, 1.0, P, 180), (.24, 1.0, 10, 12, .42, .37, .28, 1.0, P, 180),
            (.44, .98, 16, 13, .42, .36, .28, 1.1, C, 180), (.56, 1.02, 30, 13, .42, .36, .30, 1.2, C, 180), (.62, 1.09, 46, 12, .42, .36, .30, 1.3, C, 180), (.64, 1.17, 60, 11, .36, .33, .30, 1.4, C, 180)]
    for j, (y, z, lean, count, L, wd, out, down, col, reach) in enumerate(rows):
        up_ = rot('x', lean) @ V(0, 0, 1)
        for i in range(count):
            a = math.radians(-180 + 360 * (i + .5 * (j % 2)) / count + r.uniform(-2.5, 2.5)); d = V(math.sin(a), 0, 0) + up_ * math.cos(a)
            p, n = k.on_body(V(0, y, z) + d * 3, -d, .004); flank = math.sqrt(max(1 - n[2] ** 2, 0)); high = smooth(.35, .85, n[2])
            w = V(0, -smooth(.92, .55, n[1]), 0) * (1 + .4 * (n[2] < -.3)) + V(0, 0, -down * flank); w = unit(w - n * (w @ n)); L_ = L * r.uniform(.92, 1.10)
            m = plume(p - w * L_ * .12, w + n * out, n, L_, wd * r.uniform(.94, 1.08), TUFT, .15, .16, 5, 4, .12, twist=r.uniform(-4, 4))
            c0, c1 = (mix(q, e, x) for q, e, x in zip(col, ('#7a5874', '#a881a2') if col is C and y < .3 else ('#a57c8e', '#dcb0bb'), (high * (.9 if y < .3 else .7) if col is C else 0,) * 2))
            t = np.clip(m.t * 1.25 - .10 + r.uniform(-.14, .14), 0, 1); q = mix(c0, c1, t); q = mix(q, '#d39b6e', .60 * smooth(.85, .5, m.v[:, 2]) * (col is C) * (y > .3)); q = mix('#8d647f', '#bb8ca2', t) if y < -1 and n[2] < .1 else q
            b = ['body', 'neck1'] if y > .4 else (['body', 'tail1', 'tail2'] if y < -.4 else 'body')
            k.add(m, q, 'plume', b, smooth=60, group='bare' if n[2] > .36 and -.3 < y < .6 else None)
    # plum tufts between the wings, two long ones under them
    for x, y, L, wd, el in ((-.12, .04, .44, .27, 24), (.12, .04, .44, .27, 24), (0, -.10, .50, .28, 28), (-.18, -.16, .46, .26, 16), (.18, -.16, .46, .26, 16), (-.08, -.32, .46, .26, 18), (.08, -.32, .46, .26, 18)):
        p, n = k.on_body((x, y, 3), (0, 0, -1), .03); e = math.radians(el); m = plume(p, (x * 1.2, -math.cos(e), math.sin(e)), n + V(0, .3, 0), L, wd, TUFT, .14, .12, 5, 4, .07)
        k.add(m, mix('#6d4e6c', '#a07a9c', np.clip(m.t * 1.1 + r.uniform(-.2, .1), 0, 1)), 'plume', 'body', smooth=60, group='bare' if y > -.1 else None)
    for sx in (-1, 1):
        for w, L, wd, z in (((sx * .72, -1, .12), .95, .13, 1.40), ((sx * 1.2, -.5, .02), .36, .22, 1.34)):
            m = plume((sx * .30, -.24, z), w, (sx * .3, 0, 1), L, wd, (.6, .9, 1, .96, .92, .84, .30), .22, .06, 6, 4, .10); k.add(m, mix('#573d54', PLUM2, .8 * m.t), 'plume', 'body', smooth=60)

    # Legs: short soft sleeves with a scalloped hem over dark tapered feet -------------------
    for n, y, f in LEGS:
        L = [n + '_l_a', n + '_l_b', n + '_l_c']; S_ = 28
        m = tube([(-.29, y, .82), (-.36, y + f * .3, .66), (-.43, y + f * .8, .47), (-.458, y + f, .33)], [.10, .142, .166, .158], S_, 8, cap=False)
        low = np.arange(len(m.v)) >= len(m.v) - S_; lobe = np.abs(np.sin(np.arange(S_) * math.pi * 7 / S_)); m.v[low, 2] -= .050 * lobe - .02
        inner = m.v[-S_:].copy(); mid = inner.mean(0); i0 = len(m.v); m = M(np.vstack([m.v, mid + (inner - mid) * .82 + V(0, 0, .03)]), m.f + [(i0 - S_ + a, i0 - S_ + (a + 1) % S_, i0 + (a + 1) % S_, i0 + a) for a in range(S_)])
        k.add(m, grad('z', (.28, '#eecabf'), (.50, '#e2bdb2'), (.80, CREAM_)), 'velvet', ['body'] + L[:2], mirror=True, smooth=True)
        foot = tube([(-.460, y + f, .42), (-.472, y + f * 1.1, .28), (-.482, y + f * 1.2, .13), (-.486, y + f * 1.25, .03), (-.486, y + f * 1.25, .0)], [.136, .132, .104, .084, .060], 14, 10)
        k.add(foot, grad('z', (0, '#6a4a63'), (.12, '#835c79'), (.36, '#956e88')), 'hide', L[1:], mirror=True, smooth=True)

    # Head: a plum mask in the collar, under a cream hood that runs out into soft points --------
    h = Clay(.014); h.ball((0, .74, 1.345), (.370, .345, .268)); h.ball((0, 1.04, 1.235), (.240, .215, .165), .26); h.ball((-.24, .92, 1.36), (.12, .16, .13), .07)
    skull = h.mesh(4200); mask = lambda v, n: mix(mix('#8a5c74', '#a97f93', smooth(1.02, 1.36, v[:, 2])), '#a27890', .6 * smooth(.85, .60, v[:, 1]))
    x, y, z = np.abs(skull.v[:, 0]), skull.v[:, 1], skull.v[:, 2]; ph = np.degrees(np.arctan2(x, y - .72))
    low = np.interp(ph, [0, 9, 18, 28, 38, 50, 64, 80, 96, 112, 135, 180], [1.165, 1.205, 1.310, 1.375, 1.415, 1.445, 1.475, 1.480, 1.465, 1.43, 1.42, 1.42]) + .034 * np.abs(np.sin(np.radians(ph) * 5.5)) * smooth(20, 40, ph)
    hood = cap_of(skull, z - low, .026, .004)
    k.add(hood, lambda v, n: mix('#cba398', '#e6bbb2', smooth(-.2, .8, n[:, 2] * .6 + n[:, 1] * .5)), 'velvet', ['head', 'neck1'], smooth=50)
    k.add(cap_of(skull, low - z + .045, 0, .001), mask, 'smooth', ['head', 'neck1'], smooth=True)
    hold = skin_of(k, skull)
    p, n = k.on_body((-1.5, .935, 1.355), (1, 0, 0), -.030); k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    eye2(k, p, unit(V(-1, .50, .05)), .100, '#4d3549')
    way = lambda a: V(math.sin(math.radians(a)), math.cos(math.radians(a)), 0)
    line(k, [(V(0, .95, 1.150 + .040 * (abs(a) / 75) ** 2) + way(a) * 1.5, -way(a)) for a in np.linspace(-75, 75, 15)], .0075, '#452f42', rings=32)
    p, n = k.on_body(V(0, .95, 1.27) + way(-20) * 1.5, -way(-20), .0); k.add(orb((0, 0, 0), (.012, .034, .012), 8, 6).at(frame(p, n, (0, 0, 1))), '#3a2536', 'hide', 'head', mirror=True, smooth=True)
    for (y, z), w, L, wd, col, o in (((.66, 1.52), (-.12, -.9, .34), .27, .24, ('#5f4560', '#866688'), .02), ((.62, 1.44), (-.22, -.9, -.05), .25, .20, ('#8f6c88', '#b591a6'), .0)):   # tufts behind the eye
        q, n = k.on_body((-2, y, z), (1, 0, 0), o); m = plume(q, V(*w) + n * .10, n, L, wd, TUFT, .10, .20, 4, 4, .10); k.add(m, mix(col[0], col[1], m.t), 'plume', ['head', 'neck1'], mirror=True, smooth=60)
    pad = cap_of(skull, np.where(skull.v[:, 0] < 0, 1 - ((skull.v[:, 1] - .685) / .125) ** 2 - ((skull.v[:, 2] - 1.385) / .105) ** 2, -1), .034, .002)
    k.add(pad, lambda v, n: mix('#a67d98', '#e0abb0', smooth(.85, .68, v[:, 1]) * smooth(1.45, 1.36, v[:, 2])), 'velvet', ['head', 'neck1'], mirror=True, smooth=50)
    for x, y, L in ((-.20, .58, .26), (.20, .58, .26), (0, .56, .28)):                        # the hood runs out into tufts
        q, n = k.on_body((x, y, 3), (0, 0, -1), .030); m = plume(q, (x * 1.0, -1, .0), n, L, .30, TUFT, .12, .2, 4, 4, .07); k.add(m, mix('#e6c4b4', '#d8adb8', m.t), 'plume', ['head', 'neck1'], smooth=60)
    skin_of(k, core); k._bvh = hold

    # Feelers with lamps ----------------------------------------------------------
    ant = ['head', 'ant_l_1', 'ant_l_2', 'ant_l_3', 'ant_l_4']
    k.add(tube(feel, [.036, .033, .032, .031, .029, .028], 8, 24), grad('z', (1.5, '#62435a'), (2.3, '#8d667a')), 'smooth', ant, mirror=True, smooth=True)
    e = V(-.30, 1.185, 2.09)
    k.add(tube([e + V(0, 0, z) for z in (.055, .035, .005, -.020, -.030)], [.032, .058, .074, .072, .050], 14, 8), '#a87a80', 'smooth', 'ant_l_4', mirror=True, smooth=True)
    mid = e - V(0, 0, .142); lamp = orb((0, 0, 0), (.128, .128, .146), 20, 15); lamp.v[:, :2] *= (1 - .5 * lamp.v[:, 2:]) ; lamp = lamp.move(mid)
    a_ = lambda v: np.arctan2(v[:, 1] - mid[1], np.abs(v[:, 0]) - abs(mid[0]))
    def lit(v, n): z = v[:, 2] - mid[2]; return mix(mix('#f6d793', '#fff3cd', smooth(-.12, .03, z)), mix('#d4f7ea', '#58d3dc', smooth(.02, .13, z)), smooth(-.022, .022, z - .025 - .045 * np.abs(np.sin(a_(v) * 2.5))))
    k.add(lamp, lit, 'lamp', 'ant_l_4', glow=.22, mirror=True, smooth=True)

    # Wings: four broad leaves with fine shining veins ------------------------------------
    def wing(root, tip, chord, front, back, turn, bones, main, sub, nu, nv):
        """root, tip and chord (towards the front edge) as in the drawing; turn = the pose there (k.guide_pose), taken off again for the rest pose."""
        Q_ = (rot('z', turn[1]) @ rot('y', turn[0])).T; R = V(root); go = Q_ @ (V(tip) - R); length = np.linalg.norm(go); w = go / length; u_ = Q_ @ V(chord); chord = np.linalg.norm(u_ - w * (u_ @ w)); u_ = unit(u_ - w * (u_ @ w))
        T = np.append(np.linspace(0, .94, len(front) - 1), 1.0)
        F = [R + w * length * (t - .02 * (t < .01)) + u_ * chord * f for t, f in zip(T, front)]; B = [R + w * length * t - u_ * chord * b for t, b in zip(T, back)]
        k.chain(bones, [R + w * length * t for t in np.linspace(0, .97, len(bones) + 1)], 'body')
        m, W = fin(F, B, nu, nv, 0); nn = np.cross(w, u_); nn = nn if nn[2] > 0 else -nn; u, v = W.uv.T; m.v += np.outer(.05 * np.sin(v * math.pi) * np.sin(u * math.pi) * chord, nn); m.q[:, 2] = 0; s = np.abs(v - .5) * 2
        c = mix('#ff9f66', '#ec9fa8', smooth(.12, .50, u)); c = mix(c, '#ee86b8', smooth(.40, .88, u)); c = mix(c, '#b4d8d0', .85 * np.exp(-(s / .42) ** 2) * smooth(.03, .22, u) * smooth(.88, .30, u)); c = mix(c, '#b98ccb', .50 * smooth(.95, .35, s) * smooth(.12, .5, u)); c = mix(c, '#f8b9a4', .85 * smooth(.62, 1.0, s))
        k.add(m, c, 'fin', ['body'] + bones, glow=.07 + .12 * np.exp(-(s / .40) ** 2) * smooth(1, .3, u) + .22 * smooth(.72, 1, s), mirror=True, smooth=True, group='membrane')
        S = lambda a, b: V(W(a, b)) + nn * .05 * math.sin(b * math.pi) * math.sin(a * math.pi) * chord; veins = []
        def vein(uv, r0, r1, rings, sides=4): q = curve([V(*x) for x in uv], rings); veins.append(tube([S(*x) for x in q], list(np.linspace(r0, r1, rings)), sides, rings, .8, cap=False))
        vein([(.05, .50), (.3, .54), (.62, .47), (.94, .5)], main, .005, 18, 5)
        for i, a in enumerate(sub):
            for sg in (-1, 1):
                b = a + (.07 if sg > 0 else 0); k_ = 1 - .45 * a
                vein([(b, .515), (b + .11 * k_, .5 + sg * .08), (b + .20 * k_, .5 + sg * .19), (b + .25 * k_, .5 + sg * .31), (b + .32 * k_, .5 + sg * .43)], main * .70 * k_, .0030, 9)
                m0 = (b + .20 * k_, .5 + sg * .19); vein([m0, (m0[0] + .10 * k_, .5 + sg * .21), (m0[0] + .19 * k_, .5 + sg * .26), (m0[0] + .27 * k_, .5 + sg * .35)], main * .38, .0020, 6)
        X = join(veins); far = np.linalg.norm(X.v - R, axis=1) / length; edge = np.abs((X.v - R) @ u_) / chord
        k.add(X, mix(mix('#a4e9e2', '#c4f1eb', smooth(.2, .7, far)), '#f3e0e4', np.clip(smooth(.16, .46, edge) * .8 + smooth(.7, 1, far), 0, 1)), 'glow', ['body'] + bones, glow=.30 - .16 * smooth(.4, 1, far), mirror=True, smooth=True)
        rim = np.vstack([W.F, W.B[-2::-1]])[::4]; n_ = len(rim)
        k.add(tube(rim, [.015] * n_, 5, n_, .9), mix('#f9b597', '#fac9c4', smooth(.2, 1, np.linalg.norm(np.repeat(rim, 5, 0) - R, axis=1) / length)), 'glow', ['body'] + bones, glow=.12, mirror=True, smooth=True)
    wing((-.24, -.14, 1.44), (-1.40, -1.75, 2.44), (-.04, .85, .50), (.03, .24, .42, .53, .58, .59, .57, .52, .45, .33, 0), (.03, .12, .26, .40, .50, .56, .58, .55, .47, .32, 0), (31, 26), ['wing_l_a', 'wing_l_b', 'wing_l_c'], .018, (.10, .30, .48), 28, 8)
    wing((-.22, -.28, 1.31), (-1.46, -1.20, 1.13), (0, .20, .56), (.03, .24, .39, .48, .51, .49, .42, .31, .17, 0), (.03, .16, .30, .42, .50, .52, .47, .36, .20, 0), (9, 30), ['wing2_l_a', 'wing2_l_b'], .015, (.14, .38), 18, 7)

    # Saddle ----------------------------------------------------------------------
    gear = inflate(core, .085); trunk(k, gear)
    zt = k.on_body((0, 0, 3), (0, 0, -1))[0][2]; top = V(0, 0, zt + .085)
    k.sockets(top, top + V(-.17, .44, .25), (-.52, .15, top[2] - .43), 'body', (0, 1.30, 1.14), 'head', (0, .74, 1.66))
    ray = around(0, 1.02)
    def pad(u_, v_):
        half = np.interp(v_, [0, .15, .30, .5, .75, .92, 1], [66, 74, 62, 76, 84, 66, 50])
        return ray(90 + (u_ * 2 - 1) * half, .44 - .80 * v_)
    def pommel(u_, v_): return ray(90 + (u_ * 2 - 1) * 70, .33 + .13 * v_ - .05 * abs(u_ * 2 - 1))
    k.layer = 'saddle'
    m, B, O, on = drape(k, pad, 12, 10, .024, .026, 2); k.add(m, LEATHER, 'leather', 'skin', smooth=50); trim(k, B, O, .015, EDGE, 'leather', sides=4)
    m, B2, O2, on2 = drape(k, pommel, 12, 3, .046, .028, 1); k.add(m, LEATHER, 'leather', 'skin', smooth=50); trim(k, B2, O2, .013, EDGE, 'leather', sides=4)
    k.seat(top, .56, .42, .34, shell=LEATHER, rim=EDGE, rim_kind='leather', panel=LEATHER, emblem='leaves', caps=None, lean=16, sag=.04)
    for sx in (-1, 1): a, b = on(.5 + sx * .40, .72); k.leaves(a, b, (0, 0, 1), .10)
    zg = on2(.5, .5)[0][2]
    k.handle((-.21, .39, zg - .05), (.21, .39, zg - .05), top[2] + .25 - zg + .05, (0, .12, 1), .026, grip=LEATHER, bone='body')
    k.girth((0, .15, 1.02), (0, 1, 0), 115, 425, .085, .035, 32, buckles=(170, 10), color=LEATHER, edge=EDGE)
    k.girth((0, .50, 1.05), (0, .80, .60), 125, 415, .080, .070, 32, buckles=(180, 0, 228, 312), color=LEATHER, edge=EDGE)
    for sx in (-1, 1):
        q = V(sx * .54, .15, top[2] - .30); g = [k.on_body(*ray(90 - sx * a, .15), .050) for a in (30, 42, 50)]
        k.strap([p for p, _ in g] + [q + V(0, 0, .02), q - V(0, 0, .02)], [n for _, n in g] + [V(sx, 0, .3), V(sx, 0, 0)], .05, bone='body', color=LEATHER, edge=EDGE); k.stirrup(q, .05, 'body', side=sx)

    k.layer = 'reinforced'
    trim(k, B, O, .018); trim(k, B2, O2, .016)
    P_, O_ = k.loop((0, .50, 1.05), (0, .80, .60), 268, 272, 3, .084); k.buckle(P_[1], O_[1], (0, .6, 1), .085)
    k.layer = 'advanced'
    k.gem(P_[1] + O_[1] * .012, O_[1], (0, .6, 1), .072)
    for sx in (-1, 1): a, b = on2(.5 + sx * .40, .5); k.gem(a, b, (0, 0, 1), .036)
    k.gem(top + V(0, -.36, .36), (0, .95, .3), (0, 0, 1), .036, bone='seat')
    k.layer = 'armor'
    cells = []
    for sx in (-1, 1):
        for a0, a1, y0, y1 in ((38, 80, .44, .62), (4, 42, .48, .66)):
            cells.append(lambda u_, v_, sx=sx, a0=a0, a1=a1, y0=y0, y1=y1: ray(90 + sx * (90 - a0 - (a1 - a0) * u_), y0 + (y1 - y0) * (v_ - .25 * abs(u_ * 2 - 1) * v_)))
    plates(k, cells, '#8b7d96', lift=.060)
    k.layer = 'bags'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.30, 1.03), (-sx, 0, 0), .06); k.bag(p, n, (0, 0, 1), (.30, .24, .14), LEATHER, 'body', buckle=False)
        a, b = on(.5 + sx * .42, .92); k.strap([a, (a + p + n * .02) / 2 + n * .03, p + n * .05 + V(0, 0, .11)], n, .05, bone='body', color=LEATHER, edge=EDGE); k.buckle(p + n * .155 + V(0, 0, -.03), n, (0, 0, 1), .032, bone='body')
    k.layer = 'decor'
    for sx in (-1, 1):
        k.lantern(V(sx * .235, .44, zg + .14), .045, '#8ff5e6', 'body', hook=.04)
        k.rein([V(sx * .20, .41, zg + .13), V(sx * .34, .54, zg + .02), V(sx * .375, .80, 1.22)], .010, LEATHER, ['body', 'head'])
        a, b = on(.5 + sx * .455, .60); k.banner(a + b * .01, b, (0, 0, 1), (.12, .22), '#7b5a8c', bone='body')
