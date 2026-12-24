# Game sprites for the wiring parts: laser turret (option C), radar sensor (option A), switch, lamp and gates.
#   blender -b --factory-startup --python art_source/scripts/logic_parts.py
# Output, all in game/assets/buildings/ with 64 px frames and ground point (32, 53):
#   turret_base_64.png, turret_head_sheet.png   the head has 16 directions, counted like the tank turret (0 = towards the camera)
#   sensor_base_64.png, sensor_head_sheet.png   the same for the radar dish
#   turret_64.png, sensor_64.png                whole ones, for the build menu
#   switch_sheet.png, lamp_sheet.png            2 frames: off, on
#   and_, or_, xor_, not_gate_sheet.png         8 frames: output towards +x, +y, -x, -y (map directions), first off, then on
#   signal_wire_64.png, wire_crossing_64.png, circuit_board_64.png    menu pictures of the wires
#   art_source/previews/logic_parts_preview.png  everything, enlarged
#   art_source/models/logic_parts.blend          the models side by side
import bpy, math, os
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # art_source/
# borrow the materials, shapes and the chosen designs
src = open(os.path.join(HERE, "scripts", "turret_sensor_options.py")).read().split("TURRETS = [")[0]
exec(compile(src, "turret_sensor_options.py", "exec"))
OUT = os.path.join(PROJECT, "game", "assets", "buildings")
MAT["green"] = material("T_Green", (0.05, 0.50, 0.12), 0.5)
MAT["purple"] = material("T_Purple", (0.38, 0.08, 0.70), 0.5)
MAT["pink"] = material("T_Pink", (0.80, 0.10, 0.22), 0.5)
MAT["glass"] = material("T_Glass", (0.16, 0.17, 0.20), 0.2)
MAT["lit"] = material("T_Lit", (1.0, 0.62, 0.06), 0.3)
lit = next(n for n in MAT["lit"].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
lit.inputs["Emission Color"].default_value = (1.0, 0.65, 0.1, 1)
lit.inputs["Emission Strength"].default_value = 0.9
MAT["dark"] = material("T_Dark", (0.03, 0.09, 0.12), 0.5)
tmp = os.path.join(bpy.app.tempdir, "logic_frame.png")


def switch(ox, on=False):
    floor(ox, 1.2)
    box("Block", (0, 0, 0.42), (0.7, 0.7, 0.36), "blue", 0.06, 0, ox)
    box("Slot", (0, 0, 0.62), (0.56, 0.24, 0.06), "base", 0.01, 0, ox)
    tip = (0.42 if on else -0.42, 0, 1.25)
    rod((0, 0, 0.6), tip, 0.06, "light", ox)
    ball(0.17, "glow" if on else "red", tip, ox)


# Every gate has the shape of its symbol: AND is a D, OR a shield, XOR a shield with an extra line behind it, NOT a triangle.
# The arrow is the way out. The lamp on top shows if it is on.
def slab(outline, mat, low, high, size, ox):
    k = len(outline)
    verts = [(x * size - (1 - size) * 0.12, y * size, z) for z in (low, high) for x, y in outline]
    faces = [tuple(range(k - 1, -1, -1)), tuple(range(k, 2 * k))] + [(i, (i + 1) % k, (i + 1) % k + k, i + k) for i in range(k)]
    mesh = bpy.data.meshes.new("Slab")
    mesh.from_pydata(verts, [], faces)
    o = bpy.data.objects.new("Slab", mesh)
    o.location, o.parent = (ox, 0, 0), root
    o.data.materials.append(MAT[mat])
    sc.collection.objects.link(o)


def shield():
    side = [(-0.55 + 0.95 * t, 0.55 * (1 - t ** 2.2)) for t in np.linspace(0, 1, 9)]
    back = [(-0.55 + 0.2 * (1 - (y / 0.55) ** 2), y) for y in np.linspace(-0.55, 0.55, 9)[1:-1]]
    return [(x, -y) for x, y in side] + [(x, y) for x, y in side[::-1]][1:] + back[::-1]


def gate(kind, ox, on=False):
    floor(ox, 1.6)
    top = {"and": "light", "or": "green", "xor": "purple", "not": "pink"}[kind]
    if kind == "and":
        outline = [(-0.55, -0.55)] + [(-0.2 + 0.55 * math.cos(math.radians(a)), 0.55 * math.sin(math.radians(a))) for a in np.linspace(-90, 90, 14)] + [(-0.55, 0.55)]
    elif kind == "not":
        outline = [(-0.5, -0.55), (0.3, 0.0), (-0.5, 0.55)]
        ball(0.13, "light", (0.3, 0, 0.5), ox)
    else:
        outline = shield()
    if kind == "and":
        slab(outline, "blue", 0.26, 0.5, 1.0, ox)
        slab(outline, top, 0.5, 0.56, 0.78, ox)
    else:   # a thin blue edge (the owner's colour) under a coloured body
        slab(outline, "blue", 0.26, 0.33, 1.08, ox)
        slab(outline, top, 0.33, 0.56, 1.0, ox)
    if kind == "xor":
        curve = [(-0.72 + 0.2 * (1 - (y / 0.55) ** 2), y) for y in np.linspace(-0.55, 0.55, 9)]
        slab(curve + [(x + 0.1, y) for x, y in curve[::-1]], top, 0.26, 0.56, 1.0, ox)
    ins = [((-0.5, 0, 0.36), (-0.78, 0, 0.36))]
    if kind != "not":
        ins += [((-0.2, 0.45, 0.36), (-0.2, 0.78, 0.36)), ((-0.2, -0.45, 0.36), (-0.2, -0.78, 0.36))]
    for a, b in ins:
        rod(a, b, 0.09, "base", ox)
    slab([(0.36, -0.36), (0.86, 0.0), (0.36, 0.36)], "orange", 0.26, 0.5, 1.0, ox)
    ball(0.16, "glow" if on else "dark", (-0.18, 0, 0.6), ox)


def lamp(ox, on=False):
    floor(ox, 1.2)
    spin([(0.34, 0), (0.28, 0.22)], "blue", (0, 0, 0.26), UP, ox)
    spin([(0.2, 0), (0.24, 0.08), (0.2, 0.16)], "metal", (0, 0, 0.46), UP, ox)
    ball(0.42, "lit" if on else "glass", (0, 0, 0.98), ox)


def start(turn=0.0):
    clear()
    root.scale = (0.75, 0.75, 0.75)
    root.rotation_euler.z = math.radians(45 + turn)   # isometric angle, like the other buildings


def shoot():
    bpy.context.view_layer.update()
    return render_sprite(tmp)


def sheet_of(frames, name):
    save(np.concatenate(frames, axis=1), os.path.join(OUT, name))
    return frames


shown = []


# A part that stands still and a part that turns, the first `still` pieces are the part that stands still.
def turning(build, still, name):
    start()
    MADE.clear()
    build(0.0)
    pieces = list(MADE)
    whole = shoot()
    save(whole, os.path.join(OUT, name + "_64.png"))
    for o in pieces[still:]:
        o.hide_render = True
    base = shoot()
    save(base, os.path.join(OUT, name + "_base_64.png"))
    for i, o in enumerate(pieces):
        o.hide_render = i < still
    frames = []
    for k in range(16):
        root.rotation_euler.z = math.radians(90 + k * 22.5)
        frames.append(shoot())
    sheet_of(frames, name + "_head_sheet.png")
    shown.append([whole, base] + frames[::2])


MADE = []   # the pieces in the order they were made
_spin, _box = spin, box


def spin(*args, **kw):
    o = _spin(*args, **kw)
    MADE.append(o)
    return o


def box(*args, **kw):
    o = _box(*args, **kw)
    MADE.append(o)
    return o


turning(laser, 4, "turret")   # floor, plate, foot, glowing ring
turning(radar, 4, "sensor")   # floor, plate, foot, post

for name, build in (("switch", switch), ("lamp", lamp)):
    row = []
    for on in (False, True):
        start()
        build(0.0, on)
        row.append(shoot())
    shown.append(sheet_of(row, name + "_sheet.png"))
for kind in ("and", "or", "xor", "not"):
    row = []
    for on in (False, True):
        for k in range(4):
            start(k * 90)
            gate(kind, 0.0, on)
            row.append(shoot())
    shown.append(sheet_of(row, kind + "_gate_sheet.png"))

# the signal wire itself is drawn by the game (logic.gd), so it only needs a picture for its button
icon = np.zeros((SIZE, SIZE, 4), np.float32)
for x in range(8, 56):
    y = 44 - (x - 8) // 2
    icon[y - 3:y + 4, x] = (0.07, 0.08, 0.11, 1)
    icon[y - 1:y + 2, x] = (1.0, 0.82, 0.29, 1)
save(icon, os.path.join(OUT, "signal_wire_64.png"))
flat = icon[:, ::-1].copy()   # the crossing: one wire over another
for x in range(8, 56):
    y = 44 - (x - 8) // 2
    flat[y - 5:y + 6, x] = (0.07, 0.08, 0.11, 1)
    flat[y - 1:y + 2, x] = (1.0, 0.82, 0.29, 1)
save(flat, os.path.join(OUT, "wire_crossing_64.png"))
flat = np.zeros((SIZE, SIZE, 4), np.float32)   # a tile of circuit board, seen like the ground
for y in range(SIZE):
    for x in range(SIZE):
        d = abs(x - 31.5) / 26 + abs(y - 40) / 13
        if d <= 1:
            flat[y, x] = (0.79, 0.64, 0.29, 1) if d > 0.86 else (0.08, 0.44, 0.36, 1)
for x in range(22, 43):
    flat[40 - (x - 32) // 2, x] = (1.0, 0.82, 0.29, 1)
save(flat, os.path.join(OUT, "circuit_board_64.png"))

sheet = np.zeros((SIZE * len(shown), SIZE * 10, 4), np.float32)
sheet[...] = (0.36, 0.45, 0.27, 1)
for y, frames in enumerate(shown):
    for x, s in enumerate(frames):
        r = sheet[y * SIZE:(y + 1) * SIZE, x * SIZE:(x + 1) * SIZE]
        r[..., :3] = s[..., :3] * s[..., 3:] + r[..., :3] * (1 - s[..., 3:])
save(np.repeat(np.repeat(sheet, 2, 0), 2, 1), os.path.join(HERE, "previews", "logic_parts_preview.png"))

clear()
root.scale = (1, 1, 1)
root.rotation_euler.z = 0
for i, build in enumerate((laser, radar, switch, lamp, *(lambda ox, k=k: gate(k, ox) for k in ("and", "or", "xor", "not")))):
    build(i * 3.0)
for m in MAT.values():
    m.diffuse_color = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "models", "logic_parts.blend"))
print("logic parts done")
