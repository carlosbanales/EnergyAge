# Renders walk-cycle sprite sheets from the .blend files in this folder.
# Run inside Blender with UNIT set to "cyborg", "robot_dog", "human" or "engineer":
#   UNIT="cyborg"; exec(open(r"...\art_source\scripts\walk_cycle.py").read())
# or headless on Linux (the project folder is found from this script's location):
#   UNIT=human blender -b --factory-startup --python art_source/scripts/walk_cycle.py
# Sheet layout: 9 columns (standing, then 8 walk frames), 8 rows of directions:
#   S, SE, E, NE, N, NW, W, SW (as seen on screen).
import bpy, math, os, zlib, struct, numpy as np
from mathutils import Matrix, Vector

try:
    PROJECT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
except NameError:  # run through exec() inside Blender's text editor
    PROJECT = r"C:\Users\Administrator\Documents\EnergyAge"
if "UNIT" not in globals():
    UNIT = os.environ["UNIT"]
BLEND, SCENE, ROOT = {
    "cyborg": ("cyborg.blend", "Cyborg_Sprite", "Cyborg_Root"),
    "robot_dog": ("robot_dog_v2.blend", "Dog_Sprite", "Dog_Root"),
    "human": ("human.blend", "Human_Sprite", "Human_Root"),
    "engineer": ("engineer.blend", "Engineer_Sprite", "Engineer_Root"),
}[UNIT]

with bpy.data.libraries.load(os.path.join(PROJECT, "art_source", "models", BLEND), link=False) as (src, dst):
    dst.scenes = [SCENE]
sc = dst.scenes[0]
bpy.context.window.scene = sc
objs = {o.name.split(".")[0]: o for o in sc.collection.objects}
root = objs[ROOT]
bpy.context.view_layer.update()
base = {n: o.matrix_basis.copy() for n, o in objs.items() if o.parent == root}
followers = {}   # body part -> clothes and gear that move with it (see engineer.py)
for n in base:
    if "follow" in objs[n]:
        followers.setdefault(objs[n]["follow"], []).append(n)


def turn(pivot, angle):
    """Rotation about the sideways (X) axis. Positive swings a hanging limb backwards."""
    p = Vector(pivot)
    return Matrix.Translation(p) @ Matrix.Rotation(angle, 4, "X") @ Matrix.Translation(-p)


def apply(name, m):
    for n in [name] + followers.get(name, []):
        if n in base:
            objs[n].matrix_basis = m @ base[n]


def pose_cyborg(p):
    for side, x, offset in (("R", -0.25, math.pi), ("L", 0.25, 0.0)):
        swing = -math.radians(32) * math.sin(p + offset)
        bend = math.radians(55) * max(0.0, math.cos(p + offset))
        hip = turn((x, 0, 0.93), swing)
        apply("Thigh_" + side, hip)
        apply("Knee_" + side, hip)
        knee = hip @ turn((x, 0, 0.63), bend)
        apply("Shin_" + side, knee)
        apply("Boot_" + side, knee)
    left = turn((0.55, 0, 1.52), math.radians(28) * math.sin(p))
    for n in ("UpperArm_L", "Forearm_L", "Hand_L"):
        apply(n, left)
    right = turn((-0.55, 0, 1.52), -math.radians(9) * math.sin(p))
    for n in base:
        if n == "UpperArm_R" or n.startswith("Cannon_"):
            apply(n, right)
    return ["Boot_R", "Boot_L"]


def pose_human(p):
    for side, x, offset in (("R", -0.15, math.pi), ("L", 0.15, 0.0)):
        swing = -math.radians(30) * math.sin(p + offset)
        bend = math.radians(50) * max(0.0, math.cos(p + offset))
        hip = turn((x, 0, 0.96), swing)
        apply("Thigh_" + side, hip)
        apply("Knee_" + side, hip)
        knee = hip @ turn((x, 0, 0.62), bend)
        apply("Shin_" + side, knee)
        apply("Boot_" + side, knee)
        # arms swing against the leg on the same side, with the elbow bending a little
        ax = 0.37 if side == "L" else -0.37
        arm = turn((ax, 0, 1.6), math.radians(26) * math.sin(p + offset))
        apply("UpperArm_" + side, arm)
        elbow = arm @ turn((ax, 0, 1.32), -math.radians(20) * (1.0 + math.sin(p + offset)) / 2.0)
        apply("Forearm_" + side, elbow)
        apply("Hand_" + side, elbow)
    return ["Boot_R", "Boot_L"]


def pose_dog(p):
    paws = []
    for s in (-1, 1):
        for tag, y in (("F", -0.36), ("B", 0.46)):
            # trot: diagonal legs move together
            offset = 0.0 if (tag == "F") == (s == -1) else math.pi
            swing = -math.radians(24) * math.sin(p + offset)
            bend = math.radians(45) * max(0.0, math.cos(p + offset))
            x = s * 0.39
            hip = turn((x, y, 0.72), swing)
            apply(f"Dog_Upper{tag}{s}", hip)
            knee = hip @ turn((x, y + 0.20, 0.42), bend)
            apply(f"Dog_Lower{tag}{s}", knee)
            apply(f"Dog_Paw{tag}{s}", knee)
            paws.append(f"Dog_Paw{tag}{s}")
    return paws


def lowest(names):
    bpy.context.view_layer.update()
    return min((objs[n].matrix_world @ Vector(c)).z for n in names for c in objs[n].bound_box)


pose = {"cyborg": pose_cyborg, "human": pose_human, "engineer": pose_human}.get(UNIT, pose_dog)
feet = ["Boot_R", "Boot_L"] if UNIT in ("cyborg", "human", "engineer") else [f"Dog_Paw{t}{s}" for t in "FB" for s in (-1, 1)]
root.location.z = 0
ground = lowest(feet)

sc.render.resolution_x = sc.render.resolution_y = 512
tmp = os.path.join(bpy.app.tempdir, "walk_frame.png")
sc.render.filepath = tmp


def render_sprite():
    bpy.ops.render.render(write_still=True, scene=sc.name)
    im = bpy.data.images.load(tmp, check_existing=False)
    a = np.array(im.pixels[:], dtype=np.float32).reshape(512, 512, 4)[::-1]
    bpy.data.images.remove(im)
    pm = a.copy()
    pm[..., :3] *= a[..., 3:]
    d = pm.reshape(64, 8, 64, 8, 4).mean(axis=(1, 3))
    al = d[..., 3]
    rgb = d[..., :3] / np.maximum(al[..., None], 1e-6)
    solid = al > 0.45
    rgb = (rgb - 0.5) * 1.12 + 0.52
    if UNIT not in ("cyborg", "human", "engineer"):
        lum = rgb.mean(axis=-1, keepdims=True)
        rgb = lum + (rgb - lum) * 1.15
    rgb = np.round(np.clip(rgb, 0, 1) * 15) / 15
    q = np.pad(solid, 1)
    edge = (q[:-2, 1:-1] | q[2:, 1:-1] | q[1:-1, :-2] | q[1:-1, 2:]) & ~solid
    s = np.zeros((64, 64, 4), np.float32)
    s[solid, :3] = rgb[solid]
    s[solid, 3] = 1
    s[edge] = (0.07, 0.08, 0.11, 1)
    return s


sheet = np.zeros((8 * 64, 9 * 64, 4), np.float32)
for row in range(8):
    root.rotation_euler.z = math.radians(45 * row)
    for col in range(9):
        if col == 0:  # standing
            for n, m in base.items():
                objs[n].matrix_basis = m
            root.location.z = 0
        else:
            names = pose(2 * math.pi * (col - 1) / 8)
            root.location.z = 0
            root.location.z = ground - lowest(names)  # keep a foot on the ground
        root.rotation_euler.z = math.radians(45 * row)
        sheet[row * 64:(row + 1) * 64, col * 64:(col + 1) * 64] = render_sprite()


def save(a, path):  # a is top-down
    h, w = a.shape[:2]
    im = bpy.data.images.new("out", w, h, alpha=True)
    im.pixels.foreach_set(np.ascontiguousarray(a[::-1], dtype=np.float32).ravel())
    im.filepath_raw = path
    im.file_format = "PNG"
    im.save()
    bpy.data.images.remove(im)


save(sheet, os.path.join(PROJECT, "game", "assets", "units", UNIT + "_walk.png"))
if UNIT == "engineer":   # standing, for the menus
    save(sheet[64:128, :64], os.path.join(PROJECT, "game", "assets", "units", UNIT + "_64.png"))


# animated preview (APNG): all 8 directions side by side, 4x size
def chunk(t, d):
    return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)


frames = []
for col in range(1, 9):
    f = np.zeros((64, 8 * 64, 4), np.float32)
    f[...] = (0.36, 0.45, 0.27, 1)
    for row in range(8):
        s = sheet[row * 64:(row + 1) * 64, col * 64:(col + 1) * 64]
        r = f[:, row * 64:(row + 1) * 64]
        r[..., :3] = s[..., :3] * s[..., 3:] + r[..., :3] * (1 - s[..., 3:])
    frames.append(np.repeat(np.repeat((f * 255 + 0.5).astype(np.uint8), 3, 0), 3, 1))
h, w = frames[0].shape[:2]
data = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
data += chunk(b"acTL", struct.pack(">II", len(frames), 0))
seq = 0
for i, f in enumerate(frames):
    data += chunk(b"fcTL", struct.pack(">IIIIIHHBB", seq, w, h, 0, 0, 1, 12, 0, 0))
    seq += 1
    raw = zlib.compress(b"".join(b"\x00" + line.tobytes() for line in f))
    if i == 0:
        data += chunk(b"IDAT", raw)
    else:
        data += chunk(b"fdAT", struct.pack(">I", seq) + raw)
        seq += 1
os.makedirs(os.path.join(PROJECT, "art_source", "previews"), exist_ok=True)
with open(os.path.join(PROJECT, "art_source", "previews", UNIT + "_walk_preview.png"), "wb") as fh:
    fh.write(data + chunk(b"IEND", b""))
result = {"unit": UNIT, "done": True}
