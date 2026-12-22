# The mini tube desk's mat: table.blend's finished cabbage_mat (steel caps and all) with a notch cut
# through its back edge where the glass-lidded trench comes out from under it. Run on table_tube.blend
# after table_tube_geo.py and after table_geo.py + table_mat_caps.py:
#   blender -b --factory-startup <table_tube.blend> -P table_mat_notch.py -- <abs table.blend>
# Cutting the finished mat (instead of building one round the notch) keeps the two mats identical and
# lets the binding's step run straight into the notch: built round it, the step drew a ghost rectangle
# in the leather that the texture (painted for the plain mat) does not have.
import sys

import bmesh
import bpy
from mathutils import Vector

X, HALF, DEPTH = 0.48 - 0.70, 0.125, 0.07   # notch centre from the mat's centre, half width, depth
BACK = 1.70 / 2                             # the mat's back edge from its centre

old = bpy.data.objects.get("cabbage_mat_tube")
if old is not None:
    bpy.data.batch_remove([old, old.data, *old.data.materials])   # or the new material becomes table_mat.001
with bpy.data.libraries.load(sys.argv[sys.argv.index("--") + 1]) as (_, to):
    to.objects = ["cabbage_mat"]
ob = to.objects[0]
ob.name = ob.data.name = "cabbage_mat_tube"
bpy.context.scene.collection.objects.link(ob)

bm = bmesh.new()
bm.from_mesh(ob.data)


def cut(co, no, inside):
    faces = [f for f in bm.faces if inside(f.calc_center_median())]
    geom = faces + list({e for f in faces for e in f.edges}) + list({v for f in faces for v in f.verts})
    bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-6, plane_co=co, plane_no=no)


x0, x1, y0 = X - HALF, X + HALF, BACK - DEPTH
cut((x0, 0, 0), (1, 0, 0), lambda c: True)
cut((x1, 0, 0), (1, 0, 0), lambda c: True)
cut((0, y0, 0), (0, 1, 0), lambda c: x0 < c.x < x1)
gone = [f for f in bm.faces if x0 < f.calc_center_median().x < x1 and f.calc_center_median().y > y0]
bmesh.ops.delete(bm, geom=gone, context="FACES")
# The cut face: from every edge of the open rim straight down to the desk, facing into the notch.
uvl = bm.loops.layers.uv.active
size = (2.30, 1.70)
rim = [e for e in bm.edges if len(e.link_faces) == 1]
for e in rim:
    a, b = (v.co for v in e.verts)
    if max(a.z, b.z) < 1e-5 or (a.xy - b.xy).length < 1e-6:
        continue
    face = bm.faces.new([bm.verts.new(p) for p in (a, b, (b.x, b.y, 0.0), (a.x, a.y, 0.0))])
    face.normal_update()
    if face.normal.dot(Vector((X, BACK, a.z)) - a) < 0:
        face.normal_flip()
    face.smooth = False
    for loop in face.loops:
        loop[uvl].uv = (loop.vert.co.x / size[0] + 0.5, loop.vert.co.y / size[1] + 0.5)
for e in rim:
    e.smooth = False
bmesh.ops.remove_doubles(bm, verts=[v for v in bm.verts if any(len(e.link_faces) == 1 for e in v.link_edges)], dist=1e-6)
bm.to_mesh(ob.data)
bm.free()
bpy.ops.wm.save_mainfile()
print("notch ok", len(ob.data.vertices), sum(len(p.vertices) - 2 for p in ob.data.polygons), ob.dimensions[:])
