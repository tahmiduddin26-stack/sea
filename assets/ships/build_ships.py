# Ship stages 1-5 (Fish and Merge Sea Animals). Run headless:
#   blender.exe -b --factory-startup --python build_ships.py
# Every stage is a decorative shell around the code-built ship (WorldBuilder.buildShip): the curved
# hull skin stays BELOW the main deck (y < DECK_Y) so it never blocks a rail, a nest bay or a stair, and
# the extras (figurehead, bowsprit, foremast, stern windows, lanterns, gold trim) sit outside the decks.
# Coordinates are written in Roblox ship space (x = starboard, y = up, z = stern) and converted.
# Objects are named by colour class; the game colours them (ShipHulls in WorldBuilder).
# Two marker cubes, Anchor (origin) and AnchorZ (z = 100), let the game fit scale and position exactly.
import bpy, bmesh, math, os

OUT = r"G:\Projects\CODES\sea\assets\ships"
DECK = 9.0
W2 = 34.6            # half width just outside the 68-wide box hull
BOW0 = -56.0         # the straight hull starts here; it tapers to the bow tip
BOW_TIP = -84.0
STERN = 84.6
TOP = DECK - 0.35    # skin stays under the deck surface
BOTTOM = -7.0


def R(x, y, z):
    return (x, -z, y)


def clear():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    for me in list(bpy.data.meshes):
        bpy.data.meshes.remove(me)


def new_obj(name):
    me = bpy.data.meshes.new(name)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new()
    return ob, bm


def finish(ob, bm):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()


def half_width(z):
    if z >= BOW0:
        return W2
    t = min(1.0, (BOW0 - z) / (BOW0 - BOW_TIP))
    return max(0.3, W2 * math.sqrt(max(0.0, 1 - t * t)))


def stations():
    zs = [STERN] + [z for z in (70, 50, 30, 10, -10, -30, -45) if z < STERN - 6] + [BOW0]
    z = BOW0
    while z > BOW_TIP + 0.5:
        z -= 3.0
        zs.append(max(z, BOW_TIP + 0.4))
    return zs


def profile(z, grow=0.0):
    """One cross-section, port top -> keel -> starboard top (list of (x, y))."""
    hw = half_width(z) + grow
    bow = z < BOW0
    sheer = TOP  # level with the deck all the way round, so the boarding pier meets it cleanly
    pts = [(-hw, sheer), (-hw * 1.03, TOP - 3), (-hw, 2.0), (-hw * 0.86, -3.5), (-hw * 0.55, BOTTOM), (0, BOTTOM - 2)]
    return pts + [(-x, y) for (x, y) in reversed(pts[:-1])]


def loft(name, grow=0.0, ybounds=None):
    """The hull skin (or a band of it between ybounds, pushed out by `grow`)."""
    ob, bm = new_obj(name)
    rings = []
    for z in stations():
        prof = profile(z, grow)
        if ybounds:
            prof = [(x, min(max(y, ybounds[0]), ybounds[1])) for (x, y) in prof]
        rings.append([bm.verts.new(R(x, y, z)) for (x, y) in prof])
    for a, b in zip(rings, rings[1:]):
        for i in range(len(a) - 1):
            try:
                bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
            except ValueError:
                pass
    # close the stern
    try:
        bm.faces.new(list(reversed(rings[0])))
    except ValueError:
        pass
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.01)
    finish(ob, bm)
    # real planks have thickness: the skin seen from the deck must not look like a paper shell
    mod = ob.modifiers.new("solid", "SOLIDIFY")
    mod.thickness = 0.8
    return ob


def bow_deck(name):
    """Deck planking over the whole bow, out to the skin, so no water shows between the
    old stepped bow and the curved hull (sits just under the code-built deck boards)."""
    ob, bm = new_obj(name)
    y = DECK + 0.15
    zs = [z for z in stations() if z <= BOW0 + 4]
    prev = None
    for z in zs:
        hw = max(0.2, half_width(z) - 0.3)
        sh = min(4.0, max(0.0, (BOW0 - z) * 0.14))
        l = bm.verts.new(R(-hw, y + sh * 0.0, z))
        r = bm.verts.new(R(hw, y + sh * 0.0, z))
        if prev:
            try:
                bm.faces.new((prev[0], prev[1], r, l))
            except ValueError:
                pass
        prev = (l, r)
    finish(ob, bm)
    mod = ob.modifiers.new("solid", "SOLIDIFY")
    mod.thickness = 0.4
    return ob


def band(name, y0, y1, grow):
    """A strip round the hull sides (stripe, wale, gold trim)."""
    ob, bm = new_obj(name)
    zs = stations()
    for side in (-1, 1):
        prev = None
        for z in zs:
            hw = half_width(z) + grow
            sh = 0.0
            v0 = bm.verts.new(R(side * hw, y0 + sh * 0.5, z))
            v1 = bm.verts.new(R(side * hw, y1 + sh * 0.5, z))
            if prev:
                try:
                    bm.faces.new((prev[0], v0, v1, prev[1]))
                except ValueError:
                    pass
            prev = (v0, v1)
    finish(ob, bm)
    # give the band a little thickness so it reads from any angle
    mod = ob.modifiers.new("solid", "SOLIDIFY")
    mod.thickness = 0.35
    return ob


def cube(bm, center, size, rot_y=0.0):
    x, y, z = center
    sx, sy, sz = size
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    c, s = math.cos(rot_y), math.sin(rot_y)
    for v in verts:
        # the unit cube read in Roblox axes: size = (x width, y height, z length)
        rx, ry, rz = v.co.x * sx, v.co.z * sy, v.co.y * sz
        rx, rz = rx * c + rz * s, -rx * s + rz * c
        v.co = R(x + rx, y + ry, z + rz)


def blocks(name, items):
    ob, bm = new_obj(name)
    for it in items:
        cube(bm, it[0], it[1], it[2] if len(it) > 2 else 0.0)
    finish(ob, bm)
    return ob


def cylinder(bm, a, b, r, seg=10):
    """A pole from Roblox point a to b."""
    import mathutils
    A, B = mathutils.Vector(R(*a)), mathutils.Vector(R(*b))
    d = B - A
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r * 0.85, depth=d.length)
    rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=mathutils.Matrix.Translation((A + B) / 2) @ rot, verts=res["verts"])


def poles(name, items):
    ob, bm = new_obj(name)
    for a, b, r in items:
        cylinder(bm, a, b, r)
    finish(ob, bm)
    return ob


def sail(name, center, w, h, belly=2.0, z_axis=True):
    """A curved square sail facing the bow (bulging towards -z)."""
    ob, bm = new_obj(name)
    cx, cy, cz = center
    nx, ny = 6, 5
    grid = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            u, v = i / nx - 0.5, j / ny - 0.5
            bulge = belly * (1 - (2 * u) ** 2) * (1 - (2 * v) ** 2)
            row.append(bm.verts.new(R(cx + u * w, cy + v * h, cz - bulge)))
        grid.append(row)
    for j in range(ny):
        for i in range(nx):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    finish(ob, bm)
    mod = ob.modifiers.new("solid", "SOLIDIFY")
    mod.thickness = 0.3
    return ob


def figurehead(name, scale):
    """A sea-serpent head out on the bow."""
    s = scale
    z0 = BOW_TIP - 1.0
    y0 = TOP + 2.0
    return blocks(name, [
        ((0, y0, z0), (2.2 * s, 2.4 * s, 4 * s)),
        ((0, y0 + 2.2 * s, z0 - 2.6 * s), (3.4 * s, 3 * s, 4.4 * s)),
        ((0, y0 + 1.5 * s, z0 - 5.4 * s), (2.6 * s, 1.6 * s, 2.6 * s)),
    ])


RAFT = dict(x0=-41.0, x1=8.0, z0=-55.0, z1=-16.0)  # = Config.RAFT (ship space)


def build_raft():
    """Stage 1: a POOR little raft (Config.RAFT): just big enough for the egg rod, 3 nests and 2 egg mats.
    A few uneven, weathered logs with gaps between them, two crooked cross poles underneath, a couple of
    frayed lashings, and a crooked pole with a torn rag of a sail in the back corner."""
    import random
    rnd = random.Random(11)
    x0, x1, z0, z1 = RAFT["x0"], RAFT["x1"], RAFT["z0"], RAFT["z1"]
    n = 9
    pitch = (x1 - x0) / n
    ob, bm = new_obj("Log")
    ends = []
    tops = []
    for i in range(n):
        r = pitch / 2 - rnd.uniform(0.25, 0.6)   # thin and uneven: gaps show between the logs
        x = x0 + pitch * (i + 0.5) + rnd.uniform(-0.25, 0.25)
        y = DECK - r - rnd.uniform(0.0, 0.25)
        a = z0 - rnd.uniform(-0.5, 1.8)
        b = z1 + rnd.uniform(-0.5, 1.8)
        if i == n - 1:
            b = z1 - 2.5  # one log is short (broken off)
        sway = rnd.uniform(-0.6, 0.6)
        cylinder(bm, (x - sway, y, a), (x + sway, y, b), r, 9)
        ends += [((x - sway, y, a), r, -1), ((x + sway, y, b), r, 1)]
        tops.append((x, y, r))
    # two crooked cross poles underneath, half in the water
    rb = 1.5
    for z in (z0 + 4.0, z1 - 4.5):
        yb = tops[0][1] - tops[0][2] - rb + 0.6
        cylinder(bm, (x0 - 1.5, yb, z + rnd.uniform(-0.8, 0.8)), (x1 + 1.5, yb - 0.3, z + rnd.uniform(-0.8, 0.8)), rb, 8)
    finish(ob, bm)
    # pale, splintered cut ends
    ob, bm = new_obj("LogEnd")
    for (c, r, d) in ends:
        cylinder(bm, c, (c[0], c[1], c[2] + 0.15 * d), r - 0.3, 9)
    finish(ob, bm)
    # only a few frayed lashings where the logs cross the poles
    ob, bm = new_obj("Rope")
    for (x, y, r) in tops:
        for z in (z0 + 4.0, z1 - 4.5):
            if rnd.random() < 0.6:
                cylinder(bm, (x, y, z - 0.3), (x, y, z + 0.3), r + 0.1, 9)
    finish(ob, bm)
    # a crooked pole in the back-left corner with a torn rag of a sail hanging off a stick
    mx, mz = x0 + 1.3, z1 - 1.2
    top = DECK + 15
    poles("Spar", [((mx, DECK - 0.5, mz), (mx + 0.6, DECK + 7, mz - 0.3), 0.35),
                   ((mx + 0.6, DECK + 7, mz - 0.3), (mx - 0.2, top, mz + 0.2), 0.3),
                   ((mx - 4.0, top - 1.5, mz), (mx + 2.0, top - 1.0, mz), 0.2)])
    ob, bm = new_obj("Sail")
    nx, ny = 5, 5
    w, h = 6.0, 6.5
    cx, cy = mx - 1.0, top - 1.2 - h / 2
    grid = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            u, v = i / nx - 0.5, j / ny - 0.5
            jag = (rnd.uniform(0, 1.2) if j == 0 else 0.0)  # a ragged bottom edge
            row.append(bm.verts.new(R(cx + u * w, cy + v * h + jag, mz - 0.4 - 0.8 * (1 - (2 * u) ** 2))))
        grid.append(row)
    for j in range(ny):
        for i in range(nx):
            if (i, j) in ((1, 1), (3, 0), (4, 2), (2, 3)):
                continue  # holes torn in the cloth
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    finish(ob, bm)
    mod = ob.modifiers.new("solid", "SOLIDIFY")
    mod.thickness = 0.2

def build_stage(n):
    global W2, BOW_TIP, STERN, BOW0
    clear()
    if n == 1:
        build_raft()
        return export_stage(1)
    BOW0 = -56.0
    # the boat grows: the hull ends where the code-built deck of that stage ends
    # (Config.SHIP_STAGES[n].stern, plus a little so the skin tucks under the stern rail)
    STERN = {2: 37.1}.get(n, 84.6)
    # every stage is visibly bigger: a wider flare below the deck and a longer, higher prow
    W2 = 34.6 + 1.6 * (n - 1)
    BOW_TIP = -84.0 - 2.5 * (n - 1)
    made = []
    made.append(loft("HullWood"))
    made.append(bow_deck("Deck"))
    if n >= 3:
        # the foremast: taller with every stage, one more sail per stage (course, topsail, topgallant).
        # The lowest sail starts well above head height so the view to the harbour stays open.
        fz = -64.0
        base = DECK + 24
        top = base + 12 + 10 * (n - 2)
        made.append(poles("Spar", [((0, DECK, fz), (0, top, fz), 1.3)] + [((-11 + 1.5 * k, base + 9 + 10 * k, fz), (11 - 1.5 * k, base + 9 + 10 * k, fz), 0.45) for k in range(n - 2)]))
        sails = []
        for k in range(n - 2):
            sails.append(sail("Sail", (0, base + 4.5 + 10 * k, fz - 0.6), 20 - 3 * k, 9, belly=2.0))
        made += sails
        if n >= 4:
            made.append(blocks("HullDark", [((0, top - 6, fz), (6, 0.8, 6))]))  # crow's nest
        # the main mast (built in code) gets a topsail from stage 4 and a topgallant at 5
        if n >= 4:
            made.append(sail("Sail", (0, DECK + 53.5, 36 - 1.2), 24, 8, belly=1.6))
        # a stern castle: two carved towers either side of the stern, outside the hull, taller each stage
        th = {3: 30, 4: 36, 5: 42}[n]
        towers = []
        for sx in (-1, 1):
            towers.append(((sx * (W2 + 1.8), DECK + (th - DECK) / 2 - 4, 78), (3.6, th - DECK + 8, 13)))
        made.append(blocks("Castle", towers))
        caps = []
        for sx in (-1, 1):
            for dz in (-4.5, 0, 4.5):
                caps.append(((sx * (W2 + 1.8), th + 1.2, 78 + dz), (4.2, 2.4, 2.6)))
        made.append(blocks("Gold" if n >= 4 else "HullDark", caps))
    if n >= 5:
        # pennants streaming from both mast tops
        made.append(blocks("SailRed", [((0, DECK + 67, -64 + 4), (0.3, 3, 8)), ((0, DECK + 64, 36 + 4), (0.3, 3, 8))]))
    made.append(band("HullDark", -1.0, 0.6, 0.12))            # waterline wale
    made.append(band("HullDark", TOP - 1.2, TOP, 0.14))        # top wale
    if n >= 2:
        made.append(band("Gold", DECK - 4.0, DECK - 2.6, 0.2))  # the gold stripe
        ports = []
        for z in range(-48, int(STERN) - 4, 8):
            for sx in (-1, 1):
                ports.append(((sx * (W2 + 0.15), DECK - 6.2, z), (0.5, 1.8, 1.8)))
        made.append(blocks("Ports", ports))
    if n >= 3:
        # gun ports with cannon muzzles along the hull, a bowsprit and a sea-serpent figurehead
        guns = []
        for z in range(-40, 72, 14):
            for sx in (-1, 1):
                guns.append(((sx * (W2 + 0.2), 3.6, z), (0.5, 2.4, 2.6)))
        made.append(blocks("GunPort", guns))
        muzzles = []
        for z in range(-40, 72, 14):
            for sx in (-1, 1):
                muzzles.append(((sx * (W2 + 1.6), 3.6, z), (2.8, 1.2, 1.2)))
        made.append(blocks("Metal", muzzles))
        pass  # (no bowsprit: it floated out over the pier)
        pass  # (no figurehead: it sat right in front of the boarding pier)
    if n >= 4:
        # stern gallery: a row of glowing windows on the stern face under the quarterdeck rail, lanterns
        wins = []
        for x in range(-24, 25, 8):
            wins.append(((x, DECK + 4.5, STERN + 0.2), (4.6, 3.6, 0.5)))
        made.append(blocks("Glass", wins))
        frames = []
        for x in range(-28, 29, 8):
            frames.append(((x, DECK + 4.5, STERN + 0.4), (0.9, 5.2, 0.6)))
        frames.append(((0, DECK + 7.4, STERN + 0.4), (58, 0.9, 0.6)))
        frames.append(((0, DECK + 1.6, STERN + 0.4), (58, 0.9, 0.6)))
        made.append(blocks("Gold" if n >= 5 else "HullDark", frames))
        lamps = [((sx * 30, DECK + 12.5, STERN + 1.6), (1.6, 2.2, 1.6)) for sx in (-1, 1)]
        lamps += [((sx * (W2 + 1.2), DECK + 1.5, z), (1.2, 1.6, 1.2)) for sx in (-1, 1) for z in (-50, 0, 50)]
        made.append(blocks("Lantern", lamps))
        # a jib sail from the bowsprit to the deck
        pass  # (no jib sail either)
    if n >= 5:
        made.append(band("Gold", TOP - 1.3, TOP + 0.1, 0.32))
        made.append(band("Gold", -1.1, 0.7, 0.3))
        pass
        # banners hanging off the hull sides
        flags = []
        for z in (-30, 10, 50):
            for sx in (-1, 1):
                flags.append(((sx * (W2 + 0.5), DECK - 5, z), (0.3, 7, 4)))
        made.append(blocks("Banner", flags))
    return export_stage(n)


def export_stage(n):
    made = []
    # alignment markers (hidden in game)
    made.append(blocks("Anchor", [((0, 0, 0), (1, 1, 1))]))
    made.append(blocks("AnchorZ", [((0, 0, 100), (1, 1, 1))]))
    made.append(blocks("AnchorY", [((0, 100, 0), (1, 1, 1))]))
    # apply modifiers so the FBX carries real geometry
    for ob in bpy.context.scene.objects:
        bpy.context.view_layer.objects.active = ob
        for m in list(ob.modifiers):
            ob.select_set(True)
            bpy.ops.object.modifier_apply(modifier=m.name)
            ob.select_set(False)
    # give every object a unique name (Gold, Gold.001 ...): keep the class before the dot
    path = os.path.join(OUT, f"Ship{n}.fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=False, axis_forward="-Z", axis_up="Y", apply_unit_scale=True, global_scale=1.0 / 12.17598, object_types={"MESH"}, mesh_smooth_type="FACE")
    tris = sum(len(o.data.polygons) for o in bpy.context.scene.objects)
    return {"stage": n, "faces": tris, "objects": len(bpy.context.scene.objects)}


os.makedirs(OUT, exist_ok=True)
result = [build_stage(n) for n in range(1, 6)]
print("SHIPS", result)
