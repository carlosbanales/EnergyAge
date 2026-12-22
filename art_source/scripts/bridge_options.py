# Four bridge designs to choose from. Nothing here goes into the game yet.
#   blender -b --factory-startup --python art_source/scripts/bridge_options.py
# Output:
#   art_source/models/bridge_options.blend                 (all four side by side with labels, to look around)
#   art_source/previews/bridge_options_preview.png  (large render)
#   art_source/previews/bridge_options_pixels.png   (the same in the game's pixel style, enlarged 2x)
# Scale: 1 tile = 2 units. Each bridge crosses 5 tiles of water and is 2 tiles wide, with ramps on the banks.
# The tall parts are on the far side only, so they do not hide units walking across.
import os

# camera, lights, materials and box() from town_buildings.py, without rendering the buildings
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # art_source/
exec(open(os.path.join(HERE, "scripts", "town_buildings.py")).read().split("os.makedirs(OUT_DIR")[0])
from mathutils import Vector

sc.name = "Bridge_Options"
DECK = 0.6      # height of the walking surface above the water
HALF = 5.0      # half the river's width
WIDE = 1.9      # half the bridge's width

for name, args in {
    "water": ((0.03, 0.22, 0.50), 0.35), "sand": ((0.60, 0.48, 0.26), 0.95), "grass": ((0.105, 0.17, 0.055), 0.95),
    "stone": ((0.30, 0.30, 0.33), 0.9), "stone2": ((0.40, 0.40, 0.42), 0.9), "stone3": ((0.22, 0.22, 0.26), 0.9),
    "rope": ((0.52, 0.40, 0.20), 0.9), "girder": ((0.30, 0.34, 0.41), 0.4, 0.4), "road": ((0.10, 0.115, 0.145), 0.8),
    "lamp": ((1.0, 0.65, 0.15), 0.5, 0.0, (1.0, 0.6, 0.12), 2.0),
    "field": ((0.03, 0.55, 0.85), 0.3, 0.0, (0.02, 0.55, 0.9), 0.55),
    "label": ((1, 1, 1), 1.0, 0.0, (1, 1, 1), 1.0),
}.items():
    MAT[name] = material("BR_" + name, *args)


# A flat shape drawn in x and z, given thickness along y.
def slab(name, outline, y0, y1, mat):
    n = len(outline)
    verts = [(x, y, z) for y in (y0, y1) for x, z in outline]
    faces = [tuple(range(n)), tuple(reversed(range(n, 2 * n)))]
    faces += [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    o = bpy.data.objects.new(name, mesh)
    o.parent = holder
    o.data.materials.append(MAT[mat])
    sc.collection.objects.link(o)
    return o


# A straight bar between two points.
def bar(name, a, b, thick, mat):
    a, b = Vector(a), Vector(b)
    o = box(name, (a + b) / 2, (thick, thick, (b - a).length), mat, 0.015)
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = (b - a).to_track_quat("Z", "Y")
    return o


def river():
    box("Water", (0, 0, -0.1), (2 * HALF, 9, 0.2), "water", 0.0)
    for s in (-1, 1):
        box("Sand", (s * (HALF + 0.4), 0, -0.06), (0.8, 9, 0.24), "sand", 0.02)
        box("Grass", (s * (HALF + 2.3), 0, -0.05), (3.0, 9, 0.26), "grass", 0.02)


def ramps(mat):
    for s in (-1, 1):
        outline = [(s * HALF, 0.0), (s * (HALF + 1.9), 0.08), (s * (HALF + 0.5), DECK), (s * HALF, DECK)]
        slab("Ramp", outline, -WIDE, WIDE, mat)


# A: planks on wooden posts, rope railings, a lantern at each end.
def timber():
    for i in range(6):
        x = -HALF + 0.3 + i * (2 * HALF - 0.6) / 5
        for y in (-WIDE + 0.1, WIDE - 0.1):
            box("Pile", (x, y, 0.35), (0.3, 0.3, 1.0), "log", 0.05)
        box("Cross", (x, 0, DECK - 0.2), (0.24, 2 * WIDE, 0.2), "plank2", 0.03)
    for i in range(27):
        x = -HALF - 0.42 + i * (2 * HALF + 0.84) / 26
        uneven = 0.05 * ((i * 7) % 3 - 1)
        box("Plank", (x, uneven, DECK - 0.05), (0.36, 2 * WIDE + 0.1, 0.12), ("plank", "plank2", "crate")[(i * 5) % 3], 0.02)
    ramps("plank2")
    for y, high in ((-WIDE, 0.55), (WIDE, 0.85)):
        tops = []
        for i in range(6):
            x = -HALF + 0.3 + i * (2 * HALF - 0.6) / 5
            box("Post", (x, y, DECK + high / 2), (0.17, 0.17, high), "log", 0.03)
            tops.append((x, y, DECK + high - 0.08))
        for a, b in zip(tops, tops[1:]):   # the rope sags between posts
            mid = ((a[0] + b[0]) / 2, y, a[2] - 0.17)
            bar("Rope", a, mid, 0.08, "rope")
            bar("Rope", mid, b, 0.08, "rope")
    for s in (-1, 1):
        box("Lantern_Pole", (s * (HALF + 0.3), WIDE, DECK + 0.7), (0.15, 0.15, 1.5), "log", 0.03)
        box("Lantern", (s * (HALF + 0.3), WIDE, DECK + 1.5), (0.3, 0.3, 0.36), "lamp", 0.05)
        box("Lantern_Cap", (s * (HALF + 0.3), WIDE, DECK + 1.73), (0.4, 0.4, 0.1), "dark", 0.03)


# B: three stone arches with a cobbled road and low walls.
def stone():
    outline = [(-HALF, DECK - 0.08), (-HALF, -0.05)]
    span = 2 * HALF / 3
    for k in range(3):
        middle = -HALF + span * (k + 0.5)
        for i in range(11):
            a = math.pi * (1 - i / 10)
            outline.append((middle + math.cos(a) * (span / 2 - 0.32), -0.05 + math.sin(a) * 0.5))
    outline += [(HALF, -0.05), (HALF, DECK - 0.08)]
    slab("Arches", outline, -WIDE, WIDE, "stone")
    for k in range(4):   # pointed piers that split the current
        x = -HALF + span * k
        box("Pier", (x, -WIDE - 0.05, 0.2), (0.5, 0.5, 0.75), "stone3", 0.06, math.radians(45))
    for i in range(20):
        for j in range(6):
            x = -HALF + 0.27 + i * 0.5
            y = -WIDE + 0.45 + j * 0.6
            box("Cobble", (x + (0.12 if j % 2 else -0.05), y, DECK - 0.05), (0.46, 0.55, 0.1), ("stone2", "stone", "stone2", "stone3")[(i * 3 + j * 5) % 4], 0.04)
    ramps("stone")
    for y, high in ((-WIDE, 0.3), (WIDE, 0.55)):
        for i in range(12):
            x = -HALF + 0.42 + i * (2 * HALF - 0.84) / 11
            box("Wall", (x, y, DECK + high / 2 - 0.05), (0.84, 0.3, high), "stone2" if i % 2 else "stone", 0.05)
        for s in (-1, 1):
            box("Pillar", (s * (HALF + 0.1), y, DECK + 0.25), (0.6, 0.6, high + 0.7), "stone3", 0.06)
            box("Pillar_Cap", (s * (HALF + 0.1), y, DECK + 0.25 + (high + 0.7) / 2), (0.72, 0.72, 0.14), "stone2", 0.04)
    for s in (-1, 1):
        box("Fire", (s * (HALF + 0.1), WIDE, DECK + 1.05), (0.3, 0.3, 0.3), "lamp", 0.08)


# C: steel girders, a truss on the far side, team-coloured plates and light strips.
def steel():
    for x in (-HALF / 2, HALF / 2):
        box("Footing", (x, 0, 0.12), (0.9, 2 * WIDE + 0.3, 0.5), "dark", 0.08)
    box("Deck", (0, 0, DECK - 0.12), (2 * HALF + 1.0, 2 * WIDE, 0.2), "road", 0.02)
    ramps("road")
    for i in range(9):   # dashes down the middle of the road
        box("Dash", (-HALF + 0.6 + i * 1.1, 0, DECK), (0.5, 0.11, 0.03), "orange", 0.005)
    for y in (-WIDE, WIDE):
        box("Girder", (0, y, DECK - 0.1), (2 * HALF + 1.0, 0.24, 0.42), "girder", 0.03)
        box("Strip", (0, y - 0.13, DECK - 0.1), (2 * HALF + 0.6, 0.04, 0.1), "glow", 0.01)
    high = DECK + 1.6
    n = 6
    for i in range(n + 1):
        x = -HALF + i * 2 * HALF / n
        bar("Upright", (x, WIDE, DECK), (x, WIDE, high), 0.16, "girder")
        if i < n:
            x2 = x + 2 * HALF / n
            bar("Brace", (x, WIDE, DECK if i % 2 else high), (x2, WIDE, high if i % 2 else DECK), 0.12, "armor")
        box("Bollard", (x, -WIDE, DECK + 0.22), (0.16, 0.16, 0.35), "girder", 0.03)
    box("Top_Beam", (0, WIDE, high), (2 * HALF + 0.3, 0.26, 0.24), "team", 0.03)
    box("Rail", (0, -WIDE, DECK + 0.4), (2 * HALF + 0.1, 0.1, 0.1), "team", 0.02)
    for s in (-1, 1):
        for y in (-WIDE, WIDE):
            box("End_Block", (s * (HALF + 0.3), y, DECK + 0.1), (0.6, 0.5, 0.75), "team", 0.05)
            box("End_Light", (s * (HALF + 0.3), y, DECK + 0.54), (0.26, 0.26, 0.14), "orange", 0.03)


# D: a bridge of light held up by projectors on both banks. It would need power to stay open.
def energy():
    for i in range(10):
        for j in range(4):
            x = -HALF + 0.5 + i
            y = -WIDE + 0.475 + j * 0.95
            box("Panel", (x, y, DECK - 0.04), (0.9, 0.85, 0.08), "glow" if j in (0, 3) else "field", 0.03)
    for y in (-WIDE, WIDE):
        box("Beam", (0, y, DECK - 0.02), (2 * HALF, 0.1, 0.12), "glow", 0.02)
    ramps("armor")
    for s in (-1, 1):
        x = s * (HALF + 0.2)
        box("Base", (x, 0, 0.26), (1.0, 2 * WIDE + 0.9, 0.62), "dark", 0.06)
        box("Lip", (x, 0, DECK), (0.8, 2 * WIDE, 0.05), "armor", 0.02)
        for y, high in ((-WIDE - 0.2, 0.75), (WIDE + 0.2, 1.7)):
            box("Tower", (x, y, DECK + high / 2 - 0.1), (0.75, 0.6, high), "armor", 0.07)
            box("Tower_Band", (x, y, DECK + high * 0.55), (0.8, 0.65, 0.2), "team", 0.03)
            box("Emitter", (x - s * 0.36, y, DECK + high * 0.25), (0.1, 0.34, 0.24), "glow", 0.03)
            box("Tower_Cap", (x, y, DECK + high - 0.06), (0.55, 0.42, 0.18), "glow", 0.05)
        bar("Coil", (x, WIDE + 0.2, DECK + 1.6), (x, WIDE + 0.2, DECK + 2.3), 0.1, "dark")
        box("Coil_Tip", (x, WIDE + 0.2, DECK + 2.35), (0.24, 0.24, 0.24), "glow", 0.06)


# One worker model, copied onto every bridge to show the size.
with bpy.data.libraries.load(os.path.join(HERE, "models", "human.blend"), link=False) as (src, dst):
    dst.scenes = ["Human_Sprite"]
human = dst.scenes[0]
body = [(o.data, o.matrix_parent_inverse @ o.matrix_basis) for o in human.collection.all_objects if o.type == "MESH"]


def worker(x, y, turn):
    person = bpy.data.objects.new("Worker", None)
    person.location, person.rotation_euler.z, person.parent = (x, y, DECK), math.radians(turn), holder
    sc.collection.objects.link(person)
    for data, matrix in body:
        o = bpy.data.objects.new("Worker_Part", data)
        o.parent, o.matrix_local = person, matrix
        sc.collection.objects.link(o)


def label(text, x, y):
    curve = bpy.data.curves.new("Label", "FONT")
    curve.body, curve.size, curve.align_x, curve.extrude = text, 0.95, "CENTER", 0.01
    curve.materials.append(MAT["label"])
    o = bpy.data.objects.new("Label " + text[:1], curve)
    o.location, o.rotation_euler = (x, y, 0.1), (math.radians(60), 0, 0)
    sc.collection.objects.link(o)


OPTIONS = [("A  Timber", timber, -10, 11), ("B  Stone arches", stone, 10, 11),
           ("C  Steel truss", steel, -10, -11), ("D  Energy bridge", energy, 10, -11)]
for text, build, x, y in OPTIONS:
    new_holder(x)
    holder.name = text
    holder.location.y = y
    river()
    build()
    worker(-1.5, 0.3, 90)
    worker(2.4, -0.5, -90)
    label(text, x, y - 11.2)

bpy.data.scenes.remove(human)
W, H, PX = 40, 26, 22      # size of the view in units, and game pixels per unit
cam.location = Vector((0, -0.8660254, 0.5)) * 60 + Vector((0, -1.5, 0))
cam.data.clip_end = 300
cam.data.ortho_scale = W
sc.camera = cam
sc.render.resolution_x, sc.render.resolution_y = W * PX * 4, H * PX * 4
big = os.path.join(bpy.app.tempdir, "bridges.png")
sc.render.filepath = big
bpy.ops.render.render(write_still=True, scene=sc.name)
im = bpy.data.images.load(big)
a = np.array(im.pixels[:], dtype=np.float32).reshape(H * PX * 4, W * PX * 4, 4)[::-1]
bpy.data.images.remove(im)
pm = a.copy()
pm[..., :3] *= a[..., 3:]


def shrink(k, crisp):
    h, w = pm.shape[0] // k, pm.shape[1] // k
    d = pm.reshape(h, k, w, k, 4).mean(axis=(1, 3))
    out = np.ones((h, w, 4), np.float32)
    back = np.array((0.17, 0.20, 0.24))
    if crisp:      # hard edges and few shades, like render_sprite
        solid = d[..., 3:] > 0.45
        rgb = d[..., :3] / np.maximum(d[..., 3:], 1e-6)
        rgb = np.round(np.clip((rgb - 0.5) * 1.12 + 0.52, 0, 1) * 15) / 15
        out[..., :3] = np.where(solid, rgb, back)
    else:
        out[..., :3] = d[..., :3] + back * (1 - d[..., 3:])
    return out


save(shrink(2, False), os.path.join(HERE, "previews", "bridge_options_preview.png"))
save(np.repeat(np.repeat(shrink(4, True), 2, 0), 2, 1), os.path.join(HERE, "previews", "bridge_options_pixels.png"))

# open the .blend looking through the camera, with materials showing
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == "VIEW_3D":
            area.spaces[0].region_3d.view_perspective = "CAMERA"
            area.spaces[0].shading.type = "RENDERED"
            area.spaces[0].overlay.show_overlays = False
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "models", "bridge_options.blend"))
print("bridge options done")
