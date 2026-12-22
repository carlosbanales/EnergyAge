# Renders the university in the game (design C, the observatory, from university_options.py; 3x3 tiles).
#   blender -b --factory-startup --python art_source/scripts/university.py
# Output:
#   game/assets/buildings/university_192.png   ground point (96, 115)
#   art_source/models/university.blend
#   art_source/previews/university_preview.png (the sprite, enlarged 3x)
import os

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # art_source/
exec(open(os.path.join(HERE, "scripts", "university_options.py")).read().split("\n\npeople = {}")[0])
sc.name = "University_Sprite"
new_holder(0.0)
holder.name = "University"
observatory()
bpy.context.view_layer.update()
sprite = render_sprite(3, os.path.join(bpy.app.tempdir, "university_frame.png"))
save(sprite, os.path.join(OUT_DIR, "university_192.png"))
back = np.ones_like(sprite)
back[..., :3] = (0.36, 0.45, 0.27)
full = sprite[..., 3] > 0
back[full] = sprite[full]
save(np.repeat(np.repeat(back, 3, 0), 3, 1), os.path.join(HERE, "previews", "university_preview.png"))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "models", "university.blend"))
print("university done")
