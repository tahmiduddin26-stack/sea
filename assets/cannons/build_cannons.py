# The redo's bow net cannons, five tiers (Fish and Merge Sea Animals). Run headless:
#   "G:\Program Files (x86)\blender.exe" -b --factory-startup --python build_cannons.py
# Written in Roblox cannon space: x = starboard, y = up, z = toward the stern (the barrel points -Z).
# The origin is the barrel's pivot (the trunnions), which sits Config.REDO.cannon.Y = 4 studs above the
# deck, so the carriage stands on y = -4.
# Every object is named T<tier>_<B|C>_<Class>: B = barrel (the game swings it to aim), C = carriage.
# The game colours each part by its Class (RedoWorld.CANNON_LOOK). Objects of the same name are joined.
# Markers Anchor (origin), AnchorZ (z = 100) and AnchorY (y = 100) let the game fit scale and frame.
import bpy, math, os
from collections import defaultdict

OUT = r"G:\Projects\CODES\sea\assets\cannons"
FLOOR = -4.0


def R(x, y, z):
    return (x, -z, y)


def clear():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    for me in list(bpy.data.meshes):
        bpy.data.meshes.remove(me)


# axis -> Blender euler that turns a primitive's +Z (Blender) onto that cannon-space axis
AX = {"y": (0, 0, 0), "z": (math.pi / 2, 0, 0), "x": (0, math.pi / 2, 0)}


def tag(ob, name):
    ob.name = name
    ob["cls"] = name
    return ob


def cyl(name, c, axis, r, length, r2=None, verts=24):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=length, location=R(*c), rotation=AX[axis])
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=length, location=R(*c), rotation=AX[axis])
    return tag(bpy.context.active_object, name)


def cone_along(name, c, axis, r1, r2, length, sign=1, verts=24):
    # a cone whose radius1 end points toward -axis (sign=1) in cannon space
    rot = list(AX[axis])
    ob = cyl(name, c, axis, r1, length, r2, verts)
    if sign < 0:
        ob.rotation_euler[0] += math.pi
    return ob


def box(name, c, s, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=R(*c))
    ob = bpy.context.active_object
    ob.scale = (s[0], s[2], s[1])
    # rot is in cannon space (about x, y, z): map to Blender (x, -z, y)
    ob.rotation_euler = (rot[0], -rot[2], rot[1])
    return tag(ob, name)


def ball(name, c, r, sc=(1, 1, 1), seg=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=seg // 2, radius=r, location=R(*c))
    ob = bpy.context.active_object
    ob.scale = (sc[0], sc[2], sc[1])
    return tag(ob, name)


def ring(name, c, axis, major, minor, seg=28):
    bpy.ops.mesh.primitive_torus_add(major_segments=seg, minor_segments=8, major_radius=major, minor_radius=minor, location=R(*c))
    ob = bpy.context.active_object
    ob.rotation_euler = AX[axis]  # (the torus operator ignores its rotation argument)
    return tag(ob, name)


def spike(name, c, direction, r, length):
    # a cone from c pointing along direction (cannon space)
    import mathutils
    d = mathutils.Vector(R(*direction)).normalized()
    bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=r, radius2=0, depth=length, location=R(*c))
    ob = bpy.context.active_object
    ob.rotation_euler = mathutils.Vector((0, 0, 1)).rotation_difference(d).to_euler()
    ob.location = mathutils.Vector(R(*c)) + d * (length / 2)
    return tag(ob, name)


# ---------------------------------------------------------------------------- shared pieces
def carriage(t, body, trim, wheel, hub, wide=6.2, long=8.0):
    C = f"T{t}_C_"
    # two cheeks with a step, a bed between them, axles and four wheels
    for sx in (-1, 1):
        box(C + body, (sx * (wide / 2 - 0.5), FLOOR + 2.2, 0.6), (1.0, 3.2, long))
        box(C + body, (sx * (wide / 2 - 0.5), FLOOR + 3.6, 1.8), (1.0, 1.4, long * 0.45))
        box(C + trim, (sx * (wide / 2 - 0.5), FLOOR + 3.85, 0.6), (1.1, 0.25, long + 0.1))
        # the trunnion cap on top of each cheek
        cyl(C + trim, (sx * (wide / 2 - 0.5), 0, 0), "x", 0.75, 1.15)
    box(C + body, (0, FLOOR + 1.1, 0.6), (wide - 1.6, 0.8, long - 0.6))
    for z in (-long / 2 + 1.2, long / 2 - 0.4):
        cyl(C + trim, (0, FLOOR + 1.1, z), "x", 0.35, wide + 0.8)
        for sx in (-1, 1):
            cyl(C + wheel, (sx * (wide / 2 + 0.25), FLOOR + 1.1, z), "x", 1.1, 0.6)
            cyl(C + hub, (sx * (wide / 2 + 0.6), FLOOR + 1.1, z), "x", 0.4, 0.3)


def netball(t, z):
    B = f"T{t}_B_"
    ball(B + "Net", (0, 0, z), 1.0, (1, 1, 0.8))
    ring(B + "Rope", (0, 0, z), "z", 0.92, 0.1)


# ---------------------------------------------------------------------------- the five tiers
def tier1():
    # DRIFTWOOD: a stubby wooden barrel tied with rope, a brass lip
    t = 1
    B = f"T{t}_B_"
    carriage(t, "WoodDark", "Wood", "Wood", "Iron", wide=5.6, long=7)
    cyl(B + "Wood", (0, 0, -1.5), "z", 1.25, 8.5, r2=1.45)
    for z in (-4.8, -2.0, 0.8):
        ring(B + "Rope", (0, 0, z), "z", 1.42, 0.16)
    ring(B + "Brass", (0, 0, -5.75), "z", 1.3, 0.25)
    ball(B + "WoodDark", (0, 0, 2.8), 1.1)
    ball(B + "Wood", (0, 0, 3.9), 0.45)
    netball(t, -6.1)


def tier2():
    # IRON HARPOONER: a riveted iron gun with steel bands and a flared mouth
    t = 2
    B = f"T{t}_B_"
    carriage(t, "WoodDark", "Iron", "Iron", "Steel")
    cyl(B + "Iron", (0, 0, -1.6), "z", 1.35, 9.0, r2=1.7)
    for z in (-5.2, -3.0, -0.8, 1.4):
        ring(B + "Steel", (0, 0, z), "z", 1.55 + (z + 5) * 0.03, 0.18)
        for k in range(8):
            a = k / 8 * math.tau
            ball(B + "Steel", (math.cos(a) * 1.62, math.sin(a) * 1.62, z + 0.35), 0.13)
    cyl(B + "Iron", (0, 0, -6.6), "z", 1.85, 1.2, r2=1.35)
    ring(B + "Steel", (0, 0, -7.2), "z", 1.8, 0.22)
    ball(B + "Iron", (0, 0, 3.0), 1.3)
    ring(B + "Steel", (0, 0, 4.1), "z", 0.55, 0.14)
    netball(t, -7.4)


def tier3():
    # BRASS BLASTER: polished brass with a big bell mouth, gold bands and tail fins
    t = 3
    B = f"T{t}_B_"
    carriage(t, "Navy", "Gold", "Navy", "Gold")
    cyl(B + "Brass", (0, 0, -1.2), "z", 1.3, 8.0, r2=1.7)
    cyl(B + "Brass", (0, 0, -6.4), "z", 2.6, 2.8, r2=1.3)
    ring(B + "Gold", (0, 0, -7.8), "z", 2.55, 0.28)
    for z in (-4.6, -2.2, 0.4):
        ring(B + "Gold", (0, 0, z), "z", 1.5 + (z + 5) * 0.035, 0.2)
    for k in range(4):
        a = k / 4 * math.tau + math.pi / 4
        box(B + "Gold", (math.cos(a) * 1.9, math.sin(a) * 1.9, 2.0), (0.25, 1.4, 2.6), (0, 0, a))
    ball(B + "Brass", (0, 0, 3.0), 1.4)
    ball(B + "Gold", (0, 0, 4.3), 0.55)
    netball(t, -8.0)


def tier4():
    # CORAL CRYSTAL: a pink coral barrel grown with glowing crystals, a shell-ring mouth
    t = 4
    B = f"T{t}_B_"
    C = f"T{t}_C_"
    carriage(t, "CoralDark", "Coral", "CoralDark", "Crystal")
    for sx in (-1, 1):
        for z in (-2.5, 1.5, 3.8):
            ball(C + "Coral", (sx * 3.0, FLOOR + 3.5, z), 0.75)
        spike(C + "Crystal", (sx * 3.0, FLOOR + 3.6, -0.5), (sx * 0.4, 1, 0.2), 0.45, 2.2)
    cyl(B + "Coral", (0, 0, -1.5), "z", 1.4, 9.0, r2=1.75)
    for k in range(10):
        a = k / 10 * math.tau
        ball(B + "CoralDark", (math.cos(a) * 1.55, math.sin(a) * 1.55, -3.5 + (k % 3) * 2.2), 0.45)
    for (a, z, ln) in ((1.2, -3.8, 2.6), (2.0, -1.2, 3.2), (0.6, 0.8, 2.4), (2.6, 1.8, 2.0)):
        spike(B + "Crystal", (math.cos(a) * 1.4, math.sin(a) * 1.4, z), (math.cos(a), math.sin(a), 0.15), 0.42, ln)
    ring(B + "Crystal", (0, 0, -6.2), "z", 1.85, 0.32)
    ring(B + "Coral", (0, 0, -6.7), "z", 1.7, 0.22)
    ball(B + "Crystal", (0, 0, 3.2), 1.2)
    netball(t, -7.0)


def tier5():
    # KRAKEN ROYAL: a royal purple and gold gun with a toothy gold mouth, kraken tentacles curling
    # round it and a glowing gem eye at the breech
    t = 5
    B = f"T{t}_B_"
    C = f"T{t}_C_"
    carriage(t, "Purple", "Gold", "Gold", "Gem", wide=6.6, long=8.6)
    for sx in (-1, 1):
        spike(C + "Gold", (sx * 2.8, FLOOR + 4.3, 3.6), (0, 1, 0), 0.4, 1.6)
        spike(C + "Gold", (sx * 2.8, FLOOR + 4.3, -2.6), (0, 1, 0), 0.4, 1.6)
    cyl(B + "Purple", (0, 0, -1.5), "z", 1.45, 9.4, r2=1.85)
    for z in (-5.0, -2.4, 0.4, 2.4):
        ring(B + "Gold", (0, 0, z), "z", 1.6 + (z + 5) * 0.035, 0.22)
    # the mouth: a gold ring with teeth pointing in
    cyl(B + "Gold", (0, 0, -6.8), "z", 2.3, 1.6, r2=1.5)
    for k in range(10):
        a = k / 10 * math.tau
        spike(B + "White", (math.cos(a) * 2.05, math.sin(a) * 2.05, -7.5), (-math.cos(a), -math.sin(a), 0), 0.22, 0.8)
    # two tentacles spiralling round the barrel, beads shrinking toward the muzzle
    for side in (0, math.pi):
        for k in range(30):
            u = k / 29
            a = side + u * math.tau * 1.1
            z = 2.6 - u * 8.0
            rr = 1.75 + 0.1 * math.sin(u * 9)
            ball(B + "PurpleDark", (math.cos(a) * rr, math.sin(a) * rr, z), 0.62 - u * 0.36, seg=12)
            if k % 4 == 1:
                ball(B + "Pink", (math.cos(a) * (rr + 0.3), math.sin(a) * (rr + 0.3), z), 0.17)
    ball(B + "Purple", (0, 0, 3.4), 1.5)
    ball(B + "Gem", (0, 0.3, 4.7), 0.6)
    for k in range(5):
        a = (k - 2) * 0.45
        spike(B + "Gold", (math.sin(a) * 1.0, 1.3, 3.4 + math.cos(a) * 0.2), (math.sin(a) * 0.5, 1, 0), 0.28, 1.3)
    netball(t, -7.6)


def join_by_name():
    groups = defaultdict(list)
    for ob in list(bpy.context.scene.objects):
        groups[ob["cls"]].append(ob)
    for name, obs in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for ob in obs:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        if len(obs) > 1:
            bpy.ops.object.join()
        o = bpy.context.view_layer.objects.active
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        o.name = name
        o.data.name = name


clear()
for f in (tier1, tier2, tier3, tier4, tier5):
    f()
box("Anchor", (0, 0, 0), (1, 1, 1))
box("AnchorZ", (0, 0, 100), (1, 1, 1))
box("AnchorY", (0, 100, 0), (1, 1, 1))
join_by_name()
path = os.path.join(OUT, "Cannons.fbx")
bpy.ops.export_scene.fbx(filepath=path, use_selection=False, axis_forward="-Z", axis_up="Y", apply_unit_scale=True, global_scale=1.0 / 12.17598, object_types={"MESH"}, mesh_smooth_type="FACE")
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "cannons.blend"))
print("CANNONS", sorted((o.name, len(o.data.polygons)) for o in bpy.context.scene.objects))
