# Renders the farm's growing animation, using the farm model, camera and helpers from town_buildings.py.
#   blender -b --factory-startup --python art_source/scripts/farm_growth.py
# Writes game/assets/buildings/farm_growth.png: 10 frames of 128x128 in a row, ground point (64, 83).
#   frames 0-6  seeds, sprouts, growing, ripe
#   frames 7-9  ripe with one, two and three of the four rows harvested
# and art_source/previews/farm_growth_preview.png.
import os

# everything in town_buildings.py up to the part that renders the buildings
source = os.path.join(os.path.dirname(os.path.abspath(__file__)), "town_buildings.py")
exec(open(source).read().split("os.makedirs(OUT_DIR")[0])

GROWTH = [0.0, 0.18, 0.38, 0.6, 0.82, 1.0, 1.0]   # plant height in frames 0-6
RIPE = 6
FRAMES = 10


def pose_farm(frame):
    clear()
    build_farm()
    growth = GROWTH[min(frame, RIPE)]
    for o in [o for o in holder.children if o.name.startswith("Plant_")]:
        row, col = (int(n) for n in o.name.split(".")[0].split("_")[1:])
        x, y = o.location.x, o.location.y
        tall = 0.24 + 0.1 * ((row + col) % 3)
        gold = (row + col) % 3 == 2
        bpy.data.objects.remove(o, do_unlink=True)
        if frame > RIPE and row < frame - RIPE:   # harvested: only stubble left
            box("Stubble", (x, y, 0.29), (0.2, 0.2, 0.06), "hay", 0.01)
        elif growth == 0.0:                       # seeds on the ridges
            box("Seed", (x, y, 0.29), (0.13, 0.13, 0.07), "hay", 0.02)
        else:
            size = min(1.0, growth + 0.05 * ((row * 5 + col * 3) % 3 - 1)) if growth < 1.0 else 1.0
            wide = 0.26 * (0.5 + 0.5 * size)
            box("Crop", (x, y, 0.27 + tall * size / 2), (wide, wide, tall * size),
                "crop2" if gold and frame >= RIPE else "crop", 0.05 * size)
    bpy.context.view_layer.update()


tmp = os.path.join(bpy.app.tempdir, "farm_frame.png")
frames = []
for f in range(FRAMES):
    pose_farm(f)
    frames.append(render_sprite(2, tmp))
save(np.concatenate(frames, axis=1), os.path.join(OUT_DIR, "farm_growth.png"))

# preview: two rows of five on grass
rows = [np.concatenate(frames[i:i + 5], axis=1) for i in (0, 5)]
a = np.concatenate(rows, axis=0)
prev = np.ones_like(a)
prev[..., :3] = a[..., :3] * a[..., 3:] + np.array((0.36, 0.45, 0.27)) * (1 - a[..., 3:])
save(np.repeat(np.repeat(prev, 2, 0), 2, 1), os.path.join(HERE, "previews", "farm_growth_preview.png"))
print("farm growth done")
