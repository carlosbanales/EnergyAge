# Silicon (quartz/sand) deposit. Three looks were tried; B (sand mound with small shards) was chosen.
#   blender -b --factory-startup --python art_source/silicon_deposit.py
# Output:
#   game/assets/resources/silicon_64.png     (option B, 64x64, ground point (32, 53), 1 tile)
#   art_source/previews/silicon_preview.png  (top: A, B, C enlarged; bottom: game size, next to the three ores)
#   art_source/silicon.blend                 (all three side by side, to look at / edit)
import bpy, math, os, random
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))

# borrow the camera, lights, box() and sprite renderer from the ore script, without rendering the ores
src = open(os.path.join(HERE, "ore_deposit.py")).read().split("os.makedirs(OUT_DIR")[0]
exec(compile(src, "ore_deposit.py", "exec"))

sc.name = "Silicon_Sprite"
MAT.update({
    "sand": material("S_Sand", (0.38, 0.25, 0.09), 0.95),
    "sand2": material("S_Sand2", (0.52, 0.37, 0.15), 0.95),
    "quartz": material("S_Quartz", (0.55, 0.58, 0.68), 0.2),
    "quartz2": material("S_Quartz2", (0.75, 0.74, 0.74), 0.15),
    "smoky": material("S_Smoky", (0.30, 0.18, 0.42), 0.2),
    "smoky2": material("S_Smoky2", (0.58, 0.40, 0.72), 0.2),
})


def mesh_object(name, verts, faces, mat, loc, rot=(0, 0, 0)):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    o = bpy.data.objects.new(name, mesh)
    o.location, o.rotation_euler, o.parent = loc, rot, root
    o.data.materials.append(MAT[mat])
    sc.collection.objects.link(o)
    return o


def crystal(x, y, z, r, h, mat, ox, tilt=(0, 0)):
    # six-sided quartz point: a prism with a pyramid tip
    ring = [(r * math.cos(i * math.pi / 3), r * math.sin(i * math.pi / 3)) for i in range(6)]
    verts = [(a, b, 0) for a, b in ring] + [(a, b, h) for a, b in ring] + [(0, 0, h + r * 1.5)]
    faces = [(i, (i + 1) % 6, (i + 1) % 6 + 6, i + 6) for i in range(6)]
    faces += [(i + 6, (i + 1) % 6 + 6, 12) for i in range(6)] + [(5, 4, 3, 2, 1, 0)]
    mesh_object("Crystal", verts, faces, mat, (x + ox / 0.82, y, z), (tilt[0], tilt[1], 0.3))


def dune(x, y, r, h, mat, ox):
    # low many-sided mound of sand
    n = 14
    verts = []
    for k, z in ((1.0, 0.0), (0.68, h * 0.65), (0.3, h)):
        verts += [(k * r * math.cos(i * math.tau / n), k * r * math.sin(i * math.tau / n), z) for i in range(n)]
    faces = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(2) for i in range(n)]
    faces.append(tuple(range(2 * n, 3 * n)))
    mesh_object("Dune", verts, faces, mat, (x + ox / 0.82, y, 0))


def build(variant, ox=0.0):
    rng = random.Random(variant * 311)
    root.scale = (0.82, 0.82, 0.82)
    if variant == 1:  # A: quartz cluster growing out of sand
        dune(0, 0, 1.15, 0.45, "sand", ox)
        for x, y, r, h, m, t in [(0.0, 0.05, 0.27, 1.15, "quartz2", (0, 0)), (-0.48, -0.2, 0.2, 0.75, "quartz", (0.15, -0.4)),
                                 (0.48, -0.25, 0.21, 0.7, "quartz", (0.2, 0.4)), (0.1, -0.6, 0.15, 0.4, "quartz2", (0.45, 0.1))]:
            crystal(x, y, 0.2, r, h, m, ox, t)
    elif variant == 2:  # B: sand pit, mostly dunes with a few shards
        dune(-0.15, 0.15, 1.0, 0.85, "sand2", ox)
        dune(0.55, -0.3, 0.7, 0.55, "sand", ox)
        dune(-0.6, -0.45, 0.55, 0.4, "sand", ox)
        for x, y, z, s in [(0.1, -0.35, 0.55, 0.15), (-0.45, -0.1, 0.65, 0.13), (0.7, -0.5, 0.35, 0.12), (-0.1, 0.25, 0.75, 0.14)]:
            crystal(x, y, z, s, s * 1.8, "quartz2", ox, (rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5)))
    else:  # C: purple quartz in pale rock
        box("Base", (0, 0, 0.22), (1.8, 1.55, 0.44), "rock3", 0.12, 0.25, ox / 0.82)
        box("Base_B", (-0.35, 0.3, 0.55), (1.0, 0.85, 0.4), "rock2", 0.1, 0.7, ox / 0.82)
        for x, y, r, h, m, t in [(0.15, -0.05, 0.26, 0.95, "smoky2", (0, 0.15)), (-0.42, -0.25, 0.22, 0.7, "smoky", (0.25, -0.4)),
                                 (0.62, -0.3, 0.18, 0.5, "smoky", (0.3, 0.45)), (0.0, -0.6, 0.16, 0.35, "smoky2", (0.5, 0))]:
            crystal(x, y, 0.35, r, h, m, ox, t)


tmp = os.path.join(bpy.app.tempdir, "silicon_frame.png")
sprites = []
for v in (1, 2, 3):
    clear()
    build(v)
    bpy.context.view_layer.update()
    sprites.append(render_sprite(tmp))
save(sprites[1], os.path.join(OUT_DIR, "silicon_64.png"))  # B is the chosen look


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


# top row: the three options at 6x. bottom row (2x): A B C, then the existing iron, copper, silver
sheet = np.zeros((SIZE * 8, SIZE * 18, 4), np.float32)
sheet[...] = (0.36, 0.45, 0.27, 1)
for i, s in enumerate(sprites):
    paste(sheet, s, i * SIZE * 6, 0, 6)
ores = [load(os.path.join(OUT_DIR, f"ore_{v}_64.png")) for v in (1, 2, 3)]
for i, s in enumerate(sprites + ores):
    paste(sheet, s, i * SIZE * 3 + SIZE // 2, SIZE * 6, 2)
save(sheet, os.path.join(HERE, "previews", "silicon_preview.png"))

clear()
for v in (1, 2, 3):
    build(v, ox=(v - 1) * 3.0)
for m in MAT.values():  # show the colours in Blender's solid viewport too
    m.diffuse_color = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "silicon.blend"))
print("silicon preview done")
