from sculpt import *
import sculpt

# Colours of the field guide
WOOL, WOOL2, DEEP, ROSE = '#ad90b8', '#d3aecd', '#8b7198', '#f3cfda'
FUR, FUR2, FACE, FACE2, HOOF = '#a48c86', '#cfb6ae', '#bb9f96', '#e8d0c8', '#4a383f'
HORN, HORN2, WINE, HIDE_ = '#1e4d56', '#427c81', '#7d4152', '#5e3c33'
PAINT['wool'] = dict(cell=.105, line=.05, thin=.022, lip=.10, tone=.055, warm=.06, fade=.40, relief=.0004, facet=.085, mottle=.12, big=4, stroke=.13, stretch=(1, 1, 1), fine=48, bump=.0020, edge=.14, width=.016, rough=.96, sky=.24)
kit.PAINTED['wool'] = sculpt._painted('wool')

def puffs(core, count, size, keep, seed, gap=.80, tries=9000):
    """Lumps of wool of many sizes, crowded together on a mesh; only x <= 0, Clay makes the other half. size(p, n, r) = radius."""
    r = np.random.default_rng(seed); me = kit._to_bl(core); me.update(); F = core.f; A = np.array([p.area for p in me.polygons]); C = np.array([p.center for p in me.polygons]); N = np.array([p.normal for p in me.polygons]); bpy.data.meshes.remove(me)
    out = []
    for i in r.choice(len(F), tries, p=A / A.sum()):
        p, n = C[i].copy(), N[i]
        if p[0] > 0: continue
        R = size(p, n, r)
        if p[0] > -.42 * R: p[0] = 0
        elif p[0] > -.80 * R: continue
        if not keep(p, n) or any(np.linalg.norm(p - q) < gap * (R + s) for q, s, _ in out): continue
        out.append((p, R, unit(n * V(p[0] != 0, 1, 1)) if p[0] == 0 else n))
        if len(out) >= count: break
    return out

def wool(k, lumps, tris, bones, voxel=.02, soft=.022, core=None, under=None, fit=True, base=(0, 0)):
    """Lumps melted together, dark in the seams, rosy where the light falls. under(v) = how far it is cream fur instead of wool."""
    c = Clay(voxel)
    for p, R in core or []: c.ball(p, R)
    for p, R, n in lumps: c.ball(p, V(1.10, 1.02, .80) * R, soft, frame((0, 0, 0), n, (0, .2, 1))[:3, :3])
    m = heal(c.mesh(tris, 2)); v = c._fold(m.v); P = np.array([l[0] for l in lumps]); S = np.array([np.max(l[1]) for l in lumps]); D = np.linalg.norm(v[:, None] - P[None], axis=2) - S[None]
    D2 = np.linalg.norm(m.v[:, None] * V(1, 1, 1) - (P * V(-1, 1, 1))[None], axis=2) - S[None]; D2[:, P[:, 0] == 0] = 9; D = np.sort(np.concatenate([D, D2], 1), 1); gap = D[:, 1] - D[:, 0]
    tone = np.random.default_rng(5).uniform(-.10, .10, len(P))[np.argmin(np.linalg.norm(v[:, None] - P[None], axis=2) - S[None], 1)]
    lo, hi = base if base != (0, 0) else (m.v[:, 2].min(), m.v[:, 2].max())
    def col(q, n):
        light = smooth(-.55, .95, n[:, 2] + .18 * n[:, 1] + .9 * (smooth(lo, hi, q[:, 2]) - .5) + tone); a = mix(mix(DEEP, WOOL, smooth(0, .45, light)), WOOL2, smooth(.35, .85, light)); a = mix(a, ROSE, .55 * smooth(.75, 1.0, light) * smooth(.2, .9, n[:, 2]))
        a = mix(a, a * np.array([.58, .46, .66]), .85 * smooth(.050, .0, gap))
        return a if under is None else mix(a, mix(FUR, FUR2, smooth(-.7, .7, n[:, 2] + .3 * n[:, 1])) * (1 - .30 * smooth(.035, 0, gap))[:, None], under(q))
    k.add(m, col, 'wool', bones, smooth=True, fit=fit); return m

def heal(m, rounds=12):
    """Triangles that the simplification folded over become dark slits: their corners move to the middle of their neighbours."""
    for _ in range(4):                                                                      # edges with more or fewer than two faces: folds inside the skin
        e = {}
        for q in m.f:
            for i in range(len(q)): x = tuple(sorted((q[i], q[(i + 1) % len(q)]))); e[x] = e.get(x, 0) + 1
        odd = [x for x, n in e.items() if n != 2]; to = np.arange(len(m.v))
        if not odd: break
        for a, b in odd:
            if to[a] == a and to[b] == b: m.v[a] = (m.v[a] + m.v[b]) / 2; to[b] = a
        faces = {}
        for q in m.f:
            q = [int(to[i]) for i in q]; q = tuple(x for i, x in enumerate(q) if x != q[i - 1])
            if len(q) > 2 and len(set(q)) == len(q): faces.setdefault(tuple(sorted(q)), []).append(q)
        used = [q[0] for q in faces.values() if len(q) == 1]; keep = sorted({i for q in used for i in q}); new = {i: j for j, i in enumerate(keep)}; m = M(m.v[keep], [tuple(new[i] for i in q) for q in used])
    F = [q[:3] for q in m.f] + [(q[0], q[2], q[3]) for q in m.f if len(q) > 3]; F = np.array(F); near = [set() for _ in m.v]
    for a, b, c in F: near[a] |= {b, c}; near[b] |= {a, c}; near[c] |= {a, b}
    for _ in range(rounds):
        n = np.cross(m.v[F[:, 1]] - m.v[F[:, 0]], m.v[F[:, 2]] - m.v[F[:, 0]]); N = np.zeros_like(m.v)
        for i in range(3): np.add.at(N, F[:, i], n)
        N /= np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]; u = n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
        mid = np.array([m.v[list(q)].mean(0) if q else m.v[i] for i, q in enumerate(near)]); span = np.array([np.linalg.norm(m.v[list(q)] - m.v[i], axis=1).mean() if q else 1 for i, q in enumerate(near)])
        pit = np.sum((mid - m.v) * N, 1) > .45 * span; m.v[pit] = mid[pit]                              # single corners that sank in
        N2 = np.array([N[list(q)].mean(0) if q else N[i] for i, q in enumerate(near)]); bad = np.sum(u * N2[F].mean(1), 1) < .30
        if not bad.any(): break
        for i in np.unique(F[bad]): m.v[i] = m.v[list(near[i])].mean(0)
    return m

def build(k):
    k.texture = 2048; k.warm = .3; k.green = 1
    k.guide = dict(size=(720, 660), turn=36, high=9, at=(0, -.02, 1.06), wide=3.60, lens=120)
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.276, 1.30), 'root', (0, .184, 1.38)); k.bone('chest', (0, .368, 1.42), 'body', (0, .736, 1.45))
    k.bone('neck1', (0, .773, 1.44), 'chest'); k.bone('head', (0, .994, 1.46), 'neck1', (0, 1.552, 1.345)); k.bone('jaw', (0, 1.319, 1.161), 'head', (0, 1.764, 1.092)); k.bone('eye_l', (-.34, 1.45, 1.50), 'head')
    k.bone('ear_l', (-.414, 1.171, 1.414), 'head', (-.86, .92, 1.29))
    TAIL = [V(0, -1.214, 1.42), V(0, -1.50, 1.22), V(0, -1.60, .98), V(0, -1.66, .76)]
    k.chain(['tail1', 'tail2', 'tail3'], TAIL, 'body')
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], [(-.38, .515, 1.02), (-.42, .580, .58), (-.42, .515, .16), (-.42, .736, .06)], 'chest')
    k.chain(['leg2_l_a', 'leg2_l_b', 'leg2_l_c'], [(-.36, -.736, 1.02), (-.42, -.626, .60), (-.43, -.791, .16), (-.43, -.570, .06)], 'body')
    legs = [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc']; r = np.random.default_rng(12)

    # Skin: barrel, great round haunches, pillars of legs ------------------------------------
    c = Clay(.022)
    c.ball((0, .10, 1.28), (.56, .82, .50)); c.ball((0, -.68, 1.28), (.52, .56, .52), .14); c.limb([(0, .60, 1.36), (0, 1.06, 1.42)], [.46, .36], .12)
    c.ball((-.35, -.72, 1.05), (.285, .44, .46), .06, tag='haunch'); c.ball((-.36, .53, 1.00), (.26, .32, .36), .06)
    c.limb([(-.38, .53, .98), (-.415, .56, .66), (-.42, .54, .40), (-.42, .515, .16)], [.25, .222, .205, .215], .07, 'leg'); c.limb([(-.37, -.72, .90), (-.42, -.66, .62), (-.43, -.74, .38), (-.43, -.791, .16)], [.27, .215, .190, .205], .07, 'leg'); c.floor(.13, .04)
    body = heal(c.mesh(5000))
    def hide(v, n): return mix(mix(FUR, FUR2, smooth(-.7, .75, n[:, 2] * .8 + .5 * n[:, 1] + .35 * (smooth(.2, 1.3, v[:, 2]) - .5))), '#c9a48e', .35 * smooth(.75, .2, v[:, 2]))
    k.add(body, hide, 'wool', ['body', 'chest', 'neck1'] + legs, fit=True, smooth=True); skin_of(k, body)

    # Shaggy trousers over cloven hooves
    for leg, x, y0, y1 in (('leg1', -.42, .54, .515), ('leg2', -.43, -.73, -.791)):
        for low, wide, zz in ((.175, .236, .36),):                                  # a ragged hem of fur
            q = V(x, y1, 0); m = tube([(x, y1 + (y0 - y1) * .8, zz), (x, y1 + (y0 - y1) * .3, (zz + low) / 2), (x, y1, low)], [wide * .72, wide * .95, wide], 26, 5, cap=False); e = len(m.v) - 26; m.v[e:, 2] += np.where(np.arange(26) % 2, -.040, .016) * r.uniform(.3, 1.6, 26)
            inner = m.v[e:].copy(); mid = inner.mean(0); m = M(np.vstack([m.v, mid + (inner - mid) * .82 + V(0, 0, .03)]), m.f + [(e + a, e + (a + 1) % 26, e + 26 + (a + 1) % 26, e + 26 + a) for a in range(26)])
            k.add(m, lambda v, n: hide(v, n * V(1, 1, .3) + V(0, 0, .25)), 'wool', [leg + '_l_b', leg + '_l_c'], mirror=True, smooth=True)
        for sx in (-1, 1):
            pts = [(sx * (.010 + a), b, q) for a, b, q in ((0, -.215, 0), (.185, -.185, 0), (.250, .04, 0), (.190, .27, 0), (.05, .305, 0), (0, .24, 0), (0, -.17, .21), (.165, -.14, .21), (.195, .05, .215), (.140, .185, .205), (.015, .185, .20))]
            k.add(hull(pts, .020).move((x, y1, .002)), grad('z', (0, '#33262d'), (.06, HOOF), (.20, '#6d5862')), 'horn2', leg + '_l_c', mirror=True, smooth=25)

    # The cloak of wool ----------------------------------------------------------------------
    core = [((0, .32, 1.56), (.50, .54, .48)), ((0, .78, 1.26), (.40, .27, .42)), ((0, -.30, 1.54), (.46, .50, .30)), ((0, -.86, 1.50), (.30, .36, .24)), ((-.36, .22, 1.22), (.24, .36, .34)), ((-.37, .52, 1.04), (.265, .33, .30))]
    g = Clay(.03); [g.ball(p, R) for p, R in core]; hump = g.mesh(3000)
    def edge(p): return p[2] - np.interp(p[1], [-1.3, -.8, -.35, -.10, .25, .60, 1.2], [1.46, 1.42, 1.32, 1.00, .84, .84, .82])
    def size(p, n, q): return q.uniform(.90, 1.12) * np.interp(p[2], [.9, 1.3, 1.7, 1.95], [.110, .145, .220, .275]) * (1.0 if p[1] < .75 else .88)
    lumps = puffs(hump, 110, size, lambda p, n: edge(p) > 0 and not (p[1] > .98 and p[2] > 1.25), 7, .56)
    lumps += [(V(*p), q, V(-1, 0, 0)) for p, q in (((-.60, .30, .88), .165), ((-.60, .53, .82), .165), ((-.55, .10, .98), .150), ((-.50, .74, .88), .145), ((-.63, .43, .98), .150))]
    cloak = wool(k, lumps, 11000, ['body', 'chest', 'neck1'], .02, .015, core, lambda v: smooth(.95, .84, v[:, 2]) * smooth(.38, .48, np.abs(v[:, 0])), base=(.8, 2.1))
    # a pile of lumps over the tail, a ball at its end
    rear = [(V(*p), q, V(0, -1, 0)) for p, q in (((0, -1.13, 1.62), .20), ((-.17, -1.18, 1.46), .17), ((0, -1.36, 1.58), .19), ((-.11, -1.44, 1.42), .165), ((-.13, -1.34, 1.62), .14), ((0, -1.40, 1.30), .16), ((0, -1.52, 1.50), .13))]
    wool(k, rear, 1500, ['body', 'tail1'], .02, .014, base=(.95, 1.85))
    puff = [(TAIL[3] + V(-abs(math.sqrt(1 - z * z) * math.cos(a)), math.sqrt(1 - z * z) * math.sin(a), z) * .125, .112, V(0, 0, 1)) for z, a in ((.95, 0), (-.95, 0), (.45, 1.57), (.45, .52), (.45, -.52), (.45, -1.57), (-.35, 1.15), (-.35, .05), (-.35, -1.0))]
    wool(k, puff, 1100, ['tail3'], .016, .014, [(TAIL[3], .13)], fit=False, base=(.4, .95))
    k.add(tube([(0, -1.40, 1.36), (0, -1.50, 1.20), TAIL[2], TAIL[3]], [.070, .058, .050, .055], 9, 9), mix(DEEP, WOOL, .5), 'coat', ['tail1', 'tail2', 'tail3'], smooth=True)

    # Head -----------------------------------------------------------------------------------
    h = Clay(.018); h.ball((0, 1.20, 1.48), (.385, .36, .36)); h.ball((0, 1.48, 1.310), (.345, .29, .270), .14); h.ball((0, 1.58, 1.215), (.290, .23, .195), .10); h.ball((-.20, 1.40, 1.27), (.17, .22, .17), .08); h.ball((-.395, 1.50, 1.50), (.07, .09, .08), .06, cut=True); skull = heal(h.mesh(3200))
    k.add(skull, lambda v, n: mix(mix(FACE, FACE2, smooth(-.65, .55, n[:, 2] + .45 * n[:, 1])), '#b79a8f', .5 * smooth(1.18, 1.02, v[:, 2])), 'wool', ['head'], smooth=True)
    hold = skin_of(k, skull)
    p, n = k.on_body((-1.5, 1.500, 1.475), (1, 0, 0), -.018); k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1); eye2(k, p, unit(V(-1, .60, .05)), .072, '#8f7568'); fr = frame(p, unit(V(-1, .60, .05)), (0, 0, 1))
    k.add(tube([p + fr[:3, :3] @ V(.090 * math.cos(a), .078 * math.sin(a) - .004, .030 + .012 * math.sin(a)) for a in np.linspace(.0, 3.14, 9)], [.006, .015, .021, .024, .025, .024, .021, .015, .006], 7, 16), mix(FACE, FACE2, .35), 'wool', 'head', mirror=True, smooth=True)
    # nose, a small sad mouth
    p, n = k.on_body((0, 3, 1.385), (0, -1, 0)); q = Clay(.010); q.ball(p + V(0, -.012, .014), (.112, .052, .046)); q.ball(p + V(0, .004, -.034), (.045, .044, .042), .03); q.ball(p + V(-.062, .045, -.008), (.024, .022, .014), .012, cut=True)
    k.add(q.mesh(700), lambda v, n: mix('#4f3238', '#94686a', smooth(.0, .9, n[:, 2])), 'horn2', 'head', smooth=True)
    k.add(tube([k.on_body((0, 3, z), (0, -1, 0))[0] for z in (1.35, 1.27, 1.19)], .0075, 5, 6), '#6b4c4a', 'hide', 'head', smooth=True)
    line(k, [(V(x, 3, 1.190 - 1.3 * x * x), (0, -1, 0)) for x in np.linspace(-.19, .19, 13)], .0095, '#6b4c4a', rings=24)
    # cap of wool with a fringe between the eyes
    ccore = [((0, 1.12, 1.76), (.38, .35, .30)), ((-.30, 1.00, 1.46), (.16, .16, .30))]; g = Clay(.03); [g.ball(p, R) for p, R in ccore]
    cap = puffs(g.mesh(1600), 40, lambda p, n, q: q.uniform(.88, 1.14) * np.interp(p[2], [1.3, 1.7, 2.0], [.115, .145, .215]), lambda p, n: n[2] > -.35 and not (p[1] > 1.32 and p[2] < 1.72) and not (p[2] < 1.55 and p[1] > 1.12), 4, .62)
    cap += [(V(*p), q, V(0, 1, 0)) for p, q in (((0, 1.50, 1.76), .15), ((-.17, 1.44, 1.76), .15), ((-.11, 1.55, 1.63), .110), ((0, 1.64, 1.57), .115), ((0, 1.725, 1.465), .078), ((-.27, 1.36, 1.67), .13), ((-.060, 1.685, 1.53), .075))]
    wool(k, cap, 4800, ['head', 'neck1'], .018, .015, ccore, fit=False, base=(1.2, 2.15))
    # horns: rings of flat faces, in around the head
    path = curve([V(-.24, 1.22, 1.68), V(-.46, 1.27, 1.60), V(-.68, 1.27, 1.60), V(-.84, 1.23, 1.74), V(-.85, 1.19, 1.94), V(-.76, 1.19, 2.10), V(-.62, 1.22, 2.20)], 15); t = np.linspace(0, 1, 15)
    m = tube(path, list(np.interp(t, [0, .25, .5, .75, .92, 1], [.150, .168, .150, .100, .046, .005])), 9, 15); a = np.round(m.t * 14); k.add(m, mix(mix(HORN, HORN2, smooth(.0, .95, m.t)), '#69a59c', .4 * smooth(.6, 1, m.t)) * np.where(a % 2, 1.07, .93)[:, None], 'horn2', 'head', mirror=True, smooth=False)
    for i in range(1, 11): k.add(ring(path[i], path[min(i + 1, 14)] - path[i - 1], np.interp(t[i], [0, .25, .5, .75, .92, 1], [.150, .168, .150, .100, .046, .005]) * .985, .0085, 14, 4), '#1f4d55', 'horn2', 'head', mirror=True, smooth=True)
    # ears: broad, rosy inside
    b, w, face = V(-.35, 1.20, 1.42), V(-.84, -.48, -.20), unit(V(-.38, .80, .20)); EAR = (.45, .86, 1.0, .94, .72, .40, .04)
    m = plume(b, w, -face, .62, .30, EAR, .20, -.12, 8, 5, .04); m.q[:, 2] = .2; k.add(m, mix(FACE, FACE2, .25 + .5 * m.t), 'velvet', ['head', 'ear_l'], mirror=True, smooth=True)
    m = plume(b + face * .014 + unit(w) * .02, w, -face, .58, .265, EAR, .20, -.12, 8, 5, 0); M_flip(m); x_ = np.abs(m.q[:, 1] * 2 - 1); m.q[:, 2] = .6
    k.add(m, mix(mix('#c27672', '#f0ada0', np.clip(.2 + m.t, 0, 1)), FACE2, smooth(.60, .85, np.maximum(x_, smooth(.78, 1, m.t)))), 'petal2', ['head', 'ear_l'], mirror=True, smooth=True)

    # A little rock with crystals on the left flank; a saddle takes its place ----------------------
    skin_of(k, join([body, cloak])); k.group = 'bare'
    p, n = k.on_body((-3, .27, 1.58), (1, 0, 0), -.02); fr = frame(p, unit(n + V(-.6, 0, .25)), (0, 0, 1))
    for i in range(9): a = i * 2 * math.pi / 9; k.add(rock(p + fr[:3, :3] @ V(math.cos(a) * .175, math.sin(a) * .125 - .02, .035), V(.080, .080, .075) * r.uniform(.8, 1.25), i, 12, .010), ['#6d5a68', '#867280', '#5d4c5a'][i % 3], 'slate', ['body', 'chest'], smooth=False)
    k.add(rock(p + fr[:3, :3] @ V(0, -.02, .0), (.12, .14, .10), 3, 12, .010), '#5d4c5a', 'slate', ['body', 'chest'], smooth=False)
    for y, z, w, L, q in ((.0, .04, (-.34, -.18, 1), .46, .080), (.12, .03, (-.40, .20, .9), .25, .056), (-.12, .0, (-.55, -.75, .60), .28, .055), (-.04, -.02, (-.9, -.35, .55), .19, .042)): gemstone(k, p + V(-.06, y, z), w, L, q, '#4fd3cf', ['body', 'chest'], .22, int(L * 100))
    k.group = None

    # Heavy cargo saddle ----------------------------------------------------------
    F = Clay(.03); F.ball((0, .10, 1.28), (.56, .82, .50)); F.ball((0, -.68, 1.28), (.54, .56, .52), .14); F.ball((-.34, -.70, 1.04), (.265, .40, .44), .06)
    for p, R in core: F.ball(p, R)
    for p, R, _ in lumps + rear: F.ball(p, R * .98, .14)
    trunk(k, F.mesh(4000))
    top = V(0, -.313, 2.15); axis = (0, 1, 0)
    k.sockets(top, top + V(-.18, .423, .24), (-.52, -.11, 1.78), 'body', (0, 1.95, 1.10), 'head', (0, 1.15, 2.30))
    k.layer = 'saddle'
    ray = around(0, 1.42)
    def pad(u, v): return ray(90 + (u * 2 - 1) * np.interp(v, [0, .15, .5, .85, 1], [74, 84, 88, 86, 80]), .13 - .82 * v)
    m, B, O, on = drape(k, pad, 18, 9, .020, .030, 3); k.add(m, HIDE_, 'leather', 'skin', smooth=50); trim(k, B, O, .020, '#8a5c48', 'leather')
    k.seat(top, .66, .56, .44, color=WINE, shell='#4a2c30', rim=GOLD, rim_kind='metal', panel=WINE, emblem=None, caps=GOLD, sag=.07)
    zb = k.on_body((0, -.31, 4), (0, 0, -1))[0][2]
    k.add(hull([top + V(x, y, z) for x, y, z in ((-.22, .31, -.12), (.22, .31, -.12), (-.22, -.31, -.12), (.22, -.31, -.12), (-.30, .30, zb - top[2] - .05), (.30, .30, zb - top[2] - .05), (-.30, -.31, zb - top[2] - .05), (.30, -.31, zb - top[2] - .05))], .03), '#4a2c30', 'leather', 'body')
    k.handle(top + V(-.20, .386, -.12), top + V(.20, .386, -.12), .32, (0, .10, 1), .034)
    k.girth((0, -.20, 1.32), axis, 140, 400, .13, .030, 34)
    C, X = (0, .40, 1.40), (0, .74, .67)
    P, O_ = k.loop(C, X, 0, 354, 60, .030); k.strap(P, O_, .125, .020, closed=True)
    for a in (208, 332): Q, W = k.loop(C, X, a - 3, a + 3, 3, .048); k.buckle(Q[1], W[1], Q[2] - Q[0], .105, GOLD)
    for sx in (-1, 1):
        k.strap([(sx * .30, -.11, 2.03), (sx * .45, -.11, 1.98), (sx * .56, -.11, 1.84), (sx * .58, -.11, 1.76)], [(sx * .3, 0, 1), (sx * .6, 0, .8), (sx, 0, .3), (sx, 0, 0)], .07, .014, bone='body')
        k.add(box((sx * .57, -.11, 1.745), (.085, .105, .014), .006), GOLD, 'metal', 'body'); k.add(box((sx * .57, -.11, 1.764), (.070, .090, .008), .004, segments=1), DARK, 'leather', 'body')
    k.layer = 'reinforced'
    for sx in (-1, 1):
        k.add(tube([top + V(sx * .20, .386, -.12), top + V(sx * .31, .33, -.17), top + V(sx * .325, .09, -.15), top + V(sx * .33, -.14, -.13), top + V(sx * .30, -.33, -.03)], .026, 6, 16), GOLD, 'metal', 'seat', smooth=True)
        Q, W = k.loop((0, -.20, 1.32), axis, 199 if sx < 0 else -21, 201 if sx < 0 else -19, 3, .050); k.buckle(Q[1], W[1], (0, 0, 1), .105, GOLD)
        for a in (232, 252): a = a if sx < 0 else 540 - a; Q, W = k.loop(C, X, a - 1, a + 1, 3, .042); k.add(box((0, 0, .008), (.075, .020, .016), .006, segments=1).at(frame(Q[1], W[1], Q[2] - Q[0])), GOLD, 'metal', 'skin')
        for v in (.08, .92): a, b = on(.5 + sx * .20, v); k.add(ring(a + b * .012, b, .050, .015, 12, 5), GOLD, 'metal', 'skin', smooth=True)
    Q, W = k.loop(C, X, 268, 272, 3, .048); gp, gn = Q[1], W[1]
    k.add(slab([(x * .135, y * .19) for x, y in ((0, 1), (.62, .55), (1, 0), (.62, -.55), (0, -1), (-.62, -.55), (-1, 0), (-.62, .55))], .022, .007).at(frame(gp, gn, (0, 0, 1))), GOLD, 'metal', 'skin')
    k.layer = 'advanced'
    k.gem(gp + gn * .022, gn, (0, 0, 1), .098, '#62dbe8')
    for sx in (-1, 1): k.gem(top + V(sx * .30, .36, -.05), (sx, .5, 0), (0, 0, 1), .045, '#62dbe8', 'seat')
    k.layer = 'armor'
    for i, y in enumerate((.30, .47, .64)):                                       # bands of metal over the hump in front of the rider
        P, O_ = k.loop((0, y, 1.45), axis, 38 + 5 * i, 142 - 5 * i, 13, .030); k.strap(P, O_, .175, .024, '#7f7390', GOLD, ['chest', 'body', 'neck1'], 'metal')
        for j in (1, 6, 11): k.add(ball(P[j] + O_[j] * .028, (.020, .020, .020), 1), GOLD, 'metal', ['chest', 'body', 'neck1'], smooth=True)
    k.layer = 'bags'
    c = V(0, -.98, 1.99); hx, hy, hz = .36, .205, .15
    base = [k.on_body((x, c[1] + y, 4), (0, 0, -1))[0] for x in (-.2, .2) for y in (-.11, .11)]
    k.add(box(c - V(0, 0, hz + .015), (hx * 1.02, hy * 1.02, .018), .006, segments=1), WOOD, 'wood', 'body')
    for q in base: k.add(tube([q - V(0, 0, .06), V(q[0], q[1], c[2] - hz)], .030, 6, 2), WOOD, 'wood', 'body')
    for i in range(3):
        z = c[2] - hz + .055 + i * .098
        for s in (-1, 1): k.add(box((0, c[1] + s * hy, z), (hx + .02, .014, .036), .006, segments=1), WOOD, 'wood', 'body'); k.add(box((s * hx, c[1], z), (.014, hy + .02, .036), .006, segments=1), lighter(WOOD, .88), 'wood', 'body')
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.add(box((sx * (hx - .025), c[1] + sy * (hy - .025), c[2]), (.022, .022, hz + .025), .005, segments=1), lighter(WOOD, .7), 'wood', 'body')
            k.add(tube([(sx * .20, c[1] + sy * (hy + .022), c[2] + hz + .03), (sx * .205, c[1] + sy * (hy + .030), c[2]), (sx * .20, c[1] + sy * (hy + .022), c[2] - hz - .02)], .014, 5, 5), '#c49a63', 'rope', 'body', smooth=True)
    k.add(box(c + V(0, 0, .02), (hx * .95, hy * .93, .08), .02, segments=1), '#2f5a56', 'cloth', 'body')
    for x, y, w, L, q in ((0, 0, (0, .05, 1), .36, .065), (-.13, .03, (-.4, .1, 1), .25, .05), (.14, -.02, (.45, 0, 1), .27, .052), (-.23, -.04, (-.6, -.2, 1), .20, .042), (.24, .05, (.6, .2, 1), .20, .042), (.05, .10, (.1, .5, 1), .20, .042)): gemstone(k, c + V(x, y, .07), w, L, q, '#4fd3cf', 'body', .22, int(L * 100 + x * 50))
    k.layer = 'decor'
    for sx in (-1, 1):
        k.lantern((sx * (hx + .055), c[1] + .10, c[2] - .02), .085, '#ffd56a', 'body', hook=.05); k.add(tube([(sx * hx, c[1] + .10, c[2] + .02), (sx * (hx + .055), c[1] + .10, c[2] - .02)], .014, 5, 3), GOLD, 'metal', 'body')
        ps = [k.on_body(*ray(90 - sx * a, -.31), .075) for a in (42, 88)]; ts, end = ps[0][0], ps[1][0]; outw = unit(np.cross(V(0, 1, 0), end - ts)); outw = outw if outw[0] * sx > 0 else -outw; ts = ts + outw * .06
        size_ = (.34, float(np.linalg.norm(end - ts)) + .08); fr = frame(ts, outw, ts - end); w, h_ = size_[0] / 2, size_[1]
        k.add(slab([(-w, 0), (-w, -h_ * .74), (0, -h_), (w, -h_ * .74), (w, 0)], .012, .004).at(fr), GOLD, 'metal', 'body')
        k.add(slab([(-w * .84, -.02), (-w * .84, -h_ * .69), (0, -h_ * .92), (w * .84, -h_ * .69), (w * .84, -.02)], .018, .004).at(fr), WINE, 'cloth', 'body')
        cloud = [(-.095, -.02), (-.11, .03), (-.07, .065), (-.035, .05), (-.03, .10), (.02, .125), (.06, .10), (.055, .06), (.10, .055), (.115, .01), (.08, -.02), (-.095, -.02)]
        k.add(tube([(x, y - h_ * .42, .021) for x, y in cloud], .010, 5, 40).at(fr), '#f3dfcf', 'cloth', 'body', smooth=True)
        k.add(tube([(.012 + .032 * math.cos(a) * (1 - a / 9), .035 + .032 * math.sin(a) * (1 - a / 9) - h_ * .42, .021) for a in np.linspace(0, 6, 9)], .008, 5, 16).at(fr), '#f3dfcf', 'cloth', 'body', smooth=True)

