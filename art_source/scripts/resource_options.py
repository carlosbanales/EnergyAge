# Possible replacements for the resource deposits: two looks (A, B) per resource and a third for copper, each with its own silhouette and colour.
#   blender -b --factory-startup --python art_source/scripts/resource_options.py
# Chosen for the game: iron B, copper C, silver B, silicon A (see CHOSEN). Trees keep their old art.
# Output:
#   game/assets/resources/ore_1_64.png .. ore_3_64.png, silicon_64.png   (the chosen ones)
#   art_source/previews/resource_options/<name>.png       (64x64 sprites, ground point (32, 53))
#   art_source/previews/resource_options_preview.png      (rows: in the game now, A, B, C enlarged; bottom: the same at game size)
#   art_source/models/resource_options.blend                     (every option laid out and labelled, row A in front of row B)
import bpy, math, os, random
import numpy as np
from mathutils import Vector, Matrix, noise

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # art_source/

# borrow the camera, lights, box() and sprite renderer from the ore script, without rendering the ores
src = open(os.path.join(HERE, "scripts", "ore_deposit.py")).read().split("os.makedirs(OUT_DIR")[0]
exec(compile(src, "ore_deposit.py", "exec"))

sc.name = "Resource_Options"
OPT_DIR = os.path.join(HERE, "previews", "resource_options")
for name, color, rough in [
    ("rust", (0.30, 0.055, 0.02), 0.9), ("rust2", (0.48, 0.12, 0.03), 0.9), ("ochre", (0.66, 0.29, 0.06), 0.9),
    ("black", (0.035, 0.035, 0.05), 0.5), ("black2", (0.075, 0.075, 0.10), 0.5),
    ("mala", (0.01, 0.24, 0.16), 0.5), ("mala2", (0.03, 0.42, 0.29), 0.45), ("mala3", (0.16, 0.65, 0.46), 0.4),
    ("cu", (0.80, 0.25, 0.07), 0.35), ("cu2", (0.95, 0.42, 0.16), 0.35),
    ("cu_d", (0.36, 0.115, 0.045), 0.6), ("cu_m", (0.56, 0.19, 0.075), 0.55),
    ("clay", (0.33, 0.15, 0.07), 0.9), ("clay2", (0.47, 0.23, 0.11), 0.9), ("pool", (0.01, 0.36, 0.38), 0.3),
    ("slate", (0.045, 0.06, 0.13), 0.8), ("slate2", (0.09, 0.115, 0.21), 0.8),
    ("ag", (0.55, 0.64, 0.78), 0.3), ("ag2", (0.88, 0.94, 1.0), 0.25),
    ("sand", (0.50, 0.35, 0.14), 0.95), ("sand2", (0.68, 0.51, 0.24), 0.95),
    ("ame", (0.25, 0.07, 0.50), 0.25), ("ame2", (0.43, 0.17, 0.74), 0.25), ("ame3", (0.70, 0.45, 0.93), 0.2),
    ("glass", (0.08, 0.50, 0.85), 0.15), ("glass2", (0.45, 0.88, 1.0), 0.15),
    ("bark", (0.14, 0.065, 0.025), 0.9), ("birch", (0.75, 0.73, 0.66), 0.8), ("dark", (0.04, 0.035, 0.03), 0.9),
    ("oak", (0.02, 0.14, 0.025), 0.9), ("oak2", (0.055, 0.24, 0.04), 0.9),
    ("pine", (0.005, 0.085, 0.065), 0.9), ("pine2", (0.015, 0.15, 0.10), 0.9),
    ("lime", (0.25, 0.40, 0.03), 0.9), ("lime2", (0.42, 0.56, 0.06), 0.9),
    ("red", (0.42, 0.06, 0.015), 0.9), ("orange", (0.72, 0.21, 0.02), 0.9), ("pink", (0.62, 0.17, 0.32), 0.9),
    ("pink2", (0.86, 0.42, 0.55), 0.9), ("olive", (0.12, 0.19, 0.03), 0.9), ("olive2", (0.22, 0.31, 0.05), 0.9),
]:
    MAT[name] = material("RO_" + name, color, rough)
for name, strength in (("glass", 0.35), ("glass2", 0.3), ("pool", 0.05)):   # a faint glow
    b = next(n for n in MAT[name].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Emission Color"].default_value = b.inputs["Base Color"].default_value
    b.inputs["Emission Strength"].default_value = strength

K = 1.0                   # size of the option being built (rocks are shrunk a little so they fit the 64x64 frame)
OFF = Vector((0, 0, 0))   # where the option being built stands (only used for the .blend layout)


def add(name, verts, faces, mats, loc=(0, 0, 0), rot=(0, 0, 0), pick=None):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([Vector(v) * K for v in verts], [], faces)
    for m in mats:
        mesh.materials.append(MAT[m])
    if pick:
        for p in mesh.polygons:
            p.material_index = pick(p)
    mesh.update()
    o = bpy.data.objects.new(name, mesh)
    o.location, o.rotation_euler, o.parent = Vector(loc) * K + OFF, rot, root
    sc.collection.objects.link(o)
    return o


def lathe(name, rings, mats, loc=(0, 0, 0), rot=(0, 0, 0), n=8, wobble=0.0, seed=0, pick=None):
    """Stack of n-sided rings [(radius, z), ...], closed top and bottom."""
    rng = random.Random(seed)
    k = [1 + rng.uniform(-wobble, wobble) for _ in range(n)]
    verts = [(r * k[i] * math.cos(i * math.tau / n), r * k[i] * math.sin(i * math.tau / n), z) for r, z in rings for i in range(n)]
    faces = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(len(rings) - 1) for i in range(n)]
    faces += [tuple(range(n - 1, -1, -1)), tuple(range(len(verts) - n, len(verts)))]
    return add(name, verts, faces, mats, loc, rot, pick)


def lump(name, loc, size, mats, seed=0, rough=0.0, detail=2, pick=None):
    """Round faceted lump (a ball pushed in and out a bit)."""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=detail, radius=1)
    tmp_o = bpy.context.object
    off = Vector((seed * 3.7, seed * 1.3, 0))
    verts = []
    for v in tmp_o.data.vertices:
        p = v.co * (1 + rough * noise.noise(v.co * 1.3 + off))
        verts.append((p.x * size[0], p.y * size[1], p.z * size[2]))
    faces = [tuple(p.vertices) for p in tmp_o.data.polygons]
    bpy.data.objects.remove(tmp_o, do_unlink=True)
    return add(name, verts, faces, mats, loc, (0, 0, 0), pick)


def spike(loc, r, h, mat, tilt=(0, 0), n=6, tip=1.5):
    lathe("Spike", [(r * 0.85, 0), (r, h * 0.6), (r * 0.9, h), (0.01, h + r * tip)], [mat], loc, (tilt[0], tilt[1], 0.3), n)


def rod(a, b, r, mat, r2=None):
    a, b = Vector(a), Vector(b)
    d = b - a
    lathe("Rod", [(r, 0), (r2 or r, d.length)], [mat], a, d.to_track_quat("Z", "Y").to_euler(), 6)


# ---- the options. The camera looks from -y, so negative y is in front ----
def iron_a():   # red banded mesa: wide, flat topped, striped
    z = 0.0
    for i, (r, h, m) in enumerate([(1.0, 0.24, "rust"), (0.94, 0.16, "ochre"), (0.86, 0.26, "rust2"), (0.76, 0.14, "ochre"), (0.70, 0.24, "rust")]):
        lathe("Band", [(r, z), (r * 0.95, z + h)], [m], (0.04 * (i % 2), 0, 0), (0, 0, 0.3), 9, 0.10, 4)
        z += h
    lathe("Side", [(0.38, 0), (0.35, 0.22), (0.33, 0.22), (0.29, 0.44)], ["rust2"], (-0.72, -0.62, 0), n=7, wobble=0.12, seed=2)
    lump("Bit", (0.75, -0.68, 0.12), (0.24, 0.22, 0.2), ["ochre"], 3, 0.4, 1)


def iron_b():   # pile of near-black round boulders with rusty tops
    top = lambda p: 1 if p.normal.z > 0.55 else 0
    for i, (x, y, z, s) in enumerate([(-0.48, 0.1, 0.42, 0.56), (0.5, 0.15, 0.38, 0.52), (0.02, 0.1, 0.98, 0.48), (0.05, -0.55, 0.3, 0.42), (-0.8, -0.5, 0.18, 0.25), (0.78, -0.5, 0.2, 0.27)]):
        lump("Boulder", (x, y, z), (s, s, s * 0.88), ["black2" if i % 2 else "black", "rust2" if i % 2 else "ochre"], i + 1, 0.35, 2, top)


def copper_a():   # bubbly green malachite with a twist of raw copper on top
    for i, (x, y, z, s) in enumerate([(-0.45, 0.1, 0.32, 0.52), (0.42, 0.12, 0.36, 0.55), (0.0, -0.4, 0.28, 0.46), (0.0, 0.2, 0.72, 0.46), (-0.72, -0.4, 0.16, 0.28), (0.68, -0.45, 0.18, 0.3), (-0.3, -0.72, 0.1, 0.2)]):
        lump("Bubble", (x, y, z), (s, s, s), ["mala", "mala2", "mala3"], i, 0, 2, lambda p: 2 if p.normal.z > 0.8 else (1 if p.normal.z > 0.1 else 0))
    for a, b, m in [((0, 0, 1.0), (0.05, 0, 1.75), "cu"), ((0.03, 0, 1.3), (0.42, -0.05, 1.65), "cu2"), ((0.02, 0, 1.2), (-0.38, -0.05, 1.5), "cu2")]:
        rod(a, b, 0.11, m, 0.07)


def copper_b():   # little open pit: clay terraces around a turquoise pool
    lathe("Pit", [(1.12, 0), (1.04, 0.24), (0.92, 0.24), (0.86, 0.50), (0.70, 0.50), (0.60, 0.34), (0.5, 0.34)],
          ["clay", "clay2", "pool"], n=12, wobble=0.06, seed=3,
          pick=lambda p: 2 if len(p.vertices) > 4 and p.normal.z > 0.5 else (1 if p.normal.z > 0.5 else 0))
    for i, (x, y, z, s) in enumerate([(-0.72, -0.5, 0.36, 0.2), (0.62, -0.68, 0.34, 0.18), (0.78, 0.25, 0.55, 0.2), (-0.35, 0.75, 0.58, 0.22), (0.02, -0.98, 0.16, 0.17)]):
        lump("Nugget", (x, y, z), (s, s, s * 0.9), ["cu2" if i % 2 else "cu"], i, 0.4, 1)


def copper_c():   # sharp upright rocks: copper sides, green weathered tops, raw copper nuggets
    def pick(p):
        c = p.center / K
        if p.normal.z > 0.35:
            return 3                                        # tops: light green
        return 2 if c.z > 0.42 + 0.25 * math.sin(p.index * 2.1) else p.index % 2   # green runs down some sides
    for i, (x, y, r, h, tx, ty) in enumerate([(-0.12, 0.25, 0.52, 1.45, 0.05, -0.10), (0.48, 0.12, 0.44, 1.0, 0.05, 0.28), (-0.66, 0.05, 0.40, 0.8, 0.05, -0.34),
                                            (0.12, -0.42, 0.42, 0.6, 0.18, 0.08), (-0.45, -0.55, 0.28, 0.34, 0.2, -0.2), (0.75, -0.48, 0.27, 0.36, 0.2, 0.3)]):
        lathe("Shard", [(r, 0), (r * 1.02, h * 0.35), (r * 0.86, h * 0.72), (r * 0.36, h)], ["cu_d", "cu_m", "mala2", "mala3"], (x, y, 0), (tx, ty, i * 1.1), 5, 0.14, i + 3, pick)
    for i, (x, y, z, q) in enumerate([(0.36, -0.72, 0.2, 0.17), (-0.18, -0.72, 0.14, 0.15), (-0.28, -0.28, 0.62, 0.15)]):
        lump("Nugget", (x, y, z), (q, q, q), ["cu2"], i, 0.4, 1)


def silver_a():   # fan of bright blades out of dark blue slate
    for x, y, r, h in [(0, 0.05, 0.95, 0.42), (-0.6, -0.35, 0.42, 0.3), (0.55, -0.4, 0.46, 0.34)]:
        lathe("Slate", [(r, 0), (r * 0.92, h * 0.6), (r * 0.6, h)], ["slate", "slate2"], (x, y, 0), (0, 0, x), 8, 0.12, 5, lambda p: 1 if p.normal.z > 0.6 else 0)
    for i, (x, t, h) in enumerate([(-0.42, -0.85, 0.85), (-0.24, -0.42, 1.15), (0.0, 0.0, 1.4), (0.24, 0.42, 1.15), (0.42, 0.85, 0.85)]):
        spike((x, -0.05 - 0.05 * (i % 2), 0.28), 0.17, h * 0.85, "ag2" if i % 2 == 0 else "ag", (0.08, t), 4, 2.2)


def silver_b():   # cracked-open boulder: two dark halves leaning apart, packed with bright silver
    tilt = 0.42
    for side in (-1, 1):
        lathe("Half", [(0.5, 0), (0.62, 0.35), (0.6, 0.8), (0.36, 1.2)], ["slate", "slate2"], (side * 0.55, 0.05, 0), (0, side * tilt * 0.6, side * 0.4), 7, 0.12, 6 + side,
              lambda p: 1 if p.normal.z > 0.3 else 0)
    rng = random.Random(8)
    for i, (x, y, z, h) in enumerate([(0, 0.1, 0.35, 0.8), (-0.18, -0.1, 0.3, 0.62), (0.18, -0.1, 0.3, 0.66), (-0.05, -0.3, 0.15, 0.5), (0.12, -0.42, 0.05, 0.34), (-0.2, -0.45, 0.02, 0.26), (0.3, -0.4, 0.02, 0.22)]):
        spike((x, y, z), 0.16, h, "ag2" if i % 2 == 0 else "ag", (0.15, x * 1.1), 5, 1.4)
    lump("Chip", (-0.72, -0.62, 0.1), (0.2, 0.18, 0.16), ["ag2"], 3, 0.4, 1)
    lump("Chip", (0.7, -0.66, 0.1), (0.16, 0.16, 0.14), ["ag"], 4, 0.4, 1)


def dunes():
    for x, y, r, h, m in [(0, 0.05, 1.0, 0.36, "sand"), (0.5, -0.4, 0.5, 0.24, "sand2"), (-0.55, -0.35, 0.48, 0.22, "sand2")]:
        lathe("Dune", [(r, 0), (r * 0.7, h * 0.65), (r * 0.3, h)], [m], (x, y, 0), n=14)


def silicon_a():   # purple quartz points in pale sand
    dunes()
    for x, y, r, h, m, t in [(0.0, 0.1, 0.27, 1.0, "ame3", (0, 0.05)), (-0.42, 0.0, 0.22, 0.65, "ame2", (0.1, -0.4)), (0.42, 0.0, 0.23, 0.7, "ame2", (0.1, 0.4)), (-0.12, -0.42, 0.18, 0.35, "ame", (0.4, -0.15)), (0.3, -0.45, 0.15, 0.25, "ame3", (0.45, 0.3))]:
        spike((x, y, 0.2), r, h, m, t)


def silicon_b():   # fulgurite: sand fused into blue glass branches by a lightning strike
    dunes()
    for a, b, r, r2, m in [((0, 0, 0.2), (-0.1, 0, 0.8), 0.17, 0.14, "glass"), ((-0.1, 0, 0.75), (0.16, 0, 1.25), 0.14, 0.11, "glass2"), ((0.16, 0, 1.2), (0.02, 0, 1.75), 0.11, 0.05, "glass"),
                           ((-0.08, 0, 0.65), (-0.52, 0, 1.0), 0.11, 0.09, "glass2"), ((-0.52, 0, 0.96), (-0.55, 0, 1.4), 0.09, 0.04, "glass"),
                           ((0.05, 0, 0.95), (0.5, 0, 1.1), 0.10, 0.08, "glass"), ((0.5, 0, 1.06), (0.66, 0, 1.45), 0.08, 0.04, "glass2"),
                           ((0.45, -0.4, 0.15), (0.6, -0.45, 0.55), 0.09, 0.05, "glass2")]:
        rod(a, b, r, m, r2)


def leaves(spots, lo, hi):
    for i, (x, y, z, s) in enumerate(spots):
        lump("Leaves", (x, y, z), (s, s, s * 0.85), [lo, hi], i + 1, 0.35, 2, lambda p: 1 if p.normal.z > 0.35 else 0)


def tree1_a():   # wide round oak
    rod((0, 0, 0), (0, 0, 0.9), 0.19, "bark", 0.14)
    leaves([(0, 0.05, 1.25, 0.62), (-0.48, 0, 1.12, 0.44), (0.48, 0, 1.15, 0.44), (0.05, -0.1, 1.7, 0.46)], "oak", "oak2")


def tree2_a():   # pointed blue-green pine
    rod((0, 0, 0), (0, 0, 0.5), 0.13, "bark")
    for i, (z, r) in enumerate([(0.35, 0.74), (0.8, 0.58), (1.22, 0.42), (1.6, 0.27)]):
        lathe("Skirt", [(r, z), (r * 0.25, z + 0.6)], ["pine2" if i % 2 else "pine"], n=9, wobble=0.1, seed=i)
    lathe("Tip", [(0.13, 2.05), (0.01, 2.4)], ["pine2"], n=6)


def tree3_a():   # slim white birch with lime leaves
    rod((0, 0, 0), (0.04, 0, 1.5), 0.12, "birch", 0.08)
    for z in (0.2, 0.45, 0.7):
        box("Mark", Vector((0.03, -0.1, z)) + OFF, (0.13, 0.06, 0.06), "dark", 0.01)
    leaves([(0, 0, 1.25, 0.4), (-0.18, 0, 1.55, 0.36), (0.2, 0, 1.65, 0.36), (0.03, 0, 2.0, 0.32)], "lime", "lime2")


def tree1_b():   # autumn maple
    rod((0, 0, 0), (0, 0, 0.9), 0.17, "bark", 0.13)
    leaves([(0, 0.05, 1.3, 0.58), (-0.4, 0, 1.1, 0.4), (0.42, 0, 1.2, 0.42), (-0.08, -0.05, 1.75, 0.45)], "red", "orange")


def tree2_b():   # flat-topped acacia
    rod((0, 0, 0), (0.05, 0, 0.8), 0.13, "bark", 0.10)
    rod((0.05, 0, 0.75), (-0.45, 0, 1.4), 0.08, "bark")
    rod((0.05, 0, 0.75), (0.45, 0, 1.55), 0.08, "bark")
    for i, (x, z, s) in enumerate([(-0.42, 1.45, 0.58), (0.42, 1.62, 0.62)]):
        lump("Canopy", (x, 0, z), (s, s, s * 0.32), ["olive", "olive2"], i, 0.25, 2, lambda p: 1 if p.normal.z > 0.35 else 0)


def tree3_b():   # pink blossom
    rod((0, 0, 0), (-0.12, 0, 0.6), 0.14, "dark", 0.11)
    rod((-0.12, 0, 0.55), (0.1, 0, 1.1), 0.11, "dark", 0.08)
    leaves([(-0.35, 0, 1.15, 0.4), (0.32, 0, 1.3, 0.46), (-0.05, 0, 1.6, 0.46)], "pink", "pink2")


ROWS = [[iron_a, copper_a, silver_a, silicon_a, tree1_a, tree2_a, tree3_a], [iron_b, copper_b, silver_b, silicon_b, tree1_b, tree2_b, tree3_b],
        [None, copper_c]]
LABELS = [["IRON A\nstriped mesa", "COPPER A\nmalachite", "SILVER A\nblade fan", "SILICON A\npurple quartz", "TREE 1 A\nround oak", "TREE 2 A\npine", "TREE 3 A\nwhite birch"],
          ["IRON B\nrusty boulders", "COPPER B\nclay pit", "SILVER B\ncracked boulder", "SILICON B\nlightning glass", "TREE 1 B\nmaple", "TREE 2 B\nacacia", "TREE 3 B\nblossom"],
          [None, "COPPER C\nsharp rocks"]]
CHOSEN = {"iron_b": "ore_1_64.png", "copper_c": "ore_2_64.png", "silver_b": "ore_3_64.png", "silicon_a": "silicon_64.png"}   # option -> game sprite
CURRENT = ["ore_1", "ore_2", "ore_3", "silicon", "tree_1", "tree_2", "tree_3"]


def load(path):  # top-down pixels
    im = bpy.data.images.load(path, check_existing=False)
    w, h = im.size
    a = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]
    bpy.data.images.remove(im)
    return a


def paste(sheet, s, x, y, zoom):
    s = np.repeat(np.repeat(s, zoom, 0), zoom, 1)
    r = sheet[y:y + s.shape[0], x:x + s.shape[1]]
    r[..., :3] = s[..., :3] * s[..., 3:] + r[..., :3] * (1 - s[..., 3:])


os.makedirs(OPT_DIR, exist_ok=True)
frame = os.path.join(bpy.app.tempdir, "option_frame.png")
grid = [[load(os.path.join(OUT_DIR, n + "_64.png")) for n in CURRENT]]
for row in ROWS:
    grid.append([])
    for make in row:
        if make is None:
            grid[-1].append(None)
            continue
        clear()
        K = 1.0 if make.__name__.startswith("tree") else 0.86
        make()
        bpy.context.view_layer.update()
        s = render_sprite(frame)
        ys, xs = np.nonzero(s[..., 3])
        print("OPTION", make.__name__, "x", xs.min(), xs.max(), "y", ys.min(), ys.max())
        grid[-1].append(s)
        save(s, os.path.join(OPT_DIR, make.__name__ + ".png"))
        if make.__name__ in CHOSEN:
            save(s, os.path.join(OUT_DIR, CHOSEN[make.__name__]))

Z = 4
sheet = np.zeros((SIZE * (Z * len(grid) + 2), SIZE * Z * 7, 4), np.float32)
sheet[...] = (0.36, 0.45, 0.27, 1)
for j, row in enumerate(grid):
    sheet[SIZE * Z * j:SIZE * Z * j + 2, :, :3] = 0.2
    for i, s in enumerate(row):
        if s is None:
            continue
        paste(sheet, s, i * SIZE * Z, j * SIZE * Z, Z)
        paste(sheet, s, (j * 7 + i) * SIZE, SIZE * Z * len(grid) + SIZE // 2, 1)   # real game size
save(sheet, os.path.join(HERE, "previews", "resource_options_preview.png"))

def label(text, loc):   # only in the .blend, never in the sprites
    curve = bpy.data.curves.new("Label", "FONT")
    curve.body, curve.size, curve.align_x, curve.extrude = text, 0.38, "CENTER", 0.01
    curve.materials.append(MAT["label"])
    o = bpy.data.objects.new("Label " + text.split("\n")[0], curve)
    o.location, o.rotation_euler = loc, (math.radians(60), 0, 0)
    sc.collection.objects.link(o)


MAT["label"] = material("RO_label", (1, 1, 1), 1.0)
b = next(n for n in MAT["label"].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
b.inputs["Emission Color"].default_value = (1, 1, 1, 1)
b.inputs["Emission Strength"].default_value = 1.0
clear()
for j, row in enumerate(ROWS):
    for i, make in enumerate(row):
        if make is None:
            continue
        K = 1.0 if make.__name__.startswith("tree") else 0.86
        OFF = Vector((i * 3.0, j * 7.0, 0))
        make()
        label(LABELS[j][i], (i * 3.0, j * 7.0 - 1.5, 0.1))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "models", "resource_options.blend"))
print("options done")
