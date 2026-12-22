# SUPERSEDED: the game now draws water as terrain (see make_lakes in game/main.gd), so these sprites
# are no longer in game/assets. Kept only as art reference.
# Builds and renders the water deposits (springs, ponds, lakes, great lakes) for the map.
#   blender -b --factory-startup --python art_source/scripts/water_deposit.py
# Output (game/assets/resources/), ground point = (W/2, W/2 + 19):
#   water_spring_{1,2}_64.png    1x1 tile   (64 px)
#   water_{1,2,3}_128.png        2x2 tiles  (128 px)   the original ponds
#   water_lake_{1,2}_192.png     3x3 tiles  (192 px)
#   water_great_{1,2}_256.png    4x4 tiles  (256 px)
#   art_source/models/water_deposit.blend              (all of them side by side, to look at / edit)
#   art_source/previews/water_deposit_preview.png
# Same camera and lights as the buildings (copied from energy_station.blend). Only the
# camera's ortho scale grows with the footprint, so every sprite has the same pixel scale.
# Each body of water is modelled flat on the ground (z = 0) and turned 45 degrees to sit in
# its tile diamond.
import bpy, math, os, random
import numpy as np

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # art_source/
PROJECT = os.path.dirname(HERE)
OUT_DIR = os.path.join(PROJECT, "game", "assets", "resources")
PREVIEW = os.path.join(HERE, "previews", "water_deposit_preview.png")
BLEND = os.path.join(HERE, "models", "water_deposit.blend")

# name, tiles per side, water radius, stretch, rng seed
SPRITES = [
    ("water_spring_1_64", 1, 0.45, 1.0, 101),
    ("water_spring_2_64", 1, 0.40, 1.2, 102),
    ("water_1_128", 2, 1.25, 1.0, 7919),
    ("water_2_128", 2, 1.20, 1.25, 15838),
    ("water_3_128", 2, 1.00, 0.85, 23757),
    ("water_lake_1_192", 3, 2.10, 1.1, 301),
    ("water_lake_2_192", 3, 1.90, 1.3, 302),
    ("water_great_1_256", 4, 3.10, 1.1, 401),
    ("water_great_2_256", 4, 2.80, 1.25, 402),
]
BANK = {1: 0.5, 2: 0.75, 3: 0.9, 4: 0.95}   # width of the muddy bank by size
RENDER_PER_TILE = 512
PX_PER_TILE = 64

with bpy.data.libraries.load(os.path.join(HERE, "models", "energy_station.blend"), link=False) as (src, dst):
    dst.scenes = ["Station_Sprite"]
sc = dst.scenes[0]
for other in [s for s in bpy.data.scenes if s != sc]:
    bpy.data.scenes.remove(other)
sc.name = "Water_Sprite"
bpy.context.window.scene = sc
for o in list(sc.collection.objects):
    if o.type not in ("CAMERA", "LIGHT"):
        bpy.data.objects.remove(o, do_unlink=True)
cam = next(o for o in sc.collection.objects if o.type == "CAMERA")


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


MAT = {
    "water": material("Water", (0.02, 0.22, 0.62), 0.15, 0.0, (0.03, 0.30, 0.85), 0.5),
    "shine": material("WaterShine", (0.6, 0.85, 1.0), 0.2, 0.0, (0.6, 0.9, 1.0), 1.2),
    "deep": material("WaterDeep", (0.01, 0.12, 0.42), 0.15, 0.0, (0.02, 0.18, 0.6), 0.4),
    "mud": material("Mud", (0.13, 0.08, 0.04), 0.95),
    "sand": material("WetSand", (0.30, 0.22, 0.11), 0.9),
    "stone": material("Stone", (0.20, 0.21, 0.23), 0.8),
    "stone2": material("StoneLight", (0.32, 0.33, 0.34), 0.8),
    "reed": material("Reed", (0.10, 0.30, 0.06), 0.8),
    "cattail": material("Cattail", (0.18, 0.08, 0.03), 0.8),
    "pad": material("LilyPad", (0.08, 0.40, 0.12), 0.6),
}

root = bpy.data.objects.new("Water_Root", None)
sc.collection.objects.link(root)
holder = None   # the empty (turned 45 degrees) that the current body of water hangs from


def add(name, verts, faces, mat, bevel=0.0, loc=(0, 0, 0), rot_z=0.0):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    o = bpy.data.objects.new(name, mesh)
    o.location = loc
    o.rotation_euler.z = rot_z
    o.parent = holder
    o.data.materials.append(MAT[mat])
    if bevel:
        mod = o.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
    sc.collection.objects.link(o)
    return o


def prism(name, pts, z0, z1, mat, bevel=0.0):
    """A flat slab with the outline `pts` (list of (x, y)) from height z0 to z1."""
    n = len(pts)
    verts = [(x, y, z0) for x, y in pts] + [(x, y, z1) for x, y in pts]
    faces = [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))]
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, j, j + n, i + n))
    return add(name, verts, faces, mat, bevel)


def box(name, center, dim, mat, bevel=0.03, rot_z=0.0):
    x, y, z = (d / 2 for d in dim)
    verts = [(sx * x, sy * y, sz * z) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return add(name, verts, faces, mat, bevel, center, rot_z)


def blob(rng, radius, jitter, n=14, stretch=1.0):
    """A rounded, lumpy outline around the origin."""
    pts = []
    for i in range(n):
        a = math.tau * i / n
        r = radius * (1.0 + rng.uniform(-jitter, jitter))
        pts.append((math.cos(a) * r * stretch, math.sin(a) * r))
    return pts


def build(spec, ox=0.0):
    global holder
    _, size, pond_r, stretch, seed = spec
    rng = random.Random(seed)
    holder = bpy.data.objects.new("Holder", None)
    holder.location = (ox, 0, 0)
    holder.rotation_euler.z = math.radians(45)   # fit the tile diamond
    holder.parent = root
    sc.collection.objects.link(holder)
    bank = BANK[size]
    n = min(28, 10 + int(pond_r * 4))
    # muddy bank first (it blends the water into the grass), then wet sand, then the water
    prism("Mud", blob(rng, pond_r + bank, 0.12, n + 2, stretch), 0.0, 0.04, "mud")
    prism("Sand", blob(rng, pond_r + bank * 0.5, 0.1, n + 2, stretch), 0.0, 0.07, "sand")
    prism("Water_Deep", blob(rng, pond_r, 0.08, n, stretch), 0.0, 0.1, "deep")
    prism("Water", blob(rng, pond_r * 0.88, 0.07, n, stretch), 0.0, 0.13, "water")
    # sparkles on the surface
    for i in range(3 + int(pond_r * 3)):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.1, pond_r * 0.65)
        box(f"Shine_{i}", (math.cos(a) * r * stretch, math.sin(a) * r, 0.14),
            (rng.uniform(0.14, 0.3), 0.05, 0.02), "shine", 0.0, rng.uniform(-0.5, 0.5))
    # lily pads
    for i in range(max(1, int(pond_r * 1.5))):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(pond_r * 0.2, pond_r * 0.6)
        prism(f"Pad_{i}", blob(rng, 0.17, 0.1, 8), 0.13, 0.15, "pad").location = (math.cos(a) * r * stretch, math.sin(a) * r, 0)
    # rocks around the bank
    rocks = 6 + int(pond_r * 6)
    for i in range(rocks):
        a = math.tau * i / rocks + rng.uniform(-0.15, 0.15)
        r = pond_r + rng.uniform(0.1, bank * 0.7)
        h = rng.uniform(0.12, 0.38)
        s = rng.uniform(0.16, 0.34)
        box(f"Rock_{i}", (math.cos(a) * r * stretch, math.sin(a) * r, h / 2), (s, s * rng.uniform(0.8, 1.3), h),
            "stone" if rng.random() < 0.6 else "stone2", 0.04, rng.uniform(0, math.pi))
    # reed clumps along the bank
    for c in range(1 + int(pond_r * 1.1)):
        base = rng.uniform(0, math.tau)
        for k in range(4):
            a = base + rng.uniform(-0.18, 0.18)
            r = pond_r + rng.uniform(0.15, bank * 0.75)
            h = rng.uniform(0.55, 0.95)
            x, y = math.cos(a) * r * stretch, math.sin(a) * r
            box(f"Reed_{c}_{k}", (x, y, h / 2), (0.05, 0.05, h), "reed", 0.01, rng.uniform(0, 1))
            if k % 2 == 0:
                box(f"Cattail_{c}_{k}", (x, y, h + 0.07), (0.07, 0.07, 0.17), "cattail", 0.02)


def clear():
    for o in list(root.children):
        for ch in list(o.children):
            bpy.data.objects.remove(ch, do_unlink=True)
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        if m.users == 0:
            bpy.data.meshes.remove(m)


def render_sprite(size, path):
    """Render a size x size tile area and shrink it to 64 px per tile."""
    px = RENDER_PER_TILE * size
    out = PX_PER_TILE * size
    cam.data.ortho_scale = 2.9 * size
    sc.render.resolution_x = sc.render.resolution_y = px
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True, scene=sc.name)
    im = bpy.data.images.load(path, check_existing=False)
    a = np.array(im.pixels[:], dtype=np.float32).reshape(px, px, 4)[::-1]
    bpy.data.images.remove(im)
    k = px // out
    pm = a.copy()
    pm[..., :3] *= a[..., 3:]
    d = pm.reshape(out, k, out, k, 4).mean(axis=(1, 3))
    al = d[..., 3]
    rgb = d[..., :3] / np.maximum(al[..., None], 1e-6)
    solid = al > 0.45
    rgb = (rgb - 0.5) * 1.12 + 0.52
    rgb = np.round(np.clip(rgb, 0, 1) * 15) / 15
    q = np.pad(solid, 1)
    edge = (q[:-2, 1:-1] | q[2:, 1:-1] | q[1:-1, :-2] | q[1:-1, 2:]) & ~solid
    s = np.zeros((out, out, 4), np.float32)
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
tmp = os.path.join(bpy.app.tempdir, "water_frame.png")
sprites = []
for spec in SPRITES:
    clear()
    build(spec)
    bpy.context.view_layer.update()
    s = render_sprite(spec[1], tmp)
    sprites.append(s)
    save(s, os.path.join(OUT_DIR, spec[0] + ".png"))

# contact sheet: bottom-aligned on grass, shown at 2x
height = max(s.shape[0] for s in sprites)
width = sum(s.shape[1] for s in sprites)
sheet = np.zeros((height, width, 4), np.float32)
sheet[...] = (0.36, 0.45, 0.27, 1)
x = 0
for s in sprites:
    h, w = s.shape[:2]
    r = sheet[height - h:, x:x + w]
    r[..., :3] = s[..., :3] * s[..., 3:] + r[..., :3] * (1 - s[..., 3:])
    x += w
save(np.repeat(np.repeat(sheet, 2, 0), 2, 1), PREVIEW)

# every body of water side by side in the saved .blend, so they can be opened and edited
clear()
ox = 0.0
for spec in SPRITES:
    ox += spec[1] * 2.6
    build(spec, ox)
    ox += spec[1] * 2.6
bpy.ops.wm.save_as_mainfile(filepath=BLEND)
print("water deposits done")
