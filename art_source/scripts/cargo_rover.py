# Electric cargo rover: six wheels, glass cab, battery packs and a solar panel on the back.
#   blender -b --factory-startup --python art_source/scripts/cargo_rover.py
# Output:
#   game/assets/units/cargo_rover_64.png         (64x64 icon, ground point (32, 53))
#   game/assets/units/cargo_rover_walk.png       (9 columns: parked, then 8 driving frames; rows S SE E NE N NW W SW)
#   art_source/previews/cargo_rover_preview.png  (top: large view; bottom: 8 directions at game size, 3x)
#   art_source/models/cargo_rover.blend                 (the model, to look at / edit)
import bpy, math, os
import numpy as np
from mathutils import Matrix

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # art_source/

# borrow the camera, lights, box() and sprite renderer from the ore script, without rendering the ores
src = open(os.path.join(HERE, "scripts", "ore_deposit.py")).read().split("os.makedirs(OUT_DIR")[0]
exec(compile(src, "ore_deposit.py", "exec"))

sc.name = "Rover_Sprite"
MAT.update({
    "base": material("R_Base", (0.05, 0.055, 0.07), 0.8),
    "metal": material("R_Metal", (0.36, 0.39, 0.44), 0.4),
    "body": material("R_Body", (0.70, 0.36, 0.01), 0.5),
    "white": material("R_White", (0.55, 0.58, 0.64), 0.4),
    "glass": material("R_Glass", (0.02, 0.16, 0.30), 0.15),
    "panel": material("R_Panel", (0.015, 0.04, 0.22), 0.25),
    "glow": material("R_Glow", (0.02, 0.6, 0.9), 0.3),
})
glow = next(n for n in MAT["glow"].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
glow.inputs["Emission Color"].default_value = (0.02, 0.6, 0.9, 1)
glow.inputs["Emission Strength"].default_value = 0.8


spokes = []


def wheel(x, y, r=0.34, width=0.28, n=16):  # axle runs along y
    for name, radius, w, mat in (("Tyre", r, width, "base"), ("Hub", r * 0.45, width + 0.06, "metal")):
        ring = [(radius * math.cos(i * math.tau / n), radius * math.sin(i * math.tau / n)) for i in range(n)]
        verts = [(a, -w / 2, b) for a, b in ring] + [(a, w / 2, b) for a, b in ring]
        faces = [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
        faces += [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(verts, [], faces)
        mesh.update()
        o = bpy.data.objects.new(name, mesh)
        o.location, o.parent = (x, y, r), root
        o.data.materials.append(MAT[mat])
        sc.collection.objects.link(o)
    s = box("Spoke", (x, y * 1.29, r), (r * 0.8, 0.04, 0.07), "base", 0.01)  # shows the wheel turning
    spokes.append(s)


def build():  # the front of the rover is +x
    for x in (-0.82, -0.05, 0.8):
        for y in (-0.66, 0.66):
            wheel(x, y)
    box("Chassis", (0, 0, 0.5), (2.35, 1.05, 0.3), "metal", 0.06)
    # cab
    box("Cab", (0.72, 0, 0.98), (0.82, 1.15, 0.7), "body", 0.16)
    box("Windscreen", (1.11, 0, 1.08), (0.1, 0.9, 0.34), "glass", 0.03)
    for y in (-0.57, 0.57):
        box("Window", (0.76, y, 1.08), (0.48, 0.06, 0.32), "glass", 0.02)
    box("Cab_Roof", (0.66, 0, 1.38), (0.62, 0.95, 0.14), "white", 0.06)
    box("Beacon", (0.55, 0, 1.52), (0.18, 0.34, 0.14), "glow", 0.04)
    for y in (-0.38, 0.38):
        box("Headlight", (1.17, y, 0.72), (0.08, 0.2, 0.14), "glow", 0.02)
    box("Bumper", (1.2, 0, 0.48), (0.16, 1.2, 0.2), "base", 0.05)
    # cargo bed with battery packs
    box("Bed", (-0.5, 0, 0.73), (1.35, 1.18, 0.18), "body", 0.04)
    for y in (-0.55, 0.55):
        box("Rail", (-0.5, y, 0.93), (1.35, 0.1, 0.26), "body", 0.03)
    for x in (-0.86, -0.42):
        box("Battery", (x, 0, 1.02), (0.36, 0.8, 0.42), "white", 0.07)
        box("Charge", (x, 0, 1.25), (0.12, 0.6, 0.05), "glow", 0.01)
    # solar panel on posts, tilted to the back
    for y in (-0.5, 0.5):
        box("Post", (-0.12, y, 1.15), (0.08, 0.08, 0.7), "metal", 0.02)
    tilt = Matrix.Rotation(math.radians(-16), 4, "Y")
    for name, size, lift, mat in (("Frame", (0.95, 1.2, 0.07), 0.0, "white"), ("Cells", (0.83, 1.08, 0.04), 0.05, "panel")):
        o = box(name, (0, 0, 0), size, mat, 0.01)
        o.matrix_basis = Matrix.Translation((-0.52, 0, 1.55)) @ tilt @ Matrix.Translation((0, 0, lift))


def paste(sheet, s, x, y, zoom):
    s = np.repeat(np.repeat(s, zoom, 0), zoom, 1)
    r = sheet[y:y + s.shape[0], x:x + s.shape[1]]
    r[..., :3] = s[..., :3] * s[..., 3:] + r[..., :3] * (1 - s[..., 3:])


build()
root.scale = (0.72, 0.72, 0.72)  # keeps the model inside the 64 px frame in every direction
tmp = os.path.join(bpy.app.tempdir, "rover_frame.png")
sheet = np.zeros((SIZE * 8, SIZE * 9, 4), np.float32)
sprites = []
for row in range(8):
    root.rotation_euler.z = math.radians(45 * row - 90)  # the front is +x, so -90 faces the camera
    for col in range(9):
        for spoke in spokes:
            spoke.rotation_euler.y = math.radians(22.5 * max(col - 1, 0))  # a bar repeats every 180 degrees
        bpy.context.view_layer.update()
        frame = render_sprite(tmp)
        sheet[row * SIZE:(row + 1) * SIZE, col * SIZE:(col + 1) * SIZE] = frame
        if col == 0:
            sprites.append(frame)
for spoke in spokes:
    spoke.rotation_euler.y = 0
icon = sprites[1]  # front toward the lower right
save(sheet, os.path.join(PROJECT, "game", "assets", "units", "cargo_rover_walk.png"))
save(icon, os.path.join(PROJECT, "game", "assets", "units", "cargo_rover_64.png"))

sheet = np.zeros((SIZE * 11, SIZE * 24, 4), np.float32)
sheet[...] = (0.36, 0.45, 0.27, 1)
paste(sheet, icon, SIZE * 8, 0, 8)
for i, s in enumerate(sprites):
    paste(sheet, s, i * SIZE * 3, SIZE * 8, 3)
save(sheet, os.path.join(HERE, "previews", "cargo_rover_preview.png"))

root.scale = (1, 1, 1)
root.rotation_euler.z = 0
for m in MAT.values():  # show the colours in Blender's solid viewport too
    m.diffuse_color = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "models", "cargo_rover.blend"))
print("rover done")
