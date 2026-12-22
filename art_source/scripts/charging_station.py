# Robot charging station (1 tile). Three looks were tried; C (covered dock) was chosen.
#   blender -b --factory-startup --python art_source/scripts/charging_station.py
# Output:
#   game/assets/buildings/charger_64.png              (option C, 64x64, ground point (32, 53))
#   art_source/previews/charging_station_preview.png  (top: A, B, C enlarged; bottom: game size next to game art)
#   art_source/models/charging_station.blend                 (all three side by side, to look at / edit)
import bpy, math, os
import numpy as np

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # art_source/

# borrow the camera, lights, box() and sprite renderer from the ore script, without rendering the ores
src = open(os.path.join(HERE, "scripts", "ore_deposit.py")).read().split("os.makedirs(OUT_DIR")[0]
exec(compile(src, "ore_deposit.py", "exec"))

sc.name = "Charger_Sprite"
MAT.update({
    "base": material("C_Base", (0.12, 0.13, 0.16), 0.7),
    "metal": material("C_Metal", (0.36, 0.39, 0.44), 0.4),
    "white": material("C_White", (0.42, 0.46, 0.52), 0.4),
    "yellow": material("C_Yellow", (0.70, 0.36, 0.01), 0.5),
    "glow": material("C_Glow", (0.02, 0.55, 0.85), 0.3),
})
glow = next(n for n in MAT["glow"].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
glow.inputs["Emission Color"].default_value = (0.02, 0.6, 0.9, 1)
glow.inputs["Emission Strength"].default_value = 0.6


def mesh_object(name, verts, faces, mat, loc):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    o = bpy.data.objects.new(name, mesh)
    o.location, o.parent = loc, root
    o.data.materials.append(MAT[mat])
    sc.collection.objects.link(o)
    return o


def disc(x, y, z, r, h, mat, ox, n=20):
    ring = [(r * math.cos(i * math.tau / n), r * math.sin(i * math.tau / n)) for i in range(n)]
    verts = [(a, b, 0) for a, b in ring] + [(a, b, h) for a, b in ring]
    faces = [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    faces += [tuple(range(n, 2 * n)), tuple(range(n - 1, -1, -1))]
    mesh_object("Disc", verts, faces, mat, (x + ox, y, z))


def bolt(x, y, z, s, mat, ox):
    # lightning bolt sign, facing the camera side (-y)
    pts = [(0.15, 1.0), (-0.45, -0.1), (-0.05, -0.1), (-0.2, -1.0), (0.45, 0.15), (0.05, 0.15), (0.4, 1.0)]
    n = len(pts)
    verts = [(a * s, d, b * s) for d in (-0.05, 0.05) for a, b in pts]
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    faces += [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    mesh_object("Bolt", verts, faces, mat, (x + ox, y, z))


def pad(x, y, z, r, ox):  # round charging plate with a glowing ring
    disc(x, y, z, r, 0.1, "metal", ox)
    disc(x, y, z + 0.1, r * 0.78, 0.04, "glow", ox)
    disc(x, y, z + 0.14, r * 0.55, 0.04, "base", ox)


def build(variant, ox=0.0):
    if variant == 1:  # A: landing pad with a pylon at the back
        box("Floor", (0, 0, 0.08), (1.8, 1.8, 0.16), "base", 0.05, 0, ox)
        pad(-0.15, -0.2, 0.16, 0.68, ox)
        box("Pylon", (0.55, 0.55, 0.85), (0.34, 0.34, 1.45), "white", 0.07, 0, ox)
        box("Cap", (0.55, 0.55, 1.65), (0.46, 0.46, 0.18), "yellow", 0.05, 0, ox)
        bolt(0.55, 0.34, 1.0, 0.36, "yellow", ox)
    elif variant == 2:  # B: charging post with cable and plug, like a car charger
        box("Floor", (0, 0, 0.1), (1.6, 1.3, 0.2), "base", 0.06, 0, ox)
        box("Post", (-0.1, 0.1, 0.95), (0.8, 0.55, 1.5), "white", 0.14, 0, ox)
        box("Top", (-0.1, 0.1, 1.8), (0.9, 0.65, 0.22), "yellow", 0.08, 0, ox)
        box("Screen", (-0.1, -0.2, 1.35), (0.55, 0.08, 0.34), "glow", 0.02, 0, ox)
        bolt(-0.1, -0.24, 0.72, 0.34, "yellow", ox)
        box("Cable_A", (0.45, -0.05, 1.2), (0.3, 0.12, 0.12), "base", 0.04, 0, ox)
        box("Cable_B", (0.6, -0.05, 0.75), (0.12, 0.12, 0.95), "base", 0.04, 0, ox)
        box("Plug", (0.6, -0.3, 0.33), (0.24, 0.55, 0.2), "yellow", 0.05, 0, ox)
    else:  # C: covered dock, the robot parks under the roof
        box("Floor", (0, 0, 0.08), (1.8, 1.7, 0.16), "base", 0.05, 0, ox)
        pad(0, -0.2, 0.16, 0.6, ox)
        box("Back", (0, 0.68, 0.75), (1.7, 0.22, 1.2), "metal", 0.05, 0, ox)
        for x in (-0.72, 0.72):
            box("Side", (x, 0.4, 0.75), (0.24, 0.6, 1.2), "white", 0.06, 0, ox)
        box("Roof", (0, 0.35, 1.45), (1.9, 0.95, 0.22), "yellow", 0.07, 0, ox)
        box("Strip", (0, -0.14, 1.45), (1.5, 0.06, 0.09), "glow", 0.01, 0, ox)
        bolt(0, 0.54, 0.85, 0.34, "glow", ox)


tmp = os.path.join(bpy.app.tempdir, "charger_frame.png")
sprites = []
for v in (1, 2, 3):
    clear()
    root.scale = (0.75, 0.75, 0.75)  # keeps the model inside the 64 px tile
    root.rotation_euler.z = math.radians(45)  # isometric angle, like the other buildings
    build(v)
    bpy.context.view_layer.update()
    sprites.append(render_sprite(tmp))
save(sprites[2], os.path.join(PROJECT, "game", "assets", "buildings", "charger_64.png"))  # C is the chosen look


def load(*path):  # top-down pixels of an existing game sprite
    im = bpy.data.images.load(os.path.join(PROJECT, "game", "assets", *path), check_existing=False)
    w, h = im.size
    a = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]
    bpy.data.images.remove(im)
    return a


def paste(sheet, s, x, y, zoom):
    s = np.repeat(np.repeat(s, zoom, 0), zoom, 1)
    r = sheet[y:y + s.shape[0], x:x + s.shape[1]]
    r[..., :3] = s[..., :3] * s[..., 3:] + r[..., :3] * (1 - s[..., 3:])


# top row: the three options at 6x. bottom row (2x): A B C, then repeater, robot dog, cyborg
sheet = np.zeros((SIZE * 8, SIZE * 18, 4), np.float32)
sheet[...] = (0.36, 0.45, 0.27, 1)
for i, s in enumerate(sprites):
    paste(sheet, s, i * SIZE * 6, 0, 6)
others = [load("buildings", "repeater_64.png"), load("units", "robot_dog_v2_64.png"), load("units", "cyborg_64.png")]
for i, s in enumerate(sprites + others):
    paste(sheet, s, i * SIZE * 3 + SIZE // 2, SIZE * 6, 2)
save(sheet, os.path.join(HERE, "previews", "charging_station_preview.png"))

clear()
root.scale = (1, 1, 1)
root.rotation_euler.z = 0
for v in (1, 2, 3):
    build(v, ox=(v - 1) * 3.0)
for m in MAT.values():  # show the colours in Blender's solid viewport too
    m.diffuse_color = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "models", "charging_station.blend"))
print("charger preview done")
