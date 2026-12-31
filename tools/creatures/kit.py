"""Modelling kit for the creatures of Sky Shards. Runs inside Blender (see build.py).

A species file (species/<id>.py) has   def build(k):   and describes one creature with its saddle.

SPACE   metres, Z up, the creature looks along +Y, its LEFT is -X. Feet stand on z = 0.
        (In the game this becomes: looks along -Z, y up.)
BONES   k.bone(name, at, parent, tail=None). All bones keep the world's axes, so the game can turn
        any of them the same way. `tail` is only used to spread weights along the bone.
        Names matter, creature_rig.gd finds chains by them. See README.md.
MESHES  functions return an M (vertices, faces). M has .move .scale .turn .at(frame) .mirror() and +
PARTS   k.add(mesh, color, kind, bone, ...) puts a mesh into the creature, or into a saddle layer.
"""
import bpy, bmesh, math, os, zlib, struct, json
import numpy as np
from mathutils import Vector, Matrix, Quaternion
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LAYERS = ["saddle", "reinforced", "advanced", "armor", "bags", "decor"]


# ---------------------------------------------------------------- numbers and colours

def V(*a):
    a = a[0] if len(a) == 1 else a
    return np.array(a, float)

def unit(a):
    a = np.asarray(a, float)
    return a / max(np.linalg.norm(a), 1e-9)

def rgb(c):
    """'#8a7bb0' or (r, g, b) 0..1 as seen on screen -> linear numbers."""
    if isinstance(c, str):
        c = c.lstrip('#')
        c = [int(c[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    c = np.asarray(c, float)[:3]
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)

def smooth(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def mix(a, b, t):
    """Colours (hex, linear triple or one per vertex) mixed by t (number or one per vertex)."""
    a = rgb(a) if isinstance(a, str) else np.asarray(a, float)
    b = rgb(b) if isinstance(b, str) else np.asarray(b, float)
    t = np.asarray(t, float)
    return a + (b - a) * (t[:, None] if t.ndim else t)

def grad(axis, *stops):
    """grad('z', (0.2, '#cbb'), (1.0, '#87a')): colour by position along an axis or direction."""
    way = {'x': V(1, 0, 0), 'y': V(0, 1, 0), 'z': V(0, 0, 1)}[axis] if isinstance(axis, str) else unit(axis)
    pos = [s[0] for s in stops]
    cols = np.array([rgb(s[1]) for s in stops])
    return lambda v, n: np.stack([np.interp(v @ way, pos, cols[:, i]) for i in range(3)], 1)

def along(a, b, *stops):
    """Colour by how far a vertex is from point a (0) to point b (1)."""
    a, b = V(a), V(b)
    pos = [s[0] for s in stops]
    cols = np.array([rgb(s[1]) for s in stops])
    return lambda v, n: np.stack([np.interp((v - a) @ (b - a) / ((b - a) @ (b - a)), pos, cols[:, i]) for i in range(3)], 1)

def hashed(*a):
    return np.random.default_rng(abs(hash(tuple(round(float(x), 4) for x in a))) % (2 ** 32))


# ---------------------------------------------------------------- frames

def frame(at, out=(0, 0, 1), up=(0, 1, 0)):
    """4x4 matrix whose local z points `out` (away from the surface) and local y about `up`."""
    z = unit(out)
    y = V(up) - z * (V(up) @ z)
    if np.linalg.norm(y) < 1e-4:
        y = V(1, 0, 0) - z * z[0]
    y = unit(y)
    m = np.eye(4)
    m[:3, 0], m[:3, 1], m[:3, 2], m[:3, 3] = np.cross(y, z), y, z, V(at)
    return m

def rot(axis, degrees):
    return np.array(Matrix.Rotation(math.radians(degrees), 3, Vector({'x': (1, 0, 0), 'y': (0, 1, 0), 'z': (0, 0, 1)}[axis] if isinstance(axis, str) else tuple(axis))))


# ---------------------------------------------------------------- meshes

class M:
    def __init__(s, v, f):
        s.v = np.array(v, float).reshape(-1, 3)
        s.f = [tuple(int(i) for i in q) for q in f]
        s.t = None  # optional number per vertex, for example 0..1 along a tube or a leaf
        s.q = None  # optional place on a leaf, for painted veins and grain: along 0..1, across 0..1, strength, chance (see sculpt.py)
        s.n = None  # optional normals of its own (moss that is lit like one soft cushion)

    def copy(s):
        m = M(s.v.copy(), s.f); m.t = None if s.t is None else s.t.copy(); m.q = None if s.q is None else s.q.copy(); return m

    def move(s, *d):
        m = s.copy(); m.v = m.v + V(*d); return m

    def scale(s, *k):
        m = s.copy(); m.v = m.v * (V(*k) if len(k) > 1 or np.ndim(k[0]) else k[0]); return m

    def turn(s, axis, degrees, about=(0, 0, 0)):
        m = s.copy(); m.v = (m.v - V(about)) @ rot(axis, degrees).T + V(about); return m

    def at(s, fr):
        m = s.copy(); m.v = m.v @ fr[:3, :3].T + fr[:3, 3]; return m

    def mirror(s):
        m = s.copy(); m.v = m.v * V(-1, 1, 1); m.f = [q[::-1] for q in m.f]; m.n = None if s.n is None else s.n * V(-1, 1, 1); return m

    def bend(s, fn):
        """fn(v) -> new v, for any deformation."""
        m = s.copy(); m.v = np.array(fn(m.v.copy()), float); return m

    def __add__(s, o):
        m = M(np.vstack([s.v, o.v]), s.f + [tuple(i + len(s.v) for i in q) for q in o.f])
        if s.t is not None and o.t is not None:
            m.t = np.concatenate([s.t, o.t])
        if s.q is not None or o.q is not None:
            m.q = np.vstack([np.zeros((len(x.v), 4)) if x.q is None else x.q for x in (s, o)])
        return m

def join(meshes):
    out = meshes[0]
    for m in meshes[1:]:
        out = out + m
    return out

def both(m):
    """The mesh and its mirror image."""
    return m + m.mirror()

def _to_bl(m, name='tmp'):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(p) for p in m.v], [], m.f)
    me.validate()
    return me

def _from_bl(me):
    v = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', v)
    return M(v.reshape(-1, 3), [tuple(p.vertices) for p in me.polygons])

def _bm(m, work):
    bm = bmesh.new()
    vs = [bm.verts.new(tuple(p)) for p in m.v]
    for q in m.f:
        try: bm.faces.new([vs[i] for i in q])
        except ValueError: pass
    work(bm)
    bm.verts.index_update()
    out = M([tuple(v.co) for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces])
    bm.free()
    return out

def ball(at=(0, 0, 0), size=(1, 1, 1), detail=3, turn=None):
    """Ellipsoid. size = half axes, or one radius. detail 1..5. turn = ('x', 30) or a 3x3 matrix."""
    size = V(size) if np.ndim(size) else V(size, size, size)
    me = bpy.data.meshes.new('b'); bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=1.0); bm.to_mesh(me); bm.free()
    m = _from_bl(me); bpy.data.meshes.remove(me)
    m.v = m.v * size
    if turn is not None:
        m.v = m.v @ (rot(*turn) if isinstance(turn, tuple) else turn).T
    return m.move(at)

def curve(points, count):
    """Smooth curve through the points (Catmull-Rom), `count` points evenly spaced. Works on any width."""
    p = np.array([np.atleast_1d(np.asarray(q, float)) for q in points])
    if len(p) == 2:
        return p[0] + (p[1] - p[0]) * np.linspace(0, 1, count)[:, None]
    e = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    fine = []
    for i in range(len(p) - 1):
        a, b, c, d = e[i:i + 4]
        for t in np.linspace(0, 1, 24, endpoint=False):
            fine.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    fine = np.array(fine + [p[-1]])
    way = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(fine[:, :3], axis=0), axis=1))])
    want = np.linspace(0, way[-1], count)
    return np.stack([np.interp(want, way, fine[:, i]) for i in range(p.shape[1])], 1)

def tube(points, radii, sides=8, rings=None, flat=1.0, up=(0, 0, 1), cap=True, twist=0.0):
    """Round body along a curve. radii: one per point (or a single number); a radius near 0 makes a tip.
    flat: height / width of the section (a number or one per point), measured along `up`.
    M.t is 0..1 along the tube."""
    pts = [V(p) for p in points]
    radii = [radii] * len(pts) if np.ndim(radii) == 0 else list(radii)
    flats = [flat] * len(pts) if np.ndim(flat) == 0 else list(flat)
    rings = rings or max(len(pts) * 3, 4)
    c = curve([np.concatenate([p, [r, f]]) for p, r, f in zip(pts, radii, flats)], rings)
    pos, rad, fl = c[:, :3], np.maximum(c[:, 3], 0.0004), c[:, 4]
    way = np.gradient(pos, axis=0)
    side = None
    v, f, t = [], [], []
    for i in range(rings):
        w = unit(way[i])
        if side is None:
            side = np.cross(w, V(up))
            if np.linalg.norm(side) < 0.05: side = np.cross(w, V(0, 1, 0.01))
        side = unit(side - w * (side @ w))
        top = np.cross(side, w)
        for s in range(sides):
            a = 2 * math.pi * (s + 0.5) / sides + twist * i / rings
            v.append(pos[i] + rad[i] * (side * math.cos(a) + top * math.sin(a) * fl[i])); t.append(i / (rings - 1))
    for i in range(rings - 1):
        for s in range(sides):
            a, b = i * sides + s, i * sides + (s + 1) % sides
            f.append((a, a + sides, b + sides, b))
    if cap:
        f.append(tuple(range(sides))); f.append(tuple(range((rings - 1) * sides, rings * sides))[::-1])
    m = M(v, f); m.t = np.array(t)
    return m

def cone(base, tip, radius, bow=(0, 0, 0), sides=6, rings=6, flat=1.0, up=(0, 0, 1), power=1.0):
    """Horn, claw, tooth or thorn from base to tip. bow pushes its middle sideways."""
    base, tip = V(base), V(tip)
    pts = [base + (tip - base) * t + V(bow) * 4 * t * (1 - t) for t in np.linspace(0, 1, 5)]
    return tube(pts, [radius * (1 - t) ** power for t in np.linspace(0, 1, 5)], sides, rings, flat, up)

def blend(meshes, voxel=0.04, soft=6, tris=3000, symmetric=True):
    """Melts closed meshes into one skin. voxel = finest detail in metres, soft = smoothing steps."""
    me = _to_bl(join(meshes)); ob = bpy.data.objects.new('blend', me)
    bpy.context.collection.objects.link(ob)
    r = ob.modifiers.new('r', 'REMESH'); r.mode = 'VOXEL'; r.voxel_size = voxel
    s = ob.modifiers.new('s', 'SMOOTH'); s.factor = 0.5; s.iterations = soft
    out = _from_bl(bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get())))
    count = sum(len(q) - 2 for q in out.f)
    if tris and count > tris:
        d = ob.modifiers.new('d', 'DECIMATE'); d.ratio = tris / count
        d.use_symmetry = symmetric; d.symmetry_axis = 'X'
        out = _from_bl(bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get())))
    bpy.data.objects.remove(ob)
    return out

def hull(points, bevel=0.0):
    """Convex body around points, edges cut off by `bevel` metres."""
    def work(bm):
        r = bmesh.ops.convex_hull(bm, input=bm.verts)
        bmesh.ops.delete(bm, geom=[g for g in set(r['geom_interior'] + r['geom_unused']) if isinstance(g, bmesh.types.BMVert)], context='VERTS')
        bmesh.ops.dissolve_limit(bm, angle_limit=0.12, verts=bm.verts, edges=bm.edges)
        if bevel > 0:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, profile=0.5, affect='EDGES', clamp_overlap=True)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _bm(M(np.array(points), []), work)

def rock(at, size, seed=0, points=16, bevel=0.02, turn=None):
    """Faceted stone. size = half axes."""
    r = np.random.default_rng(seed)
    p = r.normal(size=(points, 3)); p /= np.linalg.norm(p, axis=1)[:, None]
    p = np.sign(p) * np.abs(p) ** 0.7
    m = hull(p * (V(size) if np.ndim(size) else size) * r.uniform(0.86, 1.05, (points, 1)), bevel)
    if turn is not None: m = m.turn(*turn)
    return m.move(at)

def plate(at, out, down, size, thick=.09, seed=0, sides=8, bevel=.02, dome=.25):
    """Stone or shell plate lying on a body: flat rounded polygon, size = half (across, down), slightly domed."""
    r = np.random.default_rng(seed); p = []
    for i in range(sides):
        a = 2 * math.pi * (i + r.uniform(-.22, .22)) / sides; c, q = math.cos(a), math.sin(a)
        x, y = math.copysign(abs(c) ** .8, c) * size[0] * r.uniform(.92, 1.06), math.copysign(abs(q) ** .8, q) * size[1] * r.uniform(.92, 1.06)
        p += [(x * .92, y * .92, -thick * .5), (x, y, thick * .1), (x * .86, y * .86, thick * .5)]
    p += [(size[0] * r.uniform(-.3, .3), size[1] * r.uniform(-.3, .3), thick * (.5 + dome)) for _ in range(3)]
    return hull(p, bevel).at(frame(at, out, down))

def crystal(base, way, length, radius, sides=6, tip=0.32, foot=0.75):
    """Six-sided crystal with a point. M.t 0..1 from foot to tip."""
    w = unit(way); fr = frame(base, w, (0.3, 1, 0.2)); v, t = [], []
    for z, r in ((0, foot), (1 - tip, 1.0)):
        for s in range(sides):
            a = 2 * math.pi * s / sides
            v.append((math.cos(a) * r * radius, math.sin(a) * r * radius, z * length)); t.append(z)
    v.append((radius * 0.15, 0, length)); t.append(1.0)
    f = [(s, (s + 1) % sides, sides + (s + 1) % sides, sides + s) for s in range(sides)]
    f += [(sides + s, sides + (s + 1) % sides, 2 * sides) for s in range(sides)] + [tuple(range(sides))[::-1]]
    m = M(v, f).at(fr); m.t = np.array(t)
    return m

def leaf(base, way, up, length, width, droop=0.15, fold=0.12, thick=0.012, rows=5, shape='leaf', tip=1.0, thin=False):
    """A closed thin leaf, petal, feather, scale or plate. shape: leaf (widest at 40 %), petal (70 %, round end),
    feather (long, even), plate (wide foot, pointed), or a list of half widths 0..1 from foot to tip.
    thin = one layer only (the game draws both sides): a third of the triangles, for small or many leaves.
    droop bends the tip away from `up` (metres per metre), fold lifts the edges. M.t 0..1 along it."""
    prof = {'leaf': [0.12, 0.75, 1.0, 0.85, 0.5, 0.03], 'petal': [0.25, 0.6, 0.9, 1.0, 0.85, 0.35],
            'feather': [0.3, 0.75, 0.95, 1.0, 0.8, 0.08], 'plate': [0.8, 1.0, 0.95, 0.75, 0.42, 0.03]}.get(shape, shape)
    w = unit(way); n = unit(V(up) - w * (V(up) @ w)); s = np.cross(w, n)
    v, f, t = [], [], []
    for i in range(rows + 1):
        a = i / rows
        half = np.interp(a, np.linspace(0, 1, len(prof)), prof) * width * 0.5
        mid = V(base) + w * length * a * tip - n * droop * length * a * a
        th = thick * (1 - 0.6 * a)
        for x, lift in ((-1, fold), (0, 0), (1, fold)):
            v.append(mid + s * half * x + n * lift * half); t.append(a)
        for x in (-1, 0, 1):
            if not thin: v.append(mid + s * half * x * 0.8 + n * (fold * half * abs(x) - th)); t.append(a)
    if thin:
        for i in range(rows):
            a, b = i * 3, i * 3 + 3
            f += [(a, a + 1, b + 1, b), (a + 1, a + 2, b + 2, b + 1)]
        m = M(v, f); m.t = np.array(t)
        return m
    for i in range(rows):
        a, b = i * 6, i * 6 + 6
        f += [(a, a + 1, b + 1, b), (a + 1, a + 2, b + 2, b + 1), (a + 3, b + 3, b + 4, a + 4), (a + 4, b + 4, b + 5, a + 5),
              (a, b, b + 3, a + 3), (a + 2, a + 5, b + 5, b + 2)]
    e = rows * 6
    f += [(0, 3, 4, 1), (1, 4, 5, 2), (e, e + 1, e + 4, e + 3), (e + 1, e + 2, e + 5, e + 4)]
    m = M(v, f); m.t = np.array(t)
    return m

def sheet(rails, across=6, along_=8):
    """Thin single-sided-looking skin (the game draws both sides) stretched over rails: a list of curves
    (each a list of points) from one edge to the other. For wing membranes and fins.
    M.t is 0..1 along the rails."""
    r = np.array([curve(q, along_ + 1) for q in rails])
    v, f, t = [], [], []
    for j in range(along_ + 1):
        for p in curve(r[:, j], across + 1): v.append(p); t.append(j / along_)
    n = across + 1
    for j in range(along_):
        for i in range(across):
            f.append((j * n + i, j * n + i + 1, j * n + n + i + 1, j * n + n + i))
    m = M(v, f); m.t = np.array(t)
    return m

def slab(outline, thick, bevel=0.01):
    """Flat board from a 2D outline [(x, y)...], lying in local xy, thickness along z. Use .at(frame(...))."""
    p = [(x, y, 0.0) for x, y in outline]
    def work(bm):
        fs = list(bm.faces)
        r = bmesh.ops.extrude_face_region(bm, geom=fs)
        bmesh.ops.translate(bm, verts=[g for g in r['geom'] if isinstance(g, bmesh.types.BMVert)], vec=(0, 0, thick))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel > 0:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, profile=0.5, affect='EDGES', clamp_overlap=True)
    return _bm(M(p, [tuple(range(len(p)))]), work)

def box(at, half, bevel=0.015, turn=None, segments=2):
    hx, hy, hz = half
    def work(bm):
        bmesh.ops.convex_hull(bm, input=bm.verts)
        bmesh.ops.dissolve_limit(bm, angle_limit=0.05, verts=bm.verts, edges=bm.edges)
        if bevel > 0: bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=segments, profile=0.5, affect='EDGES', clamp_overlap=True)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m = _bm(M([(x * hx, y * hy, z * hz) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], []), work)
    if turn is not None: m = m.turn(*turn) if isinstance(turn, tuple) else M(m.v @ np.asarray(turn).T, m.f)
    return m.move(at)

def ring(at, out, radius, thick, sides=12, section=5, squash=1.0, up=(0, 1, 0)):
    """Torus around the direction `out`."""
    v, f = [], []
    for i in range(sides):
        a = 2 * math.pi * i / sides
        for j in range(section):
            b = 2 * math.pi * j / section
            r = radius + thick * math.cos(b)
            v.append((r * math.cos(a), r * math.sin(a) * squash, thick * math.sin(b)))
    for i in range(sides):
        for j in range(section):
            a, b = i * section, (i + 1) % sides * section
            f.append((a + j, b + j, b + (j + 1) % section, a + (j + 1) % section))
    return M(v, f).at(frame(at, out, up))


# ---------------------------------------------------------------- the surfaces

#           cell size, crease, colour jitter, tilted facets, noise size, noise amount, stretch, edge light, edge width, roughness, metal, bump
KINDS = {
    'skin':    dict(cell=.16, crease=.08, jitter=.06, tilt=.30, noise=6, grain=.10, edge=.15, width=.010, rough=.72),
    'scales':  dict(cell=.15, crease=.17, jitter=.09, tilt=.30, dome=.010, noise=7, grain=.12, edge=.18, width=.010, rough=.66),
    'fur':     dict(cell=.10, crease=.12, jitter=.07, tilt=.16, noise=9, grain=.20, stretch=(1, 1, .25), edge=.12, width=.012, rough=.95, fine=.0035),
    'feather': dict(cell=.22, crease=0, jitter=.05, tilt=.10, noise=14, grain=.16, edge=.30, width=.012, rough=.80, fine=.002),
    'stone':   dict(cell=.22, crease=.10, jitter=.10, tilt=.30, noise=5, grain=.26, edge=.60, width=.018, rough=.82, fine=.003),
    'chitin':  dict(cell=.15, crease=.10, jitter=.10, tilt=.26, noise=6, grain=.22, edge=.45, width=.012, rough=.52, fine=.0015),
    'bark':    dict(cell=.12, crease=.45, jitter=.10, tilt=.25, noise=7, grain=.35, stretch=(1, 1, .22), edge=.30, width=.010, rough=.88, fine=.005),
    'wood':    dict(cell=.5, crease=0, jitter=.04, tilt=0, noise=16, grain=.38, stretch=(.9, .12, .9), edge=.35, width=.008, rough=.75, fine=.002),
    'leaf':    dict(cell=.30, crease=0, jitter=.08, tilt=.10, noise=8, grain=.18, edge=.30, width=.008, rough=.70),
    'moss':    dict(cell=.045, crease=.40, jitter=.20, tilt=.5, noise=18, grain=.40, edge=.20, width=.006, rough=.97, fine=.006),
    'bone':    dict(cell=.16, crease=.06, jitter=.05, tilt=.18, noise=8, grain=.16, edge=.30, width=.007, rough=.48),
    'claw':    dict(cell=.3, crease=0, jitter=.03, tilt=.1, noise=8, grain=.12, edge=.45, width=.008, rough=.35),
    'crystal': dict(cell=.16, crease=0, jitter=.14, tilt=.25, noise=4, grain=.30, edge=.75, width=.010, rough=.16),
    'eye':     dict(cell=9, crease=0, jitter=0, tilt=0, noise=1, grain=0, edge=0, width=.004, rough=.07, ao=0),
    'glow':    dict(cell=.2, crease=0, jitter=.05, tilt=.05, noise=5, grain=.10, edge=.2, width=.006, rough=.35, ao=.2),
    'membrane':dict(cell=.4, crease=0, jitter=.05, tilt=.03, noise=5, grain=.14, edge=0, width=.004, rough=.45, ao=.2),
    'leather': dict(cell=.12, crease=.04, jitter=.05, tilt=.06, noise=22, grain=.22, edge=.45, width=.008, rough=.62, fine=.0012),
    'cloth':   dict(cell=.10, crease=.03, jitter=.03, tilt=.04, noise=40, grain=.14, edge=.22, width=.008, rough=.92, fine=.0012),
    'metal':   dict(cell=.12, crease=0, jitter=.05, tilt=.07, noise=11, grain=.18, edge=.70, width=.007, rough=.34, metal=.85),
    'rope':    dict(cell=.02, crease=.45, jitter=.08, tilt=.2, noise=30, grain=.25, edge=.2, width=.004, rough=.92),
}
PAINTED = {} # further surfaces, filled in by sculpt.py: kind -> function(name) that makes the material

def large(f):
    """Coarser surfaces, for bodies f times as large as a common creature."""
    for o in KINDS.values():
        o['cell'] *= f; o['noise'] /= f; o['width'] *= f; o['fine'] = o.get('fine', .001) * f
GOLD, IRON, BROWN, DARK, RED, CREAM, WOOD = '#c9a24a', '#8d8a92', '#6b4338', '#4a2f2c', '#7a4148', '#d9c3a0', '#8a5a3c'

class _Nodes:
    def __init__(s, tree): s.t = tree
    def __call__(s, kind, *ins, out=0, **props):
        n = s.t.nodes.new('ShaderNode' + kind)
        named = {}
        for key, val in props.items():
            if key in n.bl_rna.properties and key not in ('Scale', 'Distance'): setattr(n, key, val)
            else: named[key] = val
        for i, val in list(enumerate(ins)) + list(named.items()):
            if val is None: continue
            sock = n.inputs[i]
            if hasattr(val, 'links') or isinstance(val, bpy.types.NodeSocket): s.t.links.new(val, sock)
            else: sock.default_value = val
        return n.outputs[out]
    def m(s, op, a, b=None, clamp=False): return s('Math', a, b, operation=op, use_clamp=clamp)
    def v(s, op, a, b=None, out=0): return s('VectorMath', a, b, operation=op, out=out)
    def tint(s, color, factor): return s.v('MULTIPLY', color, s('CombineXYZ', factor, factor, factor))
    def lerp(s, a, b, t):
        return s.v('ADD', a, s.tint(s.v('SUBTRACT', b, a), t))

def material(kind):
    """Procedural surface. Its colour, roughness etc. go out through one emission node, see _bake."""
    name = 'K_' + kind
    if name in bpy.data.materials: return bpy.data.materials[name]
    if kind in PAINTED: return PAINTED[kind](name)
    o = dict(cell=.1, crease=0, jitter=0, tilt=0, dome=0, noise=5, grain=0, stretch=None, edge=0, width=.01, rough=.7, metal=0, fine=.001, ao=1)
    o.update(KINDS[kind])
    mat = bpy.data.materials.new(name); mat.use_nodes = True
    t = mat.node_tree; t.nodes.clear(); N = _Nodes(t)
    attr = t.nodes.new('ShaderNodeAttribute'); attr.attribute_name = 'Col'
    base, glow = attr.outputs['Color'], attr.outputs['Alpha']
    pos = N('TexCoord', out='Object')
    sp = N.v('MULTIPLY', pos, o['stretch']) if o['stretch'] else pos
    wob = N('TexNoise', sp, Scale=2.0 / o['cell'] * .5, Detail=1.0, out='Color')
    warped = N.v('ADD', pos, N.v('MULTIPLY', N.v('SUBTRACT', wob, (.5, .5, .5)), (o['cell'] * .35,) * 3))
    vor = N('TexVoronoi', warped, Scale=1 / o['cell'], Randomness=.9).node
    edge_d = N('TexVoronoi', warped, Scale=1 / o['cell'], Randomness=.9, feature='DISTANCE_TO_EDGE')
    lines = N('MapRange', edge_d, 0.0, .07, 0.0, 1.0, interpolation_type='SMOOTHSTEP')
    noise = N('TexNoise', sp, Scale=float(o['noise']), Detail=4.0, Roughness=.62, out=0)
    fine = N('TexNoise', sp, Scale=float(o['noise'] * 7), Detail=2.0, out=0)
    rnd = N('SeparateColor', vor.outputs['Color']).node
    # colour
    k = N.m('ADD', 1.0, N.m('MULTIPLY', N.m('SUBTRACT', rnd.outputs[0], .5), 2 * o['jitter']))
    k = N.m('MULTIPLY', k, N.m('ADD', 1 - o['grain'] * .5, N.m('MULTIPLY', noise, o['grain'])))
    k = N.m('MULTIPLY', k, N.m('ADD', 1 - o['grain'] * .3, N.m('MULTIPLY', fine, o['grain'] * .6)))
    k = N.m('MULTIPLY', k, N.m('ADD', 1 - o['crease'], N.m('MULTIPLY', lines, o['crease'])))
    col = N.tint(base, k)
    ao = N('AmbientOcclusion', samples=8, Distance=.45, out='AO')
    if o['ao'] > 0: # painted shade in the corners, a little warm and purple
        shade = N.v('MULTIPLY', col, (.50, .42, .55))
        col = N.lerp(shade, col, N.m('ADD', 1 - o['ao'], N.m('MULTIPLY', N('MapRange', ao, .15, .95, 0.0, 1.0), o['ao'])))
    if o['edge'] > 0:
        geo = N('NewGeometry').node
        bev = N('Bevel', o['width'], samples=6)
        turned = N.m('SUBTRACT', 1.0, N.v('DOT_PRODUCT', bev, geo.outputs['Normal'], out='Value'))
        e = N.m('MULTIPLY', N.m('MULTIPLY', turned, 5.0, clamp=True), N.m('MULTIPLY', o['edge'], N('MapRange', ao, .35, .8, 0.0, 1.0)))
        light = N.v('ADD', N.v('MULTIPLY', col, (1.7, 1.65, 1.6)), (.05, .045, .05))
        col = N.lerp(col, light, e)
    # height in metres
    h = N.m('MULTIPLY', noise, o['fine'] * 2)
    h = N.m('ADD', h, N.m('MULTIPLY', fine, o['fine']))
    if o['tilt'] > 0:
        slope = N.v('DOT_PRODUCT', N.v('SUBTRACT', warped, vor.outputs['Position']), N.v('SUBTRACT', vor.outputs['Color'], (.5, .5, .5)), out='Value')
        h = N.m('ADD', h, N.m('MULTIPLY', slope, o['tilt']))
    if o['crease'] > 0: h = N.m('ADD', h, N.m('MULTIPLY', lines, o['cell'] * .07 * (o['crease'] + .15)))
    if o['dome'] > 0: h = N.m('SUBTRACT', h, N.m('MULTIPLY', vor.outputs['Distance'], o['dome']))
    bump = N('Bump', Strength=1.0, Distance=1.0, Height=h)
    rough = N.m('ADD', o['rough'] - .08, N.m('MULTIPLY', noise, .16))
    orm = N('CombineXYZ', N.m('MAXIMUM', ao, 1 - o['ao']) if o['ao'] < 1 else ao, rough, o['metal'])
    emit = t.nodes.new('ShaderNodeEmission'); emit.name = 'OUT_EMIT'
    bsdf = t.nodes.new('ShaderNodeBsdfPrincipled'); bsdf.name = 'OUT_BSDF'
    t.links.new(bump, bsdf.inputs['Normal']); t.links.new(col, bsdf.inputs['Base Color']); t.links.new(rough, bsdf.inputs['Roughness'])
    bsdf.inputs['Metallic'].default_value = o['metal']
    t.links.new(col, bsdf.inputs['Emission Color'])
    t.links.new(N.m('MULTIPLY', glow, 1.6), bsdf.inputs['Emission Strength'])
    if kind == 'membrane': bsdf.inputs['Alpha'].default_value = .82
    out = t.nodes.new('ShaderNodeOutputMaterial'); out.name = 'OUT'
    t.links.new(bsdf.outputs[0], out.inputs[0])
    for tag, sock in (('albedo', col), ('orm', orm), ('glow', N('CombineXYZ', glow, glow, glow))):
        r = t.nodes.new('NodeReroute'); r.name = 'PASS_' + tag; t.links.new(sock, r.inputs[0])
    img = t.nodes.new('ShaderNodeTexImage'); img.name = 'TARGET'
    return mat


# ---------------------------------------------------------------- the creature

class Kit:
    def __init__(s, id):
        s.id = id
        s.bones = {}   # name -> dict(at, parent, tail)
        s.parts = []   # dict(mesh, color, kind, weights, smooth, glow, layer)
        s.layer = None # None = the creature itself, or one of LAYERS
        s.group = None # group of all parts added from now on ('bare' = hidden under a saddle)
        s.view = 'left' # which side the reference shows: 'left' = it looks to the left
        s.zoom = 1.0
        s.texture = 1024
        s.light = 1.0 # > 1 = brighter in the game than in the pictures; white stays white
        s.green = 0.0 # 1 = teal skin turns towards green (see warmed)
        s.warm = False # True = colours corrected for the cool light of the game (see warmed); .2 = the same, but purples stay strong
        s._bvh = s._kd = None

    # -- bones
    def bone(s, name, at, parent=None, tail=None, radius=0.0):
        """Mirrored automatically: a name ending in _l (or containing _l_) also makes the _r bone."""
        assert parent is None or parent in s.bones, parent
        s.bones[name] = dict(at=V(at), parent=parent, tail=None if tail is None else V(tail), radius=radius)
        if parent and s.bones[parent]['tail'] is None: s.bones[parent]['tail'] = V(at)
        o = swap(name)
        if o != name and o not in s.bones:
            f = V(-1, 1, 1)
            s.bones[o] = dict(at=V(at) * f, parent=swap(parent) if parent else None, tail=None if tail is None else V(tail) * f, radius=radius)
            p = s.bones[o]['parent']
            if p and s.bones[p]['tail'] is None: s.bones[p]['tail'] = V(at) * f

    def chain(s, names, points, parent, radius=0.0):
        """Several bones in a row; one point more than names gives the end of the last one."""
        for i, n in enumerate(names):
            s.bone(n, points[i], parent, None if i + 1 < len(names) else (points[i + 1] if len(points) > len(names) else None), radius)
            parent = n

    # -- parts
    def add(s, mesh, color, kind='skin', bone='body', smooth=None, glow=0.0, mirror=False, vary=0.0, fit=False, power=4.0, layer=None, group=None, over=None):
        """color  '#hex', a function(v, n) from grad()/along()/your own, or an array (linear, one per vertex)
        kind   a surface from KINDS
        bone   'head' = rigid; ['a', 'b'] = weights spread by distance to these bones;
               'skin' = moves like the nearest place of the creature (straps!)
        smooth True round, False every face flat, None by kind; a number = angle that stays sharp
        glow   0..1, number, or function(v, n), or array: light of its own (colour = color)
        mirror also adds the mirror image, with _l bones swapped for _r
        vary   random lightness of the whole part, +- this much
        fit    straps are laid on parts with fit=True (see girth, on_body)
        group  a mesh of its own with this name, that the game can light or hide (bosses: 'weak', 'cracks2'...)
        over   (color, field, soft): a second colour where field(v, n) > 0, with a border `soft` metres wide that stays sharp
               however coarse the mesh is; only for the painted surfaces of sculpt.py"""
        if isinstance(mesh, list): mesh = join(mesh)
        if len(mesh.f) == 0: return
        layer = layer or s.layer; group = group or s.group
        me = _to_bl(mesh); me.update()
        n = np.empty(len(me.vertices) * 3); me.vertex_normals.foreach_get('vector', n); n = n.reshape(-1, 3)
        bpy.data.meshes.remove(me)
        v = mesh.v
        c = color(v, n) if callable(color) else (np.tile(rgb(color), (len(v), 1)) if isinstance(color, (str, tuple)) else np.asarray(color, float))
        if c.ndim == 1: c = np.tile(c, (len(v), 1))
        if vary: c = c * (1 + np.random.default_rng(len(s.parts)).uniform(-vary, vary))
        g = glow(v, n) if callable(glow) else np.broadcast_to(np.asarray(glow, float), (len(v),))
        if smooth is None: smooth = {'stone': False, 'chitin': 30, 'crystal': False, 'metal': 35, 'wood': 35, 'leather': 40, 'bone': 40, 'claw': 40, 'feather': 40, 'leaf': 40, 'bark': 45}.get(kind, True)
        w = s._weights(v, bone, power)
        o = None
        if over:
            oc = over[0](v, n) if callable(over[0]) else np.tile(rgb(over[0]), (len(v), 1))
            o = np.concatenate([np.clip(oc, 0, 1), np.full((len(v), 1), over[2])], 1), over[1](v, n)
        s.parts.append(dict(mesh=mesh, color=np.clip(c, 0, 1), kind=kind, weights=w, smooth=smooth, glow=np.clip(g, 0, 1), layer=layer, fit=fit, group=group, over=o))
        if mirror:
            s.parts.append(dict(mesh=mesh.mirror(), color=np.clip(c, 0, 1), kind=kind, weights={swap(b): x for b, x in w.items()}, smooth=smooth, glow=np.clip(g, 0, 1), layer=layer, fit=fit, group=group, over=o))
        if fit: s._bvh = None
        s._kd = None if layer is None else s._kd

    def _weights(s, v, bone, power):
        if bone == 'skin':
            if s._kd is None:
                s._kd_parts = [p for p in s.parts if p['layer'] is None and p['fit']]
                total = sum(len(p['mesh'].v) for p in s._kd_parts)
                s._kd = KDTree(total); i = 0; s._kd_ref = []
                for p in s._kd_parts:
                    for j, q in enumerate(p['mesh'].v): s._kd.insert(tuple(q), i); s._kd_ref.append((p, j)); i += 1
                s._kd.balance()
            out = {}
            for i, q in enumerate(v):
                near = s._kd.find_n(tuple(q), 4); tot = sum(1 / (d + .01) for _, _, d in near)
                for _, idx, d in near:
                    p, j = s._kd_ref[idx]
                    for b, w in p['weights'].items():
                        if w[j] > 0: out.setdefault(b, np.zeros(len(v)))[i] += w[j] / (d + .01) / tot
            return out
        if isinstance(bone, str):
            assert bone in s.bones, 'no bone ' + bone
            return {bone: np.ones(len(v))}
        raw = {}
        for b in bone:
            a = s.bones[b]['at']; e = s.bones[b]['tail']; e = a if e is None else e
            d = e - a; L = d @ d
            t = np.clip((v - a) @ d / L, 0, 1)[:, None] if L > 1e-9 else np.zeros((len(v), 1))
            raw[b] = 1.0 / np.maximum(np.linalg.norm(v - (a + d * t), axis=1) - s.bones[b]['radius'], .015) ** power
        tot = sum(raw.values())
        return {b: w / tot for b, w in raw.items()}

    # -- laying things on the body
    def _fit(s):
        if s._bvh is None:
            m = join([p['mesh'] for p in s.parts if p['fit'] and p['layer'] is None])
            s._bvh = BVHTree.FromPolygons([tuple(p) for p in m.v], m.f)
        return s._bvh

    def on_body(s, start, way, lift=0.0):
        """Where a ray from `start` along `way` meets the body: (point, normal). lift = metres above it."""
        hit, n, _, _ = s._fit().ray_cast(Vector(tuple(V(start))), Vector(tuple(unit(way))))
        assert hit is not None, 'ray from %s misses the body' % (start,)
        n = V(tuple(n)); n = n if n @ unit(way) < 0 else -n
        return V(tuple(hit)) + n * lift, n

    def nearest(s, at, lift=0.0):
        hit, n, _, _ = s._fit().find_nearest(Vector(tuple(V(at))))
        d = unit(V(at) - V(tuple(hit))) if np.linalg.norm(V(at) - V(tuple(hit))) > 1e-4 else V(tuple(n))
        return V(tuple(hit)) + d * lift, d

    def loop(s, center, axis=(0, 1, 0), start=0, end=360, count=36, lift=0.012, taut=True, up=(0, 0, 1), reach=4.0):
        """Path around the body through the plane at `center` across `axis`: (points, normals).
        Angles: 0 = right (+X side), 90 = up, 180 = left, 270 = below. taut = pulled tight over hollows."""
        ax = unit(axis); w = unit(V(up) - ax * (V(up) @ ax)); u = np.cross(ax, w)
        c = V(center); pts = []
        angles = np.radians(np.linspace(0, 360, 72, endpoint=False))
        for a in angles:
            d = u * math.cos(a) + w * math.sin(a)
            hit, _, _, _ = s._fit().ray_cast(Vector(tuple(c + d * reach)), Vector(tuple(-d)), reach)
            pts.append(0.02 if hit is None else np.linalg.norm(V(tuple(hit)) - c))
        r = np.array(pts)
        if taut: # convex hull of the section
            q = np.stack([r * np.cos(angles), r * np.sin(angles)], 1); fine = []
            order = sorted(range(72), key=lambda i: (q[i][0], q[i][1]))
            def half(idx):
                h = []
                for i in idx:
                    while len(h) > 1 and np.cross(q[h[-1]] - q[h[-2]], q[i] - q[h[-2]]) <= 0: h.pop()
                    h.append(i)
                return h[:-1]
            h = np.array([q[i] for i in half(order) + half(order[::-1])])
            for a in angles:
                d = V(math.cos(a), math.sin(a)); best = 0
                for i in range(len(h)):
                    p, e = h[i], h[(i + 1) % len(h)] - h[i]
                    den = d[0] * e[1] - d[1] * e[0]
                    if abs(den) < 1e-9: continue
                    t = (p[0] * e[1] - p[1] * e[0]) / den; k_ = (p[0] * d[1] - p[1] * d[0]) / den
                    if t > 0 and -1e-6 <= k_ <= 1 + 1e-6: best = max(best, t)
                fine.append(best)
            r = np.array(fine)
        want = np.radians(np.linspace(start, end, count))
        rr = np.interp(want % (2 * math.pi), np.append(angles, 2 * math.pi), np.append(r, r[0])) + lift
        P = np.array([c + (u * math.cos(a) + w * math.sin(a)) * q for a, q in zip(want, rr)])
        T = np.gradient(P, axis=0); O = np.array([unit(np.cross(t, ax)) for t in T])
        O = np.array([o if o @ (p - c) > 0 else -o for o, p in zip(O, P)])
        return P, O

    # ------------------------------------------------------------ saddle pieces
    # They go into the layer set with k.layer = 'saddle' etc.

    def strap(s, pts, outs, width=.07, thick=.014, color=BROWN, edge='#8d5c48', bone='skin', kind='leather', closed=False, wide=None):
        """Leather band along points with outward normals (from k.loop, or your own), edges lighter."""
        P, O = np.asarray(pts, float), np.asarray(outs, float)
        if len(O.shape) == 1: O = np.tile(O, (len(P), 1))
        T = np.gradient(P, axis=0); v, f, c = [], [], []
        prof = [(-1, 0), (-1, .8), (-.72, 1), (.72, 1), (1, .8), (1, 0)]
        for i in range(len(P)):
            o = unit(O[i]); a = unit(np.cross(unit(T[i]), o)); w = width if wide is None else wide[i]
            for x, z in prof:
                v.append(P[i] + a * x * w * .5 + o * z * thick); c.append(rgb(color) if abs(x) < .8 else rgb(edge))
        n = 6
        for i in range(len(P) - 1 if not closed else len(P)):
            j = (i + 1) % len(P)
            for q in range(n): f.append((i * n + q, i * n + (q + 1) % n, j * n + (q + 1) % n, j * n + q))
        if not closed: f += [tuple(range(n))[::-1], tuple(range((len(P) - 1) * n, len(P) * n))]
        s.add(M(v, f), np.array(c), kind, bone, smooth=50)

    def girth(s, center, axis=(0, 1, 0), start=0, end=360, width=.09, lift=.006, count=40, buckles=(), **kw):
        """Belt around the body, with buckles at the given angles (0 right, 90 up, 180 left, 270 below)."""
        P, O = s.loop(center, axis, start, end, count, lift)
        s.strap(P, O, width, closed=abs(end - start) >= 359.9, **kw)
        for a in buckles:
            Q, W = s.loop(center, axis, a - 1, a + 1, 3, lift + .014)
            s.buckle(Q[1], W[1], np.cross(W[1], unit(axis)), width * .72)

    def buckle(s, at, out, up, size=.06, color=GOLD, bone='skin', emblem=False):
        fr = frame(at, out, up); h = size
        for x, y, w, l in ((-h, 0, .22, 1.0), (h, 0, .22, 1.0), (0, -h, 1.2, .22), (0, h, 1.2, .22)):
            s.add(box((x, y, .012), (w * h, l * h, .014), .005, segments=1).at(fr), color, 'metal', bone)
        if emblem: s.leaves(at + unit(out) * .012, out, up, h * .75, bone)
        else: s.add(box((0, 0, .02), (.10 * h, h, .008), .003, segments=1).at(fr), color, 'metal', bone)

    def leaves(s, at, out, up, size=.08, bone='skin', color=GOLD):
        """The leaf emblem of the friendly saddles."""
        fr = frame(at, out, up)
        for x, y, a, l in ((0, .1, 0, .9), (-.05, -.3, 42, .7), (.05, -.3, -42, .7)):
            w = rot('z', a) @ V(0, 1, 0)
            s.add(leaf((x * size, y * size, .004), w, (0, 0, 1), l * size, .42 * size, 0, .05, .008, 4).at(fr), color, 'metal', bone)

    def gem(s, at, out, up, size=.06, color='#5ff0ee', bone='skin', frame_color=GOLD, glow=.75):
        """Cut diamond in a metal setting."""
        fr = frame(at, out, up); q = [(0, 1.45), (.85, 0), (0, -1.45), (-.85, 0)]
        s.add(slab([(x * size * 1.35, y * size * 1.35) for x, y in q], .018, .005).at(fr), frame_color, 'metal', bone)
        v = [(x * size, y * size, .014) for x, y in q] + [(x * size * .5, y * size * .5, .014 + size * .5) for x, y in q]
        s.add(M(v, [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)] + [(4, 5, 6, 7), (3, 2, 1, 0)]).at(fr), color, 'crystal', bone, glow=glow)

    def handle(s, a, b, height=.2, way=(0, 0, 1), thick=.026, grip=BROWN, metal=GOLD, bone='seat', wood=None):
        """Arched grip from a to b: metal or wooden posts, leather around the top. Hands hold it at the ends of the leather."""
        a, b, w = V(a), V(b), V(way)
        pts = [a, a + w * height * .75, a + (b - a) * .14 + w * height, (a + b) / 2 + w * height * 1.06, b - (b - a) * .14 + w * height, b + w * height * .75, b]
        s.add(tube(pts, thick, 7, 24), wood or metal, 'wood' if wood else 'metal', bone, smooth=True)
        c = curve(pts, 41)[13:28]
        s.add(tube(c, thick * 1.45, 8, 15), grip, 'leather', bone, smooth=True)
        for i in range(0, 15, 2): s.add(ring(c[i], c[min(i + 1, 14)] - c[max(i - 1, 0)], thick * 1.42, thick * .22, 8, 4), DARK, 'leather', bone)
        for p in (c[0], c[-1]): s.add(ring(p, b - a, thick * 1.4, thick * .5, 9, 5), metal, 'metal', bone)
        for p in (a, b): s.add(box(p, (thick * 1.9, thick * 1.9, thick * .9), .008), metal, 'metal', bone)

    def seat(s, at, length=.62, width=.44, back=.38, color=CREAM, shell=BROWN, rim=WOOD, rim_kind='wood', panel=BROWN,
             sag=.05, thick=.07, tilt=0, bone='seat', emblem='leaves', caps=GOLD, lean=18):
        """Quilted seat with its base, a rim around it and a round backrest. `at` = middle of the cushion top,
        where the rider sits. It faces +Y."""
        at = V(at); R = rot('x', tilt); hl, hw = length / 2, width / 2
        put = lambda m: M(m.v @ R.T + at, m.f)
        def lift(x, y): return sag * (abs(y / hl) ** 2.2) + sag * .35 * (abs(x / hw) ** 2)
        nx, ny = 12, 16; v, f = [], []
        for j in range(ny + 1):
            for i in range(nx + 1):
                x, y = (i / nx * 2 - 1), (j / ny * 2 - 1)
                k_ = 1 - .16 * abs(y) ** 3
                q = abs(math.sin((x + 1) * math.pi * 1.5)) ** .55 * abs(math.sin((y + 1) * math.pi * 2)) ** .55
                edge = 1 - max(abs(x), abs(y)) ** 7
                v.append((x * hw * k_, y * hl * (1 - .10 * abs(x) ** 3), lift(x * hw, y * hl) - .012 + (.020 * q) * edge - thick * .75 * (1 - edge)))
        n = nx + 1
        for j in range(ny):
            for i in range(nx): f.append((j * n + i, j * n + i + 1, j * n + n + i + 1, j * n + n + i))
        s.add(put(M(v, f)), color, 'cloth' if color == CREAM else 'leather', bone, smooth=True)
        lo = [(math.cos(a), math.sin(a)) for a in np.linspace(0, 2 * math.pi, 24, endpoint=False)]
        sq = lambda c: math.copysign(abs(c) ** .55, c)
        rimp = [V(sq(x) * hw * 1.05, sq(y) * hl * 1.04, lift(sq(x) * hw, sq(y) * hl) - thick * .62) for x, y in lo]
        s.add(put(tube(rimp + [rimp[0]], .030, 7, 49, 1.25)), rim, rim_kind, bone, smooth=True)
        s.add(put(hull([p + V(0, 0, dz) * 1 for p in rimp for dz in (-.02, -.06)] , 0)), shell, 'leather', bone)
        if back > 0:
            B = rot('x', lean); foot = V(0, -hl * .98, sag - thick * .3)
            arch = [(-hw * .92, 0), (-hw * .92, back * .55), (-hw * .62, back * .9), (0, back * 1.04), (hw * .62, back * .9), (hw * .92, back * .55), (hw * .92, 0)]
            pts = [B @ V(x, 0, z) + foot for x, z in arch]
            s.add(put(tube(pts, .030, 7, 30, 1.3)), rim, rim_kind, bone, smooth=True)
            inner = curve([V(x * .93, z * .95, 0) for x, z in arch], 16)
            pan = slab([(p[0], p[1]) for p in inner[::-1]], .045, .012)
            pan = M(np.stack([pan.v[:, 0], pan.v[:, 2] - .022, pan.v[:, 1]], 1) @ B.T + foot, [q[::-1] for q in pan.f])
            s.add(put(pan), panel, 'leather', bone)
            if emblem == 'leaves':
                s.leaves(R @ (B @ V(0, .028, back * .55) + foot) + at, R @ B @ V(0, 1, 0), R @ B @ V(0, 0, 1), back * .30, bone)
            if caps:
                for x, z in ((arch[1]), (arch[5])): s.add(put(ring(B @ V(x, 0, z) + foot, B @ V(0, 0, 1), .031, .014, 9, 5, 1.25)), caps, 'metal', bone)
        return at

    def stirrup(s, top, length=.35, bone='body', color=GOLD, size=.075, width=.04, side=-1):
        """Hanging strap with a metal step at its end. `top` on the body's left; returns where the foot goes."""
        top = V(top); end = top - V(0, 0, length)
        s.strap([top, (top + end) / 2, end], V(side, 0, 0), width, .012, bone=bone)
        s.buckle((top * .35 + end * .65) + V(side, 0, 0) * .012, (side, 0, 0), (0, 0, 1), width * .55, color, bone)
        a = size; e = end
        pts = [e + V(0, 0, 0), e + V(0, a * .75, -a * .7), e + V(0, a, -a * 1.9), e + V(0, -a, -a * 1.9), e + V(0, -a * .75, -a * .7), e]
        s.add(tube(pts[:3], .013, 6, 10) + tube(pts[3:], .013, 6, 10), color, 'metal', bone, smooth=True)
        s.add(box(e + V(0, 0, -a * 1.95), (.055, a * 1.1, .014), .006), color, 'metal', bone)
        s.add(box(e + V(0, 0, -a * 1.75), (.045, a * .9, .010), .004), DARK, 'leather', bone)
        return e + V(0, 0, -a * 1.6)

    def bag(s, at, out, up=(0, 0, 1), size=(.26, .2, .12), color=BROWN, bone='body', buckle=True):
        """Satchel. size = width, height, depth; `at` = middle of its back, on the body."""
        fr = frame(at, out, up); w, h, d = size[0] / 2, size[1] / 2, size[2] / 2
        s.add(box((0, 0, d), (w, h, d), min(w, h, d) * .45).at(fr), color, 'leather', bone, smooth=50)
        flap = [(-w * 1.04, h * 1.02, -.1 * d), (-w * 1.04, h * 1.04, d * 1.9), (-w * .95, h * .1, d * 2.12), (-w * .6, -h * .12, d * 2.14),
                (w * .6, -h * .12, d * 2.14), (w * .95, h * .1, d * 2.12), (w * 1.04, h * 1.04, d * 1.9), (w * 1.04, h * 1.02, -.1 * d)]
        s.add(hull(flap + [(x * .98, y * .9, z * .9) for x, y, z in flap], .006).at(fr), _lighter(color, 1.25), 'leather', bone)
        for x in (-w * .5, w * .5):
            s.add(box((x, h * .15, d * 2.12), (w * .10, h * .95, .008), .004, segments=1).at(fr), DARK, 'leather', bone)
            if buckle: s.buckle((fr @ np.append(V(x, -h * .15, d * 2.12), 1))[:3], fr[:3, 2], fr[:3, 1], min(w, h) * .20, GOLD, bone)

    def roll(s, a, b, radius=.07, color='#7f8a63', bone='body', straps=2):
        """Rolled blanket between two points."""
        a, b = V(a), V(b); w = unit(b - a)
        s.add(tube([a, (a + b) / 2, b], radius, 10, 8), color, 'cloth', bone, smooth=50)
        for p, o in ((a, -w), (b, w)):
            for r in (.72, .42, .15): s.add(ring(p + o * .004, o, radius * r, radius * .10, 12, 4), _lighter(color, .62), 'cloth', bone)
        for i in range(straps):
            p = a + (b - a) * ((i + 1) / (straps + 1)); s.add(ring(p, w, radius * 1.02, .012, 12, 4), BROWN, 'leather', bone)

    def lantern(s, at, size=.08, color='#ffd56a', bone='body', metal=DARK, hook=.08):
        """Hanging lamp; `at` = where it hangs from."""
        at = V(at); c = at - V(0, 0, hook + size)
        s.add(tube([at, at - V(0, 0, hook)], size * .10, 5, 3), GOLD, 'metal', bone)
        s.add(tube([c - V(0, 0, size * .8), c, c + V(0, 0, size * .8)], [size * .62, size * .72, size * .62], 6, 5), color, 'glow', bone, glow=1.0)
        for z, r in ((.95, .85), (-.95, .85)): s.add(tube([c + V(0, 0, size * (z - .14)), c + V(0, 0, size * (z + .14))], size * r, 6, 3), GOLD, 'metal', bone)
        s.add(cone(c + V(0, 0, size * 1.05), c + V(0, 0, size * 1.6), size * .7, sides=6), GOLD, 'metal', bone)
        for i in range(6):
            q = V(math.cos(i * math.pi / 3 + .52), math.sin(i * math.pi / 3 + .52), 0) * size * .74
            s.add(tube([c + q - V(0, 0, size * .9), c + q + V(0, 0, size * .9)], size * .07, 4, 3), metal, 'metal', bone)

    def banner(s, at, out, up=(0, 0, 1), size=(.16, .3), color='#7d3f63', trim=GOLD, bone='skin'):
        """Hanging pennant with a point at the bottom; `at` = middle of its upper edge."""
        w, h = size[0] / 2, size[1]; fr = frame(at, out, up)
        s.add(slab([(-w, 0), (-w, -h * .72), (0, -h), (w, -h * .72), (w, 0)], .010, .003).at(fr), trim, 'cloth', bone)
        s.add(slab([(-w * .82, -.01), (-w * .82, -h * .68), (0, -h * .9), (w * .82, -h * .68), (w * .82, -.01)], .015, .003).at(fr), color, 'cloth', bone)
        s.add(slab([(0, -h * .24), (w * .32, -h * .42), (0, -h * .62), (-w * .32, -h * .42)], .019, .003).at(fr), trim, 'metal', bone)

    def rein(s, points, radius=.011, color=BROWN, bone=None):
        """Loose cord; give bones as a list so that both ends follow what they hang on."""
        s.add(tube(points, radius, 6, 24), color, 'leather', bone or 'skin', smooth=True)

    # -- decoration of the creature
    def cover(s, center, out, size=.3, color=('#2f8a66', '#6fc08a'), bone='body', count=40, strand=.10, seed=1, hang=.5, kind='leaf'):
        """Patch of moss that lies on the body: a soft cushion under many short strands that point outwards and hang down."""
        r = np.random.default_rng(seed); o = unit(out); fr = frame(center, o, (0, .3, 1)); ms, cs = [], []
        s.add(ball((0, 0, 0), (size * .95, size * .8, size * .16), 3).at(fr).bend(lambda v: v + r.normal(0, size * .018, v.shape)), color[0], 'moss', bone)
        for i in range(count):
            q = math.sqrt((i + .5) / count); a = i * 2.39996 + r.uniform(-.3, .3)
            at = (fr @ np.append(V(math.cos(a) * q * size, math.sin(a) * q * size * .85, size * .15 * (1 - q * q)), 1))[:3]
            side = unit(fr[:3, :3] @ V(math.cos(a), math.sin(a), .0)); w = unit(side * (.35 + q) + o * (.75 - .55 * q) + V(0, 0, -hang * q))
            m = leaf(at - w * strand * .25, w, o, strand * r.uniform(.8, 1.35) * (1 + hang * q * (side[2] < -.2)), strand * .36, .35, .2, .010, 2, thin=True)
            ms.append(m); cs.append(mix(color[0], color[1], np.clip(m.t * .85 + r.uniform(-.2, .25), 0, 1)))
        s.add(join(ms), np.vstack(cs), kind, bone)

    def tuft(s, at, out, size=.15, count=9, color=('#2f8f6b', '#57b98a'), bone='body', kind='leaf', seed=None, spread=.9, droop=.45, width=.24):
        """Grass, moss or fur strands spreading from a point."""
        r = np.random.default_rng(int(abs(V(at) @ V(371, 737, 911)) * 100) % 99991 if seed is None else seed); o = unit(out)
        ms, cs = [], []
        for i in range(count):
            a = r.normal(size=3); a = unit(a - o * (a @ o)); w = unit(o + a * r.uniform(.25, 1) * spread * 1.6)
            m = leaf(V(at) + a * size * .12, w, o + V(0, 0, .3), size * r.uniform(.65, 1.15), size * width, droop, .15, .008, 3, thin=True)
            ms.append(m); cs.append(mix(color[0], color[1], np.clip(m.t * .9 + r.uniform(-.15, .25), 0, 1)))
        s.add(join(ms), np.vstack(cs), kind, bone)

    def flower(s, at, up, size=.09, color='#ef7f92', center='#f6c667', stem=.10, bone='body', petals=5):
        at, u = V(at), unit(up); top = at + u * stem; fr = frame(top, u, (.3, 1, .1))
        if stem > .01: s.add(tube([at - u * .02, at + u * stem * .5 + V(.01, .01, 0), top], size * .09, 5, 5), '#4f7d4c', 'leaf', bone)
        ms = [leaf((0, 0, 0), rot('z', 360 / petals * i) @ V(0, 1, .25), (0, 0, 1), size, size * .85, .12, .16, .010, 3, 'petal', thin=True) for i in range(petals)]
        m = join(ms).at(fr); t = np.concatenate([x.t for x in ms])
        s.add(m, mix(_lighter(color, .78), _lighter(color, 1.12), t), 'leaf', bone, smooth=True)
        s.add(ball(top + u * size * .10, size * .2, 1), center, 'leaf', bone, smooth=True)

    def crystals(s, at, out, size=.2, color='#58e6ea', count=3, bone='body', glow=.45, spread=.5, seed=1, tip=None):
        """Cluster: one big crystal and smaller ones around it."""
        r = np.random.default_rng(seed); o = unit(out)
        for i in range(count):
            a = r.normal(size=3); a = unit(a - o * (a @ o)); k_ = 1 if i == 0 else r.uniform(.38, .68)
            m = crystal(V(at) + (a * size * .24 if i else 0) - o * size * .06, o + (a * spread * r.uniform(.6, 1.2) if i else a * .06), size * k_, size * k_ * .20)
            c0, c1 = _lighter(color, .62), tip or _lighter(color, 1.35)
            s.add(m, mix(c0, c1, m.t), 'crystal', bone, glow=m.t * glow + glow * .35)

    def eye(s, at, out, size=.06, color='#0c0b10', bone='eye_l', ring_color=None, shine=True, mirror=True, bulge=.62, glow=0.0, iris=None):
        """Glossy eye with a light spot. Give it an eye_l bone: the game blinks by flattening it."""
        o = unit(out); fr = frame(at, o, (0, 0, 1)); kw = dict(mirror=mirror)
        if ring_color: s.add(ball((0, 0, -size * .12), (size * 1.28, size * 1.28, size * bulge * .9), 2).at(fr), ring_color, 'skin', bone, **kw)
        if iris:
            s.add(ball((0, 0, 0), (size, size, size * bulge), 3).at(fr), iris, 'eye', bone, glow=glow, **kw)
            s.add(ball((0, 0, size * bulge * .22), (size * .74, size * .74, size * bulge * .86), 3).at(fr), color, 'eye', bone, **kw)
        else: s.add(ball((0, 0, 0), (size, size, size * bulge), 3).at(fr), color, 'eye', bone, glow=glow, **kw)
        if shine:
            s.add(ball((size * .30, size * .38, size * bulge * .84), (size * .22, size * .22, size * .10), 2).at(fr), '#ffffff', 'eye', bone, glow=.35, **kw)
            s.add(ball((-size * .28, -size * .30, size * bulge * .88), (size * .10, size * .10, size * .06), 1).at(fr), '#cfd6ff', 'eye', bone, glow=.2, **kw)

    def sockets(s, seat, hand, foot, parent='body', mouth=None, mouth_bone='head', top=None):
        """Where the rider's hips, left hand and left foot go; hands and feet are mirrored."""
        s.bone('seat', seat, parent)
        s.bone('hand_l', hand, 'seat'); s.bone('foot_l', foot, parent)
        if mouth is not None: s.bone('mouth', mouth, mouth_bone)
        if top is not None: s.bone('top', top, mouth_bone)

def swap(name):
    if not isinstance(name, str): return name
    if name.endswith('_l'): return name[:-2] + '_r'
    if name.endswith('_r'): return name[:-2] + '_l'
    if '_l_' in name: return name.replace('_l_', '_r_')
    if '_r_' in name: return name.replace('_r_', '_l_')
    return name

def _lighter(c, k_):
    c = rgb(c) if isinstance(c, str) else np.asarray(c, float)
    c = np.clip(c * k_, 0, 1); s = np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055)
    return '#%02x%02x%02x' % tuple(int(round(x * 255)) for x in s)
lighter = _lighter


# ---------------------------------------------------------------- output

def make_objects(k):
    arm_d = bpy.data.armatures.new('Rig'); arm = bpy.data.objects.new('Rig', arm_d)
    bpy.context.collection.objects.link(arm); bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode='EDIT')
    for name, b in k.bones.items():
        e = arm_d.edit_bones.new(name); e.head = tuple(b['at']); e.tail = tuple(b['at'] + V(0, 0, .08)); e.roll = 0
        if b['parent']: e.parent = arm_d.edit_bones[b['parent']]
    bpy.ops.object.mode_set(mode='OBJECT')
    objects = {}
    groups = {}
    for p in k.parts:
        groups.setdefault(p['layer'] or p['group'] or ('membrane' if p['kind'] == 'membrane' else 'body'), []).append(p)
    for layer, parts in groups.items():
        made = []
        for p in parts:
            me = _to_bl(p['mesh'], layer); n = len(me.vertices)
            col = me.attributes.new('Col', 'FLOAT_COLOR', 'POINT')
            col.data.foreach_set('color', np.concatenate([p['color'], p['glow'][:, None]], 1).astype(np.float32).ravel())
            if p.get('over'):
                me.attributes.new('Col2', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', p['over'][0].astype(np.float32).ravel())
                me.attributes.new('Mask', 'FLOAT', 'POINT').data.foreach_set('value', (p['over'][1] + 10).astype(np.float32)) # 0 = none
            if p['mesh'].q is not None:
                me.attributes.new('Leaf', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', p['mesh'].q.astype(np.float32).ravel())
            me.materials.append(material(p['kind']))
            flat = p['smooth'] is False
            me.polygons.foreach_set('use_smooth', [not flat] * len(me.polygons))
            if not flat and p['smooth'] is not True: me.set_sharp_from_angle(angle=math.radians(p['smooth']))
            if p['mesh'].n is not None: me.normals_split_custom_set_from_vertices(p['mesh'].n.tolist())
            ob = bpy.data.objects.new(layer, me); bpy.context.collection.objects.link(ob)
            names = list(p['weights']); W = np.stack([p['weights'][b] for b in names], 1)
            if W.shape[1] > 4:
                W[W < np.sort(W, 1)[:, -4][:, None]] = 0
            W /= np.maximum(W.sum(1), 1e-9)[:, None]
            for j, b in enumerate(names):
                g = ob.vertex_groups.new(name=b); w = np.round(W[:, j], 3)
                for val in np.unique(w[w > .004]): g.add(np.nonzero(w == val)[0].tolist(), float(val), 'REPLACE')
            made.append(ob)
        bpy.ops.object.select_all(action='DESELECT')
        for ob in made: ob.select_set(True)
        bpy.context.view_layer.objects.active = made[0]
        if len(made) > 1: bpy.ops.object.join()
        ob = bpy.context.view_layer.objects.active; ob.name = layer.capitalize(); ob.data.name = ob.name
        tri = ob.modifiers.new('Rig', 'ARMATURE'); tri.object = arm; ob.parent = arm
        objects[layer] = ob
    return arm, objects

def settle(new, path, tries=90):
    """Puts a finished file in its place. Waits while another program (an import of the game, a virus scanner) holds the old one."""
    import os, time
    for i in range(tries):
        try: os.replace(new, path); return
        except OSError:
            if i == tries - 1: raise
            time.sleep(1)

def _png(path, a):
    a = (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8); h, w, c = a.shape
    raw = b''.join(b'\0' + a[y].tobytes() for y in range(h))
    chunk = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    with open(path + '.new', 'wb') as f: f.write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, {3: 2, 4: 6}[c], 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw, 7)) + chunk(b'IEND', b''))
    settle(path + '.new', path)

SMALL = {'frond': .6, 'moss2': .5} # surfaces that need less room in the picture

def apart(ob, rounds=4, N=2048):
    """Where one piece of skin was unfolded onto itself (a leg in front of the belly), the faces that lie on others move away and
    become pieces of their own. Otherwise the leg would show a patch of the belly."""
    me = ob.data; n = len(me.polygons); first = np.empty(n, int); count = np.empty(n, int); me.polygons.foreach_get('loop_start', first); me.polygons.foreach_get('loop_total', count)
    uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers.active.data.foreach_get('uv', uv); uv = uv.reshape(-1, 2); todo = range(n); moved = 0
    for r in range(rounds):
        taken = np.zeros((N, N), bool); over = []
        for f in todo:
            q = (uv[first[f]:first[f] + count[f]] - (2 * r, 0)) * N; lo = np.maximum(np.floor(q.min(0)).astype(int), 0); hi = np.minimum(np.ceil(q.max(0)).astype(int) + 1, N)
            if (hi <= lo).any(): continue
            x, y = np.meshgrid(np.arange(lo[0], hi[0]) + .5, np.arange(lo[1], hi[1]) + .5); inside = np.zeros(x.shape, bool)
            for i in range(1, len(q) - 1):
                a, b, c = q[0], q[i], q[i + 1]; D = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
                if abs(D) < 1e-6: continue
                u = ((x - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (y - a[1])) / D; v = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / D; inside |= (u > .02) & (v > .02) & (u + v < .98)
            part = taken[lo[1]:hi[1], lo[0]:hi[0]]
            if inside.any() and (part & inside).sum() > .05 * inside.sum(): over.append(f)
            else: part |= inside
        if not over: break
        for f in over: uv[first[f]:first[f] + count[f], 0] += 2
        moved += len(over) if r == 0 else 0; todo = over
    me.uv_layers.active.data.foreach_set('uv', uv.ravel()); return moved

def unwrap(objects, tight=False):
    """One texture for all given objects."""
    bpy.ops.object.select_all(action='DESELECT')
    for ob in objects:
        if not ob.data.uv_layers: ob.data.uv_layers.new(name='UVMap')
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=.0025, area_weight=.3, correct_aspect=False)
    if tight: # many small leaves: packed again, closer and with corners filled
        bpy.ops.object.mode_set(mode='OBJECT'); print('REPORT overlapping faces moved', sum(apart(ob) for ob in objects)); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale()
        bpy.ops.object.mode_set(mode='OBJECT')
        for ob in objects:
            me = ob.data; share = np.array([SMALL.get(m.name[2:], 1.0) for m in me.materials])
            of = np.empty(len(me.polygons), int); me.polygons.foreach_get('material_index', of); n = np.empty(len(me.polygons), int); me.polygons.foreach_get('loop_total', n)
            uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers.active.data.foreach_get('uv', uv); me.uv_layers.active.data.foreach_set('uv', uv * np.repeat(share[of], n * 2).astype(np.float32))
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT')
        bpy.ops.uv.pack_islands(rotate=True, rotate_method='ANY', margin_method='FRACTION', margin=.0009, shape_method='CONVEX')
    bpy.ops.object.mode_set(mode='OBJECT')

def warmed(c, dull=1.0, green=0.0):
    """The light of the game is cool: cream looks grey there and plum violet. Makes these warmer, leaves greens and teals as
    they are. dull < 1 = purples stay strong; green = teal turns towards green, which the light would make blue."""
    r, g, b = c[..., 0], c[..., 1], c[..., 2]; top = np.maximum(c.max(-1), 1e-4)
    keep = 1 - np.clip(3 * (g - r) / top, 0, 1); plum = np.clip(2 * (b - g) / top, 0, 1) * keep
    grey = (c @ np.array([.30, .59, .11], c.dtype))[..., None]; c = grey + (c - grey) * (1 - .32 * dull * plum[..., None])
    c = c * (1 + keep[..., None] * (np.array([1.10, .98, .76], c.dtype) - 1) * (.5 + .5 * dull))
    return c * (1 + (1 - keep[..., None]) * green * (np.array([1.10, 1.0, .78], c.dtype) - 1))

def bake(objects, path, size, others=(), warm=False, green=0.0, light=1.0):
    """Writes <path>_albedo.png (alpha = glow), _normal.png and _orm.png."""
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'
    unwrap(objects, size > 1024)
    mats = {m for o in objects for m in o.data.materials}
    out = {}
    for ob in others: ob.hide_render = True
    for tag, samples in (('albedo', 10), ('orm', 10), ('glow', 1), ('normal', 4)):
        img = bpy.data.images.new(tag, size, size, alpha=False, float_buffer=True); img.colorspace_settings.name = 'Non-Color'
        img.generated_color = (.5, .5, 1, 1) if tag == 'normal' else (0, 0, 0, 1)
        for m in mats:
            t = m.node_tree; n = t.nodes['TARGET']; n.image = img; t.nodes.active = n
            src = t.nodes['OUT_BSDF'].outputs[0]
            if tag != 'normal':
                t.links.new(t.nodes['PASS_' + tag].outputs[0], t.nodes['OUT_EMIT'].inputs[0]); src = t.nodes['OUT_EMIT'].outputs[0]
            t.links.new(src, t.nodes['OUT'].inputs[0])
        sc.cycles.samples = samples
        bpy.ops.object.select_all(action='DESELECT')
        for ob in objects: ob.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        sc.render.bake.margin = 6 if size <= 1024 else 4; sc.render.bake.use_clear = True
        bpy.ops.object.bake(type='NORMAL' if tag == 'normal' else 'EMIT')
        a = np.empty(size * size * 4, np.float32); img.pixels.foreach_get(a); out[tag] = a.reshape(size, size, 4)[::-1, :, :3].copy()
        bpy.data.images.remove(img)
    for m in mats:
        t = m.node_tree; t.links.new(t.nodes['OUT_BSDF'].outputs[0], t.nodes['OUT'].inputs[0])
    for ob in others: ob.hide_render = False
    c = np.clip(warmed(out['albedo'], float(warm), green) if warm else out['albedo'], 0, 1); c = c * light / (1 + (light - 1) * c); c = np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055)
    _png(path + '_albedo.png', np.concatenate([c, out['glow'][:, :, :1]], 2))
    _png(path + '_normal.png', out['normal']); _png(path + '_orm.png', out['orm'])

def export(arm, objects, path):
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    for ob in objects: ob.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(filepath=path + '.new.glb', export_format='GLB', use_selection=True, export_yup=True, export_apply=False, export_animations=False,
        export_skins=True, export_materials='NONE', export_normals=True, export_tangents=False, export_texcoords=True, export_vertex_color='NONE',
        export_morph=False, export_def_bones=False, export_rest_position_armature=True)
    settle(path + '.new.glb', path)

def shoot(path, k, objects, shown, angle=0, size=(600, 500), samples=9, box_=None):
    """Picture of the present state, from about the direction of the concept sheets."""
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = samples; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 2; sc.cycles.diffuse_bounces = 1
    sc.view_settings.view_transform = 'Standard'
    if 'ShotCam' not in bpy.data.objects:
        cam = bpy.data.objects.new('ShotCam', bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 70
        sun = bpy.data.objects.new('Sun', bpy.data.lights.new('s', 'SUN')); sc.collection.objects.link(sun); sun.data.energy = 3.0; sun.data.angle = .15; sun.data.color = (1, .95, .86)
        w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.58, .64, .60, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .95
        bpy.ops.mesh.primitive_plane_add(size=60); g = bpy.context.object; g.name = 'ShotFloor'; gm = bpy.data.materials.new('floor'); gm.use_nodes = True
        gm.node_tree.nodes['Principled BSDF'].inputs[0].default_value = (.30, .40, .30, 1); g.data.materials.append(gm)
    sign = -1 if k.view == 'left' else 1
    box_ = getattr(k, 'preview_box', None) if box_ is None else box_
    pts = np.array([p for part in k.parts if part['layer'] is None for p in part['mesh'].v]) if box_ is None else np.array(box_)
    lo, hi = pts.min(0), pts.max(0); mid = (lo + hi) / 2; far = np.linalg.norm(hi - lo) * 1.72 / k.zoom
    a = math.radians(38 + angle); d = V(sign * math.cos(a), math.sin(a), .20)
    cam = bpy.data.objects['ShotCam']; cam.location = tuple(mid + unit(d) * far)
    cam.rotation_euler = Vector(tuple(-unit(d))).to_track_quat('-Z', 'Y').to_euler()
    bpy.data.objects['Sun'].rotation_euler = Vector(tuple(-unit(V(sign * .55, .55, 1.0)))).to_track_quat('-Z', 'Y').to_euler()
    for name, ob in objects.items(): ob.hide_render = name not in shown
    sc.render.resolution_x, sc.render.resolution_y = size; sc.render.filepath = path; sc.render.image_settings.file_format = 'PNG'
    bpy.ops.render.render(write_still=True)
    for ob in objects.values(): ob.hide_render = False

def pose(arm, turns, k=None):
    """Bends bones for the preview pictures: {bone: (x, y, z) degrees around the axes of the model}. The export stays at rest."""
    for name, t in turns.items():
        b = arm.pose.bones[name]; B = np.array(b.bone.matrix_local.to_3x3()); R = rot('z', t[2]) @ rot('y', t[1]) @ rot('x', t[0])
        b.rotation_mode = 'QUATERNION'; b.rotation_quaternion = Matrix((B.T @ R @ B).tolist()).to_quaternion()
    bpy.context.view_layer.update()
    if k is not None and getattr(k, 'preview_low', None) is not None: # sets it on the floor and looks at what stands up
        at = np.array([tuple(b.head) for b in arm.pose.bones]); up = k.preview_low - at[:, 2].min(); arm.location = (0, 0, up); at[:, 2] += up
        seen = at[at[:, 1] > k.preview_from]; k.preview_box = [seen.min(0) - 1.2, seen.max(0) + 1.2]; bpy.context.view_layer.update()

def report(k, objects):
    tris = {n: sum(len(p.vertices) - 2 for p in o.data.polygons) for n, o in objects.items()}
    print('REPORT', k.id, 'bones', len(k.bones), 'triangles', tris)
    missing = [l for l in LAYERS if l not in objects]
    if missing: print('REPORT missing saddle layers:', missing)
    for b in ('seat', 'hand_l', 'foot_l', 'mouth', 'top', 'head', 'root', 'body'):
        if b not in k.bones: print('REPORT missing bone:', b)
    return tris
