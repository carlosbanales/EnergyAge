# Builds and renders the trees for the map.
#   blender -b --factory-startup --python art_source/scripts/tree_deposit.py
# Output:
#   game/assets/resources/tree_1_64.png .. tree_3_64.png   (64x64, ground point (32, 53), 1 tile)
#   art_source/models/trees.blend                                  (all four side by side, to look at / edit)
#   art_source/previews/tree_preview.png                    (all variants, enlarged)
# Same camera and lights as the units (copied from cyborg.blend), so the scale matches.
# Variants: 1 oak, 2 pine, 3 tall poplar (green, for the meadow);
# 4 autumn oak, 5 autumn poplar, 6 bare tree (for the autumn zone).
import bpy, math, os, random
import numpy as np

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # art_source/
PROJECT = os.path.dirname(HERE)
OUT_DIR = os.path.join(PROJECT, "game", "assets", "resources")
PREVIEW = os.path.join(HERE, "previews", "tree_preview.png")
BLEND = os.path.join(HERE, "models", "trees.blend")
VARIANTS = 3   # 4-6 (autumn colours, bare tree) are built in `build` but switched off for now
SIZE = 64
RENDER = 512

with bpy.data.libraries.load(os.path.join(HERE, "models", "cyborg.blend"), link=False) as (src, dst):
    dst.scenes = ["Cyborg_Sprite"]
sc = dst.scenes[0]
for other in [s for s in bpy.data.scenes if s != sc]:
    bpy.data.scenes.remove(other)
sc.name = "Tree_Sprite"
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
    "bark": material("Bark", (0.12, 0.06, 0.025)),
    "bark_light": material("BarkLight", (0.2, 0.11, 0.05)),
    "leaf_dark": material("LeafDark", (0.012, 0.09, 0.025)),
    "leaf": material("Leaf", (0.03, 0.17, 0.035)),
    "leaf_light": material("LeafLight", (0.07, 0.26, 0.05)),
    "pine_dark": material("PineDark", (0.005, 0.07, 0.04)),
    "pine": material("Pine", (0.01, 0.13, 0.06)),
    "pine_light": material("PineLight", (0.035, 0.2, 0.09)),
    "fall_red": material("FallRed", (0.45, 0.07, 0.02)),
    "fall_orange": material("FallOrange", (0.70, 0.25, 0.02)),
    "fall_yellow": material("FallYellow", (0.75, 0.55, 0.04)),
}

root = bpy.data.objects.new("Tree_Root", None)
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


def trunk(ox, h=0.95, w=0.3, mat="bark"):
    box("Trunk", (0, 0, h / 2), (w, w, h), mat, 0.04, 0.0, ox)
    box("Root_A", (w * 0.55, 0.0, 0.07), (0.22, 0.16, 0.14), mat, 0.03, 0.4, ox)
    box("Root_B", (-w * 0.5, w * 0.3, 0.07), (0.18, 0.2, 0.14), mat, 0.03, -0.5, ox)


def blobs(ox, rng, spots, mats):
    """Lumpy foliage: boxes (x, y, z, size) turned at random angles."""
    for i, (x, y, z, s) in enumerate(spots):
        box(f"Leaves_{i}", (x, y, z), (s, s * rng.uniform(0.9, 1.1), s * rng.uniform(0.75, 0.95)),
            mats[i % len(mats)], 0.09, rng.uniform(0, math.pi / 2), ox)


def build(variant, ox=0.0):
    rng = random.Random(variant * 313)
    if variant in (1, 4):
        trunk(ox)
        mats = ["leaf_dark", "leaf", "leaf_light", "leaf"] if variant == 1 else ["fall_red", "fall_orange", "fall_yellow", "fall_orange"]
        blobs(ox, rng, [
            (0.0, 0.0, 1.2, 1.15),
            (0.32, 0.15, 1.4, 0.75),
            (-0.3, -0.15, 1.45, 0.8),
            (0.05, -0.08, 1.7, 0.85),
            (0.15, 0.2, 1.95, 0.5),
            (-0.18, -0.1, 2.0, 0.45),
        ], mats)
    elif variant == 2:  # pine: stacked, shrinking layers
        trunk(ox, 0.8, 0.26)
        layers = [(0.8, 1.2), (1.1, 1.0), (1.4, 0.8), (1.7, 0.6), (1.95, 0.4)]
        for i, (z, w) in enumerate(layers):
            box(f"Layer_{i}", (0, 0, z), (w, w, 0.42), ["pine_dark", "pine", "pine_light"][i % 3], 0.07, math.radians(45 * (i % 2)) + 0.2, ox)
        box("Tip", (0, 0, 2.2), (0.16, 0.16, 0.26), "pine_light", 0.05, 0.3, ox)
    elif variant in (3, 5):  # tall poplar (5 = autumn colours)
        trunk(ox, 0.7, 0.24, "bark_light")
        mats = ["leaf", "leaf_dark", "leaf_light", "leaf"] if variant == 3 else ["fall_yellow", "fall_orange", "fall_yellow", "fall_red"]
        for i, (z, w) in enumerate([(1.0, 0.8), (1.4, 0.9), (1.8, 0.78), (2.12, 0.5)]):
            box(f"Column_{i}", (0, 0, z), (w, w, 0.62), mats[i], 0.1, rng.uniform(0, 1.5), ox)
    elif variant == 6:  # bare tree: a trunk with crooked branches and a few leaves left
        trunk(ox, 1.5, 0.27, "bark")
        for i, (z, length, angle, side) in enumerate([(0.9, 0.8, 0.5, 1), (1.15, 0.7, 2.2, -1), (1.45, 0.75, 1.2, 1), (1.7, 0.55, 3.6, -1), (1.95, 0.4, 0.2, 1)]):
            box(f"Branch_{i}", (side * length * 0.38, 0.0, z), (length, 0.13, 0.13), "bark_light", 0.03, angle * 0.25, ox)
            box(f"Twig_{i}", (side * length * 0.75, 0.06, z + 0.17), (0.11, 0.11, 0.3), "bark_light", 0.02, angle, ox)
        box("Top", (0, 0, 2.0), (0.16, 0.16, 0.7), "bark", 0.03, 0.0, ox)
        for i, (x, y, z) in enumerate([(0.38, 0.0, 1.35), (-0.3, 0.1, 1.55), (0.12, 0.05, 2.3)]):
            box(f"Leaf_{i}", (x, y, z), (0.28, 0.28, 0.2), "fall_orange" if i != 1 else "fall_red", 0.05, i, ox)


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
tmp = os.path.join(bpy.app.tempdir, "tree_frame.png")
sprites = []
for v in range(1, VARIANTS + 1):
    clear()
    build(v)
    bpy.context.view_layer.update()
    s = render_sprite(tmp)
    sprites.append(s)
    save(s, os.path.join(OUT_DIR, f"tree_{v}_64.png"))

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
print("trees done")
