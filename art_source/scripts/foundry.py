# Models and renders the foundry (2x2 tiles).
#   blender -b --factory-startup --python art_source/scripts/foundry.py
# Output:
#   game/assets/buildings/foundry_128.png   ground point (64, 83)
#   art_source/models/foundry.blend
#   art_source/previews/foundry_preview.png
import os

# reuse the camera, lights, materials and box helpers of the other buildings
_here = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(_here, "town_buildings.py")).read().split("def build_town")[0])
_src = open(os.path.join(_here, "town_buildings.py")).read()
exec("def render_sprite" + _src.split("def render_sprite")[1].split("os.makedirs")[0])   # render_sprite, save

MAT["brick"] = material("F_Brick", (0.28, 0.07, 0.035), 0.9)
MAT["fire"] = material("F_Fire", (1.0, 0.2, 0.01), 0.5, 0.0, (1.0, 0.16, 0.0), 1.1)
MAT["copper"] = material("F_Copper", (0.72, 0.27, 0.12), 0.35, 0.8)
MAT["smoke"] = material("F_Smoke", (0.35, 0.36, 0.38), 1.0)

new_holder(0.0)
box("Base", (0, 0, 0.1), (3.7, 3.7, 0.2), "dark", 0.05)
box("Yard", (0, 0, 0.22), (3.35, 3.35, 0.08), "rock", 0.02)
# furnace house: brick walls, stone plinth, team-colour roof
box("Plinth", (-0.15, 0.35, 0.45), (2.3, 1.9, 0.4), "rock2", 0.06)
box("Walls", (-0.15, 0.35, 1.05), (2.1, 1.7, 1.0), "brick", 0.05)
box("Roof", (-0.15, 0.35, 1.65), (2.4, 2.0, 0.2), "team", 0.05)
box("Roof_Top", (-0.35, 0.35, 1.85), (1.5, 1.3, 0.2), "team", 0.04)
# tall chimney with a fiery mouth and smoke
box("Chimney", (0.6, 0.85, 2.3), (0.6, 0.6, 1.4), "brick", 0.04)
box("Chimney_Band", (0.6, 0.85, 2.65), (0.68, 0.68, 0.12), "dark", 0.02)
box("Chimney_Lip", (0.6, 0.85, 3.05), (0.74, 0.74, 0.14), "dark", 0.02)
box("Chimney_Glow", (0.6, 0.85, 3.13), (0.42, 0.42, 0.05), "fire", 0.01)
for i, (dx, z, s) in enumerate([(0.05, 3.45, 0.32), (0.22, 3.8, 0.42), (0.48, 4.15, 0.5)]):
    box(f"Smoke_{i}", (0.6 + dx, 0.85, z), (s, s, s * 0.8), "smoke", s * 0.3, 0.4 * i)
# furnace mouth
box("Mouth_Frame", (-0.3, -0.52, 0.85), (1.05, 0.1, 1.05), "dark", 0.04)
box("Mouth", (-0.3, -0.58, 0.78), (0.75, 0.06, 0.75), "fire", 0.03)
for i, x in enumerate((-0.5, -0.3, -0.1)):
    box(f"Grate_{i}", (x, -0.63, 0.78), (0.06, 0.04, 0.75), "black", 0.01)
# crucible pouring molten metal into a mould
box("Crucible", (0.85, -0.75, 0.75), (0.55, 0.55, 0.45), "dark", 0.1)
box("Molten", (0.85, -0.75, 0.99), (0.38, 0.38, 0.05), "fire", 0.01)
box("Crucible_Stand", (0.85, -0.75, 0.4), (0.3, 0.3, 0.3), "steel", 0.03)
box("Mould", (0.85, -1.3, 0.34), (0.6, 0.35, 0.16), "rock2", 0.03)
box("Mould_Fill", (0.85, -1.3, 0.43), (0.45, 0.22, 0.04), "fire", 0.01)
# raw ore on the left, firewood behind
for i, (x, y, z, s, m) in enumerate([(-1.4, -0.7, 0.45, 0.45, "ore_c"), (-1.1, -1.05, 0.4, 0.35, "ore_i"),
                                     (-1.45, -1.2, 0.38, 0.32, "ore_s"), (-1.3, -0.95, 0.68, 0.28, "ore_i")]):
    box(f"Ore_{i}", (x, y, z), (s, s, s * 0.8), m, s * 0.18, 0.5 * i)
log_pile("Firewood", 1.4, 0.3, 0.26)
# finished ingots: copper, iron, silver
for col, m in enumerate(("copper", "dark", "steel")):
    x = -0.55 + col * 0.35
    for k, z in enumerate((0.33, 0.47)):
        box(f"Ingot_{m}_{k}", (x, -1.45, z), (0.28, 0.5 - k * 0.1, 0.12), m, 0.04)

bpy.context.view_layer.update()
cam.data.ortho_scale = 6.6
cam.data.shift_y += 0.06
sc.render.resolution_x = sc.render.resolution_y = 768
sc.render.filepath = os.path.join(HERE, "previews", "foundry_preview.png")
bpy.ops.render.render(write_still=True, scene=sc.name)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "models", "foundry.blend"))
# game sprite: the top smoke puff would be cut off by the 128px frame, so leave it out
bpy.data.objects["Smoke_2"].hide_render = True
cam.data.shift_y -= 0.06
save(render_sprite(2, os.path.join(bpy.app.tempdir, "foundry_frame.png")), os.path.join(OUT_DIR, "foundry_128.png"))
print("foundry done")
