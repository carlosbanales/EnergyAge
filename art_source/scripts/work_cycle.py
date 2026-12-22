# Renders the worker's work animations: swinging an axe (chopping trees) and a hammer (building),
# and scooping water with a bucket.
#   blender -b --factory-startup --python art_source/scripts/work_cycle.py
# Writes game/assets/units/human_chop.png, human_hammer.png and human_bucket.png.
# UNIT=engineer in front of the command makes engineer_hammer.png instead (engineers only build).
# Set ONLY=axe, hammer or bucket in front of the command to render just that sheet.
# Sheet layout: 8 columns (animation frames) x 8 rows of directions (S, SE, E, NE, N, NW, W, SW),
# frames are 96x96 (bigger than the 64x64 walk frames so the raised tool is not cut off).
# Ground point in a frame: (48, 69).
import bpy, math, os, numpy as np
from mathutils import Matrix, Vector

PROJECT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
UNIT = os.environ.get("UNIT", "human")
with bpy.data.libraries.load(os.path.join(PROJECT, "art_source", "models", UNIT + ".blend"), link=False) as (src, dst):
    dst.scenes = [UNIT.capitalize() + "_Sprite"]
sc = dst.scenes[0]
bpy.context.window.scene = sc
objs = {o.name.split(".")[0]: o for o in sc.collection.objects}
root = objs[UNIT.capitalize() + "_Root"]
for n, o in objs.items():
    if n.startswith("Blueprint"):
        o.hide_render = True   # put down while hammering
bpy.context.view_layer.update()
base = {n: o.matrix_basis.copy() for n, o in objs.items() if o.parent == root}
followers = {}   # body part -> clothes and gear that move with it (see engineer.py)
for n in base:
    if "follow" in objs[n]:
        followers.setdefault(objs[n]["follow"], []).append(n)

CELL = 96
RENDER = 768
cam = next(o for o in sc.collection.objects if o.type == "CAMERA")
cam.data.ortho_scale *= 1.5            # same pixel size as the 64px sprites, just a wider view
sc.render.resolution_x = sc.render.resolution_y = RENDER
tmp = os.path.join(bpy.app.tempdir, "work_frame.png")
sc.render.filepath = tmp


def turn(pivot, angle):
    p = Vector(pivot)
    return Matrix.Translation(p) @ Matrix.Rotation(angle, 4, "X") @ Matrix.Translation(-p)


def material(name, color, rough=0.6, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


WOOD = material("W_Handle", (0.34, 0.20, 0.08), 0.85)
STEEL = material("W_Steel", (0.62, 0.66, 0.72), 0.3, 0.6)
DARK = material("W_DarkSteel", (0.22, 0.24, 0.28), 0.4, 0.6)


def box(name, center, dim, mat):
    x, y, z = (d / 2 for d in dim)
    verts = [(sx * x, sy * y, sz * z) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    o = bpy.data.objects.new(name, mesh)
    o.location = center
    o.parent = root
    o.data.materials.append(mat)
    mod = o.modifiers.new("Bevel", "BEVEL")
    mod.width = 0.02
    mod.segments = 2
    sc.collection.objects.link(o)
    return o


STEEL_LIGHT = material("W_Bucket", (0.60, 0.64, 0.68), 0.45, 0.2)
WATER = material("W_Water", (0.10, 0.55, 0.95), 0.2)


# An open bucket: a cone that is wider at the top, with a floor. z is the height of its bottom.
def bucket_shell(name, x, y, z, r_low, r_high, height, mat, solid=False, sides=16):
    verts, faces = [], []
    floor = height if solid else 0.03   # solid = filled to the brim (used for the water)
    for radius, h in ((r_low, 0.0), (r_high, height), (r_high - 0.03, height), (r_low - 0.03, floor)):
        for i in range(sides):
            a = 2 * math.pi * i / sides
            verts.append((radius * math.cos(a), radius * math.sin(a), h))
    for ring in range(3):
        for i in range(sides):
            j = (i + 1) % sides
            faces.append((ring * sides + i, ring * sides + j, (ring + 1) * sides + j, (ring + 1) * sides + i))
    faces.append(tuple(reversed(range(sides))))
    faces.append(tuple(range(3 * sides, 4 * sides)))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    o = bpy.data.objects.new(name, mesh)
    o.location = (x, y, z)
    o.parent = root
    o.data.materials.append(mat)
    sc.collection.objects.link(o)
    return o


HAND = Vector((-0.37, 0.0, 0.99))          # right hand when the arm hangs
SHOULDER = (-0.37, 0, 1.6)
ELBOW = (-0.37, 0, 1.32)


def make_tool(kind):
    for o in [o for o in sc.collection.objects if o.name.startswith("Tool_")]:
        bpy.data.objects.remove(o, do_unlink=True)
    parts = []
    hx, hy = HAND.x, HAND.y
    if kind == "axe":
        parts.append(box("Tool_Handle", (hx, hy, 1.32), (0.08, 0.08, 0.86), WOOD))
        parts.append(box("Tool_Head", (hx, hy - 0.1, 1.68), (0.07, 0.34, 0.26), STEEL))
        parts.append(box("Tool_Back", (hx, hy + 0.12, 1.68), (0.09, 0.1, 0.16), DARK))
    elif kind == "bucket":   # hangs below the hand
        low = HAND.z - 0.60
        parts.append(bucket_shell("Tool_Bucket", hx, hy, low, 0.16, 0.23, 0.38, STEEL_LIGHT))
        parts.append(bucket_shell("Tool_Water", hx, hy, low + 0.30, 0.19, 0.235, 0.09, WATER, solid=True))
        for side in (-1, 1):   # the wire handle, up to the hand
            wire = box("Tool_Wire", (hx + side * 0.11, hy, HAND.z - 0.11), (0.04, 0.04, 0.32), DARK)
            wire.rotation_euler = (0, side * math.radians(-45), 0)
            parts.append(wire)
    else:
        parts.append(box("Tool_Handle", (hx, hy, 1.2), (0.08, 0.08, 0.62), WOOD))
        parts.append(box("Tool_Head", (hx, hy, 1.56), (0.16, 0.34, 0.17), DARK))
        parts.append(box("Tool_Face", (hx, hy - 0.2, 1.56), (0.17, 0.06, 0.19), STEEL))
    bpy.context.view_layer.update()
    return [(p, p.matrix_basis.copy()) for p in parts]


def apply(name, m):
    for n in [name] + followers.get(name, []):
        if n in base:
            objs[n].matrix_basis = m @ base[n]


# s runs 0 (tool raised) to 1 (tool strikes)
SWING = [0.0, 0.12, 0.55, 1.0, 1.0, 0.7, 0.35, 0.12]
UP, DOWN = math.radians(-120), math.radians(-55)           # upper arm angle
TOOL_UP, TOOL_DOWN = math.radians(-25), math.radians(125)  # angle of the tool itself
LEAN = math.radians(9)


def pose(frame, tool_parts):
    s = SWING[frame]
    for n, m in base.items():
        objs[n].matrix_basis = m
    arm = turn(SHOULDER, UP + (DOWN - UP) * s)
    bend = arm @ turn(ELBOW, math.radians(-30) * (1.0 - s * 0.5))
    apply("UpperArm_R", arm)
    apply("Forearm_R", bend)
    apply("Hand_R", bend)
    # the other arm swings the opposite way for balance
    off = turn((0.37, 0, 1.6), math.radians(-10) - math.radians(30) * s)
    for n in ("UpperArm_L", "Forearm_L", "Hand_L"):
        apply(n, off)
    hand_now = bend @ HAND
    psi = TOOL_UP + (TOOL_DOWN - TOOL_UP) * s
    m = Matrix.Translation(hand_now) @ Matrix.Rotation(psi, 4, "X") @ Matrix.Translation(-HAND)
    for part, b in tool_parts:
        part.matrix_basis = m @ b
    return LEAN * s


# Scooping water: b is how far down the worker bends (0 upright, 1 bucket at the water),
# tip is how much the bucket is tilted, and it is full from the bottom of the scoop on.
SCOOP = [(0.0, 0, False), (0.5, 15, False), (1.0, 60, False), (1.0, 25, True),
         (0.65, 0, True), (0.25, 0, True), (0.0, 0, True), (0.0, 0, True)]
HIP = (0, 0, 0.98)
LEGS = ("Boot", "Shin", "Knee", "Thigh", "Hips", "Belt", "Pouch")


def pose_bucket(frame, tool_parts):
    b, tip, full = SCOOP[frame]
    torso = turn(HIP, math.radians(58) * b)
    for n, m in base.items():
        objs[n].matrix_basis = m if n.startswith(LEGS) else torso @ m
    # upright: elbow bent, bucket held in front. Bent over: the arm reaches straight down and forward.
    arm = torso @ turn(SHOULDER, math.radians(-30 - 58 * b))
    fore = arm @ turn(ELBOW, math.radians(-50) * (1.0 - b))
    apply("UpperArm_R", arm)
    apply("Forearm_R", fore)
    apply("Hand_R", fore)
    off = torso @ turn((0.37, 0, 1.6), math.radians(-35) * b)   # other hand towards the knee
    for n in ("UpperArm_L", "Forearm_L", "Hand_L"):
        apply(n, off)
    m = Matrix.Translation(fore @ HAND) @ Matrix.Rotation(math.radians(tip), 4, "X") @ Matrix.Translation(-HAND)
    for part, rest in tool_parts:
        part.matrix_basis = m @ rest
        if part.name.startswith("Tool_Water"):
            part.hide_render = not full
    return 0.0


def render_sprite():
    bpy.ops.render.render(write_still=True, scene=sc.name)
    im = bpy.data.images.load(tmp, check_existing=False)
    a = np.array(im.pixels[:], dtype=np.float32).reshape(RENDER, RENDER, 4)[::-1]
    bpy.data.images.remove(im)
    pm = a.copy()
    pm[..., :3] *= a[..., 3:]
    k = RENDER // CELL
    d = pm.reshape(CELL, k, CELL, k, 4).mean(axis=(1, 3))
    al = d[..., 3]
    rgb = d[..., :3] / np.maximum(al[..., None], 1e-6)
    solid = al > 0.45
    rgb = (rgb - 0.5) * 1.12 + 0.52
    rgb = np.round(np.clip(rgb, 0, 1) * 15) / 15
    q = np.pad(solid, 1)
    edge = (q[:-2, 1:-1] | q[2:, 1:-1] | q[1:-1, :-2] | q[1:-1, 2:]) & ~solid
    s = np.zeros((CELL, CELL, 4), np.float32)
    s[solid, :3] = rgb[solid]
    s[solid, 3] = 1
    s[edge] = (0.07, 0.08, 0.11, 1)
    return s


def save(a, path):
    h, w = a.shape[:2]
    im = bpy.data.images.new("out", w, h, alpha=True)
    im.pixels.foreach_set(np.ascontiguousarray(a[::-1], dtype=np.float32).ravel())
    im.filepath_raw = path
    im.file_format = "PNG"
    im.save()
    bpy.data.images.remove(im)


for kind, name in (("axe", "human_chop.png"), ("hammer", "human_hammer.png"), ("bucket", "human_bucket.png")):
    if os.environ.get("ONLY", kind) != kind:
        continue
    if UNIT != "human":
        if kind != "hammer":
            continue
        name = name.replace("human", UNIT)
    parts = make_tool(kind)
    sheet = np.zeros((8 * CELL, 8 * CELL, 4), np.float32)
    for row in range(8):
        for col in range(8):
            lean = pose_bucket(col, parts) if kind == "bucket" else pose(col, parts)
            root.rotation_euler = (lean, 0, math.radians(45 * row))
            root.location.z = 0
            sheet[row * CELL:(row + 1) * CELL, col * CELL:(col + 1) * CELL] = render_sprite()
    save(sheet, os.path.join(PROJECT, "game", "assets", "units", name))
    # contact sheet: all 8 frames of directions S and E, on grass
    prev = np.zeros((2 * CELL, 8 * CELL, 4), np.float32)
    prev[...] = (0.36, 0.45, 0.27, 1)
    for i, row in enumerate((0, 2)):
        for col in range(8):
            s = sheet[row * CELL:(row + 1) * CELL, col * CELL:(col + 1) * CELL]
            r = prev[i * CELL:(i + 1) * CELL, col * CELL:(col + 1) * CELL]
            r[..., :3] = s[..., :3] * s[..., 3:] + r[..., :3] * (1 - s[..., 3:])
    save(np.repeat(np.repeat(prev, 2, 0), 2, 1), os.path.join(PROJECT, "art_source", "previews", name.replace(".png", "_preview.png")))
print("work cycle done")
