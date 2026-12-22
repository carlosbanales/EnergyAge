# Renders the tank hull (8 directions) and turret (16 angles) sprite sheets from tank.blend.
# Run: TANK_LIB=art_source/scripts/tank_lib.py TANK_OUT=<folder> blender -b art_source/models/tank.blend --python art_source/scripts/tank_sheets.py
# Copy tank_hull_sheet.png and tank_turret_sheet.png into game/assets/units/.
# muzzle.json = where the cannon tip is in each turret frame (pasted into UNITS["tank"].muzzles in main.gd).
import sys, os, json
exec(open(os.environ["TANK_LIB"]).read())
out = os.environ["TANK_OUT"]
HULL_DIRS, TURRET_ANGLES = 8, 16
glow = bpy.data.objects["Tank_MuzzleGlow"]
ANCHOR = Vector((48, 59))

# hull only: root turns in 45 degree steps (S, SE, E, NE, N, NW, W, SW as seen on screen)
show(turret_parts, False); show(hull_parts, True)
hull = np.zeros((SIZE, HULL_DIRS * SIZE, 4), np.float32)
for i in range(HULL_DIRS):
    root.rotation_euler.z = math.radians(360.0 / HULL_DIRS * i)
    bpy.context.view_layer.update()
    hull[:, i * SIZE:(i + 1) * SIZE] = pixelate(render_raw())
save_png(hull, os.path.join(out, "tank_hull_sheet.png"))

# turret only, on a bigger canvas so the barrel is never cut off
HULL = hull
set_canvas(160)
bpy.context.view_layer.update()
ORIGIN = to_sprite_px(root.matrix_world.translation)
print("GEN turret canvas origin px", tuple(round(v, 2) for v in ORIGIN))
root.rotation_euler.z = 0
show(turret_parts, True); show(hull_parts, False)
tur = np.zeros((SIZE, TURRET_ANGLES * SIZE, 4), np.float32)
muzzle = []
for i in range(TURRET_ANGLES):
    turret.rotation_euler.z = math.radians(360.0 / TURRET_ANGLES * i)
    bpy.context.view_layer.update()
    tur[:, i * SIZE:(i + 1) * SIZE] = pixelate(render_raw())
    p = to_sprite_px(glow.matrix_world.translation) - ORIGIN
    muzzle.append([round(p.x, 1), round(p.y, 1)])
save_png(tur, os.path.join(out, "tank_turret_sheet.png"))
json.dump(muzzle, open(os.path.join(out, "muzzle.json"), "w"))

# preview: hull + turret together, facing each of 8 directions, 3x
show(hull_parts, True)
comp = np.zeros((SIZE, 8 * SIZE, 4), np.float32)
for i in range(8):
    h = np.zeros((SIZE, SIZE, 4), np.float32)
    h[32:128, 32:128] = HULL[:, i * 96:(i + 1) * 96]
    t = tur[:, (i * 2) * SIZE:(i * 2 + 1) * SIZE]
    m = t[..., 3:4] > 0
    comp[:, i * SIZE:(i + 1) * SIZE] = np.where(m, t, h)
bg = np.zeros_like(comp); bg[...] = (0.34, 0.43, 0.27, 1)
comp = np.where(comp[..., 3:4] > 0, comp, bg)
save_png(np.repeat(np.repeat(comp, 2, 0), 2, 1), os.path.join(out, "preview.png"))
print("GEN done", muzzle)
