# Three looks for the university (3x3 tiles), next to the town center for comparison. Nothing here goes into the game yet.
#   blender -b --factory-startup --python art_source/scripts/university_options.py
# Output:
#   art_source/models/university_options.blend           (all of them, labelled)
#   art_source/previews/university_options_preview.png   (large render)
#   art_source/previews/university_options_pixels.png    (the game's size and pixel style, enlarged 2x)
# Blue parts take the player's colour in the game. 1 tile = 2 units.
import os
from mathutils import Matrix

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # art_source/
# camera, lights, materials, box(), slab() and bar() from the bridge designs (which get most of them from town_buildings.py)
exec(open(os.path.join(HERE, "scripts", "bridge_options.py")).read().split("# A: planks")[0])
sc.name = "University_Options"

for name, args in {
    "brick": ((0.36, 0.095, 0.05), 0.9), "brick2": ((0.26, 0.065, 0.04), 0.9), "cream": ((0.62, 0.54, 0.40), 0.85),
    "marble": ((0.74, 0.72, 0.66), 0.7), "glass": ((0.03, 0.20, 0.34), 0.15, 0.3), "white": ((0.72, 0.75, 0.80), 0.5),
    "leaf": ((0.05, 0.24, 0.05), 0.9), "gold": ((0.85, 0.50, 0.06), 0.35, 0.4), "path": ((0.27, 0.27, 0.29), 0.9),
    "window": ((1.0, 0.72, 0.25), 0.5, 0.0, (1.0, 0.68, 0.2), 0.7),
}.items():
    MAT[name] = material("UN_" + name, *args)


def solid(name, verts, faces, center, mat, smooth=False):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    if smooth:
        for p in mesh.polygons:
            p.use_smooth = True
    mesh.update()
    o = bpy.data.objects.new(name, mesh)
    o.location, o.parent = center, holder
    o.data.materials.append(MAT[mat])
    sc.collection.objects.link(o)
    return o


def column(name, x, y, z, radius, height, mat, top=None, n=16):   # a cylinder standing at z; top = radius at the top
    top = radius if top is None else top
    ring = [(math.cos(2 * math.pi * i / n), math.sin(2 * math.pi * i / n)) for i in range(n)]
    verts = [(a * radius, b * radius, 0) for a, b in ring] + [(a * top, b * top, height) for a, b in ring]
    faces = [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)] + [tuple(reversed(range(n))), tuple(range(n, 2 * n))]
    return solid(name, verts, faces, (x, y, z), mat)


def dome(name, x, y, z, radius, mat, n=20, rings=6):
    verts, faces = [], []
    for k in range(rings):
        a = math.pi / 2 * k / rings
        verts += [(radius * math.cos(a) * math.cos(2 * math.pi * i / n), radius * math.cos(a) * math.sin(2 * math.pi * i / n), radius * math.sin(a)) for i in range(n)]
    verts.append((0, 0, radius))
    for k in range(rings - 1):
        faces += [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i) for i in range(n)]
    faces += [((rings - 1) * n + i, (rings - 1) * n + (i + 1) % n, len(verts) - 1) for i in range(n)]
    return solid(name, verts, faces, (x, y, z), mat, True)


def pyramid(name, x, y, z, half, height, mat):
    return solid(name, [(-half, -half, 0), (half, -half, 0), (half, half, 0), (-half, half, 0), (0, 0, height)],
                 [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)], (x, y, z), mat)


# A roof with a ridge along local y (or x) and overhanging eaves.
def gable(name, x0, x1, y0, y1, z, height, mat, along="y"):
    if along == "y":
        return slab(name, [(x0, z), (x1, z), ((x0 + x1) / 2, z + height)], y0, y1, mat)
    m = (y0 + y1) / 2
    verts = [(x, y, zz) for x in (x0, x1) for y, zz in ((y0, z), (y1, z), (m, z + height))]
    return solid(name, verts, [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], (0, 0, 0), mat)


def cap(x, y, z, size=1.0):   # a graduation cap
    box("Cap_Base", (x, y, z + 0.13 * size), (0.42 * size, 0.42 * size, 0.26 * size), "dark", 0.03)
    box("Cap_Board", (x, y, z + 0.30 * size), (0.95 * size, 0.95 * size, 0.08 * size), "dark", 0.01)
    box("Cap_Button", (x, y, z + 0.36 * size), (0.12 * size, 0.12 * size, 0.06 * size), "gold", 0.0)
    bar("Cap_String", (x, y, z + 0.37 * size), (x - 0.42 * size, y - 0.42 * size, z + 0.36 * size), 0.06 * size, "gold")
    bar("Cap_Tassel", (x - 0.46 * size, y - 0.46 * size, z + 0.36 * size), (x - 0.46 * size, y - 0.46 * size, z + 0.02), 0.09 * size, "gold")


def bush(x, y, z=0.32, size=0.5):
    box("Bush", (x, y, z + size / 2), (size, size, size), "leaf", 0.12)


def ground():
    box("Base", (0, 0, 0.12), (5.7, 5.7, 0.24), "dark", 0.06)
    box("Plaza", (0, 0, 0.27), (5.3, 5.3, 0.1), "path", 0.03)


# A: a stone hall with columns and a clock tower.
def classic():
    ground()
    box("Hall", (0, 0.75, 1.25), (4.7, 3.1, 1.9), "cream", 0.04)
    box("Hall_Foot", (0, 0.75, 0.42), (4.85, 3.25, 0.24), "stone", 0.03)
    gable("Roof", -2.6, 2.6, -1.55, 2.5, 2.25, 1.05, "team")
    slab("Pediment", [(-2.2, 2.33), (2.2, 2.33), (0, 3.2)], -1.64, -1.5, "marble")
    box("Beam", (0, -1.2, 2.16), (4.9, 0.85, 0.24), "marble", 0.03)
    column("Emblem", 0, 0, 0, 0.24, 0.08, "glow").matrix_basis = Matrix.Translation((0, -1.64, 2.66)) @ Matrix.Rotation(math.radians(90), 4, "X")
    for i in range(6):
        x = -2.1 + i * 0.84
        column("Column", x, -1.3, 0.5, 0.17, 1.55, "marble")
        box("Column_Foot", (x, -1.3, 0.52), (0.42, 0.42, 0.12), "marble", 0.02)
    for i in range(3):
        box("Step", (0, -1.75 - 0.24 * i, 0.47 - 0.07 * i), (3.6 + 0.3 * i, 0.3, 0.14), "marble", 0.02)
    box("Door", (0, -0.83, 1.05), (0.8, 0.08, 1.15), "window", 0.02)
    for x in (-1.68, -0.84, 0.84, 1.68):
        box("Window_Front", (x * 1.0, -0.82, 1.3), (0.34, 0.06, 0.8), "window", 0.02)
    for y in (-0.2, 0.55, 1.3, 2.0):
        box("Window_Side", (-2.37, y, 1.35), (0.06, 0.36, 0.85), "window", 0.02)
    box("Tower", (0, 1.2, 3.35), (1.35, 1.35, 1.9), "cream", 0.04)
    box("Tower_Trim", (0, 1.2, 4.3), (1.55, 1.55, 0.16), "marble", 0.03)
    for m in (Matrix.Translation((0, 0.51, 3.75)) @ Matrix.Rotation(math.radians(90), 4, "X"),
              Matrix.Translation((-0.69, 1.2, 3.75)) @ Matrix.Rotation(math.radians(-90), 4, "Y")):
        column("Clock", 0, 0, 0, 0.42, 0.06, "glow").matrix_basis = m
        for angle, long in ((0, 0.3), (120, 0.2)):   # the hands
            hand = box("Clock_Hand", (0, 0, 0), (0.07, long, 0.03), "dark", 0.0)
            hand.matrix_basis = m @ Matrix.Rotation(math.radians(angle), 4, "Z") @ Matrix.Translation((0, long / 2, 0.075))
    pyramid("Tower_Roof", 0, 1.2, 4.36, 0.82, 1.15, "team")
    box("Tower_Tip", (0, 1.2, 5.55), (0.12, 0.12, 0.3), "gold", 0.02)
    for x in (-2.3, 2.3):
        bush(x, -2.2)
    bush(-2.45, 2.4, 0.32, 0.4)


# B: a modern campus of glass, with a round lecture hall, solar panels and a satellite dish.
def modern():
    ground()
    box("Block", (0.75, 0.8, 1.75), (3.6, 3.3, 2.9), "armor", 0.05)
    for z in (0.95, 1.8, 2.65):   # glass floors
        box("Glass_Front", (0.75, -0.87, z), (3.3, 0.07, 0.55), "glass", 0.01)
        box("Glass_Side", (-1.07, 0.8, z), (0.07, 3.0, 0.55), "glass", 0.01)
    for i, (x, z) in enumerate(((-0.4, 0.95), (1.6, 0.95), (0.4, 1.8), (2.0, 1.8), (-0.2, 2.65), (1.2, 2.65))):
        box("Lit_Room", (x, -0.91, z), (0.55, 0.05, 0.45), "window", 0.01)
    box("Block_Roof", (0.75, 0.8, 3.26), (3.8, 3.5, 0.16), "team", 0.04)
    box("Block_Roof_Top", (0.75, 0.8, 3.35), (3.5, 3.2, 0.05), "plaza", 0.01)
    for i in range(3):   # solar panels on the roof
        o = box("Panel", (-0.25 + i * 0.95, 1.35, 3.6), (0.82, 1.3, 0.07), "team", 0.01)
        o.rotation_euler.x = math.radians(24)
        o = box("Panel_Frame", (-0.25 + i * 0.95, 1.36, 3.56), (0.9, 1.4, 0.05), "white", 0.01)
        o.rotation_euler.x = math.radians(24)
    column("Dish_Pole", 1.95, -0.25, 3.3, 0.08, 0.6, "dark")
    dish = column("Dish", 0, 0, 0, 0.12, 0.28, "white", 0.55)
    dish.matrix_basis = Matrix.Translation((1.9, -0.3, 3.85)) @ Matrix.Rotation(math.radians(50), 4, "X") @ Matrix.Rotation(math.radians(-20), 4, "Y")
    column("Lecture", -1.35, -1.25, 0.3, 1.25, 1.35, "white", None, 28)
    column("Lecture_Glass", -1.35, -1.25, 0.75, 1.28, 0.5, "glass", None, 28)
    column("Lecture_Roof", -1.35, -1.25, 1.65, 1.36, 0.16, "team", None, 28)
    column("Lecture_Ring", -1.35, -1.25, 1.8, 0.95, 0.06, "glow", None, 28)
    cap(-1.35, -1.25, 1.9, 1.5)
    box("Door", (1.2, -0.93, 0.85), (0.95, 0.08, 1.0), "glow", 0.02)
    box("Canopy", (1.2, -1.3, 1.45), (1.4, 0.8, 0.1), "team", 0.02)
    box("Walk", (1.2, -1.85, 0.33), (1.1, 1.7, 0.05), "white", 0.01)
    bush(2.3, -1.6)
    bush(2.3, -2.3, 0.32, 0.42)


# C: red brick wings around a court, with an observatory dome in the middle.
def observatory():
    ground()
    for x in (-1.85, 1.85):
        box("Wing", (x, 0.1, 1.05), (1.5, 4.6, 1.5), "brick", 0.04)
        box("Wing_Foot", (x, 0.1, 0.42), (1.6, 4.7, 0.2), "stone", 0.02)
        box("Wing_Trim", (x, 0.1, 1.78), (1.64, 4.74, 0.12), "marble", 0.02)
        gable("Wing_Roof", x - 0.88, x + 0.88, -2.35, 2.55, 1.84, 0.75, "team")
        for dx in (-0.33, 0.33):
            box("Window_Front", (x + dx, -2.22, 1.15), (0.3, 0.06, 0.7), "window", 0.02)
    for y in (-1.6, -0.75, 0.1, 0.95, 1.8):
        box("Window_Side", (-2.62, y, 1.15), (0.06, 0.38, 0.75), "window", 0.02)
    box("Middle", (0, 1.1, 1.3), (2.4, 2.7, 2.0), "brick", 0.04)
    box("Middle_Trim", (0, 1.1, 2.33), (2.6, 2.9, 0.16), "marble", 0.03)
    box("Door_Frame", (0, -0.28, 0.98), (1.15, 0.1, 1.3), "marble", 0.03)
    box("Door", (0, -0.34, 0.92), (0.8, 0.06, 1.1), "glow", 0.02)
    column("Drum", 0, 1.1, 2.4, 1.2, 0.55, "marble", None, 28)
    column("Drum_Band", 0, 1.1, 2.75, 1.25, 0.14, "team", None, 28)
    dome("Dome", 0, 1.1, 2.93, 1.18, "white")
    # the opening in the dome, with the telescope looking out over the front corner
    aim = Matrix.Translation((0, 1.1, 2.95)) @ Matrix.Rotation(math.radians(-45), 4, "Z")
    for i in range(6):
        a = math.radians(22 + i * 13)
        o = box("Slit", (0, 0, 0), (0.42, 0.34, 0.06), "dark", 0.0)
        o.matrix_basis = aim @ Matrix.Translation((0, -math.cos(a) * 1.18, math.sin(a) * 1.18)) @ Matrix.Rotation(math.radians(90) - a, 4, "X")
    tube = column("Telescope", 0, 0, 0, 0.15, 1.75, "gold", 0.2)
    tube.matrix_basis = aim @ Matrix.Rotation(math.radians(48), 4, "X")
    lens = column("Lens", 0, 0, 1.75, 0.17, 0.04, "glow")
    lens.matrix_basis = aim @ Matrix.Rotation(math.radians(48), 4, "X") @ Matrix.Translation((0, 0, 1.75))
    box("Court", (0, -1.45, 0.34), (1.9, 2.1, 0.06), "marble", 0.01)
    column("Pedestal", 0, -1.6, 0.35, 0.34, 0.5, "stone", 0.28)
    cap(0, -1.6, 0.85, 1.15)
    for x in (-0.8, 0.8):
        bush(x, -2.35, 0.32, 0.36)


people = {}
for who in ("human", "engineer"):
    title = who.capitalize()
    with bpy.data.libraries.load(os.path.join(HERE, "models", who + ".blend"), link=False) as (src, dst):
        dst.scenes = [title + "_Sprite"]
    people[who] = [(o.data, o.matrix_parent_inverse @ o.matrix_basis, [m.width for m in o.modifiers if m.type == "BEVEL"]) for o in dst.scenes[0].collection.all_objects if o.type == "MESH"]
    bpy.data.scenes.remove(dst.scenes[0])


def person(who, x, y, turn):
    e = bpy.data.objects.new(who, None)
    e.location, e.rotation_euler.z, e.parent = (x, y, 0), math.radians(turn), holder
    sc.collection.objects.link(e)
    for data, matrix, bevels in people[who]:
        o = bpy.data.objects.new(who + "_part", data)
        o.parent = e
        o.matrix_basis = matrix
        for w in bevels:
            mod = o.modifiers.new("Bevel", "BEVEL")
            mod.width, mod.segments = w, 2
        sc.collection.objects.link(o)


def label(text, x, y):
    curve = bpy.data.curves.new("Label", "FONT")
    curve.body, curve.size, curve.align_x = text, 0.8, "CENTER"
    curve.materials.append(MAT["label"])
    o = bpy.data.objects.new("Label " + text, curve)
    o.location, o.rotation_euler = (x, y, 0.3), (math.radians(60), 0, 0)
    sc.collection.objects.link(o)


for text, build, x, y in (("Town center (now)", None, -6.5, 7.5), ("A  Classic", classic, 6.5, 7.5),
                          ("B  Modern campus", modern, -6.5, -8.5), ("C  Observatory", observatory, 6.5, -8.5)):
    if build:
        new_holder(x)
        build()
        person("human", 1.3, -3.7, -20)
        person("engineer", 2.9, -3.8, 20)
    else:
        build_town(x)
        person("human", 1.3, -3.7, -20)
    holder.name = text
    holder.location.y = y
    label(text, x, y - 6.4)
holder = None
lawn = box("Lawn", (0, 0, -0.06), (90, 90, 0.1), "grass", 0.0)

W, H, PX, K = 28, 21, 22, 4
cam.location = Vector((0, -0.8660254, 0.5)) * 70 + Vector((0, 1.6, 0))
cam.data.clip_end = 300
cam.data.ortho_scale = W
sc.camera = cam
sc.render.resolution_x, sc.render.resolution_y = W * PX * K, H * PX * K
raw = os.path.join(bpy.app.tempdir, "university.png")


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


big = shrink(render(), 2)
big[..., 3] = 1
save(big, os.path.join(HERE, "previews", "university_options_preview.png"))
extras = [lawn] + [o for o in sc.collection.objects if o.type == "FONT"]
for o in extras:
    o.hide_render = True
d = shrink(render(), K)
for o in extras:
    o.hide_render = False
full = d[..., 3] > 0.45
rgb = np.round(np.clip((d[..., :3] / np.maximum(d[..., 3:], 1e-6) - 0.5) * 1.12 + 0.52, 0, 1) * 15) / 15
q = np.pad(full, 1)
edge = (q[:-2, 1:-1] | q[2:, 1:-1] | q[1:-1, :-2] | q[1:-1, 2:]) & ~full
pic = np.ones((*full.shape, 4), np.float32)
pic[..., :3] = (0.36, 0.45, 0.27)
pic[full, :3] = rgb[full]
pic[edge, :3] = (0.07, 0.08, 0.11)
save(np.repeat(np.repeat(pic, 2, 0), 2, 1), os.path.join(HERE, "previews", "university_options_pixels.png"))

for screen in bpy.data.screens:   # open looking through the camera, with materials showing
    for area in screen.areas:
        if area.type == "VIEW_3D":
            area.spaces[0].region_3d.view_perspective = "CAMERA"
            area.spaces[0].shading.type = "RENDERED"
            area.spaces[0].overlay.show_overlays = False
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "models", "university_options.blend"))
print("university options done")
