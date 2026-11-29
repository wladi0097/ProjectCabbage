# THE HEAD OFFICE (direction A, SAVOY ANNEXE), build. Prepend blender_lib.py + desk_vc_common.py.
# Built in the mockup frame (stalk along +X, head radius ~1), then turned so the barrel points
# Blender +Y = Godot -Z. Objects:
#   Station (empty, the yaw pivot at the head centre)
#     Heart     inner leaves (cabbage atlas, inner cell) on a dark core, reactor slots in the gaps
#     Armature  -> Leaves: the 5 wrapper leaves, one skinned mesh, bones Leaf1..Leaf5 at the stalk
#     Stalk     the directive emitter: stalk core in ribbed collars, octagonal lens housing, ticker tape
#   Scaffold   grey lattice + gantry arm (not under Station: it never turns)
# Surfaces: cabbage (cabbage.tres), machine_paint (vertex colours), head_office_lights (atlas).
# Env: SAVE=1 saves the .blend, SHOTS=1 renders check shots.
import random

D = math.radians
random.seed(7)
SAVE = os.environ.get("SAVE") == "1"
SHOTS = os.environ.get("SHOTS") == "1"

# ---------------------------------------------------------------- materials / colour indices
LEAF, STEEL, GUN, SCAF, LIGHT, CORE, HAZ_D, HAZ_S = range(8)
# SCAF: grey-sage painted metal; HAZ_D / HAZ_S: the scaffold's hazard bands, dark grey and cold sage (never B/W)
COLOURS = {LEAF: (1, 1, 1), STEEL: (0.42, 0.44, 0.43), GUN: (0.15, 0.16, 0.17), SCAF: (0.20, 0.23, 0.21),
           LIGHT: (1, 1, 1), CORE: (0.05, 0.055, 0.06), HAZ_D: (0.08, 0.09, 0.09), HAZ_S: (0.28, 0.33, 0.30)}
SURFACE = {LEAF: 0, STEEL: 1, GUN: 1, SCAF: 1, LIGHT: 2, CORE: 1, HAZ_D: 1, HAZ_S: 1}
cab = material("cabbage", (1, 1, 1), 0.0, 0.45)
textured(cab, "cabbage", 1.0)
lights = material("head_office_lights", (1, 1, 1), 0.0, 0.5)
_nt = lights.node_tree; _p = _nt.nodes["Principled BSDF"]
_a = _nt.nodes.new("ShaderNodeTexImage"); _a.image = bpy.data.images.load(TEX + "head_office/head_office_albedo.png")
_e = _nt.nodes.new("ShaderNodeTexImage"); _e.image = bpy.data.images.load(TEX + "head_office/head_office_emission.png")
_nt.links.new(_a.outputs["Color"], _p.inputs["Base Color"]); _nt.links.new(_e.outputs["Color"], _p.inputs["Emission Color"])
_p.inputs["Emission Strength"].default_value = 3.0
MATS = [cab, paint, lights]

# atlas rects (u0, u1, v0, v1)
OUTER = (0.0, 0.42, 2 / 3, 1.0)        # cabbage outer leaf, tint row a
INNER = (0.42, 0.84, 1 / 3, 2 / 3)     # cabbage inner leaf, tint row b (deeper green)
GIRDER = (0.0, 0.5, 0.0, 1.0)
TICKER = (0.5, 1.0, 0.875, 1.0)        # ticker tape paper: sprocket holes and punched dashes, no lettering
LENS = (0.5, 0.75, 0.0, 0.25)
PLAIN = (0.5, 1.0, 0.25, 0.5)
EDGE = (0.5, 1.0, 0.5, 0.75)           # soft cold glow under the wrapper tips (shows on the crack)


def rect_uv(rect, a, b):
    """a, b in 0..1 across the rect."""
    return (rect[0] + (rect[1] - rect[0]) * a, rect[2] + (rect[3] - rect[2]) * b)


def sdir(th, ph):
    return Vector((math.cos(th), math.sin(th) * math.cos(ph), math.sin(th) * math.sin(ph)))


class Part:
    """A bmesh with a UV layer; faces carry colour indices in material_index."""
    def __init__(s):
        s.bm = bmesh.new(); s.uv = s.bm.loops.layers.uv.new("UVMap")

    def face(s, verts, ci, uvs):
        f = s.bm.faces.new(verts); f.material_index = ci
        for loop, t in zip(f.loops, uvs):
            loop[s.uv].uv = t
        return f


def slab(pt, P, u0, u1, v0, v1, cols, rows, thick, ci, uvf, back_ci=None):
    """Closed shell between P(u,v,0) and P(u,v,-thick); uvf(u,v) -> uv for front, back and rim."""
    bm = pt.bm; back_ci = ci if back_ci is None else back_ci
    us = [u0 + (u1 - u0) * i / cols for i in range(cols + 1)]
    vs = [v0 + (v1 - v0) * j / rows for j in range(rows + 1)]
    F = [[bm.verts.new(P(u, v, 0.0)) for v in vs] for u in us]
    B = [[bm.verts.new(P(u, v, -thick)) for v in vs] for u in us]
    for i in range(cols):
        for j in range(rows):
            q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            pt.face([F[a][b] for a, b in q], ci, [uvf(us[a], vs[b]) for a, b in q])
            q = list(reversed(q))
            pt.face([B[a][b] for a, b in q], back_ci, [uvf(us[a], vs[b]) for a, b in q])
    loop = [(i, 0) for i in range(cols)] + [(cols, j) for j in range(rows)] + \
           [(i, rows) for i in range(cols, 0, -1)] + [(0, j) for j in range(rows, 0, -1)]
    for k, (i, j) in enumerate(loop):
        i2, j2 = loop[(k + 1) % len(loop)]
        t1, t2 = uvf(us[i], vs[j]), uvf(us[i2], vs[j2])
        pt.face((F[i][j], F[i2][j2], B[i2][j2], B[i][j]), back_ci, (t1, t2, t2, t1))


def tube_uv(pt, pts, radius, sides, ci, rect=None, vlen=None, caps=True, twist=0.0):
    """Swept tube; with a rect, u runs round the tube across the rect and v along by arc length / vlen."""
    bm = pt.bm; pts = [Vector(p) for p in pts]
    rings = []; n = None; s = 0.0; arc = [0.0]
    for a, b in zip(pts, pts[1:]):
        s += (b - a).length; arc.append(s)
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        if n is None:
            ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
            n = t.cross(ref).normalized()
        else:
            n = (n - t * n.dot(t)).normalized()
        b = t.cross(n)
        rings.append([bm.verts.new(p + (n * math.cos(k * math.tau / sides + twist) + b * math.sin(k * math.tau / sides + twist)) * radius) for k in range(sides)])
    def uv(i, k):
        if rect is None:
            return (0.0, 0.0)
        return rect_uv(rect, k / sides, arc[i] / (vlen or s))
    for i, (r0, r1) in enumerate(zip(rings, rings[1:])):
        for k in range(sides):
            k2 = k + 1
            pt.face((r0[k], r0[k2 % sides], r1[k2 % sides], r1[k]), ci, (uv(i, k), uv(i, k2), uv(i + 1, k2), uv(i + 1, k)))
    if caps:
        cap = PLAIN if rect is GIRDER else rect
        c = (lambda: rect_uv(cap, 0.5, 0.5)) if cap else (lambda: (0.0, 0.0))
        pt.face(list(reversed(rings[0])), ci if cap is not PLAIN else ci, [c()] * sides)
        pt.face(rings[-1], ci, [c()] * sides)


def box_uv(pt):
    """Box-project UVs (1 unit = 1 m) on the vertex-coloured paint faces only."""
    for f in pt.bm.faces:
        if SURFACE[f.material_index] != 1:
            continue
        f.normal_update()
        axis = max(range(3), key=lambda i: abs(f.normal[i]))
        a, b = [i for i in range(3) if i != axis]
        for loop in f.loops:
            loop[pt.uv].uv = (loop.vert.co[a], loop.vert.co[b])


ROT = Matrix.Rotation(D(90), 4, "Z")   # stalk +X -> +Y (Godot -Z)


def to_mesh(name, pt):
    box_uv(pt)
    bm = pt.bm
    bmesh.ops.transform(bm, matrix=ROT, verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for e in bm.edges:
        if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(35):
            e.smooth = False
    for f in bm.faces:
        f.smooth = True
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in MATS:
        me.materials.append(m)
    return me


def make_obj(name, me, parent):
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    ob.parent = parent
    wn = ob.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL"); wn.keep_sharp = True; wn.weight = 100
    colourise(ob)
    return ob


class Leaf:
    def __init__(s, phic, hw, th0, th1, r, flare=0.1, crinkle=0.0):
        s.phic, s.hw, s.th0, s.th1, s.r, s.flare, s.crk = phic, hw, th0, th1, r, flare, crinkle

    def P(s, u, v, off=0.0):
        # savoy blade: narrow foot, broad all the way out, a round tip (the edge rows end early on a
        # quarter circle, so the outline meets the sides smoothly; a pointed tip read as a claw)
        wid = 0.3 + 0.7 * math.sin(0.5 * math.pi * min(1.0, v / 0.45)) ** 0.8
        t1 = s.th1 - (s.th1 - s.th0) * 0.2 * (1 - math.sqrt(max(0.0, 1 - u * u)))
        th = s.th0 + (t1 - s.th0) * v
        ph = s.phic + s.hw * u * wid
        c = s.crk * (math.sin(11 * u + 3) * math.sin(13 * v) + 0.5 * math.sin(19 * u + 1) * math.sin(23 * v + 2)) * (0.3 + v)
        return sdir(th, ph) * (s.r + s.flare * v ** 2.2 + c + off)

    def foot(s):
        return s.P(0, 0), Vector((0, -math.sin(s.phic), math.cos(s.phic)))


def open_axis(lf):
    """Unit hinge axis (mockup frame) whose positive rotation peels the leaf outward."""
    F, axis = lf.foot()
    tip = lf.P(0, 0.9)
    R = Matrix.Rotation(D(20), 4, axis)
    if (R @ (tip - F) + F).length < tip.length:
        axis = -axis
    return F, axis.normalized()


# ---------------------------------------------------------------- heart
def heart():
    pt = Part()
    core = bmesh.new(); bmesh.ops.create_uvsphere(core, u_segments=16, v_segments=10, radius=0.84)
    me = bpy.data.meshes.new("c"); core.to_mesh(me); core.free(); pt.bm.from_mesh(me); bpy.data.meshes.remove(me)
    # the core is leaf green too (a dark core between the leaves read as a mouth): inner-leaf cell,
    # mapped by angle round the stalk and along it
    for f in pt.bm.faces:
        f.material_index = LEAF
        for loop in f.loops:
            c = loop.vert.co
            loop[pt.uv].uv = rect_uv(INNER, 0.5 + 0.45 * math.sin(math.atan2(c.z, c.y)), 0.5 - 0.45 * c.x / 0.84)
    # inner leaves overlap (6 x 2 x 34 deg > 360): no gap shows between them
    for k in range(6):
        lf = Leaf(D(60 * k + 15), D(34), D(52 + 8 * (k % 2)), D(184), 0.93 + 0.016 * k, flare=0.03, crinkle=0.012)
        slab(pt, lf.P, -1, 1, 0, 1, 7, 8, 0.03, LEAF, lambda u, v: rect_uv(INNER, (u + 1) / 2, v))
    return to_mesh("Heart", pt)


# ---------------------------------------------------------------- wrapper leaves (5 bones)
# wrappers stop at 128 deg (past ~150 the open tips curled back over the heart like claws)
WRAP = [Leaf(D(72 * k + 125), D(42), D(14), D(128), 1.05, flare=0.14, crinkle=0.024) for k in range(5)]
VREF = 2.6   # midrib arc length: one window row every VREF / 24


def wrapper(k, lf):
    pt = Part()
    slab(pt, lf.P, -1, 1, 0, 1, 12, 14, 0.045, LEAF, lambda u, v: rect_uv(OUTER, (u + 1) / 2, v))
    # soft cold light on the blade's underside near the tip: hidden closed, a lit edge on the crack
    slab(pt, lambda u, v, o: lf.P(u, v, -0.05 + o), -0.85, 0.85, 0.80, 0.96, 8, 1, 0.01, LIGHT,
         lambda u, v: rect_uv(EDGE, (u + 0.85) / 1.7, (v - 0.80) / 0.16))
    # midrib + side veins on the atlas veins (v = n / 4.5 + 0.5 |u|^0.7): riveted girders with windows
    rib = [lf.P(0, 0.02 + 0.92 * i / 12, 0.014) for i in range(13)]
    tube_uv(pt, rib, 0.046, 6, LIGHT, GIRDER, VREF)
    for n in (1, 2, 3):
        for sgn in (-1, 1):
            uvs = [(sgn * 0.88 * t, n / 4.5 + 0.5 * (0.88 * t) ** 0.7) for t in [i / 5 for i in range(6)]]
            pts = [lf.P(u, v, 0.010) for u, v in uvs if v < 0.9]   # stay on the blade (round tip)
            if len(pts) > 1:
                tube_uv(pt, pts, 0.027, 4, LIGHT, GIRDER, VREF)
    return pt


def leaves(parent):
    parts = []
    axes = []
    for k, lf in enumerate(WRAP):
        F, axis = open_axis(lf)
        parts.append(("Leaf%d" % (k + 1), F, wrapper(k, lf)))
        axes.append((F, axis))
    bm = bmesh.new(); uv = bm.loops.layers.uv.new("UVMap")
    deform = bm.verts.layers.deform.verify()
    for index, (_b, _F, pt) in enumerate(parts):
        box_uv(pt)
        me = bpy.data.meshes.new("p"); pt.bm.to_mesh(me); pt.bm.free()
        first = len(bm.verts); bm.from_mesh(me); bpy.data.meshes.remove(me)
        deform = bm.verts.layers.deform.verify(); bm.verts.ensure_lookup_table()
        for v in bm.verts[first:]:
            v[deform][index] = 1.0
    wrap = Part.__new__(Part); wrap.bm = bm; wrap.uv = bm.loops.layers.uv.get("UVMap")
    me = to_mesh("Leaves", wrap)
    arm_data = bpy.data.armatures.new("Armature")
    arm = bpy.data.objects.new("Armature", arm_data); bpy.context.scene.collection.objects.link(arm)
    arm.parent = parent
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for (bone, F, _pt) in parts:
        eb = arm_data.edit_bones.new(bone)
        eb.head = ROT @ F; eb.tail = eb.head + Vector((0, 0, 0.1))
    bpy.ops.object.mode_set(mode="OBJECT")
    ob = bpy.data.objects.new("Leaves", me); bpy.context.scene.collection.objects.link(ob)
    ob.parent = arm
    for bone, _F, _pt in parts:
        ob.vertex_groups.new(name=bone)
    wn = ob.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL"); wn.keep_sharp = True; wn.weight = 100
    mod = ob.modifiers.new("Armature", "ARMATURE"); mod.object = arm
    colourise(ob)
    # Godot frame: (x, y, z)_godot = (x, z, -y)_blender
    print("GODOT_HINGES")
    for k, (F, axis) in enumerate(axes):
        f = ROT @ F; a = (ROT.to_3x3() @ axis).normalized()
        print("  Leaf%d pivot Vector3(%.4f, %.4f, %.4f) axis Vector3(%.4f, %.4f, %.4f)" % (k + 1, f.x, f.z, -f.y, a.x, a.z, -a.y))
    return arm, ob, axes


# ---------------------------------------------------------------- stalk (directive emitter)
def lathe_x(pt, prof, sides, ci, rect=None, uvf=None, twist=0.0, knurl=0.0, centre=(0.0, 0.0)):
    """Closed solid of revolution round the X axis (through (y, z) = centre); prof = [(x, r)], both ends capped.
    UVs: uvf(x, angle) if given, else u round / v along across `rect` (paint faces are box-projected later).
    knurl > 0 ridges every other vertex outward by that fraction (a knurled ring)."""
    bm = pt.bm; cy, cz = centre
    rings = []
    for x, r in prof:
        ring = []
        for k in range(sides):
            a = k * math.tau / sides + twist
            rr = r * (1.0 + knurl * (k % 2))
            ring.append((bm.verts.new((x, cy + rr * math.cos(a), cz + rr * math.sin(a))), a))
        rings.append(ring)

    def uv(i, k):
        x, a = prof[i][0], rings[i][k % sides][1]
        if uvf:
            return uvf(x, a)
        return rect_uv(rect, k / sides, i / max(1, len(prof) - 1)) if rect else (0.0, 0.0)
    for i in range(len(rings) - 1):
        for k in range(sides):
            pt.face((rings[i][k][0], rings[i][(k + 1) % sides][0], rings[i + 1][(k + 1) % sides][0], rings[i + 1][k][0]),
                    ci, (uv(i, k), uv(i, k + 1), uv(i + 1, k + 1), uv(i + 1, k)))
    for i in (0, len(rings) - 1):
        c = uv(i, 0) if rect is None or uvf else rect_uv(rect, 0.5, 0.5)
        pt.face([v for v, _a in (rings[i] if i else reversed(rings[i]))], ci, [c] * sides)


def ribbon(pt, pts, w, thick, ci, rect):
    """A paper strip along `pts` (width across, sideways to the path, lying flat-ish), u along the rect by arc length."""
    bm = pt.bm; pts = [Vector(p) for p in pts]
    arc = [0.0]
    for a, b in zip(pts, pts[1:]):
        arc.append(arc[-1] + (b - a).length)
    top, bot = [], []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = t.cross(Vector((0, 0, 1))).normalized()
        n = side.cross(t).normalized()
        top.append([bm.verts.new(p + side * s * w / 2) for s in (-1, 1)])
        bot.append([bm.verts.new(p + side * s * w / 2 - n * thick) for s in (-1, 1)])
    uvs = lambda i, s: rect_uv(rect, arc[i] / arc[-1], s)
    for i in range(len(pts) - 1):
        pt.face((top[i][0], top[i][1], top[i + 1][1], top[i + 1][0]), ci, (uvs(i, 0), uvs(i, 1), uvs(i + 1, 1), uvs(i + 1, 0)))
        pt.face((bot[i + 1][0], bot[i + 1][1], bot[i][1], bot[i][0]), ci, (uvs(i + 1, 0), uvs(i + 1, 1), uvs(i, 1), uvs(i, 0)))
        for s in (0, 1):
            pt.face((top[i][s], top[i + 1][s], bot[i + 1][s], bot[i][s]), ci, [uvs(i, 0.02)] * 4)
    for i in (0, len(pts) - 1):
        pt.face((top[i][0], top[i][1], bot[i][1], bot[i][0]), ci, [uvs(i, 0.02)] * 4)


def block(pt, lo, hi, ci):
    """Axis-aligned box (paint faces: box-projected UVs later)."""
    bm = pt.bm
    vs = [bm.verts.new((hi[0] if i & 1 else lo[0], hi[1] if i & 2 else lo[1], hi[2] if i & 4 else lo[2])) for i in range(8)]
    for q in ((0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)):
        pt.face([vs[i] for i in q], ci, [(0.0, 0.0)] * 4)


# THE DIRECTIVE EMITTER: the cabbage's own stalk, tapered and pale green, held by a riveted root flange and
# one riveted steel strap, ending in a square lens housing like a rubber-stamp head (flat face up for the
# board camera) with a knurled focus ring, a lit ring (the heading from any angle) and a pale projector lens.
# A ticker on the housing feeds a strip of punched tape back over the stalk. Lens face at x LENS_X = Godot
# z -LENS_X: head_office.tscn's Muzzle.
LENS_X = 2.47


def studs(pt, x, r, n, phase=0.5):
    """n rivet heads standing out of a cylinder of radius r at x."""
    for k in range(n):
        a = math.tau * (k + phase) / n
        d = Vector((0, math.cos(a), math.sin(a)))
        tube_uv(pt, [Vector((x, 0, 0)) + d * (r - 0.01), Vector((x, 0, 0)) + d * (r + 0.025)], 0.026, 6, STEEL)


def stalk():
    pt = Part()
    core_r = lambda x: 0.255 - 0.08 * max(0.0, x - 1.06) / 0.94
    stalk_uv = lambda x, a: rect_uv(INNER, 0.5 + 0.4 * math.sin(a), 0.1 + 0.8 * (x - 0.7) / 1.4)
    lathe_x(pt, [(0.70, 0.27)] + [(x, core_r(x)) for x in (1.06, 1.40, 1.75, 2.10)], 12, LEAF, uvf=stalk_uv)
    # root flange where the stalk leaves the head, riveted
    lathe_x(pt, [(1.07, 0.36), (1.09, 0.40), (1.13, 0.40), (1.16, 0.36)], 16, GUN)
    for k in range(8):
        a = math.tau * (k + 0.5) / 8
        lathe_x(pt, [(1.15, 0.026), (1.175, 0.022), (1.185, 0.012)], 6, STEEL, centre=(0.30 * math.cos(a), 0.30 * math.sin(a)))
    # one riveted strap round the stalk, mid-way
    rc = core_r(1.57)
    lathe_x(pt, [(1.48, rc - 0.01), (1.48, rc + 0.05), (1.50, rc + 0.07), (1.64, rc + 0.07), (1.66, rc + 0.05), (1.66, rc - 0.01)], 16, GUN)
    studs(pt, 1.57, rc + 0.07, 6)
    lathe_x(pt, [(1.92, 0.16), (1.94, 0.23), (2.00, 0.26)], 16, GUN)   # neck
    # lens housing: a square stamp head, chamfered back and front
    lathe_x(pt, [(1.98, 0.36), (2.02, 0.56), (2.05, 0.60), (2.26, 0.60), (2.29, 0.54), (2.30, 0.42)], 4, SCAF, twist=D(45))
    for k in range(4):   # corner rivets on the front face
        a = D(45 + 90 * k)
        lathe_x(pt, [(2.29, 0.03), (2.315, 0.026), (2.325, 0.014)], 6, STEEL, centre=(0.36 * math.cos(a), 0.36 * math.sin(a)))
    lathe_x(pt, [(2.29, 0.31), (2.40, 0.31)], 28, GUN, knurl=0.06)   # knurled focus ring
    lathe_x(pt, [(2.395, 0.315), (2.425, 0.315)], 24, LIGHT, LENS)    # lit ring
    lathe_x(pt, [(2.42, 0.30), (2.44, 0.28), (2.445, 0.24)], 24, STEEL)  # bezel
    lathe_x(pt, [(2.43, 0.245), (2.455, 0.20), (2.467, 0.12), (LENS_X, 0.02)], 24, LIGHT, LENS)
    # the ticker: a dark box on the head's top face, its punched tape fed back over the stalk and off the side
    top = 0.60 * math.cos(D(45))
    block(pt, (2.08, -0.15, top - 0.01), (2.22, 0.15, top + 0.11), GUN)
    block(pt, (2.07, -0.09, top + 0.06), (2.085, 0.09, top + 0.095), STEEL)   # feed slot lip
    tape = [(2.10, 0.0, top + 0.078), (2.00, 0.0, top + 0.11), (1.90, 0.02, top + 0.08), (1.81, 0.08, top + 0.0),
            (1.74, 0.17, top - 0.10), (1.70, 0.25, top - 0.22), (1.68, 0.30, top - 0.36)]
    ribbon(pt, tape, 0.14, 0.008, LIGHT, TICKER)
    return to_mesh("Stalk", pt)


# ---------------------------------------------------------------- scaffold (GALAXY build stage)
def scaffold():
    # Chunky square beams (4 sides, turned 45 degrees so a flat face looks up), readable from the board
    # camera; the end rings and the boom carry hazard bands in alternating segments.
    pt = Part(); r = 1.5; xs = [-1.25, -0.6, 0.0, 0.6, 1.25]; n = 12
    BEAM, BRACE, SQ = 0.09, 0.05, D(45)
    ring = lambda x, k: Vector((x, r * math.cos(math.tau * k / n), r * math.sin(math.tau * k / n)))
    for x in xs:
        for k in range(n):
            ci = (HAZ_D if k % 2 else HAZ_S) if x in (xs[0], xs[-1]) else SCAF
            tube_uv(pt, [ring(x, k), ring(x, k + 1)], BEAM, 4, ci, twist=SQ)
    for k in range(n):
        for a, b in zip(xs, xs[1:]):
            tube_uv(pt, [ring(a, k), ring(b, k)], BEAM, 4, SCAF, twist=SQ)
            tube_uv(pt, [ring(a, k), ring(b, k + 1) if k % 2 else ring(b, k - 1)], BRACE, 4, SCAF, twist=SQ)
    foot = Vector((-2.4, 1.6, -1.4))   # gantry boom to the view's lower left (Godot (-1.6, -1.4, 2.4))
    for root, width in ((ring(-1.25, 10), 0.15), (ring(0.0, 10), 0.12)):
        segs = 6
        for i in range(segs):   # banded spar
            a = root.lerp(foot, i / segs); b = root.lerp(foot, (i + 1) / segs)
            tube_uv(pt, [a, b], width, 4, HAZ_D if i % 2 else HAZ_S, twist=SQ)
    for k in (0, 3, 6, 9):   # work lamps on the far ring
        c = ring(1.25, k)
        tube_uv(pt, [c - Vector((0.05, 0, 0)), c + Vector((0.05, 0, 0))], 0.09, 4, LIGHT, LENS)
    return to_mesh("Scaffold", pt)


station = bpy.data.objects.new("Station", None); bpy.context.scene.collection.objects.link(station)
make_obj("Heart", heart(), station)
arm, leaves_ob, AXES = leaves(station)
make_obj("Stalk", stalk(), station)
scaf = make_obj("Scaffold", scaffold(), None)


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


print("TRIS station", sum(tris(o) for o in bpy.data.objects if o.type == "MESH" and o.name in ("Heart", "Leaves", "Stalk")),
      "heart", tris(bpy.data.objects["Heart"]), "leaves", tris(leaves_ob), "stalk", tris(bpy.data.objects["Stalk"]),
      "scaffold", tris(scaf))

if SAVE:
    bpy.ops.wm.save_as_mainfile(filepath=OUT)
    print("SAVED", OUT)

if SHOTS:
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    world = bpy.data.worlds.new("World"); scene.world = world; world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.004, 0.005, 0.007, 1)
    scene.view_settings.view_transform = "AgX"

    def sun(name, rot, power, rgb):
        l = bpy.data.objects.new(name, bpy.data.lights.new(name, "SUN")); l.data.energy = power; l.data.color = rgb
        l.rotation_euler = rot; scene.collection.objects.link(l)
    sun("Key", (D(40), D(-30), D(-35)), 3.2, (0.92, 0.95, 1.0))
    sun("Rim", (D(-60), D(20), D(160)), 1.4, (0.7, 0.8, 1.0))
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scene.collection.objects.link(cam); scene.camera = cam
    cam.data.sensor_fit = "VERTICAL"; cam.data.angle_y = D(50)

    def pose(angle):
        for (F, axis), b in zip(AXES, arm.pose.bones):
            b.rotation_mode = "AXIS_ANGLE"
            # pose-bone axis in bone-local space: rest bone points +Z, so local = world rotated into bone space
            loc = b.bone.matrix_local.to_3x3().inverted() @ (ROT.to_3x3() @ axis)
            b.rotation_axis_angle = (angle, *loc)

    def shot(tag, pitch, dist, yaw=D(-70)):
        station.rotation_euler = (0, 0, yaw); scaf.rotation_euler = (0, 0, yaw)
        cam.location = Vector((0, -math.cos(pitch) * dist, math.sin(pitch) * dist))
        cam.rotation_euler = (-cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.resolution_x = 960; scene.render.resolution_y = 540
        scene.render.filepath = PNG + "/" + tag + ".png"
        bpy.ops.render.render(write_still=True)
    scaf.hide_render = True
    pose(0); shot("closed", D(45), 4.6)
    pose(D(22)); shot("open", D(45), 4.6)
    pose(D(7)); shot("crack", D(45), 4.6)
    pose(0); leaves_ob.hide_render = True; bpy.data.objects["Stalk"].hide_render = True; scaf.hide_render = False
    shot("heart", D(45), 6.0)
