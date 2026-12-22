# Builds and renders the town center (3x3 tiles), and the 2x2 buildings workers make: storage depot,
# house and farm. The lumber and mining huts were removed from the game; their models are still in build_lumber
# and build_mine, add them to BUILDERS to render them again.
#   blender -b --factory-startup --python art_source/scripts/town_buildings.py
# Output:
#   game/assets/buildings/town_center_192.png   ground point (96, 115)
#   game/assets/buildings/depot_128.png         ground point (64, 83)
#   game/assets/buildings/house_128.png, farm_128.png   (2x2, ground point (64, 83))
#   art_source/models/town_buildings.blend             (both side by side, to look at / edit)
#   art_source/previews/town_buildings_preview.png
# Same camera and lights as the energy station (energy_station.blend); only the ortho scale grows
# with the footprint, so the pixel scale matches. Models are turned 45 degrees to sit in the tile diamond.
import bpy, math, os
import numpy as np

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # art_source/
PROJECT = os.path.dirname(HERE)
OUT_DIR = os.path.join(PROJECT, "game", "assets", "buildings")
PREVIEW = os.path.join(HERE, "previews", "town_buildings_preview.png")
BLEND = os.path.join(HERE, "models", "town_buildings.blend")
RENDER_PER_TILE = 512
PX_PER_TILE = 64

with bpy.data.libraries.load(os.path.join(HERE, "models", "energy_station.blend"), link=False) as (src, dst):
    dst.scenes = ["Station_Sprite"]
sc = dst.scenes[0]
for other in [s for s in bpy.data.scenes if s != sc]:
    bpy.data.scenes.remove(other)
sc.name = "Town_Sprite"
bpy.context.window.scene = sc
for o in list(sc.collection.objects):
    if o.type not in ("CAMERA", "LIGHT"):
        bpy.data.objects.remove(o, do_unlink=True)
cam = next(o for o in sc.collection.objects if o.type == "CAMERA")


def material(name, color, rough=0.6, metal=0.0, emit=None, strength=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit:
        bsdf.inputs["Emission Color"].default_value = (*emit, 1)
        bsdf.inputs["Emission Strength"].default_value = strength
    return m


MAT = {
    "dark": material("TC_Dark", (0.042, 0.051, 0.074), 0.5, 0.5),
    "plaza": material("TC_Plaza", (0.12, 0.14, 0.18), 0.7, 0.2),
    "armor": material("TC_Armor", (0.258, 0.309, 0.392), 0.45, 0.35),
    "team": material("TC_Team", (0.018, 0.125, 0.745), 0.5, 0.1),
    "glow": material("TC_Glow", (0.036, 0.871, 1.0), 0.5, 0.0, (0.04, 0.87, 1.0), 1.6),
    "orange": material("TC_Orange", (0.9, 0.38, 0.02), 0.5),
    "crate": material("TC_Crate", (0.42, 0.26, 0.09), 0.8),
    "crate2": material("TC_Crate2", (0.30, 0.18, 0.06), 0.8),
    "barrel": material("TC_Barrel", (0.05, 0.25, 0.65), 0.4, 0.3),
    "log": material("TC_Log", (0.20, 0.10, 0.04), 0.9),
    "logend": material("TC_LogEnd", (0.45, 0.30, 0.15), 0.9),
    "soil": material("W_Soil", (0.13, 0.07, 0.03), 0.95),
    "soil2": material("W_Soil2", (0.20, 0.11, 0.05), 0.95),
    "crop": material("W_Crop", (0.07, 0.40, 0.08), 0.7),
    "crop2": material("W_Crop2", (0.55, 0.45, 0.04), 0.7),
    "plank": material("W_Plank", (0.34, 0.20, 0.08), 0.85),
    "plank2": material("W_Plank2", (0.22, 0.12, 0.05), 0.85),
    "rock": material("W_Rock", (0.16, 0.16, 0.18), 0.85),
    "rock2": material("W_Rock2", (0.27, 0.27, 0.29), 0.85),
    "steel": material("W_Steel", (0.45, 0.48, 0.52), 0.35, 0.7),
    "ore_i": material("W_OreIron", (0.55, 0.20, 0.06), 0.5, 0.5),
    "ore_c": material("W_OreCopper", (0.12, 0.50, 0.38), 0.5, 0.5),
    "ore_s": material("W_OreSilver", (0.6, 0.72, 0.9), 0.3, 0.8),
    "hay": material("W_Hay", (0.75, 0.6, 0.12), 0.9),
    "black": material("W_Black", (0.01, 0.01, 0.015), 0.9),
}

root = bpy.data.objects.new("Town_Root", None)
sc.collection.objects.link(root)
holder = None


def box(name, center, dim, mat, bevel=0.04, rot_z=0.0):
    x, y, z = (d / 2 for d in dim)
    verts = [(sx * x, sy * y, sz * z) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    o = bpy.data.objects.new(name, mesh)
    o.location = center
    o.rotation_euler.z = rot_z
    o.parent = holder
    o.data.materials.append(MAT[mat])
    mod = o.modifiers.new("Bevel", "BEVEL")
    mod.width = bevel
    mod.segments = 2
    sc.collection.objects.link(o)
    return o


def new_holder(ox):
    global holder
    holder = bpy.data.objects.new("Holder", None)
    holder.location = (ox, 0, 0)
    holder.rotation_euler.z = math.radians(45)
    holder.parent = root
    sc.collection.objects.link(holder)


def barrel(name, x, y, z0=0.0):
    box(name, (x, y, z0 + 0.34), (0.5, 0.5, 0.68), "barrel", 0.08)
    box(name + "_band", (x, y, z0 + 0.34), (0.54, 0.54, 0.08), "dark", 0.01)


def log_pile(name, x, y, z0=0.0):
    for i, (dx, dz) in enumerate([(-0.2, 0.0), (0.2, 0.0), (0.0, 0.3)]):
        box(f"{name}_{i}", (x + dx, y, z0 + 0.16 + dz), (0.34, 1.2, 0.32), "log", 0.06)
        box(f"{name}_{i}_end", (x + dx, y - 0.6, z0 + 0.16 + dz), (0.26, 0.04, 0.24), "logend", 0.01)


def build_town(ox=0.0):
    new_holder(ox)
    box("Base", (0, 0, 0.12), (5.7, 5.7, 0.24), "dark", 0.06)
    box("Plaza", (0, 0, 0.27), (5.2, 5.2, 0.1), "plaza", 0.03)
    # the main hall
    box("Hall", (0, 0.3, 1.1), (3.4, 2.8, 1.5), "armor", 0.06)
    box("Hall_Trim", (0, 0.3, 0.42), (3.5, 2.9, 0.12), "dark", 0.03)
    box("Roof", (0, 0.3, 1.95), (3.8, 3.2, 0.22), "team", 0.05)
    box("Roof_Edge", (0, 0.3, 1.8), (3.6, 3.0, 0.12), "dark", 0.03)
    # front door and windows glow cyan
    box("Door_Frame", (0, -1.12, 0.95), (1.1, 0.1, 1.25), "dark", 0.03)
    box("Door", (0, -1.17, 0.9), (0.85, 0.06, 1.05), "glow", 0.02)
    for i, x in enumerate((-1.25, 1.25)):
        box(f"Window_{i}", (x, -1.12, 1.15), (0.55, 0.05, 0.45), "glow", 0.02)
    for i, y in enumerate((-0.3, 0.7)):
        box(f"SideWindow_{i}", (-1.72, y, 1.15), (0.05, 0.55, 0.45), "glow", 0.02)
    # tower with an energy core, antenna on top
    box("Tower_Base", (0, 0.3, 2.45), (1.7, 1.7, 0.8), "armor", 0.06)
    box("Tower_Core", (0, 0.3, 3.1), (1.25, 1.25, 0.6), "glow", 0.05)
    box("Tower_Ring", (0, 0.3, 3.45), (1.6, 1.6, 0.14), "team", 0.03)
    box("Tower_Cap", (0, 0.3, 3.6), (1.0, 1.0, 0.18), "dark", 0.03)
    box("Antenna", (0, 0.3, 4.05), (0.09, 0.09, 0.75), "dark", 0.01)
    box("Antenna_Tip", (0, 0.3, 4.48), (0.22, 0.22, 0.22), "glow", 0.04)
    # corner pylons
    for i, (x, y) in enumerate(((-2.5, -2.5), (2.5, -2.5), (-2.5, 2.5), (2.5, 2.5))):
        box(f"Pylon_{i}", (x, y, 0.95), (0.28, 0.28, 1.35), "dark", 0.05)
        box(f"Pylon_Tip_{i}", (x, y, 1.72), (0.34, 0.34, 0.2), "glow", 0.05)
    # banner on the roof corner
    box("Pole", (-1.6, -1.1, 2.55), (0.07, 0.07, 1.0), "dark", 0.01)
    box("Banner", (-1.6, -1.1, 2.85), (0.07, 0.6, 0.38), "orange", 0.02)
    # storage in the plaza: crates, water barrels, a log pile
    box("Crate_A", (-1.7, -2.05, 0.62), (0.7, 0.7, 0.7), "crate", 0.05, 0.2)
    box("Crate_B", (-1.7, -2.05, 1.22), (0.55, 0.55, 0.5), "crate2", 0.05, 0.5)
    box("Crate_C", (-0.9, -2.2, 0.55), (0.55, 0.55, 0.55), "crate2", 0.05, -0.2)
    barrel("Barrel_A", 1.5, -2.15, 0.32)
    barrel("Barrel_B", 2.05, -1.75, 0.32)
    log_pile("Logs", 2.3, 0.6, 0.32)


def build_depot(ox=0.0):
    new_holder(ox)
    box("Base", (0, 0, 0.1), (3.7, 3.7, 0.2), "dark", 0.05)
    box("Plaza", (0, 0, 0.22), (3.35, 3.35, 0.08), "plaza", 0.02)
    # open shed: back wall, four posts, team-colour roof
    box("Back_Wall", (0, 0.95, 0.85), (2.9, 0.14, 1.1), "armor", 0.04)
    for i, (x, y) in enumerate(((-1.35, -0.95), (1.35, -0.95), (-1.35, 0.95), (1.35, 0.95))):
        box(f"Post_{i}", (x, y, 0.85), (0.16, 0.16, 1.1), "dark", 0.03)
    box("Roof", (0, 0, 1.5), (3.2, 2.5, 0.16), "team", 0.04)
    box("Roof_Edge", (0, 0, 1.38), (3.0, 2.3, 0.1), "dark", 0.02)
    box("Sign", (0, -1.28, 1.52), (0.9, 0.05, 0.26), "glow", 0.02)
    # stock under the roof
    box("Crate_A", (-0.9, 0.35, 0.58), (0.7, 0.7, 0.7), "crate", 0.05, 0.15)
    box("Crate_B", (-0.9, 0.35, 1.12), (0.5, 0.5, 0.4), "crate2", 0.04, 0.4)
    box("Crate_C", (-0.1, 0.55, 0.52), (0.6, 0.6, 0.6), "crate2", 0.05, -0.2)
    barrel("Barrel_A", 0.75, 0.45, 0.26)
    barrel("Barrel_B", 1.2, 0.0, 0.26)
    log_pile("Logs", 0.9, -1.35, 0.26)



def build_house(ox=0.0):
    new_holder(ox)
    box("Base", (0, 0, 0.1), (3.7, 3.7, 0.2), "dark", 0.05)
    box("Plaza", (0, 0, 0.22), (3.35, 3.35, 0.08), "plaza", 0.02)
    # walls, stepped roof in the team colour, a small solar panel on the roof
    box("Walls", (0, 0.1, 0.95), (2.4, 2.1, 1.3), "armor", 0.05)
    box("Walls_Trim", (0, 0.1, 0.36), (2.5, 2.2, 0.12), "dark", 0.03)
    box("Roof_A", (0, 0.1, 1.7), (2.9, 2.6, 0.22), "team", 0.05)
    box("Roof_B", (0, 0.1, 1.95), (2.2, 1.9, 0.22), "team", 0.05)
    box("Roof_C", (0, 0.1, 2.18), (1.4, 1.2, 0.2), "team", 0.04)
    box("Solar", (0.35, -0.25, 2.3), (0.7, 0.55, 0.05), "glow", 0.01)
    box("Chimney", (-0.75, 0.55, 2.2), (0.3, 0.3, 0.7), "dark", 0.03)
    # door and windows
    box("Door", (0, -0.98, 0.75), (0.6, 0.06, 0.9), "orange", 0.02)
    box("Door_Frame", (0, -0.97, 0.78), (0.76, 0.05, 1.02), "dark", 0.02)
    for i, x in enumerate((-0.85, 0.85)):
        box(f"Window_{i}", (x, -0.98, 1.05), (0.4, 0.05, 0.4), "glow", 0.02)
    box("Window_Side", (-1.22, -0.1, 1.05), (0.05, 0.45, 0.4), "glow", 0.02)
    # a little fence and a crate by the door
    for i, x in enumerate((-1.5, -1.0, 1.0, 1.5)):
        box(f"Fence_{i}", (x, -1.55, 0.45), (0.1, 0.1, 0.4), "plank", 0.02)
    box("Rail", (-1.25, -1.55, 0.5), (0.7, 0.05, 0.06), "plank", 0.01)
    box("Rail2", (1.25, -1.55, 0.5), (0.7, 0.05, 0.06), "plank", 0.01)
    box("Crate", (1.35, -0.7, 0.55), (0.5, 0.5, 0.5), "crate", 0.04, 0.3)


def build_farm(ox=0.0):
    new_holder(ox)
    box("Field", (0, 0, 0.08), (3.8, 3.8, 0.16), "soil", 0.05)
    # four ridges of crops
    for i in range(4):
        y = -1.2 + i * 0.8
        box(f"Ridge_{i}", (0, y, 0.2), (3.2, 0.5, 0.14), "soil2", 0.04)
        for k in range(6):
            x = -1.35 + k * 0.54
            tall = 0.24 + 0.1 * ((i + k) % 3)
            box(f"Plant_{i}_{k}", (x, y, 0.27 + tall / 2), (0.26, 0.26, tall), "crop2" if (i + k) % 3 == 2 else "crop", 0.05)
    # fence posts and rails round the field
    for i, (x, y) in enumerate(((-1.95, -1.95), (1.95, -1.95), (-1.95, 1.95), (1.95, 1.95), (0, -1.95), (0, 1.95))):
        box(f"Post_{i}", (x, y, 0.4), (0.14, 0.14, 0.5), "plank", 0.03)
    box("Rail_N", (0, 1.95, 0.5), (3.9, 0.06, 0.07), "plank", 0.01)
    box("Rail_W", (-1.95, 0, 0.5), (0.06, 3.9, 0.07), "plank", 0.01)
    # scarecrow in one corner
    box("Scare_Pole", (1.5, 1.45, 0.75), (0.08, 0.08, 1.2), "plank2", 0.01)
    box("Scare_Arms", (1.5, 1.45, 1.05), (0.7, 0.07, 0.07), "plank2", 0.01)
    box("Scare_Head", (1.5, 1.45, 1.48), (0.26, 0.26, 0.26), "hay", 0.05)
    box("Scare_Hat", (1.5, 1.45, 1.68), (0.4, 0.4, 0.07), "dark", 0.02)
    # irrigation: a water barrel and a glowing pipe
    barrel("Barrel", -1.75, -1.55, 0.14)
    box("Pipe", (-0.9, -1.58, 0.28), (1.5, 0.09, 0.09), "glow", 0.02)


def build_lumber(ox=0.0):
    new_holder(ox)
    box("Base", (0, 0, 0.09), (3.7, 3.7, 0.18), "dark", 0.05)
    box("Yard", (0, 0, 0.2), (3.35, 3.35, 0.08), "soil2", 0.02)
    # a log hut: plank walls, team-colour roof
    box("Walls", (-0.25, 0.45, 0.85), (2.0, 1.6, 1.1), "plank", 0.05)
    for i, y in enumerate((0.1, 0.5, 0.9)):
        box(f"Log_Band_{i}", (-0.25, 1.26, 0.45 + i * 0.35), (2.05, 0.05, 0.08), "plank2", 0.01)
    box("Roof_A", (-0.25, 0.45, 1.5), (2.5, 2.1, 0.2), "team", 0.05)
    box("Roof_B", (-0.25, 0.45, 1.72), (1.7, 1.4, 0.2), "team", 0.04)
    box("Door", (-0.25, -0.38, 0.7), (0.6, 0.06, 0.85), "plank2", 0.02)
    box("Window", (-0.95, -0.38, 1.0), (0.4, 0.05, 0.35), "glow", 0.02)
    # chopping block with an axe, and big stacks of logs
    box("Block", (1.2, -0.9, 0.42), (0.55, 0.55, 0.45), "log", 0.08)
    box("Axe_Handle", (1.2, -0.9, 0.9), (0.07, 0.07, 0.6), "plank", 0.01)
    box("Axe_Head", (1.3, -0.9, 1.1), (0.28, 0.06, 0.16), "steel", 0.01)
    log_pile("Logs_A", 1.1, 0.85, 0.2)
    log_pile("Logs_B", 1.1, 0.85, 0.52)
    log_pile("Logs_C", -1.4, -1.0, 0.2)
    box("Planks", (-0.6, -1.3, 0.3), (1.0, 0.5, 0.2), "logend", 0.03, 0.2)
    box("Sign_Post", (-1.5, -1.55, 0.75), (0.08, 0.08, 1.0), "plank2", 0.01)
    box("Sign", (-1.5, -1.55, 1.15), (0.55, 0.06, 0.4), "crop", 0.02)


def build_mine(ox=0.0):
    new_holder(ox)
    box("Base", (0, 0, 0.09), (3.7, 3.7, 0.18), "dark", 0.05)
    box("Yard", (0, 0, 0.2), (3.35, 3.35, 0.08), "rock", 0.02)
    # a stone hut built into the hill with the shaft entrance in front
    box("Hill", (0, 0.9, 0.7), (3.0, 1.5, 1.0), "rock2", 0.12)
    box("Hill_Top", (0, 1.0, 1.35), (2.2, 1.2, 0.4), "rock", 0.12)
    box("Walls", (0, 0.05, 0.85), (2.2, 1.0, 1.1), "armor", 0.05)
    box("Roof", (0, 0.05, 1.5), (2.6, 1.4, 0.2), "dark", 0.05)
    box("Roof_Stripe", (0, -0.62, 1.5), (2.6, 0.12, 0.22), "team", 0.02)
    box("Shaft", (0, -0.5, 0.7), (0.9, 0.06, 0.95), "black", 0.02)
    box("Beam_L", (-0.55, -0.52, 0.72), (0.14, 0.12, 1.1), "plank", 0.02)
    box("Beam_R", (0.55, -0.52, 0.72), (0.14, 0.12, 1.1), "plank", 0.02)
    box("Beam_Top", (0, -0.52, 1.25), (1.3, 0.12, 0.14), "plank", 0.02)
    box("Lamp", (0, -0.58, 1.38), (0.14, 0.1, 0.14), "glow", 0.02)
    # rails and an ore cart
    box("Rail_L", (-0.3, -1.3, 0.27), (0.07, 1.6, 0.05), "steel", 0.01)
    box("Rail_R", (0.3, -1.3, 0.27), (0.07, 1.6, 0.05), "steel", 0.01)
    box("Cart", (0, -1.25, 0.5), (0.8, 0.6, 0.36), "steel", 0.05)
    box("Cart_Ore_A", (-0.15, -1.25, 0.78), (0.3, 0.3, 0.25), "ore_i", 0.05, 0.3)
    box("Cart_Ore_B", (0.17, -1.22, 0.76), (0.28, 0.28, 0.22), "ore_s", 0.05, 0.6)
    # a glowing ore pile and a pickaxe
    box("Pile_A", (1.35, -0.8, 0.4), (0.55, 0.55, 0.4), "ore_c", 0.07, 0.4)
    box("Pile_B", (1.6, -0.45, 0.35), (0.4, 0.4, 0.35), "ore_i", 0.06, 0.1)
    box("Pile_C", (1.2, -0.45, 0.6), (0.28, 0.28, 0.3), "glow", 0.05, 0.7)
    box("Pick_Handle", (-1.4, -0.8, 0.65), (0.07, 0.07, 0.9), "plank", 0.01)
    box("Pick_Head", (-1.4, -0.8, 1.12), (0.5, 0.06, 0.08), "steel", 0.01)


def clear():
    for o in list(root.children):
        for ch in list(o.children):
            bpy.data.objects.remove(ch, do_unlink=True)
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        if m.users == 0:
            bpy.data.meshes.remove(m)


def render_sprite(size, path):
    px = RENDER_PER_TILE * size
    out = PX_PER_TILE * size
    cam.data.ortho_scale = 2.9 * size
    sc.render.resolution_x = sc.render.resolution_y = px
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True, scene=sc.name)
    im = bpy.data.images.load(path, check_existing=False)
    a = np.array(im.pixels[:], dtype=np.float32).reshape(px, px, 4)[::-1]
    bpy.data.images.remove(im)
    k = px // out
    pm = a.copy()
    pm[..., :3] *= a[..., 3:]
    d = pm.reshape(out, k, out, k, 4).mean(axis=(1, 3))
    al = d[..., 3]
    rgb = d[..., :3] / np.maximum(al[..., None], 1e-6)
    solid = al > 0.45
    rgb = (rgb - 0.5) * 1.12 + 0.52
    rgb = np.round(np.clip(rgb, 0, 1) * 15) / 15
    q = np.pad(solid, 1)
    edge = (q[:-2, 1:-1] | q[2:, 1:-1] | q[1:-1, :-2] | q[1:-1, 2:]) & ~solid
    s = np.zeros((out, out, 4), np.float32)
    s[solid, :3] = rgb[solid]
    s[solid, 3] = 1
    s[edge] = (0.07, 0.08, 0.11, 1)
    return s


def save(a, path):  # a is top-down
    h, w = a.shape[:2]
    im = bpy.data.images.new("out", w, h, alpha=True)
    im.pixels.foreach_set(np.ascontiguousarray(a[::-1], dtype=np.float32).ravel())
    im.filepath_raw = path
    im.file_format = "PNG"
    im.save()
    bpy.data.images.remove(im)


os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
tmp = os.path.join(bpy.app.tempdir, "town_frame.png")
sprites = []
BUILDERS = [("town_center_192", 3, build_town), ("depot_128", 2, build_depot), ("house_128", 2, build_house),
            ("farm_128", 2, build_farm)]
for name, size, builder in BUILDERS:
    clear()
    builder()
    bpy.context.view_layer.update()
    s = render_sprite(size, tmp)
    sprites.append(s)
    save(s, os.path.join(OUT_DIR, name + ".png"))

height = max(s.shape[0] for s in sprites)
width = sum(s.shape[1] for s in sprites)
sheet = np.zeros((height, width, 4), np.float32)
sheet[...] = (0.36, 0.45, 0.27, 1)
x = 0
for s in sprites:
    h, w = s.shape[:2]
    r = sheet[height - h:, x:x + w]
    r[..., :3] = s[..., :3] * s[..., 3:] + r[..., :3] * (1 - s[..., 3:])
    x += w
save(np.repeat(np.repeat(sheet, 2, 0), 2, 1), PREVIEW)

# all buildings side by side in the saved .blend
clear()
ox = 0.0
for name, size, builder in BUILDERS:
    ox += size * 2.6
    builder(ox)
    ox += size * 2.6
bpy.ops.wm.save_as_mainfile(filepath=BLEND)
print("town buildings done")
