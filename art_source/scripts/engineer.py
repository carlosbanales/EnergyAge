# Saves the engineer (design D of engineer_options.py: button-up shirt, slacks, blue hard hat, blueprints) as a model
# of its own, art_source/models/engineer.blend, with the same body parts as the worker. Then render the sprites with:
#   blender -b --factory-startup --python art_source/scripts/engineer.py
#   UNIT=engineer blender -b --factory-startup --python art_source/scripts/walk_cycle.py     (engineer_walk.png, engineer_64.png)
#   UNIT=engineer blender -b --factory-startup --python art_source/scripts/work_cycle.py     (engineer_chop, _hammer and _bucket.png)
# Parts with a "follow" property move along with that body part.
import os

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # art_source/
exec(open(os.path.join(HERE, "scripts", "engineer_options.py")).read().split("def label(")[0])

for o in [o for o in sc.collection.objects if o.type == "EMPTY"]:
    bpy.data.objects.remove(o, do_unlink=True)
sc.name = "Engineer_Sprite"
holder = bpy.data.objects.new("Engineer_Root", None)
sc.collection.objects.link(holder)
office()
bpy.context.view_layer.update()
body_parts = {name for name, *_ in BODY}
for i, o in enumerate(holder.children):
    name = o.name.split(".")[0]
    if name in body_parts:
        continue
    if name == "Rolled_Sleeve":
        o["follow"] = "UpperArm_L" if o.location.x > 0 else "UpperArm_R"
    elif name.startswith("Blueprint"):
        o["follow"] = "Forearm_L"
    o.name = f"{name}_{i}"   # the animation scripts need every name to be different
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "models", "engineer.blend"))
print("engineer done")
