# Design options for the powered turret and the sensor (1 tile each): three looks for both, to pick from.
#   blender -b --factory-startup --python art_source/scripts/turret_sensor_options.py
# Output:
#   art_source/previews/turret_sensor_options_preview.png  (turrets, sensors, and all of them at game size next to game art)
#   art_source/models/turret_sensor_options.blend          (all six side by side, to look at / edit)
# No game sprites yet: those are made once a look is chosen. Blue parts become the owner's colour in the game.
import bpy, math, os
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # art_source/

# borrow the camera, lights, box() and sprite renderer from the ore script, without rendering the ores
src = open(os.path.join(HERE, "scripts", "ore_deposit.py")).read().split("os.makedirs(OUT_DIR")[0]
exec(compile(src, "ore_deposit.py", "exec"))

sc.name = "Options_Sprite"
MAT.update({
    "base": material("T_Base", (0.05, 0.06, 0.08), 0.7),
    "metal": material("T_Metal", (0.30, 0.34, 0.42), 0.45),
    "light": material("T_Light", (0.50, 0.55, 0.64), 0.4),
    "blue": material("T_Blue", (0.02, 0.14, 0.75), 0.45),
    "orange": material("T_Orange", (0.90, 0.30, 0.01), 0.5),
    "glow": material("T_Glow", (0.02, 0.60, 0.85), 0.3),
    "red": material("T_Red", (0.85, 0.05, 0.04), 0.4),
})
for name, color, power in (("glow", (0.03, 0.75, 1.0, 1), 0.9), ("red", (1.0, 0.08, 0.05, 1), 0.7)):
    bsdf = next(n for n in MAT[name].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Emission Color"].default_value = color
    bsdf.inputs["Emission Strength"].default_value = power

UP = Matrix.Identity(4)
FRONT = Vector((-1, 0, 0))   # shows as "towards the lower left" once the model is turned to the isometric angle


# A round shape: profile is a list of (radius, height), spun around its axis.
def spin(profile, mat, at=(0, 0, 0), turn=UP, ox=0.0, n=24, caps=True):
    verts, faces = [], []
    for r, z in profile:
        verts += [(r * math.cos(i * math.tau / n), r * math.sin(i * math.tau / n), z) for i in range(n)]
    for k in range(len(profile) - 1):
        faces += [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i) for i in range(n)]
    if caps:
        faces += [tuple(range(n - 1, -1, -1)), tuple(range((len(profile) - 1) * n, len(profile) * n))]
    mesh = bpy.data.meshes.new("Round")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    o = bpy.data.objects.new("Round", mesh)
    o.parent = root
    o.matrix_basis = Matrix.Translation(Vector(at) + Vector((ox, 0, 0))) @ turn
    o.data.materials.append(MAT[mat])
    sc.collection.objects.link(o)
    return o


def ball(r, mat, at, ox):
    steps = [(-90 + 180 * i / 10) for i in range(11)]
    spin([(max(0.001, r * math.cos(math.radians(a))), r * math.sin(math.radians(a))) for a in steps], mat, at, UP, ox)


def ring(r, thick, mat, at, turn, ox):
    t = thick / 2
    spin([(r - thick, -t), (r, -t), (r, t), (r - thick, t), (r - thick, -t)], mat, at, turn, ox, caps=False)


def aim(direction):   # turns "up" towards a direction
    return Vector((0, 0, 1)).rotation_difference(Vector(direction).normalized()).to_matrix().to_4x4()


def rod(a, b, r, mat, ox):
    a, b = Vector(a), Vector(b)
    spin([(r, 0), (r, (b - a).length)], mat, a, aim(b - a), ox, 12)


def floor(ox, size=1.7):
    box("Floor", (0, 0, 0.08), (size, size, 0.16), "base", 0.05, 0, ox)
    box("Plate", (0, 0, 0.2), (size * 0.8, size * 0.8, 0.12), "metal", 0.04, 0, ox)


def tesla(ox):   # A: a coil that zaps with lightning. Shoots all around, so it never has to turn
    floor(ox)
    spin([(0.56, 0.0), (0.42, 0.34)], "blue", (0, 0, 0.26), UP, ox)
    spin([(0.24, 0), (0.18, 1.35)], "base", (0, 0, 0.55), UP, ox)
    for i in range(4):
        r = 0.42 - i * 0.05
        spin([(r - 0.06, 0), (r, 0.05), (r, 0.12), (r - 0.06, 0.17)], "orange" if i % 2 == 0 else "glow", (0, 0, 0.68 + i * 0.27), UP, ox)
    spin([(0.2, 0), (0.42, 0.08), (0.42, 0.16), (0.2, 0.24)], "light", (0, 0, 1.78), UP, ox)
    ball(0.27, "glow", (0, 0, 2.17), ox)
    for x, y in ((-0.6, -0.6), (0.6, -0.6), (-0.6, 0.6), (0.6, 0.6)):
        spin([(0.09, 0), (0.09, 0.3)], "metal", (x, y, 0.2), UP, ox, 10)
        ball(0.1, "glow", (x, y, 0.55), ox)


def cannon(ox):   # B: twin guns on a turning head, like the tank
    floor(ox)
    spin([(0.6, 0), (0.52, 0.28)], "metal", (0, 0, 0.26), UP, ox)
    ring(0.6, 0.1, "glow", (0, 0, 0.6), UP, ox)
    spin([(0.4, 0), (0.4, 0.14)], "base", (0, 0, 0.54), UP, ox)
    box("Head", (0.08, 0, 1.0), (0.9, 0.82, 0.62), "blue", 0.14, 0, ox)
    box("Hatch", (0.12, 0, 1.35), (0.5, 0.46, 0.14), "light", 0.05, 0, ox)
    box("Battery", (0.6, 0, 1.0), (0.24, 0.6, 0.42), "orange", 0.05, 0, ox)
    for y in (-0.22, 0.22):
        rod((-0.3, y, 1.02), (-1.2, y, 1.02), 0.1, "light", ox)
        rod((-0.95, y, 1.02), (-1.27, y, 1.02), 0.135, "base", ox)
        rod((-1.2, y, 1.02), (-1.29, y, 1.02), 0.075, "glow", ox)
    ball(0.09, "red", (0.25, 0, 1.5), ox)


def laser(ox):   # C: a lens held in a fork, that shoots a beam
    floor(ox)
    spin([(0.55, 0), (0.42, 0.22), (0.36, 0.45)], "metal", (0, 0, 0.26), UP, ox)
    ring(0.5, 0.08, "glow", (0, 0, 0.5), UP, ox)
    box("Yoke", (0, 0, 0.8), (0.4, 1.1, 0.18), "blue", 0.05, 0, ox)
    for y in (-0.5, 0.5):
        box("Arm", (0, y, 1.2), (0.32, 0.16, 0.8), "blue", 0.05, 0, ox)
    turn = aim(FRONT + Vector((0, 0, 0.12)))
    at = Vector((0, 0, 1.4))
    spin([(0.2, -0.62), (0.34, -0.5), (0.36, 0.2), (0.3, 0.38)], "light", at, turn, ox)
    spin([(0.375, -0.12), (0.375, 0.04)], "orange", at, turn, ox)
    spin([(0.27, 0.36), (0.24, 0.44), (0.1, 0.5)], "glow", at, turn, ox)
    for k in range(3):
        a = math.radians(90 + 120 * k)
        side = turn @ Vector((math.cos(a) * 0.3, math.sin(a) * 0.3, 0.3))
        rod(at + side, at + turn @ Vector((math.cos(a) * 0.12, math.sin(a) * 0.12, 0.85)), 0.045, "base", ox)
    ball(0.09, "glow", at + turn @ Vector((0, 0, 0.85)), ox)


def radar(ox):   # A: a dish that turns around and around
    floor(ox, 1.4)
    spin([(0.4, 0), (0.3, 0.3)], "blue", (0, 0, 0.26), UP, ox)
    spin([(0.11, 0), (0.09, 0.85)], "metal", (0, 0, 0.5), UP, ox)
    turn = aim(FRONT + Vector((0, 0, 0.55)))
    at = Vector((0, 0, 1.4))
    curve = [(0.06, 0.0), (0.3, 0.05), (0.5, 0.15), (0.66, 0.3)]
    spin(curve + [(0.62, 0.32), (0.47, 0.19), (0.28, 0.1), (0.02, 0.06)], "light", at, turn, ox)
    spin([(0.66, 0.26), (0.71, 0.27), (0.71, 0.36), (0.6, 0.36), (0.6, 0.3)], "blue", at, turn, ox, caps=False)
    ring(0.36, 0.06, "glow", at + turn @ Vector((0, 0, 0.13)), turn, ox)
    rod(at, at + turn @ Vector((0, 0, 0.55)), 0.04, "base", ox)
    ball(0.11, "red", at + turn @ Vector((0, 0, 0.58)), ox)
    box("Motor", (0.12, 0, 1.3), (0.3, 0.26, 0.26), "orange", 0.05, 0, ox)


def eye(ox):   # B: a round eye on three legs, watching
    for k in range(3):
        a = math.radians(45 + 60 + 120 * k)
        foot = (math.cos(a) * 0.72, math.sin(a) * 0.72, 0.08)
        rod(foot, (math.cos(a) * 0.12, math.sin(a) * 0.12, 0.95), 0.075, "metal", ox)
        spin([(0.17, 0), (0.12, 0.12)], "orange", (foot[0], foot[1], 0), UP, ox, 12)
    spin([(0.2, 0), (0.28, 0.2)], "base", (0, 0, 0.82), UP, ox)
    at = Vector((0, 0, 1.38))
    ball(0.46, "light", at, ox)
    spin([(0.475, -0.06), (0.475, 0.06)], "blue", at, UP, ox)
    turn = aim(Vector((-1, -0.55, 0.1)))
    spin([(0.33, 0.3), (0.33, 0.42), (0.27, 0.46)], "base", at, turn, ox)
    spin([(0.25, 0.4), (0.22, 0.48), (0.1, 0.52)], "glow", at, turn, ox)
    spin([(0.09, 0.5), (0.05, 0.56)], "base", at, turn, ox, 12)
    rod((0, 0, 1.8), (0, 0, 2.1), 0.03, "base", ox)
    ball(0.08, "red", (0, 0, 2.12), ox)


def beacon(ox):   # C: a slim mast with rings that light up when something comes near
    floor(ox, 1.3)
    spin([(0.36, 0), (0.24, 0.3)], "blue", (0, 0, 0.26), UP, ox)
    spin([(0.13, 0), (0.1, 1.45)], "metal", (0, 0, 0.5), UP, ox)
    for i, r in enumerate((0.3, 0.42, 0.54)):   # wider towards the top, like a signal spreading out
        ring(r, 0.08, "glow" if i != 1 else "light", (0, 0, 0.91 + i * 0.34), UP, ox)
        for k in range(3):
            a = k * math.tau / 3 + 0.4
            rod((0, 0, 0.91 + i * 0.34), (math.cos(a) * (r - 0.05), math.sin(a) * (r - 0.05), 0.91 + i * 0.34), 0.03, "base", ox)
    spin([(0.18, 0), (0.18, 0.1), (0.04, 0.24)], "orange", (0, 0, 1.92), UP, ox)
    ball(0.09, "red", (0, 0, 2.2), ox)


TURRETS = [("A  Tesla coil", tesla), ("B  Twin cannon", cannon), ("C  Laser", laser)]
SENSORS = [("A  Radar dish", radar), ("B  Watching eye", eye), ("C  Ring beacon", beacon)]

tmp = os.path.join(bpy.app.tempdir, "option_frame.png")
sprites = []
for _, build in TURRETS + SENSORS:
    clear()
    root.scale = (0.75, 0.75, 0.75)
    root.rotation_euler.z = math.radians(45)
    build(0.0)
    bpy.context.view_layer.update()
    sprites.append(render_sprite(tmp))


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


# turrets on top, sensors in the middle (6x), and everything at 2x with a worker, repeater, charger and tank
sheet = np.zeros((SIZE * 14, SIZE * 20, 4), np.float32)
sheet[...] = (0.36, 0.45, 0.27, 1)
for i, s in enumerate(sprites):
    paste(sheet, s, SIZE + i % 3 * SIZE * 6, i // 3 * SIZE * 6, 6)
others = [load("units", "human_64.png"), load("buildings", "repeater_64.png"), load("buildings", "charger_64.png")]
for i, s in enumerate(sprites + others):
    paste(sheet, s, SIZE + i * SIZE * 2, SIZE * 12, 2)
save(sheet, os.path.join(HERE, "previews", "turret_sensor_options_preview.png"))


def label(text, x, y):
    curve = bpy.data.curves.new("Label", "FONT")
    curve.body, curve.size, curve.align_x = text, 0.36, "CENTER"
    o = bpy.data.objects.new("Label " + text, curve)
    o.location, o.rotation_euler = (x, y, 0.05), (math.radians(60), 0, 0)
    sc.collection.objects.link(o)


# the file to look at: every option turned the way the game shows it, with its name in front
clear()
root.scale = (1, 1, 1)
root.rotation_euler.z = 0
for i, (name, build) in enumerate(TURRETS + SENSORS):
    old = set(root.children)
    build(0.0)
    group = bpy.data.objects.new(name, None)
    group.rotation_euler.z = math.radians(45)
    group.location = ((i % 3 - 1) * 4.0, 3.0 - i // 3 * 6.4, 0)
    sc.collection.objects.link(group)
    for o in [o for o in root.children if o not in old]:
        o.parent = group
    label(("Turret " if i < 3 else "Sensor ") + name, group.location.x, group.location.y - 2.0)
for m in MAT.values():  # show the colours in Blender's solid viewport too
    m.diffuse_color = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value
cam = sc.camera
cam.location = Vector((0, -0.8660254, 0.5)) * 40 + Vector((0, -0.2, 0.6))
cam.data.clip_end = 200
cam.data.ortho_scale = 14.5
MAT["grass"] = material("T_Grass", (0.10, 0.17, 0.05), 0.95)
lawn = box("Lawn", (0, 0, -0.06), (60, 60, 0.1), "grass", 0.0)
sc.render.resolution_x, sc.render.resolution_y = 1280, 960
for screen in bpy.data.screens:   # open looking through the camera, with materials showing
    for area in screen.areas:
        if area.type == "VIEW_3D":
            area.spaces[0].region_3d.view_perspective = "CAMERA"
            area.spaces[0].shading.type = "RENDERED"
            area.spaces[0].overlay.show_overlays = False
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "models", "turret_sensor_options.blend"))
if os.environ.get("LOOK"):   # a picture of what the file looks like when opened
    sc.render.filepath = os.environ["LOOK"]
    bpy.ops.render.render(write_still=True, scene=sc.name)
print("turret and sensor options done")
