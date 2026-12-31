"""Facet, the Splitting Light: great cut crystals that float around a core. data/facet.json says where each of them is while it has the shape
of a guardian; the other shapes are made in the game by moving the bones. Light runs through it from violet on its left to gold on its right.
The game draws it with boss_prism.gdshader: what is smoother than .25 becomes glass there ('gem2'), the dark settings ('obsidian') do not."""
import json
from sculpt import *
from mycel_matron import huge, camera, lens, ramp, turned

PAINT['gem2'] = dict(cell=.42, tone=.13, facet=.07, mottle=.20, big=2.2, line=-.16, thin=.02, fade=.6, stroke=.07, stretch=(1, 1, .35), fine=14, edge=1.5, width=.022, rough=.13, sky=.10, bump=0, ao=.45, warm=.05)
PAINT['obsidian'] = dict(cell=.30, line=.10, thin=.02, lip=.10, tone=.10, facet=.09, mottle=.20, big=3, stroke=.10, stretch=(1, 1, 1), fine=26, edge=1.1, width=.016, rough=.42, metal=.45, sky=.24, bump=.001, warm=.06)
PAINT['gilt'] = dict(cell=.16, tone=.08, facet=.05, mottle=.20, big=5, stroke=.12, stretch=(1, 1, 1), fine=30, edge=1.1, width=.010, rough=.42, metal=.70, sky=.20, bump=.001)
RAINBOW = [(-3.2, '#6b3fc4'), (-2.2, '#5561e0'), (-1.1, '#3a9fe0'), (-.2, '#3fcfc4'), (.8, '#8fd888'), (1.6, '#f0c860'), (2.4, '#f2925a'), (3.2, '#e85f7a')]
NIGHT, NIGHT2, GILT, ICE = '#2b2140', '#6d5c86', '#dca957', rgb('#eaf6ff')


def hue(x, light=1.0): return np.array([np.interp(x, [s[0] for s in RAINBOW], [rgb(s[1])[i] for s in RAINBOW]) for i in range(3)]) * light


class Stone:
    """One grown and cut crystal from a to b: uneven sides, slanting shoulders, a point that is not in the middle."""
    def __init__(s, a, b, r, sides=6, seed=0, foot=.30, flat=.82, bevel=.055, shoulder=(.18, .56, .80)):
        q = np.random.default_rng(seed); a, b = V(a), V(b); s.L = L = np.linalg.norm(b - a); s.r, s.n, s.fr = r, sides, frame(a, b - a, (0, 1, .02) if abs(unit(b - a)[1]) < .9 else (0, 0, 1))
        s.w = [2 * math.pi * (i + q.uniform(-.17, .17)) / sides + q.uniform(0, .2) for i in range(sides)]; own = q.uniform(.88, 1.10, sides); tip = q.uniform(-.20, .20, 2); base = q.uniform(-.15, .15, 2)
        e = min(L * .30, r * 1.5); zs = (min(shoulder[0] * L, r * .8), shoulder[1] * L, L - e); s.rows = []
        for z, R, slant in ((zs[0], .86, .30), (zs[1], 1.03, .20), (zs[2], .84, .55)):
            s.rows.append([V(math.cos(w) * R * o, math.sin(w) * R * o * flat, 0) * r + V(0, 0, z + slant * r * q.uniform(-1, 1)) for w, o in zip(s.w, own)])
        s.low = s.rows[0]; p = [x for row in s.rows for x in row] + [V(base[0] + foot * math.cos(w), base[1] + foot * math.sin(w), 0) * r for w in (0, 2.1, 4.2)] + [V(tip[0], tip[1], 0) * r + V(0, 0, L), V(tip[0] * .5 + .10, tip[1] * .5, 0) * r + V(0, 0, L * .985)]
        m = hull(p, min(r * bevel, .03)); s.t = np.clip(m.v[:, 2] / L, 0, 1); s.mesh = m.at(s.fr)
    def world(s, p): return (s.fr @ np.append(p, 1))[:3]
    def ring(s, z):
        """Its corners at height z (0..1), in its own axes."""
        out = []
        for i in range(s.n): c = [row[i] for row in s.rows]; out.append(V(np.interp(z * s.L, [q[2] for q in c], [q[0] for q in c]), np.interp(z * s.L, [q[2] for q in c], [q[1] for q in c]), z * s.L))
        return out


def build(k):
    huge(k); k.zoom = 1.0; k.view = 'right'; data = json.load(open(os.path.join(ROOT, 'data', 'facet.json')))
    camera(k, size=(720, 860), turn=62, high=5, at=(0, 0, 4.25), wide=10.2, lens=70)
    core = V(data['core']); k.bone('root', (0, 0, 0)); k.bone('body', core, 'root', core + V(0, 0, .5))

    def glass(st, n, glow=.10, pale=.0, shift=0.0):
        x = st.mesh.v[:, 0] + shift; t = st.t; base = hue(x).T; deep = hue(x - .7, .16).T + rgb('#241848') * .55
        k.add(st.mesh, mix(mix(deep, base, smooth(.0, .50, t)), ICE, np.clip(pale + .55 * smooth(.62, 1, t), 0, 1)), 'gem2', n, smooth=False, glow=glow * (.4 + smooth(.3, 1, t)))

    for i, p in enumerate(data['prisms']):
        a, b, r = V(p['a']), V(p['b']), p['r']; n = p['name']; k.bones[n] = dict(at=a, parent='root', tail=b, radius=0.0); q = np.random.default_rng(40 + i); way = unit(b - a); part = n.split('_')[0].rstrip('0123456789'); side = -1 if (a + b)[0] < -.05 else 1
        if part == 'face': continue
        a, b = a - way * r * .32, b + way * r * .42; seed = 7 + i; thick = {'shoulder': 1.02, 'fore': 1.05, 'shin': 1.02}.get(part, .95)
        st = Stone(a, b, r * thick, 5 if part in ('crown', 'rib', 'flank') else 6, seed, foot=.52); L = st.L; glass(st, n)
        at_ = lambda ang, z, out=1.0: st.world(V(math.cos(ang) * r * out, math.sin(ang) * r * out * .82, z * L)); out_ = lambda ang: st.fr[:3, :3] @ V(math.cos(ang), math.sin(ang), 0)
        kin = {'shoulder': 4, 'fore': 3, 'hand': 3, 'foot': 3, 'shin': 2, 'crown': 1}.get(part, 2); start = q.uniform(0, 6.28)        # crystals grown out of its side
        for j in range(kin):
            g = start + j * 2.4; z = q.uniform(.34, .50) if part not in ('hand', 'foot') else q.uniform(.40, .52); size = q.uniform(.34, .48) * (1.15 if part in ('shoulder', 'fore') else 1); long_ = L * q.uniform(.36, .52) * (1.05 if part in ('hand', 'foot') else 1); d = unit(way + out_(g) * q.uniform(.22, .48))
            glass(Stone(at_(g, z, .52), at_(g, z, .52) + d * long_, r * size, 5, 200 + i * 6 + j, .6, .9, .08), n, .16, .10, .5 * (j % 2))
        # A setting of dark glass that holds it like a claw, with a golden edge, and light along two of its corners
        h = min(r * .27, L * .085) / L; zc = max(np.mean([c[2] for c in st.low]) / L + h * .9, .19); lo, mid, hi, top_ = (st.ring(z) for z in (zc - h, zc, zc + h, zc + h * 2.7)); rad = lambda v, f: V(v[0] * f, v[1] * f, v[2])
        for e in range(st.n):
            f = (e + 1) % st.n; pts = [rad(x, w) for x, w in ((lo[e], 1.02), (lo[f], 1.02), (lo[e], 1.07), (lo[f], 1.07), (mid[e], 1.13), (mid[f], 1.13), (hi[e], 1.07), (hi[f], 1.07), (hi[e], 1.0), (hi[f], 1.0))] + [rad((top_[e] + top_[f]) / 2, w) for w in (1.0, 1.07)] + [rad((mid[e] + mid[f]) / 2, 1.24)]
            k.add(hull(pts, min(r * .035, .016)).at(st.fr), lambda v, nn: mix(NIGHT, NIGHT2, smooth(-.5, .9, nn[:, 2])), 'obsidian', n, smooth=False)
            c = rad((mid[e] + mid[f]) / 2, 1.215)
            if e % 2 == 0: k.add(hull([c + V(0, 0, z) * r + V(-math.sin(s_), math.cos(s_), 0) * x * r for s_ in ((st.w[e] + st.w[f] + (2 * math.pi if f == 0 else 0)) / 2,) for x, z in ((-.10, 0), (.10, 0), (0, -.17), (0, .26))] + [rad(c, 1.07)], 0).at(st.fr), GILT, 'gilt', n, smooth=False)
        k.add(tube([rad(x, 1.06) for x in lo + lo[:1]], r * .050, 4, st.n * 2 + 1, cap=False).at(st.fr), GILT, 'gilt', n, smooth=True)
        glow_ = hue((a + b)[0] / 2) * .45 + .55
        for e in (int(q.integers(st.n)), int(q.integers(st.n))):
            c = [st.ring(z)[e] for z in (zc + h * 1.2, .5, .72)]; k.add(tube([rad(x, .955) for x in c], [r * .045, r * .06, r * .012], 4, 5).at(st.fr), lambda v, nn, c=glow_: np.tile(c, (len(v), 1)), 'ember', n, glow=1.0, smooth=True)
        for j in range(2):                                                     # splinters that float beside it
            g = q.uniform(0, 6.28); c = at_(g, .18 + .45 * j + q.uniform(0, .12), q.uniform(1.45, 1.75)); h_ = r * q.uniform(.45, .80); d = unit(way + q.normal(0, .16, 3)); glass(Stone(c - d * h_, c + d * h_, r * q.uniform(.13, .20), 4, 400 + i * 5 + j, .1, .8, 0), n, .28, .25)

    # The face: two halves of a stern mask with a slit of light between them ----------------------------------------
    for sx, s in ((-1, 'l'), (1, 'r')):
        n = 'face_' + s; P = lambda x, y, z: V(sx * x, y, z)
        mask = [P(.05, .78, 7.02), P(.05, .92, 6.62), P(.05, .96, 6.42), P(.06, .82, 6.12), P(.10, .70, 5.72), P(.24, .56, 5.80), P(.44, .52, 6.18), P(.54, .44, 6.62), P(.50, .36, 7.02), P(.34, .40, 7.42), P(.14, .52, 7.70), P(.05, .62, 7.45), P(.05, .15, 6.0), P(.30, .05, 6.3), P(.36, .02, 7.0), P(.10, .10, 7.45)]
        def face(pts, bevel, dark, light, pale):
            m = hull(pts, bevel); t = np.clip((m.v[:, 2] - 5.7) / 2.0, 0, 1); x = m.v[:, 0] * 1.6; k.add(m, mix(mix(hue(x - .4, .28).T + rgb(NIGHT) * .3, hue(x).T, smooth(dark, light, t)), ICE, pale * smooth(.5, 1, t)), 'gem2', n, smooth=False, glow=.05 + .12 * t)
        face(mask, .022, -.1, .7, .45)
        face([P(.03, .98, 6.70), P(.05, 1.06, 6.86), P(.36, .82, 7.02), P(.62, .52, 7.34), P(.66, .42, 7.22), P(.44, .66, 6.86), P(.10, .90, 6.98), P(.30, .60, 7.10)], .016, -.5, .3, .8)       # brow
        face([P(.22, .74, 6.38), P(.48, .60, 6.52), P(.52, .46, 6.20), P(.30, .58, 5.92), P(.18, .74, 6.12), P(.34, .78, 6.30), P(.30, .4, 6.2)], .016, -.2, .5, .6)                          # cheek
        face([P(.03, .72, 5.98), P(.03, .80, 5.86), P(.15, .70, 5.90), P(.17, .60, 5.72), P(.05, .62, 5.40), P(.03, .50, 5.70), P(.13, .50, 5.9)], .014, -.3, .3, .5)                            # chin
        e = P(.265, .795, 6.665); o = unit(V(sx * .52, 1, -.12)); w = unit(V(sx * 1, 0, .48))
        k.add(lens(e - o * .015, o, w, .50, .21, .05), '#1c1230', 'obsidian', n, smooth=True); k.add(lens(e + o * .010, o, w, .40, .105, .05), '#ffffff', 'ember', n, glow=1.0)
        k.add(tube([P(.030, .93, 6.62), P(.030, .985, 6.42), P(.030, .86, 6.12), P(.030, .74, 5.85)], [.010, .022, .022, .006], 5, 7), lambda v, nn: np.tile(hue(sx * .8) * .4 + .6, (len(v), 1)), 'ember', n, glow=1.0)
        for j, (x, y, z, dx, L_, r_) in enumerate(((.50, .20, 6.75, .55, .95, .15), (.46, .20, 6.40, .75, .60, .11), (.26, .12, 7.10, .28, .95, .15))): glass(Stone(P(x, y, z), P(x, y, z) + unit(V(sx * dx, -.35, 1)) * L_, r_, 5, 700 + j + sx, .5, .9, .08), n, .12, .1)

    # The core: a star of light in a cage of six shells ----------------------------------------------------------------
    star = [(0, 0, 1), (0, 0, -1)] + [(math.cos(a), math.sin(a), 0) for a in np.linspace(0, 2 * math.pi, 6, endpoint=False)]; k.add(hull([V(p) * .58 for p in star] + [V(p) * .47 for p in ((.7, .4, .7), (-.7, .4, .7), (0, -.8, .7), (.7, -.4, -.7), (-.7, -.4, -.7), (0, .8, -.7))], .012).move(*core), '#fff0c8', 'ember', 'body', smooth=False, glow=1.0, group='weak')
    for i in range(12):
        q = np.random.default_rng(i); d = unit(q.normal(size=3)); st = Stone(core + d * .30, core + d * q.uniform(.68, .80), .10, 4, i, .8, .9, 0); k.add(st.mesh, mix('#ffd9a0', '#ffffff', st.t), 'ember', 'body', smooth=False, glow=1.0, group='weak')
    for i in range(6):                                                           # lunes from the front pole (+Y) to the back
        n = 'shell%d' % (i + 1); a0 = 60 * i; mid = math.radians(a0); k.bones[n] = dict(at=core, parent='body', tail=core + V(math.cos(mid), 0, math.sin(mid)), radius=0.0); own = hue(math.cos(mid) * 3); rr = np.random.default_rng(900 + i)
        def at(u, th, R): w = math.radians(a0 + u); return core + V(math.sin(th) * math.cos(w), math.cos(th), math.sin(th) * math.sin(w)) * R
        T = np.radians([9, 38, 72, 108, 142, 171]); W = [6, 20, 27, 27, 20, 6]
        for j in range(5):                                                      # five heavy plates each, with gaps through which it shines
            t0, t1 = T[j] + .035, T[j + 1] - .035; tm = (t0 + t1) / 2; wm = (W[j] + W[j + 1]) / 2 + 1.5
            pts = [at(u * f, t, R) for t, w in ((t0, W[j]), (t1, W[j + 1]), (tm, wm)) for u in (-w, w) for R, f in ((.84, 1), (.98, 1), (1.06, .74))] + [at(rr.uniform(-4, 4), tm + rr.uniform(-.08, .08), 1.17)]
            k.add(hull(pts, .020), lambda v, nn: mix(mix(NIGHT, NIGHT2, smooth(-.6, .9, nn[:, 2])), own, .10), 'obsidian', n, smooth=False)
            if j in (1, 2, 3):                                                   # a cut stone in a golden setting
                k.add(hull([at(u, th, R) for u, th in ((-W[2] * .40, tm), (W[2] * .40, tm), (0, t0 + .07), (0, t1 - .07)) for R in (1.06, 1.15)], .010), GILT, 'gilt', n, smooth=False)
                k.add(hull([at(u, th, 1.14) for u, th in ((-W[2] * .27, tm), (W[2] * .27, tm), (0, t0 + .15), (0, t1 - .15))] + [at(0, tm, 1.26)], .006), lambda v, nn: np.tile(own * .8 + .15, (len(v), 1)), 'gem2', n, smooth=False, glow=.30)
            k.add(tube([at(-W[j] * .9, t0 - .01, .93), at(0, t0 - .012, .97), at(W[j] * .9, t0 - .01, .93)], .020, 4, 4), lambda v, nn: np.tile(own * .5 + .5, (len(v), 1)), 'ember', n, glow=1.0)
        a_, b_ = at(0, .62, .98), at(0, .16, 1.72); glass(Stone(a_, b_, .17, 5, 800 + i, .8, .8, .07), n, .30, .05)                        # a tooth at the front of each shell
    k.bone('mouth', core + V(0, 1.2, 0), 'body'); k.bone('top', (0, -.6, 8.7), 'body')
