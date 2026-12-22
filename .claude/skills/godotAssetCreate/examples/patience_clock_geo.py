# Patience clock (entities/patience_clock/, desk card inaction, chapter 4): a squat bureau timer on the
# desk's left, between the research light and the price slate. A sage enamel drum behind a thick black
# bakelite bezel, a chrome lamp socket on its crown, tilted back on a dark cast plinth with one strut.
# The dial, hand, readout and lamp lens are Godot-side (patience_clock.tscn). Prepend blender_lib.py +
# desk_vc_common.py. Exported with GLB=<path> + glb_to_res.gd (prefix patience_clock):
#   Base   static, desk frame: origin on the desk under the clock's centre, Godot +Y up.
#   Case   clock frame: origin at the dial's centre, the face looking along Godot +Z, up Godot +Y
#          (the scene's Tilt node leans it back TILT degrees so it looks at the game camera).
# Godot (x, y, z) = Blender (x, -z, y), via G().
ASSET = "patience_clock"
GM = 7
COLOURS[GM] = (0.13, 0.16, 0.14); SURFACE[GM] = 0   # sage: near-black, the plinth sank into the slate's shadow

TILT = 45.0
CENTRE_Y = 0.10      # the Tilt node's height above the desk
DRUM_R, DRUM_D = 0.064, 0.05
LAMP_Z = -0.022      # the lamp socket's place along the drum's crown


def boxed(lo, hi, bevel):
    """blender_lib's, with bevel segments by size on screen (the desk is about 500 px per metre) and a
    bevel that never passes the box's middle (it would turn the box inside out)."""
    part = bmesh.new()
    box(part, lo, hi, min(bevel, 0.4 * min(abs(h - l) for l, h in zip(lo, hi))), 3 if bevel >= 0.008 else 2 if bevel >= 0.003 else 1)
    return part


def G(x, y, z):
    return Vector((x, -z, y))


def face_spin(bm, profile, mat, steps=44):
    # profile (r, h): h along the face normal (Godot +Z). lathe() turns about Blender Y.
    part = lathed(list(profile), steps)
    for v in part.verts:
        v.co = G(v.co.x, v.co.z, v.co.y)
    merge(bm, part, I, mat)


case = bmesh.new()
face_spin(case, [(0.0, -DRUM_D), (DRUM_R - 0.006, -DRUM_D), (DRUM_R, -DRUM_D + 0.006), (DRUM_R, -0.006), (0.0, -0.006)], E)
# Back cover: a darker stepped disc, so the drum does not read as a tin can from behind the lean.
face_spin(case, [(0.0, -DRUM_D - 0.004), (0.045, -DRUM_D - 0.004), (0.048, -DRUM_D + 0.001), (0.0, -DRUM_D + 0.001)], K)
# Bezel: a chunky bakelite ring standing proud of the dial, a soft chamfer on its lip.
face_spin(case, [(0.054, -0.008), (0.069, -0.008), (0.073, -0.003), (0.073, 0.007), (0.068, 0.012),
                 (0.058, 0.012), (0.0535, 0.007), (0.0535, 0.0), (0.054, -0.008)], K)
# Lamp socket on the crown: a chrome collar the Godot lens sits in.
c = G(0, DRUM_R - 0.004, LAMP_Z)
rod(case, c, G(0, DRUM_R + 0.012, LAMP_Z), 0.013, H)
rod(case, G(0, DRUM_R + 0.012, LAMP_Z), G(0, DRUM_R + 0.016, LAMP_Z), 0.016, H)
# Two side bosses (winding knobs, dark) so the silhouette is not a plain puck from above.
for s in (-1, 1):
    rod(case, G(s * (DRUM_R - 0.004), 0.0, -0.028), G(s * (DRUM_R + 0.012), 0.0, -0.028), 0.011, K)

base = bmesh.new()
part_box(base, G(-0.075, 0.0, -0.06), G(0.075, 0.018, 0.045), 0.006, GM)
part_box(base, G(-0.05, 0.018, -0.045), G(0.05, 0.024, 0.02), 0.003, E)
# The strut from the plinth up to the drum's back, at the lean.
s, k = math.sin(math.radians(TILT)), math.cos(math.radians(TILT))
back = Vector((0.0, CENTRE_Y - DRUM_D * s, -DRUM_D * k))
rod(base, G(0.0, 0.02, back.z - 0.004), G(0.0, back.y, back.z), 0.011, H)

objs = []
ob = finish("Base", base, [paint, metal]); colourise(ob); objs.append(ob)
ob = finish("Case", case, [paint, metal]); colourise(ob); objs.append(ob)

GLB = os.environ.get("GLB")
if GLB:
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=GLB, use_selection=True, export_apply=True, export_tangents=True,
                              export_vertex_color="ACTIVE", export_materials="EXPORT")

# Preview: the case leaned back on its plinth as in the scene, shown at 6x.
case_ob = bpy.data.objects["Case"]
case_ob.location = G(0, CENTRE_Y, 0)
case_ob.rotation_euler = (math.radians(-TILT), 0, 0)
for o in objs:
    o.scale = (6, 6, 6); o.location = o.location * 6
FRAME = ((0.6, -1.8, 1.9), (0, 0, 0.45), 50, 900, 900)
