"""Build Cave Rush props in Blender and export their geometry to the game's native asset format.

Matches assets/monsters/spec.py's flat colours, chunky silhouettes and square eyes.
Run Blender in background with --python assets/cave_dive/build_assets.py.
"""
import json
import math
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

OUT = Path(__file__).resolve().parent
ROOT = OUT.parent.parent
BASIS = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
PALETTE = {
    "ink": (22, 24, 40), "white": (246, 247, 237),
    "gold": (255, 199, 65), "cream": (255, 235, 166),
    "pink": (190, 83, 156), "coral": (244, 133, 184),
    "cyan": (91, 208, 220), "blue": (49, 124, 188),
    "stone": (95, 111, 133), "shade": (67, 76, 102),
}
materials = {}
assets = {}
objects = {}
current = None


def material(colour, kind):
    key = (colour, kind)
    if key not in materials:
        mat = bpy.data.materials.new(colour + "_" + kind)
        rgb = tuple(v / 255 for v in PALETTE[colour])
        mat.diffuse_color = (*rgb, 0.28 if kind == "Glass" else 1)
        mat.use_nodes = True
        shader = mat.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = (*rgb, 1)
        shader.inputs["Roughness"].default_value = 0.43
        if kind == "Glass":
            shader.inputs["Alpha"].default_value = 0.28
            mat.surface_render_method = "DITHERED"
        if kind == "Neon":
            shader.inputs["Emission Color"].default_value = (*rgb, 1)
            shader.inputs["Emission Strength"].default_value = 0.35
        materials[key] = mat
    return materials[key]


def vec(value):
    return "Vector3.new(" + ", ".join(f"{v:.5f}" for v in value) + ")"


def begin(name):
    global current
    current = name
    assets[name], objects[name] = [], []


def piece(name, shape, size, position, colour, rotation=(0, 0, 0), kind="SmoothPlastic"):
    rot = Matrix.Rotation(math.radians(rotation[0]), 3, "X") @ Matrix.Rotation(math.radians(rotation[1]), 3, "Y") @ Matrix.Rotation(math.radians(rotation[2]), 3, "Z")
    if shape == "Ball":
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8)
    elif shape == "Cylinder":
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.5, depth=1)
        # Roblox cylinders have their long axis along X.
        bpy.context.object.rotation_euler[1] = math.pi / 2
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    else:
        bpy.ops.mesh.primitive_cube_add(size=1)
    obj = bpy.context.object
    obj.name = current + "_" + name
    obj.location = BASIS @ Vector(position)
    obj.rotation_euler = (BASIS @ rot @ BASIS.transposed()).to_euler()
    obj.dimensions = (size[0], size[2], size[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material(colour, kind))
    objects[current].append(obj)
    assets[current].append("{ name = %s, shape = %s, size = %s, pos = %s, rot = %s, colour = Color3.fromRGB(%s), material = %s, alpha = %s }" % (
        json.dumps(name), json.dumps(shape), vec(size), vec(position), vec(tuple(math.radians(v) for v in rotation)),
        ", ".join(map(str, PALETTE[colour])), json.dumps(kind), "0.65" if kind == "Glass" else "0"))
    return obj


def mesh(name, verts, faces, colour):
    data = bpy.data.meshes.new(current + name)
    data.from_pydata([BASIS @ Vector(v) for v in verts], [], faces)
    data.update()
    obj = bpy.data.objects.new(current + "_" + name, data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(material(colour, "SmoothPlastic"))
    objects[current].append(obj)
    data.calc_loop_triangles()
    triangles = []
    for face in data.loop_triangles:
        points = [BASIS.transposed() @ data.vertices[i].co for i in face.vertices]
        triangles.append("{ " + ", ".join(vec(v) for v in points) + " }")
    assets[current].append("{ name = %s, triangles = { %s }, colour = Color3.fromRGB(%s) }" % (
        json.dumps(name), ", ".join(triangles), ", ".join(map(str, PALETTE[colour]))))


begin("Gem")
verts = [(0, 1.05, 0), (0, -0.85, 0)]
verts += [(math.cos(i * math.tau / 6) * 0.68, 0.15, math.sin(i * math.tau / 6) * 0.68) for i in range(6)]
faces = [(0, 2+i, 2+(i+1)%6) for i in range(6)] + [(1, 2+(i+1)%6, 2+i) for i in range(6)]
mesh("HoneyCrystal", verts, faces, "gold")
piece("Glint", "Ball", (0.13, 0.37, 0.13), (-0.28, 0.36, -0.48), "cream", kind="Neon")

begin("Air")
piece("Bubble", "Ball", (2.45, 2.45, 2.45), (0, 0, 0), "cyan", kind="Glass")
piece("Pearl", "Ball", (1.18, 1.18, 1.18), (0, 0, 0), "white")
piece("Glint", "Ball", (0.23, 0.57, 0.18), (-0.58, 0.57, -0.77), "white", rotation=(0, 0, -28))
for x in (-0.28, 0.28):
    piece("OxygenEye", "Block", (0.13, 0.22, 0.12), (x, 0.1, -0.59), "ink")

begin("Rock")
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1)
raw = bpy.context.object
verts = [(v.co.x * 3.75, v.co.z * 5.2, -v.co.y * 2.0) for v in raw.data.vertices]
faces = [tuple(p.vertices) for p in raw.data.polygons]
bpy.data.objects.remove(raw, do_unlink=True)
mesh("ReefBoulder", verts, faces, "stone")
for i, (x,y,z) in enumerate(((-1.6,-1.9,-1.3),(1.5,2,-1.3),(0.5,-2.6,-1.3))):
    piece("Barnacle", "Cylinder", (0.3, 0.9, 0.9), (x,y,z), "cream", rotation=(0,90,0))
    piece("BarnacleHole", "Ball", (0.42,0.42,0.12), (x,y,z-0.21), "shade")

begin("Jelly")
piece("Bell", "Ball", (8.1, 5.3, 3.7), (0, 1.1, 0), "pink")
piece("Rim", "Ball", (7.9, 1.0, 3.65), (0, -0.65, 0), "coral")
piece("CrownStripe", "Block", (1.25,0.42,2.65), (0,3.58,0), "coral")
for side in (-1,1):
    piece("EyeWhite", "Block", (1.28,1.25,0.24), (side*1.63,0.9,-1.64), "white")
    piece("EyePupil", "Block", (0.59,0.8,0.18), (side*1.44,0.79,-1.81), "ink")
    piece("Brow", "Block", (1.55,0.29,0.28), (side*1.62,1.62,-1.77), "ink", rotation=(0,0,side*-13))
for i in range(5):
    x = (i-2)*1.26
    piece("TentacleA"+str(i), "Cylinder", (1.52,0.48,0.48), (x,-1.75,0), "coral", rotation=(0,0,90+math.sin(i)*12))
    piece("TentacleB"+str(i), "Cylinder", (1.3,0.36,0.36), (x+math.sin(i)*0.25,-3.0,0.15), "pink", rotation=(0,0,76+math.cos(i)*18))

begin("Fish")
piece("Body", "Ball", (0.75,1.05,1.75), (0,0,0), "blue")
piece("Belly", "Ball", (0.68,0.56,1.3), (0,-0.3,-0.1), "cyan")
piece("TopFin", "Block", (0.19,0.62,0.65), (0,0.54,0.06), "cyan", rotation=(23,0,0))
for side in (-1,1):
    piece("Tail", "Block", (0.18,0.68,0.44), (0,side*0.2,0.92), "gold", rotation=(side*37,0,0))
    piece("EyeWhite", "Block", (0.14,0.36,0.38), (side*0.35,0.12,-0.45), "white")
    piece("Pupil", "Block", (0.16,0.22,0.2), (side*0.4,0.1,-0.53), "ink")
    piece("Fin", "Block", (0.49,0.14,0.47), (side*0.45,-0.08,0.03), "cyan", rotation=(0,side*23,side*-20))

begin("Ring")
for i in range(20):
    angle = i * math.tau / 20
    piece("Rim", "Cylinder", (1.6,0.34,0.34), (math.cos(angle)*5,math.sin(angle)*5,0), "gold", rotation=(0,0,math.degrees(angle)+90))
for side in (-1,1):
    piece("Arrow", "Block", (0.25,1.15,0.23), (side*0.38,0,-0.1), "cyan", rotation=(0,0,side*-40), kind="Neon")

lines = ["--!strict", "-- Generated in Blender by assets/cave_dive/build_assets.py.", "return {"]
for name, parts in assets.items():
    lines.append("\t" + name + " = {")
    lines.extend("\t\t" + p + "," for p in parts)
    lines.append("\t},")
lines.append("}")
(ROOT / "src/shared/CaveDiveShapes.luau").write_text("\n".join(lines)+"\n", encoding="utf-8")

# Each FBX stays centred for external mesh importing. The saved scene is a prop lineup.
(OUT / "fbx").mkdir(exist_ok=True)
for name, items in objects.items():
    bpy.ops.object.select_all(action="DESELECT")
    for obj in items:
        obj.select_set(True)
    bpy.ops.export_scene.fbx(filepath=str(OUT/"fbx"/(name+".fbx")), use_selection=True, add_leaf_bones=False, bake_anim=False)
for i, (name, items) in enumerate(objects.items()):
    for obj in items:
        obj.location += Vector(((i-2.5)*11,0,0))
scene = bpy.context.scene
scene.world = bpy.data.worlds.new("Deep Blue")
scene.world.color = (0.08,0.12,0.17)
bpy.ops.object.camera_add(location=(12,47,28))
camera = bpy.context.object
camera.rotation_euler = (Vector((0,0,0))-camera.location).to_track_quat("-Z","Y").to_euler()
camera.data.type, camera.data.ortho_scale = "ORTHO", 70
scene.camera = camera
for pos, power, size in (((0,-18,28),2600,24),((10,10,20),2200,18)):
    bpy.ops.object.light_add(type="AREA", location=pos)
    light = bpy.context.object
    light.data.energy, light.data.shape, light.data.size = power,"DISK",size
    light.rotation_euler = (-light.location).to_track_quat("-Z","Y").to_euler()
scene.render.engine = "CYCLES"
scene.cycles.samples = 24
scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 1600,640,100
scene.render.filepath = str(OUT/"props_preview.png")
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/"cave_rush_props.blend"))
bpy.ops.render.render(write_still=True)
