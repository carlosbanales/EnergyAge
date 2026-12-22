# Renders the two bridges in the game (designs A and C of bridge_options.py) as pieces, one tile long and two wide,
# that repeat to cross any river.
#   blender -b --factory-startup --python art_source/scripts/bridge_pieces.py
# Writes game/assets/buildings/bridge_timber.png and bridge_steel.png: 4 columns x 2 rows of 128x128 frames.
#   columns: end with the ramp down at the low end, middle, middle (variant), end with the ramp at the high end
#   rows: bridge along the grid's x (up and to the right), along y (up and to the left)
#   The ground point (64, 83) is the middle of the piece, between its two cells.
# and bridge_timber_icon.png, bridge_steel_icon.png for the build menu.
# Draw the pieces from far to near. The walking surface is 11 pixels above the ground.
import os

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # art_source/
exec(open(os.path.join(HERE, "scripts", "bridge_options.py")).read().split("# A: planks")[0])

far = 1   # which side (local y) is away from the camera: the tall railing goes there


def ramp(x, s, mat):   # s: which way it goes down
    slab("Ramp", [(x - s, 0.0), (x + s * 0.92, 0.06), (x - s * 0.45, DECK), (x - s, DECK)], -WIDE, WIDE, mat)


def planks(x0, x1, variant):
    n = round((x1 - x0) / 0.4)
    step = (x1 - x0) / n
    for i in range(n):
        uneven = 0.05 * (((i + variant * 2) * 7) % 3 - 1)
        box("Plank", (x0 + step * (i + 0.5), uneven, DECK - 0.05), (step - 0.03, 2 * WIDE + 0.1, 0.12),
            ("plank", "plank2", "crate")[(i * 5 + variant) % 3], 0.02)


def timber(x, end, variant):
    if end:
        ramp(x, end, "plank2")
        planks(*sorted((x - end, x - end * 0.4)), variant)
    else:
        planks(x - 1, x + 1, variant)
        box("Cross", (x, 0, DECK - 0.2), (0.24, 2 * WIDE, 0.2), "plank2", 0.03)
    post = x - end * 0.65
    for y, high in ((-WIDE * far, 0.55), (WIDE * far, 0.85)):
        if not end:
            box("Pile", (x, y * 0.95, 0.3), (0.3, 0.3, 0.8), "log", 0.05)
        box("Post", (post, y, DECK + high / 2), (0.17, 0.17, high), "log", 0.03)
        top = DECK + high - 0.08
        for side in ((-end,) if end else (-1, 1)):   # the rope sags to the seam with the next piece
            bar("Rope", (post, y, top), (x + side, y, top - 0.17), 0.08, "rope")
    if end:
        lamp = x - end * 0.35
        box("Lantern_Pole", (lamp, WIDE * far, DECK + 0.6), (0.15, 0.15, 1.7), "log", 0.03)
        box("Lantern", (lamp, WIDE * far, DECK + 1.5), (0.3, 0.3, 0.36), "lamp", 0.05)
        box("Lantern_Cap", (lamp, WIDE * far, DECK + 1.73), (0.4, 0.4, 0.1), "dark", 0.03)


def steel(x, end, variant):
    inner, outer = (x - end, x - end * 0.4) if end else (x - 1, x + 1)
    middle, length = (inner + outer) / 2, abs(outer - inner)
    if end:
        ramp(x, end, "road")
    elif variant:
        box("Footing", (x, 0, 0.12), (0.9, 2 * WIDE + 0.3, 0.5), "dark", 0.08)
    box("Deck", (middle, 0, DECK - 0.12), (length, 2 * WIDE, 0.2), "road", 0.0)
    high = DECK + 1.6
    for y in (-WIDE, WIDE):
        box("Girder", (middle, y, DECK - 0.1), (length, 0.24, 0.42), "girder", 0.0)
        out = 0.13 if y > 0 else -0.13
        box("Strip", (middle, y + out, DECK - 0.1), (length, 0.04, 0.1), "glow", 0.0)
        if end:
            box("End_Block", (x - end * 0.55, y, DECK + 0.1), (0.6, 0.5, 0.75), "team", 0.05)
            box("End_Light", (x - end * 0.55, y, DECK + 0.54), (0.26, 0.26, 0.14), "orange", 0.03)
    if end:
        bar("Brace", (x - end * 0.6, WIDE * far, DECK + 0.3), (x - end, WIDE * far, high), 0.14, "girder")
        return
    box("Dash", (x, 0, DECK), (0.8, 0.11, 0.03), "orange", 0.0)
    bar("Upright", (x, WIDE * far, DECK), (x, WIDE * far, high), 0.16, "girder")
    for side in (-1, 1):
        bar("Brace", (x, WIDE * far, high), (x + side, WIDE * far, DECK), 0.12, "armor")
    box("Bollard", (x, -WIDE * far, DECK + 0.22), (0.16, 0.16, 0.35), "girder", 0.03)
    box("Top_Beam", (x, WIDE * far, high), (2, 0.26, 0.24), "team", 0.0)
    box("Rail", (x, -WIDE * far, DECK + 0.4), (2, 0.1, 0.1), "team", 0.0)


FRAME = 128
tmp = os.path.join(bpy.app.tempdir, "bridge_piece.png")


def shot():   # like render_sprite, without the outline
    k = 8
    cam.data.ortho_scale = 5.8
    sc.render.resolution_x = sc.render.resolution_y = FRAME * k
    sc.render.filepath = tmp
    bpy.ops.render.render(write_still=True, scene=sc.name)
    im = bpy.data.images.load(tmp, check_existing=False)
    a = np.array(im.pixels[:], dtype=np.float32).reshape(FRAME * k, FRAME * k, 4)[::-1].copy()
    bpy.data.images.remove(im)
    a[..., :3] *= a[..., 3:]
    d = a.reshape(FRAME, k, FRAME, k, 4).mean(axis=(1, 3))
    rgb = d[..., :3] / np.maximum(d[..., 3:], 1e-6)
    rgb = np.round(np.clip((rgb - 0.5) * 1.12 + 0.52, 0, 1) * 15) / 15
    return d[..., 3] > 0.45, rgb


def grow(m):
    q = np.pad(m, 1)
    return q[:-2, 1:-1] | q[2:, 1:-1] | q[1:-1, :-2] | q[1:-1, 2:]


# The outline comes from the piece together with its neighbours, so there is none across the seams.
def piece(build, column, row):
    global far
    clear()
    new_holder(0)
    holder.rotation_euler.z = math.radians(45 if row == 0 else 135)
    far = 1 if row == 0 else -1
    end = {0: -1, 3: 1}.get(column, 0)
    build(0, end, 1 if column == 2 else 0)
    mine = set(holder.children)
    for side in (-1, 1):
        if side != end:
            build(2 * side, 0, 0 if column == 2 else 1)
    others = [o for o in holder.children if o not in mine]
    bpy.context.view_layer.update()
    all_solid, _ = shot()
    for o in others:
        o.visible_camera = False   # still casts its shadow on this piece
    solid, rgb = shot()
    edge = grow(all_solid) & ~all_solid & grow(solid)
    s = np.zeros((FRAME, FRAME, 4), np.float32)
    s[solid, :3] = rgb[solid]
    s[solid, 3] = 1
    s[edge] = (0.07, 0.08, 0.11, 1)
    return s


for name, build in (("timber", timber), ("steel", steel)):
    sheet = np.concatenate([np.concatenate([piece(build, c, r) for c in range(4)], axis=1) for r in range(2)], axis=0)
    save(sheet, os.path.join(OUT_DIR, f"bridge_{name}.png"))
    # icon: a short bridge put together from the pieces, shrunk to fit
    icon = np.zeros((FRAME * 2, FRAME * 2, 4), np.float32)
    for n, column in ((1, 3), (0, 1), (-1, 0)):   # far to near
        s = sheet[:FRAME, column * FRAME:(column + 1) * FRAME]
        x, y = 64 + n * 32, 64 - n * 16
        r = icon[y:y + FRAME, x:x + FRAME]
        r[s[..., 3] > 0] = s[s[..., 3] > 0]
    save(icon[48:208, 48:208], os.path.join(OUT_DIR, f"bridge_{name}_icon.png"))
print("bridge pieces done")
