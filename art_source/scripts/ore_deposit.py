# Builds and renders the ore deposits (rock outcrops with metal veins) for the map.
#   blender -b --factory-startup --python art_source/scripts/ore_deposit.py
# Output:
#   (the game sprites ore_1..3 now come from resource_options.py; these old looks are only in the preview)
#   art_source/models/ore.blend                                  (all four side by side, to look at / edit)
#   art_source/previews/ore_preview.png                    (all variants, enlarged)
# Same camera and lights as the units (copied from cyborg.blend), so the scale matches.
# Variants: 1 iron (rust orange veins), 2 copper (green-teal), 3 silver crystals. All are the same "ore" resource.
import bpy, math, os, random
import numpy as np

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # art_source/
PROJECT = os.path.dirname(HERE)
OUT_DIR = os.path.join(PROJECT, "game", "assets", "resources")
PREVIEW = os.path.join(HERE, "previews", "ore_preview.png")
BLEND = os.path.join(HERE, "models", "ore.blend")
VARIANTS = 3
SIZE = 64
RENDER = 512

with bpy.data.libraries.load(os.path.join(HERE, "models", "cyborg.blend"), link=False) as (src, dst):
    dst.scenes = ["Cyborg_Sprite"]
sc = dst.scenes[0]
for other in [s for s in bpy.data.scenes if s != sc]:
    bpy.data.scenes.remove(other)
sc.name = "Ore_Sprite"
bpy.context.window.scene = sc
for o in list(sc.collection.objects):
    if o.type not in ("CAMERA", "LIGHT"):
        bpy.data.objects.remove(o, do_unlink=True)


def material(name, color, rough=0.8):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = rough
    return m


MAT = {
    "rock": material("O_Rock", (0.17, 0.17, 0.19), 0.9),
    "rock2": material("O_Rock2", (0.27, 0.27, 0.29), 0.9),
    "rock3": material("O_Rock3", (0.36, 0.35, 0.34), 0.9),
    "iron": material("O_Iron", (0.62, 0.22, 0.06), 0.45),
    "iron2": material("O_Iron2", (0.85, 0.40, 0.10), 0.45),
    "copper": material("O_Copper", (0.10, 0.55, 0.40), 0.45),
    "copper2": material("O_Copper2", (0.25, 0.80, 0.55), 0.45),
    "silver": material("O_Silver", (0.62, 0.74, 0.92), 0.25),
    "silver2": material("O_Silver2", (0.85, 0.92, 1.0), 0.2),
}

root = bpy.data.objects.new("Ore_Root", None)
sc.collection.objects.link(root)


def box(name, center, dim, mat, bevel=0.05, rot_z=0.0, ox=0.0):
    x, y, z = (d / 2 for d in dim)
    verts = [(sx * x, sy * y, sz * z) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    o = bpy.data.objects.new(name, mesh)
    o.location = (center[0] + ox, center[1], center[2])
    o.rotation_euler.z = rot_z
    o.parent = root
    o.data.materials.append(MAT[mat])
    mod = o.modifiers.new("Bevel", "BEVEL")
    mod.width = bevel
    mod.segments = 2
    sc.collection.objects.link(o)
    return o


def build(variant, ox=0.0):
    rng = random.Random(variant * 977)
    # a lumpy mound of rock...
    box("Mound", (0, 0, 0.3), (1.9, 1.7, 0.6), "rock", 0.12, 0.2, ox)
    box("Mound_B", (-0.3, 0.2, 0.7), (1.2, 1.1, 0.55), "rock2", 0.12, 0.7, ox)
    box("Mound_C", (0.4, -0.25, 0.55), (0.9, 0.9, 0.5), "rock3", 0.1, 0.4, ox)
    box("Chunk_A", (0.85, 0.5, 0.2), (0.45, 0.4, 0.4), "rock2", 0.07, 0.9, ox)
    box("Chunk_B", (-0.9, -0.45, 0.18), (0.4, 0.35, 0.35), "rock3", 0.07, 0.3, ox)
    # ...with the metal showing through it
    a, b = {1: ("iron", "iron2"), 2: ("copper", "copper2"), 3: ("silver", "silver2")}[variant]
    if variant == 3:  # silver grows in crystals
        for i, (x, y, h) in enumerate([(0.1, -0.5, 1.0), (-0.45, -0.25, 0.8), (0.55, -0.35, 0.7), (0.0, 0.0, 1.3)]):
            box(f"Crystal_{i}", (x, y, 0.75 + h / 2 - 0.2), (0.28, 0.28, h), a if i % 2 == 0 else b, 0.05, rng.uniform(0, 1), ox)
    else:  # iron and copper show as veins and nuggets
        for i, (x, y, z, s) in enumerate([(0.1, -0.78, 0.55, 0.42), (-0.55, -0.55, 0.4, 0.34), (0.75, -0.3, 0.3, 0.3),
                                         (-0.2, -0.15, 1.0, 0.36), (0.45, 0.1, 0.85, 0.3), (-0.8, 0.2, 0.75, 0.3)]):
            box(f"Vein_{i}", (x, y, z), (s, s * 0.8, s * 0.7), a if i % 2 == 0 else b, 0.06, rng.uniform(0, 1.5), ox)


def clear():
    for o in list(root.children):
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        if m.users == 0:
            bpy.data.meshes.remove(m)


def render_sprite(path):
    sc.render.resolution_x = sc.render.resolution_y = RENDER
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True, scene=sc.name)
    im = bpy.data.images.load(path, check_existing=False)
    a = np.array(im.pixels[:], dtype=np.float32).reshape(RENDER, RENDER, 4)[::-1]
    bpy.data.images.remove(im)
    k = RENDER // SIZE
    pm = a.copy()
    pm[..., :3] *= a[..., 3:]
    d = pm.reshape(SIZE, k, SIZE, k, 4).mean(axis=(1, 3))
    al = d[..., 3]
    rgb = d[..., :3] / np.maximum(al[..., None], 1e-6)
    solid = al > 0.45
    rgb = (rgb - 0.5) * 1.12 + 0.52
    rgb = np.round(np.clip(rgb, 0, 1) * 15) / 15
    q = np.pad(solid, 1)
    edge = (q[:-2, 1:-1] | q[2:, 1:-1] | q[1:-1, :-2] | q[1:-1, 2:]) & ~solid
    s = np.zeros((SIZE, SIZE, 4), np.float32)
    s[solid, :3] = rgb[solid]
    s[solid, 3] = 1
    s[edge] = (0.07, 0.08, 0.11, 1)
    return s


def save(a, path):  # a is top-down
    h, w = a.shape[:2]
    im = bpy.data.images.new("out", w, h, alpha=True)
    im.pixels.foreach_set(np.ascontiguousarray(a[::-1], dtype=np.float32).ravel())
    im.filepath_raw = path
    im.file_format = "PNG"
    im.save()
    bpy.data.images.remove(im)


os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
tmp = os.path.join(bpy.app.tempdir, "ore_frame.png")
sprites = []
for v in range(1, VARIANTS + 1):
    clear()
    build(v)
    bpy.context.view_layer.update()
    s = render_sprite(tmp)
    sprites.append(s)

sheet = np.zeros((SIZE, SIZE * VARIANTS, 4), np.float32)
sheet[...] = (0.36, 0.45, 0.27, 1)
for i, s in enumerate(sprites):
    r = sheet[:, i * SIZE:(i + 1) * SIZE]
    r[..., :3] = s[..., :3] * s[..., 3:] + r[..., :3] * (1 - s[..., 3:])
save(np.repeat(np.repeat(sheet, 5, 0), 5, 1), PREVIEW)

# all four side by side in the saved .blend, so they can be opened and edited
clear()
for v in range(1, VARIANTS + 1):
    build(v, ox=(v - 1) * 3.0)
bpy.ops.wm.save_as_mainfile(filepath=BLEND)
print("ore done")
