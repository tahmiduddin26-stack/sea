import bpy, math, mathutils
bpy.ops.wm.open_mainfile(filepath=r"G:\Projects\CODES\sea\assets\cannons\cannons.blend")
COL = {"Wood": (0.59,0.38,0.22), "WoodDark": (0.41,0.25,0.15), "Iron": (0.22,0.24,0.3), "Steel": (0.6,0.63,0.68), "Brass": (0.85,0.62,0.25),
 "Gold": (1.0,0.78,0.2), "Rope": (0.85,0.75,0.5), "Net": (0.95,0.9,0.72), "Navy": (0.12,0.2,0.45), "Coral": (1.0,0.45,0.55), "CoralDark": (0.8,0.25,0.4),
 "Crystal": (0.4,0.95,1.0), "Purple": (0.42,0.18,0.7), "PurpleDark": (0.3,0.1,0.5), "Pink": (1.0,0.5,0.85), "Gem": (1.0,0.85,0.3), "White": (1,1,1)}
for ob in list(bpy.context.scene.objects):
    if ob.name.startswith("Anchor"):
        bpy.data.objects.remove(ob); continue
    t = int(ob.name[1]); cls = ob.name.split("_")[2]
    ob.location.x += (t - 3) * 11
    ob.color = (*COL.get(cls, (1,0,1)), 1)
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.color_type = "OBJECT"
sc.display.shading.light = "STUDIO"
sc.display.shading.show_cavity = True
sc.render.resolution_x, sc.render.resolution_y = 1600, 700
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
sc.collection.objects.link(cam)
cam.location = (30, 58, 20)
cam.rotation_euler = (mathutils.Vector((0, 0, 0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.lens = 36
sc.camera = cam
sc.render.filepath = r"G:\Projects\CODES\sea\assets\cannons\preview.png"
bpy.ops.render.render(write_still=True)
