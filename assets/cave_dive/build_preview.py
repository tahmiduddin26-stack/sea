"""Build the Cave Dive animation blockout. Run from Blender's Python or with -b --python."""

import math
import random
from pathlib import Path

import bpy
from mathutils import Matrix, Vector


OUT = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
scene.name = "Cave Dive | Animation Blockout"
scene.render.fps = 30
scene.frame_end = 169
rng = random.Random(42)


def material(name, color, glow=0.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = 0.65
    shader.inputs["Emission Color"].default_value = (*color, 1)
    shader.inputs["Emission Strength"].default_value = glow
    return mat


def box(name, center, size, mat):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = size
    obj.data.materials.append(mat)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return obj


def stone(name, center, size, mat, subdivision=1):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdivision, radius=1, location=center)
    obj = bpy.context.object
    obj.name = name
    obj.scale = size
    obj.data.materials.append(mat)
    return obj


def light(name, position, color, power, radius):
    data = bpy.data.lights.new(name, "POINT")
    data.color, data.energy, data.shadow_soft_size = color, power, radius
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.location = position
    return obj


rock = [material(f"Limestone {i + 1}", c) for i, c in enumerate([
    (0.065, 0.14, 0.16), (0.10, 0.23, 0.25), (0.15, 0.27, 0.26),
    (0.09, 0.17, 0.22), (0.18, 0.29, 0.28),
])]
wood = material("Weathered dive ledge", (0.3, 0.17, 0.075))
water = material("Blue entrance light", (0.04, 0.31, 0.43), 0.35)
cyan = material("Cyan path markers", (0.035, 0.92, 0.84), 1.4)
bubbles = material("Air bubbles", (0.34, 0.92, 1), 0.42)
gold = material("Egg glow", (1.0, 0.54, 0.095), 1.1)
neon = material("Oxygen tank", (0.74, 0.96, 0.13))
navy = material("Wetsuit", (0.028, 0.09, 0.145))
blue = material("Wetsuit trim", (0.04, 0.34, 0.48))
skin = material("Preview avatar skin", (0.83, 0.54, 0.31))
visor = material("Dive mask", (0.02, 0.53, 0.63), 0.18)

armature = bpy.data.armatures.new("R15 layout")
rig = bpy.data.objects.new("Diver | R15 pose reference", armature)
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
rig.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")


def bone(name, joint, end, parent=None):
    edit = armature.edit_bones.new(name)
    edit.head, edit.tail = joint, end
    if parent:
        edit.parent = armature.edit_bones[parent]


bone("Root", (0, 0, 0), (0, 0, 0.4))
bone("HumanoidRootPart", (0, 0, 2.25), (0, 0, 2.5), "Root")
bone("LowerTorso", (0, 0, 2.25), (0, 0, 2.82), "HumanoidRootPart")
bone("UpperTorso", (0, 0, 2.82), (0, 0, 3.75), "LowerTorso")
bone("Head", (0, 0, 3.75), (0, 0, 4.55), "UpperTorso")
for name, side in (("Left", -1), ("Right", 1)):
    x = side * 0.86
    bone(name + "UpperArm", (x, 0, 3.57), (x, 0, 2.89), "UpperTorso")
    bone(name + "LowerArm", (x, 0, 2.89), (x, 0, 2.29), name + "UpperArm")
    bone(name + "Hand", (x, 0, 2.29), (x, 0, 1.98), name + "LowerArm")
    x = side * 0.35
    bone(name + "UpperLeg", (x, 0, 2.29), (x, 0, 1.35), "LowerTorso")
    bone(name + "LowerLeg", (x, 0, 1.35), (x, 0, 0.5), name + "UpperLeg")
    bone(name + "Foot", (x, 0, 0.5), (x, 0.43, 0.3), name + "LowerLeg")
bpy.ops.object.mode_set(mode="OBJECT")


def skin_to(obj, group_name):
    obj.parent = rig
    group = obj.vertex_groups.new(name=group_name)
    group.add(list(range(len(obj.data.vertices))), 1, "REPLACE")
    obj.modifiers.new("Rigid preview skin", "ARMATURE").object = rig


for joint, center, size, mat in [
    ("LowerTorso", (0, 0, 2.52), (1.34, 0.8, 0.51), navy),
    ("UpperTorso", (0, 0, 3.26), (1.37, 0.81, 0.95), blue),
    ("Head", (0, 0, 4.14), (0.94, 0.86, 0.81), skin),
]:
    skin_to(box(joint + " shell", center, size, mat), joint)
skin_to(box("Dive mask", (0, 0.46, 4.23), (0.84, 0.17, 0.27), visor), "Head")
for name, side in (("Left", -1), ("Right", 1)):
    for piece, z, dimensions, mat in [
        ("UpperArm", 3.23, (0.42, 0.52, 0.65), blue),
        ("LowerArm", 2.59, (0.38, 0.45, 0.56), navy),
        ("Hand", 2.15, (0.36, 0.42, 0.30), skin),
        ("UpperLeg", 1.82, (0.62, 0.65, 0.91), navy),
        ("LowerLeg", 0.93, (0.51, 0.53, 0.80), blue),
        ("Foot", 0.38, (0.50, 0.91, 0.25), navy),
    ]:
        x = side * (0.86 if piece.endswith("Arm") or piece == "Hand" else 0.35)
        skin_to(box(name + piece + " shell", (x, 0.19 if piece == "Foot" else 0, z), dimensions, mat), name + piece)

bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.365, depth=1.4, location=(0, -0.68, 3.2))
tank = bpy.context.object
tank.name = "Oxygen tank | preview accessory"
tank.data.materials.append(neon)
skin_to(tank, "UpperTorso")
for z in (2.67, 3.66):
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.392, depth=0.13, location=(0, -0.68, z))
    band = bpy.context.object
    band.name = "Tank strap"
    band.data.materials.append(navy)
    skin_to(band, "UpperTorso")
skin_to(box("Regulator valve", (0, -0.68, 3.96), (0.27, 0.25, 0.18), navy), "UpperTorso")

# Cave sections use one ring profile with varied faceted rocks, leaving the center clear.
for i, along in enumerate((-5, -0.8, 3.7, 8, 12.3, 16.5, 21, 25, 29)):
    radius = 5.8 + math.sin(i * 1.15) * 0.7
    for j in range(13):
        angle = j * math.tau / 13 + (i % 2) * 0.18
        obj = stone("Cave section", (radius * math.cos(angle), along, 1.2 + radius * math.sin(angle)),
                    (rng.uniform(2.2, 3.3), rng.uniform(2.5, 3.25), rng.uniform(2.3, 3.35)),
                    rng.choice(rock))
        obj.rotation_euler = (rng.random(), rng.random(), rng.random())
    if i > 0:
        x = (-1 if i % 2 else 1) * 2.8
        stone("Bioluminescent coral marker", (x, along, -1.2), (0.23, 0.29, 0.57), cyan)
box("Closed end of the egg chamber", (0, 29, 2), (10, 1, 8), rock[0])
box("Entrance pontoon", (0, -3.4, -0.08), (3.45, 2.8, 0.55), wood)
pool = box("Entrance water light", (0, 1.7, 0.12), (7, 8, 0.07), water)
pool.hide_render = False
pool.keyframe_insert("hide_render", frame=1)
pool.hide_render = True
pool.keyframe_insert("hide_render", frame=37)
for i in range(42):
    radius = rng.uniform(0.018, 0.083)
    start = Vector((rng.uniform(-2.5, 2.5), rng.uniform(-1, 23), rng.uniform(-1.7, 3.3)))
    bubble = stone("Rising bubble", start, Vector((radius, radius, radius * 1.25)), bubbles)
    bubble.keyframe_insert("location", frame=1)
    bubble.location = start + Vector((0.21 * math.sin(i), 0, rng.uniform(0.5, 1.8)))
    bubble.keyframe_insert("location", frame=169)
stone("Egg cradle", (0, 22.9, -0.95), (1.36, 1.16, 0.7), rock[2], 2)
egg = stone("Recovered egg", (0, 22.8, 0.3), (0.59, 0.59, 0.78), gold, 2)
egg_light = light("Egg bounce", (0, 22.4, 0.9), (1, 0.60, 0.21), 180, 1.0)
light("Entrance ambient", (0, -2.2, 5.2), (0.4, 0.81, 1), 1060, 3.5)
light("Entrance water rim", (2.8, 3.8, 0.7), (0.16, 1, 0.93), 560, 2.5)
light("Mid-tunnel ambience", (1.9, 12, 3.4), (0.17, 0.74, 0.91), 770, 4)
light("Chamber key", (3.5, 20.4, 4.2), (0.30, 0.88, 1), 1030, 2.6)
light("Chamber rim", (-4.6, 24, 3.7), (0.36, 0.46, 1), 880, 3)


def pose(frame, root_pitch=0, arms=0, elbows=0, left_kick=0, right_kick=0, knees=0, gaze=0):
    rotations = {"LowerTorso": root_pitch, "Head": gaze}
    for name, kick in (("Left", left_kick), ("Right", right_kick)):
        rotations.update({name + "UpperArm": arms, name + "LowerArm": elbows,
                          name + "UpperLeg": kick, name + "LowerLeg": knees})
    for joint, angle in rotations.items():
        p = rig.pose.bones[joint]
        rest = p.bone.matrix_local.to_3x3()
        p.rotation_mode = "QUATERNION"
        turn = Matrix.Rotation(math.radians(angle), 3, "X")
        p.rotation_quaternion = (rest.inverted() @ turn @ rest).to_quaternion()
        p.keyframe_insert("rotation_quaternion", frame=frame, group=joint)


for args in [
    (1, -6, 12, 18, -6, 8, -5, 4), (12, 20, 32, 22, -20, -18, -42, -16),
    (23, -39, 99, 25, 29, -10, -22, 17), (37, -103, 144, 16, 12, -11, -20, 14),
    (53, -94, 115, 24, 19, -18, -8, 14), (64, -91, 105, 23, -17, 18, -15, 16),
    (75, -94, 115, 24, 21, -18, -10, 14), (86, -91, 105, 23, -18, 18, -15, 16),
    (96, -94, 115, 24, 16, -16, -8, 14), (104, -64, 113, 36, 12, -7, -22, 5),
    (118, -40, 99, 47, 9, -12, -24, 7), (131, -26, 77, 63, 6, -6, -22, 9),
    (147, -18, 68, 77, 3, -9, -20, -3), (169, -18, 68, 77, 3, -9, -20, -3),
]:
    pose(*args)
rig.animation_data.action.name = "Dive-in, swim, and egg discovery poses"

for frame, location in [(1, (0, -3.4, 0.11)), (12, (0, -2.9, 0.17)), (23, (0, -1.2, 0.85)),
                        (37, (0, 1.5, -1.15)), (53, (0, 5.5, -1.1)), (75, (0.25, 11.5, -1.2)),
                        (96, (0, 19.6, -1.4)), (118, (0, 20.63, -1.39)), (169, (0, 20.63, -1.39))]:
    rig.location = location
    rig.keyframe_insert("location", frame=frame, group="Preview travel only")

for frame, pos in [(1, (0, 22.8, 0.3)), (118, (0, 22.8, 0.3)), (131, (0, 22.55, 1.43)),
                   (147, (0, 22.17, 1.83)), (169, (0, 22.17, 1.83))]:
    egg.location = pos
    egg.keyframe_insert("location", frame=frame)
    egg_light.location = Vector(pos) + Vector((0.0, -0.4, 0.35))
    egg_light.keyframe_insert("location", frame=frame)

camera_data = bpy.data.cameras.new("Dive camera")
camera = bpy.data.objects.new("Dive camera", camera_data)
scene.collection.objects.link(camera)
scene.camera = camera
camera_data.lens = 30
for frame, eye, focus in [
    (1, (3.65, -8.5, 3.1), (0, -2.0, 2.4)), (23, (3.2, -6.1, 3.0), (0, 0.15, 2.1)),
    (53, (1.85, -1.25, 2.9), (0, 8.4, 1.35)), (75, (1.8, 4.4, 2.9), (0, 14.1, 1.45)),
    (96, (1.85, 13.5, 2.75), (0, 22.2, 1.30)), (118, (4.1, 17.7, 2.84), (0, 22.1, 1.27)),
    (147, (3.9, 25.3, 2.65), (0, 21.78, 1.55)), (169, (3.7, 25.7, 2.70), (0, 21.78, 1.55)),
]:
    camera.location = eye
    camera.rotation_mode = "QUATERNION"
    camera.rotation_quaternion = (Vector(focus) - camera.location).to_track_quat("-Z", "Y")
    camera.keyframe_insert("location", frame=frame)
    camera.keyframe_insert("rotation_quaternion", frame=frame)

for frame, name in [(1, "Dive in"), (53, "Control handoff / swim kick"), (96, "See the egg"), (131, "Lift the egg")]:
    scene.timeline_markers.new(name, frame=frame)

world = bpy.data.worlds.new("Underwater ambient")
scene.world = world
world.use_nodes = True
world.node_tree.nodes.get("Background").inputs[0].default_value = (0.09, 0.23, 0.31, 1)
world.node_tree.nodes.get("Background").inputs[1].default_value = 0.5
scene.render.engine = "CYCLES"
scene.cycles.samples = 8
scene.cycles.use_denoising = True
scene.render.resolution_x = 800
scene.render.resolution_y = 450
scene.render.resolution_percentage = 100
scene["Integration note"] = "Blender pose and camera blockout. Runtime uses the player's own avatar. Export pose channels without preview travel."
scene.frame_set(74)
bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "cave_dive_preview.blend"))
