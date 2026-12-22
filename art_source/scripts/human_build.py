# Builds art_source/models/human.blend: the starting worker every player begins with.
# It copies the camera, lights, world and render settings from cyborg.blend so the human
# matches the other units, then adds blocky body parts named like the cyborg's
# (Thigh_L, Knee_L, Shin_L, Boot_L, UpperArm_L, ...) so walk_cycle.py can animate it.
#   blender -b --factory-startup --python art_source/scripts/human_build.py
# Faces -Y (toward the camera). About 2.1 units tall, like the cyborg.
import bpy, os

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # art_source/
SRC = os.path.join(HERE, "models", "cyborg.blend")
OUT = os.path.join(HERE, "models", "human.blend")

with bpy.data.libraries.load(SRC, link=False) as (src, dst):
    dst.scenes = ["Cyborg_Sprite"]
sc = dst.scenes[0]
for other in [s for s in bpy.data.scenes if s != sc]:
    bpy.data.scenes.remove(other)
sc.name = "Human_Sprite"
bpy.context.window.scene = sc

# keep the camera and lights, drop every cyborg part
for o in list(sc.collection.objects):
    if o.type not in ("CAMERA", "LIGHT"):
        bpy.data.objects.remove(o, do_unlink=True)
for m in list(bpy.data.meshes):
    if m.users == 0:
        bpy.data.meshes.remove(m)


def material(name, color, rough=0.7, metal=0.0, emit=None, strength=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit:
        bsdf.inputs["Emission Color"].default_value = (*emit, 1)
        bsdf.inputs["Emission Strength"].default_value = strength
    return m


# existing cyborg materials we reuse: Skin, TeamColor, DarkMetal, EnergyGlow
mats = {
    "Skin": bpy.data.materials["Skin"],
    "Team": bpy.data.materials["TeamColor"],
    "Glow": bpy.data.materials["EnergyGlow"],
    "Pants": material("Pants", (0.05, 0.07, 0.16), 0.8),
    "Leather": material("Leather", (0.14, 0.07, 0.03), 0.6),
    "HardHat": material("HardHat", (0.95, 0.45, 0.01), 0.4),
    "Hair": material("Hair", (0.03, 0.02, 0.015), 0.8),
    "Canvas": material("Canvas", (0.30, 0.24, 0.12), 0.9),
    "Hivis": material("Hivis", (0.85, 0.7, 0.02), 0.5),
    "Steel": material("Steel", (0.35, 0.37, 0.4), 0.4, 0.6),
}

root = bpy.data.objects.new("Human_Root", None)
sc.collection.objects.link(root)


def box(name, center, dim, mat, bevel=0.035):
    """A box with its size baked into the mesh (so bevels keep a constant width)."""
    x, y, z = (d / 2 for d in dim)
    verts = [(sx * x, sy * y, sz * z) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    o = bpy.data.objects.new(name, mesh)
    o.location = center
    o.parent = root
    o.data.materials.append(mats[mat])
    mod = o.modifiers.new("Bevel", "BEVEL")
    mod.width = bevel
    mod.segments = 2
    sc.collection.objects.link(o)
    return o


for side, s in (("R", -1), ("L", 1)):
    x = 0.15 * s
    # legs
    box(f"Boot_{side}", (x, -0.05, 0.09), (0.22, 0.4, 0.18), "Leather")
    box(f"Shin_{side}", (x, 0.0, 0.4), (0.18, 0.2, 0.44), "Pants")
    box(f"Knee_{side}", (x, -0.03, 0.62), (0.2, 0.22, 0.12), "Leather")
    box(f"Thigh_{side}", (x, 0.0, 0.8), (0.2, 0.23, 0.34), "Pants")
    # arms: sleeve (team color), bare forearm (rolled sleeve), work glove
    ax = 0.37 * s
    box(f"UpperArm_{side}", (ax, 0.0, 1.46), (0.17, 0.2, 0.34), "Team")
    box(f"Forearm_{side}", (ax, 0.0, 1.18), (0.15, 0.17, 0.26), "Skin")
    box(f"Hand_{side}", (ax, 0.0, 0.99), (0.16, 0.17, 0.16), "Leather")
    # eyes
    box(f"Eye_{side}", (0.09 * s, -0.18, 1.91), (0.06, 0.03, 0.06), "Hair", 0.01)

# torso
box("Hips", (0, 0, 0.99), (0.5, 0.28, 0.14), "Leather")
box("Belt_Buckle", (0, -0.15, 0.99), (0.1, 0.03, 0.08), "Steel", 0.01)
box("Pouch", (0.24, -0.1, 0.94), (0.1, 0.1, 0.14), "Canvas", 0.02)
box("Abdomen", (0, 0, 1.18), (0.44, 0.27, 0.26), "Team")
box("Chest", (0, 0, 1.47), (0.56, 0.31, 0.34), "Team")
box("Hivis_Stripe", (0, 0, 1.38), (0.58, 0.33, 0.05), "Hivis", 0.01)
box("Backpack", (0, 0.24, 1.42), (0.36, 0.17, 0.42), "Canvas")
box("Backpack_Roll", (0, 0.27, 1.7), (0.4, 0.14, 0.12), "Leather", 0.04)
box("Neck", (0, 0, 1.68), (0.13, 0.13, 0.08), "Skin", 0.01)

# head and hard hat (the hat's headlamp is a tiny energy glow)
box("Head", (0, -0.01, 1.89), (0.32, 0.32, 0.32), "Skin")
box("Hair_Back", (0, 0.15, 1.92), (0.33, 0.1, 0.2), "Hair", 0.03)
box("HardHat", (0, 0, 2.06), (0.4, 0.4, 0.14), "HardHat", 0.05)
box("HardHat_Brim", (0, -0.24, 2.0), (0.4, 0.12, 0.04), "HardHat", 0.015)
box("HardHat_Ridge", (0, 0, 2.15), (0.1, 0.34, 0.04), "HardHat", 0.015)
box("Headlamp", (0, -0.21, 2.08), (0.09, 0.04, 0.06), "Glow", 0.01)

bpy.ops.wm.save_as_mainfile(filepath=OUT)
print("saved", OUT, len(root.children), "parts")
