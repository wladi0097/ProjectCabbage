# Raised steel corner caps on the cabbage mat: run on table.blend and table_tube.blend after
# table_geo.py / table_tube_geo.py built the mat (user 2026-12-12: the flat painted caps looked cut
# into the leather). Each cap is the texture's cap triangle (table_mat_pack.py CAP) as a 4 mm plate
# on the leather, bevelled top edges, its outer edges folded 5 mm down over the mat's sides.
#   blender -b --factory-startup <table.blend> -P table_mat_caps.py -- <mat object name>
import math
import sys

import bmesh
import bpy

name = sys.argv[sys.argv.index("--") + 1]
ob = bpy.data.objects[name]
W, H, MT = 2.30, 1.70, 0.010          # mat size and thickness (= table_geo.py), origin at bottom centre
R, CAP = 0.025, 0.13                  # mat corner radius, cap leg length (= table_mat_pack.py)
E, UP, LIP, BEV = 0.0015, 0.004, 0.005, 0.003   # overhang past the mat edge, height, fold down, bevel

bm = bmesh.new()
bm.from_mesh(ob.data)
uvl = bm.loops.layers.uv.active
old = set(bm.faces)
for sx in (-1, 1):
    for sy in (-1, 1):
        # a, b: metres in from the mat's x / y edge at this corner; the outline overhangs the edge by E
        ab = [(-E, CAP + E), (-E, R)]
        ab += [(R - (R + E) * math.cos(math.radians(11.25 * k)), R - (R + E) * math.sin(math.radians(11.25 * k)))
               for k in range(1, 8)]
        ab += [(R, -E), (CAP + E, -E)]
        top = bm.faces.new([bm.verts.new((sx * (W / 2 - a), sy * (H / 2 - b), MT + UP)) for a, b in ab])
        ext = bmesh.ops.extrude_face_region(bm, geom=[top])   # a lone face keeps the original: top stays
        bmesh.ops.translate(bm, verts=[v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)],
                            vec=(0, 0, -(UP + LIP)))
        bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if f not in old])
        bmesh.ops.bevel(bm, geom=list(top.edges), offset=BEV, segments=3, profile=0.5, affect="EDGES")
# Cap UVs: the mat's straight-down projection, held inside the texture's steel triangle so the
# sides and bevels never pick up leather from the edge or the wrap.
for f in bm.faces:
    if f in old:
        continue
    f.smooth = False
    for loop in f.loops:
        x, y = loop.vert.co.x, loop.vert.co.y
        a, b = max(W / 2 - abs(x), 0.004), max(H / 2 - abs(y), 0.004)
        over = a + b - (CAP - 0.006)
        if over > 0:
            a, b = a - over / 2, b - over / 2
        loop[uvl].uv = ((math.copysign(W / 2 - a, x) + W / 2) / W, (math.copysign(H / 2 - b, y) + H / 2) / H)
bm.to_mesh(ob.data)
bm.free()
bpy.ops.wm.save_mainfile()
print("caps ok", name, len(ob.data.vertices), ob.dimensions[:])
