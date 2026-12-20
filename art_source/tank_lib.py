import bpy, math, os, numpy as np
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view

sc = bpy.context.scene
cam = bpy.data.objects["TankCam"]
root = bpy.data.objects["Tank_Root"]
turret = bpy.data.objects["Tank_Turret"]
BASE_ORTHO = cam.data.ortho_scale
F = 8
SIZE = 96
RES = SIZE * F


def set_canvas(n):
    """Square canvas of n sprite pixels, same pixels-per-unit, same centre."""
    global SIZE, RES
    SIZE = n
    RES = n * F
    cam.data.ortho_scale = BASE_ORTHO * n / 96.0
    sc.render.resolution_x = sc.render.resolution_y = RES


set_canvas(96)
sc.render.resolution_percentage = 100
sc.render.film_transparent = True
tmp = os.path.join(bpy.app.tempdir, "tank_frame.png")
sc.render.filepath = tmp
sc.render.image_settings.file_format = "PNG"
sc.render.image_settings.color_mode = "RGBA"

turret_parts = [o for o in bpy.data.objects if o.parent == turret]
hull_parts = [o for o in bpy.data.objects if o.type == "MESH" and o.parent != turret]


def show(objs, visible):
    for o in objs:
        o.hide_render = not visible


def pixelate(a, contrast=1.12, bias=0.52, sat=1.15):
    pm = a.copy()
    pm[..., :3] *= a[..., 3:]
    d = pm.reshape(SIZE, F, SIZE, F, 4).mean(axis=(1, 3))
    al = d[..., 3]
    rgb = d[..., :3] / np.maximum(al[..., None], 1e-6)
    solid = al > 0.45
    rgb = (rgb - 0.5) * contrast + bias
    lum = rgb.mean(axis=-1, keepdims=True)
    rgb = lum + (rgb - lum) * sat
    rgb = np.round(np.clip(rgb, 0, 1) * 15) / 15
    q = np.pad(solid, 1)
    edge = (q[:-2, 1:-1] | q[2:, 1:-1] | q[1:-1, :-2] | q[1:-1, 2:]) & ~solid
    s = np.zeros((SIZE, SIZE, 4), np.float32)
    s[solid, :3] = rgb[solid]
    s[solid, 3] = 1
    s[edge] = (0.07, 0.08, 0.11, 1)
    return s


def render_raw():
    bpy.ops.render.render(write_still=True, scene=sc.name)
    im = bpy.data.images.load(tmp, check_existing=False)
    a = np.array(im.pixels[:], dtype=np.float32).reshape(RES, RES, 4)[::-1].copy()
    bpy.data.images.remove(im)
    return a


def load_png(path):
    im = bpy.data.images.load(path, check_existing=False)
    w, h = im.size
    a = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1].copy()
    bpy.data.images.remove(im)
    return a


def save_png(a, path):  # a is top-down RGBA float
    h, w = a.shape[:2]
    im = bpy.data.images.new("out", w, h, alpha=True)
    im.pixels.foreach_set(np.ascontiguousarray(a[::-1], dtype=np.float32).ravel())
    im.filepath_raw = path
    im.file_format = "PNG"
    im.save()
    bpy.data.images.remove(im)


def to_sprite_px(world):
    c = world_to_camera_view(sc, cam, world)
    return Vector((c.x * SIZE, (1.0 - c.y) * SIZE))
