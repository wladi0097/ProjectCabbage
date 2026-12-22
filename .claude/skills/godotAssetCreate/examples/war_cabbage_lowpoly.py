# The war's small cabbages, decimated from the hero cabbage (assets/meshes/Props/cabbage.blend, cabbage_a;
# same UVs, so cabbage.tres fits): Cabbage (thrown, 18 px across on the map) and CabbageTiny (the
# farmhouse crates, the shredder's strips; under 10 px). Those are MultiMeshes of 0.03-0.2x copies, and
# Godot's automatic LODs ignore the copies' scale, so the full 1.9k mesh was always drawn.
# blender -b --factory-startup cabbage.blend -P war_cabbage_lowpoly.py -- <out.glb>
# then glb_to_res.gd <out.glb> res://assets/meshes/War war
import bpy, sys
from mathutils import Matrix

deps = bpy.context.evaluated_depsgraph_get()
src = bpy.data.objects["cabbage_a"].evaluated_get(deps)
made = []
for name, tris in (("Cabbage", 420), ("CabbageTiny", 110)):
    me = bpy.data.meshes.new_from_object(src)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    me.calc_loop_triangles()
    full = len(me.loop_triangles)
    ob.modifiers.new("Weld", "WELD").merge_threshold = 0.0001
    ob.modifiers.new("Decimate", "DECIMATE").ratio = tris / full
    me.shade_smooth()
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    ev.calc_loop_triangles()
    print("TRIS_OF", name, full, "->", len(ev.loop_triangles))
    if name == "CabbageTiny":
        me.transform(Matrix.Scale(1.07, 4))  # gives back the outline the decimation shaves off
    made.append(ob)
bpy.ops.object.select_all(action="DESELECT")
for ob in made:
    ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=sys.argv[-1], use_selection=True, export_apply=True, export_tangents=True,
                          export_materials="EXPORT")
