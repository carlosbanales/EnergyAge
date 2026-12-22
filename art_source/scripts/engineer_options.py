# Four looks for the engineer (the unit that builds the electrical things), next to the worker for comparison.
# Nothing here goes into the game yet.
#   blender -b --factory-startup --python art_source/scripts/engineer_options.py
# Output:
#   art_source/models/engineer_options.blend                  (front row and back row, labelled)
#   art_source/previews/engineer_options_preview.png   (large render)
#   art_source/previews/engineer_options_pixels.png    (the game's size and pixel style, enlarged 5x)
# All are the worker's body with other clothes and gear, so the worker's walk and work animations fit them.
# Blue parts take the player's colour in the game.
import bpy, math, os
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # art_source/
with bpy.data.libraries.load(os.path.join(HERE, "models", "human.blend"), link=False) as (src, dst):
    dst.scenes = ["Human_Sprite"]
sc = dst.scenes[0]
for other in [s for s in bpy.data.scenes if s != sc]:
    bpy.data.scenes.remove(other)
sc.name = "Engineer_Options"
bpy.context.window.scene = sc
bpy.context.view_layer.update()
cam = next(o for o in sc.collection.objects if o.type == "CAMERA")
parts = [o for o in sc.collection.objects if o.type == "MESH"]
BODY = [(o.name.split(".")[0], o.data, o.matrix_local.copy(), [(m.width, m.segments) for m in o.modifiers if m.type == "BEVEL"]) for o in parts]
for o in parts:
    bpy.data.objects.remove(o, do_unlink=True)


def material(name, color, rough=0.6, metal=0.0, glow=0.0):
    m = bpy.data.materials.new("EN_" + name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if glow:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = glow
    return m


MAT = {
    "white": material("White", (0.80, 0.82, 0.86), 0.5), "coat": material("Coat", (0.66, 0.69, 0.74), 0.8),
    "vest": material("Vest", (0.95, 0.24, 0.02), 0.8), "lime": material("Lime", (0.80, 0.85, 0.05), 0.7),
    "team": material("Team", (0.018, 0.125, 0.745), 0.5), "glow": material("Glow", (0.036, 0.871, 1.0), 0.5, 0.0, 1.4),
    "steel": material("Steel", (0.50, 0.54, 0.60), 0.35, 0.5), "dark": material("Dark", (0.045, 0.05, 0.07), 0.6),
    "grey": material("Grey", (0.16, 0.18, 0.22), 0.7), "copper": material("Copper", (0.85, 0.30, 0.08), 0.35, 0.3),
    "hair": material("Hair", (0.20, 0.085, 0.03), 0.9), "shirt": material("Shirt", (0.74, 0.77, 0.82), 0.8), "seam": material("Seam", (0.42, 0.46, 0.54), 0.8),
    "slacks": material("Slacks", (0.36, 0.26, 0.14), 0.9), "skin": material("Skin", (0.584, 0.275, 0.147), 0.7), "shoe": material("Shoe", (0.06, 0.03, 0.02), 0.4),
    "rubber": material("Rubber", (0.90, 0.30, 0.02), 0.6), "grass": material("Grass", (0.105, 0.17, 0.055), 0.95),
    "label": material("Label", (1, 1, 1), 1.0, 0.0, 1.0),
}
holder = None


def link(o, mat=None):
    o.parent = holder
    if mat:
        o.data.materials.append(MAT[mat])
    sc.collection.objects.link(o)
    return o


def mesh(name, verts, faces):
    m = bpy.data.meshes.new(name)
    m.from_pydata(verts, [], faces)
    m.update()
    return bpy.data.objects.new(name, m)


def box(name, center, dim, mat, bevel=0.02, rot=(0, 0, 0)):
    x, y, z = (d / 2 for d in dim)
    o = mesh(name, [(a * x, b * y, c * z) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)],
             [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)])
    o.location, o.rotation_euler = center, [math.radians(a) for a in rot]
    if bevel:
        mod = o.modifiers.new("Bevel", "BEVEL")
        mod.width, mod.segments = bevel, 2
    return link(o, mat)


def bar(name, a, b, thick, mat):
    a, b = Vector(a), Vector(b)
    o = box(name, (a + b) / 2, (thick, thick, (b - a).length), mat, 0.01)
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = (b - a).to_track_quat("Z", "Y")
    return o


# A coil of cable: a ring stretched to go around something.
def coil(name, center, rx, rz, thick, mat, rot):
    n, k = 20, 6
    verts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        for j in range(k):
            b = 2 * math.pi * j / k
            verts.append(((rx + thick * math.cos(b)) * math.cos(a), thick * math.sin(b), (rz + thick * math.cos(b)) * math.sin(a)))
    faces = [(i * k + j, i * k + (j + 1) % k, ((i + 1) % n) * k + (j + 1) % k, ((i + 1) % n) * k + j) for i in range(n) for j in range(k)]
    o = mesh(name, verts, faces)
    o.location, o.rotation_euler = center, [math.radians(a) for a in rot]
    return link(o, mat)


# The worker's body, with some parts left out and some in another material.
def body(skip=(), wear={}):
    for name, data, matrix, bevels in BODY:
        if name.startswith(tuple(skip)) if skip else False:
            continue
        look = next((mat for start, mat in wear.items() if name.startswith(start)), None)
        o = bpy.data.objects.new(name, data.copy())
        if look:
            o.data.materials.clear()
            o.data.materials.append(MAT[look])
        link(o)
        o.matrix_basis = matrix
        for width, segments in bevels:
            mod = o.modifiers.new("Bevel", "BEVEL")
            mod.width, mod.segments = width, segments


def raise_forearm(name_end, angle):   # bend one elbow, to hold something in front
    p = Vector((0.37 if name_end == "L" else -0.37, 0, 1.32))
    m = Matrix.Translation(p) @ Matrix.Rotation(math.radians(angle), 4, "X") @ Matrix.Translation(-p)
    for o in holder.children:
        if o.name.split(".")[0] in ("Forearm_" + name_end, "Hand_" + name_end):
            o.matrix_basis = m @ o.matrix_basis


def worker():
    body()


# A: white hard hat, orange safety vest, tablet in hand, tool case with an antenna on the back.
def field():
    body(skip=("Backpack", "Hivis", "Pouch"), wear={"HardHat": "white"})
    box("Vest", (0, 0, 1.36), (0.60, 0.37, 0.52), "vest", 0.03)
    box("Vest_Gap", (0, -0.185, 1.40), (0.12, 0.02, 0.46), "team", 0.0)
    for z in (1.24, 1.44):
        box("Vest_Stripe", (0, 0, z), (0.62, 0.39, 0.055), "lime", 0.0)
    box("Case", (0, 0.30, 1.38), (0.42, 0.22, 0.44), "grey", 0.03)
    box("Case_Light", (0.1, 0.42, 1.48), (0.12, 0.03, 0.08), "glow", 0.0)
    bar("Antenna", (-0.16, 0.32, 1.58), (-0.16, 0.34, 2.18), 0.045, "dark")
    box("Antenna_Tip", (-0.16, 0.34, 2.2), (0.09, 0.09, 0.09), "glow", 0.01)
    raise_forearm("L", -80)
    box("Tablet", (0.24, -0.46, 1.36), (0.46, 0.06, 0.34), "dark", 0.02, (78, 0, 0))   # screen up, so it shows from above
    box("Tablet_Screen", (0.24, -0.455, 1.392), (0.38, 0.03, 0.26), "glow", 0.0, (78, 0, 0))
    bar("Wrench", (-0.27, -0.06, 0.72), (-0.27, -0.06, 1.0), 0.07, "steel")
    box("Wrench_Head", (-0.27, -0.06, 0.70), (0.09, 0.15, 0.1), "steel", 0.01)


# B: face shield, thick orange rubber gloves, a coil of copper cable over the shoulder, battery pack.
def electrician():
    body(skip=("Backpack", "Hivis", "Headlamp"), wear={"HardHat": "white", "Hand": "rubber", "Forearm": "rubber", "Shin": "grey", "Thigh": "grey"})
    box("Shield", (0, -0.27, 1.88), (0.36, 0.05, 0.26), "glow", 0.02)
    for x in (-0.13, 0.13):
        box("Strap", (x, 0, 1.40), (0.08, 0.35, 0.5), "dark", 0.01)
    for i, x in enumerate((0.52, 0.61)):   # hangs from the left shoulder
        coil("Cable", (x, 0.02, 1.30 - 0.03 * i), 0.27, 0.30, 0.055, "copper", (0, 0, 90))
    box("Cable_Hook", (0.50, 0.02, 1.62), (0.28, 0.12, 0.07), "dark", 0.01)
    box("Battery", (0, 0.32, 1.40), (0.44, 0.24, 0.56), "steel", 0.03)
    for z in (1.24, 1.40, 1.56):
        box("Cell", (0, 0.45, z), (0.30, 0.03, 0.085), "glow", 0.0)
    bar("Tester", (-0.37, -0.12, 0.93), (-0.37, -0.42, 0.93), 0.07, "lime")
    box("Tester_Tip", (-0.37, -0.46, 0.93), (0.06, 0.12, 0.06), "steel", 0.0)


# C: long white coat, goggles, and a robot arm on the back that holds a glowing tool.
def scientist():
    body(skip=("Backpack", "Hivis", "HardHat", "Headlamp", "Eye", "Pouch", "Belt"), wear={"UpperArm": "coat", "Forearm": "coat", "Chest": "coat", "Abdomen": "coat", "Hips": "coat", "Hand": "team", "Hair": "hair"})
    box("Coat", (0, 0.03, 0.86), (0.56, 0.36, 0.44), "coat", 0.03)
    box("Coat_Opening", (0, -0.155, 0.86), (0.10, 0.02, 0.44), "dark", 0.0)
    box("Shirt", (0, -0.165, 1.5), (0.16, 0.02, 0.26), "team", 0.0)
    box("Collar", (0, 0, 1.65), (0.40, 0.30, 0.08), "team", 0.02)
    for x in (-0.37, 0.37):
        box("Shoulder", (x, 0, 1.61), (0.22, 0.25, 0.10), "team", 0.02)
    box("Hair_Top", (0, 0.02, 2.08), (0.36, 0.36, 0.12), "hair", 0.04)
    box("Goggles", (0, -0.17, 1.93), (0.35, 0.09, 0.12), "glow", 0.02)
    box("Goggles_Band", (0, 0.02, 1.93), (0.38, 0.36, 0.06), "dark", 0.01)
    box("Pack", (0, 0.27, 1.40), (0.36, 0.18, 0.40), "grey", 0.03)
    bar("Arm_1", (-0.12, 0.34, 1.52), (-0.46, 0.32, 2.05), 0.10, "steel")
    box("Arm_Joint", (-0.46, 0.32, 2.07), (0.17, 0.17, 0.17), "team", 0.03)
    bar("Arm_2", (-0.46, 0.32, 2.07), (-0.58, -0.22, 2.2), 0.08, "steel")
    box("Arm_Tool", (-0.59, -0.28, 2.18), (0.12, 0.16, 0.12), "dark", 0.01)
    box("Arm_Spark", (-0.59, -0.38, 2.16), (0.09, 0.08, 0.09), "glow", 0.01)


# D: white button-up shirt with rolled sleeves, khaki slacks, dress shoes, blue hard hat, rolled-up blueprints.
def office():
    body(skip=("Backpack", "Hivis", "Pouch", "Belt", "Headlamp"), wear={"Chest": "shirt", "Abdomen": "shirt", "UpperArm": "shirt",
        "Hand": "skin", "Hips": "slacks", "Thigh": "slacks", "Knee": "slacks", "Shin": "slacks", "Boot": "shoe", "HardHat": "team"})
    box("Belt", (0, 0, 1.055), (0.52, 0.31, 0.07), "shoe", 0.01)
    box("Buckle", (0, -0.16, 1.055), (0.09, 0.02, 0.06), "steel", 0.0)
    box("Placket", (0, -0.163, 1.35), (0.11, 0.02, 0.54), "shirt", 0.0)   # the strip with the buttons
    for x in (-0.06, 0.06):
        box("Placket_Seam", (x, -0.163, 1.35), (0.015, 0.02, 0.54), "seam", 0.0)
    for z in (1.16, 1.29, 1.42, 1.55):
        box("Button", (0, -0.178, z), (0.05, 0.02, 0.05), "dark", 0.0)
    for s in (-1, 1):
        box("Collar", (s * 0.10, -0.13, 1.66), (0.15, 0.12, 0.07), "shirt", 0.01, (0, s * 28, s * 18))
        box("Rolled_Sleeve", (s * 0.37, 0, 1.29), (0.21, 0.23, 0.09), "shirt", 0.02)
    box("Collar_Back", (0, 0.06, 1.67), (0.28, 0.18, 0.07), "shirt", 0.02)
    box("Pocket", (0.16, -0.168, 1.46), (0.13, 0.02, 0.13), "seam", 0.0)
    box("Pen", (0.13, -0.18, 1.53), (0.03, 0.02, 0.09), "team", 0.0)
    box("Badge", (-0.16, -0.175, 1.47), (0.10, 0.02, 0.13), "glow", 0.0)
    raise_forearm("L", -62)   # blueprints tucked under the left arm
    for y, z in ((0.0, 1.20), (0.0, 1.32)):
        bar("Blueprint", (0.50, 0.34, z + 0.12), (0.50, -0.46, z - 0.10), 0.13, "team")
        for y2, dz in ((0.35, 0.123), (-0.47, -0.103)):
            box("Blueprint_End", (0.50, y2, z + dz), (0.08, 0.02, 0.08), "white", 0.0)


def label(text, x, y):
    curve = bpy.data.curves.new("Label", "FONT")
    curve.body, curve.size, curve.align_x = text, 0.27, "CENTER"
    curve.materials.append(MAT["label"])
    o = bpy.data.objects.new("Label " + text, curve)
    o.location, o.rotation_euler = (x, y, 0.15), (math.radians(60), 0, 0)
    sc.collection.objects.link(o)


STEP, BACK = 2.9, 5.6
for i, (text, build) in enumerate((("Worker (now)", worker), ("A  Field engineer", field), ("B  Electrician", electrician), ("C  Scientist", scientist), ("D  Button-up", office))):
    x = (i - 2) * STEP
    for y, turn in ((0, -30), (BACK, 150)):
        holder = bpy.data.objects.new(text, None)
        holder.location, holder.rotation_euler.z = (x, y, 0), math.radians(turn)
        sc.collection.objects.link(holder)
        build()
    label(text, x, -1.25)
holder = None
box("Ground", (0, BACK / 2, -0.06), (40, 40, 0.1), "grass", 0.0)

W, H, PX = 15, 7, 22
cam.location = Vector((0, -0.8660254, 0.5)) * 40 + Vector((0, BACK / 2 + 0.9, 0))
cam.rotation_euler = (math.radians(60), 0, 0)
cam.data.clip_end = 200
cam.data.ortho_scale = W
sc.camera = cam
K = 8
sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = W * PX * K, H * PX * K, 100
raw = os.path.join(bpy.app.tempdir, "engineers.png")


def render():
    sc.render.filepath = raw
    bpy.ops.render.render(write_still=True, scene=sc.name)
    im = bpy.data.images.load(raw, check_existing=False)
    a = np.array(im.pixels[:], dtype=np.float32).reshape(H * PX * K, W * PX * K, 4)[::-1].copy()
    bpy.data.images.remove(im)
    a[..., :3] *= a[..., 3:]
    return a


def shrink(a, k):
    return a.reshape(a.shape[0] // k, k, a.shape[1] // k, k, 4).mean(axis=(1, 3))


def save(a, path):
    out = np.ones((*a.shape[:2], 4), np.float32)
    out[..., :3] = a[..., :3]
    im = bpy.data.images.new("out", a.shape[1], a.shape[0], alpha=True)
    im.pixels.foreach_set(np.ascontiguousarray(out[::-1]).ravel())
    im.filepath_raw, im.file_format = path, "PNG"
    im.save()
    bpy.data.images.remove(im)


save(shrink(render(), 1)[::1], os.path.join(HERE, "previews", "engineer_options_preview.png"))
# the game's look: figures alone, few shades, dark outline
ground = bpy.data.objects["Ground"]
extras = [ground] + [o for o in sc.collection.objects if o.type == "FONT"]
for o in extras:
    o.hide_render = True
d = shrink(render(), K)
for o in extras:
    o.hide_render = False
solid = d[..., 3] > 0.45
rgb = np.round(np.clip((d[..., :3] / np.maximum(d[..., 3:], 1e-6) - 0.5) * 1.12 + 0.52, 0, 1) * 15) / 15
q = np.pad(solid, 1)
edge = (q[:-2, 1:-1] | q[2:, 1:-1] | q[1:-1, :-2] | q[1:-1, 2:]) & ~solid
pic = np.empty((*solid.shape, 3), np.float32)
pic[:] = (0.36, 0.45, 0.27)
pic[solid] = rgb[solid]
pic[edge] = (0.07, 0.08, 0.11)
save(np.repeat(np.repeat(pic, 5, 0), 5, 1), os.path.join(HERE, "previews", "engineer_options_pixels.png"))

for screen in bpy.data.screens:   # open looking through the camera, with materials showing
    for area in screen.areas:
        if area.type == "VIEW_3D":
            area.spaces[0].region_3d.view_perspective = "CAMERA"
            area.spaces[0].shading.type = "RENDERED"
            area.spaces[0].overlay.show_overlays = False
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "models", "engineer_options.blend"))
print("engineer options done")
