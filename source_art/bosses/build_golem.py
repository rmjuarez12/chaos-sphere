"""Models the magma golem in Blender and exports it for the game.
Run: blender --background --python build_golem.py -- <folder to write the three golem_*.glb to>

Uses the tools of the characters (chibi_parts.py), but in the game's own coordinates:
metres, x to its left, y up and z ahead of it. What the ball rolls on follows the solid
shapes of LavaGolem and GolemArm: the tops of the arm and of the chest stay flat.
Its eyes are drawn by a shader (golem_face.gdshader); lava_golem.gd moves the parts."""
import os
import random
import sys
from math import cos, pi, sin

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "characters"))
sys.dont_write_bytecode = True
import chibi_parts
from chibi_parts import MATERIALS, Part, export, start

chibi_parts.place = lambda x, y, z: Vector((x, -z, y))
NAMES = ["rock", "face", "iron", "bronze", "hot", "mouth", "tooth"]
CORNERS = [(0.72, 1), (1, 0.6), (1, -0.6), (0.72, -1), (-0.72, -1), (-1, -0.6), (-1, 0.6), (-0.72, 1)]


def hull(part, points, material, bevel):
    """A hewn rock around the points, with worn edges."""
    bm = bmesh.new()
    for p in points:
        bm.verts.new(chibi_parts.place(*p))
    made = bmesh.ops.convex_hull(bm, input=list(bm.verts))
    bmesh.ops.delete(bm, geom=list({v for v in made["geom_interior"] + made["geom_unused"] if isinstance(v, bmesh.types.BMVert)}), context="VERTS")
    bmesh.ops.dissolve_limit(bm, angle_limit=0.2, verts=bm.verts, edges=bm.edges)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=3, profile=0.5, affect="EDGES", clamp_overlap=True)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    index = MATERIALS.index(material)
    known = {v: part.bm.verts.new(v.co) for v in bm.verts}
    for f in bm.faces:
        face = part.bm.faces.new([known[v] for v in f.verts])
        face.material_index = index
        face.smooth = True
    bm.free()


def boulder(part, c, r, material, seed, count=30, bevel=0.28, power=2.7, rough=0.07):
    """Roundish, a bit boxy."""
    pick = random.Random(seed)
    points = []
    for i in range(count):
        up = 1 - 2 * (i + 0.5) / count
        turn = i * 2.39996 + pick.uniform(-0.15, 0.15)
        flat = (1 - up * up) ** 0.5
        v = (cos(turn) * flat, up, sin(turn) * flat)
        size = sum(abs(k) ** power for k in v) ** (-1 / power) * pick.uniform(1 - rough, 1)
        points.append(tuple(c[k] + r[k] * v[k] * size for k in range(3)))
    hull(part, points, material, bevel)


def outlines(rings, upright):
    """The same corners as RockHull: (half width, half height, middle, place along)."""
    points = []
    for w, h, m, at in rings:
        for x, y in CORNERS:
            points.append((x * w, at, y * h + m) if upright else (x * w, y * h + m, at))
    return points


def spike(part, points, radii, split=0.55):
    """Cooled lava, still hot at its tip."""
    steps = 12
    pts, rs = [], []
    a, b, c = (Vector(p) for p in points)
    for i in range(steps + 1):
        t = i / steps
        pts.append(a * (1 - t) ** 2 + b * 2 * t * (1 - t) + c * t * t)
        rs.append(max(radii * (1 - t) ** 0.8, 0.04))
    cut = int(steps * split)
    part.tube(pts[:cut + 1], rs[:cut + 1], "rock", segments=7)
    part.tube(pts[cut:], rs[cut:], "hot", segments=7)


def ring(part, c, r, thick, material, rivets=0):
    """A round frame that faces ahead."""
    rows = []
    for k in range(41):
        t = 2 * pi * k / 40
        rows.append([(c[0] + (r + thick * cos(s)) * cos(t), c[1] + (r + thick * cos(s)) * sin(t), c[2] + thick * 0.8 * sin(s)) for s in (2 * pi * j / 10 for j in range(10))])
    part.grid(rows, material, caps=False)
    for k in range(rivets):
        t = 2 * pi * (k + 0.5) / rivets
        part.ellipsoid((c[0] + r * cos(t), c[1] + r * sin(t), c[2] + thick * 0.75), (0.15, 0.15, 0.12), "iron", 12, 8)


def finish():
    for thing in bpy.context.scene.objects:
        bpy.context.view_layer.objects.active = thing
        modifier = thing.modifiers.new("Normals", "WEIGHTED_NORMAL")
        modifier.keep_sharp = True
        bpy.ops.object.modifier_apply(modifier=modifier.name)


def body(target):
    start(1.0, 0.0, NAMES)
    torso = Part("Torso", (0, 0, 0))
    hull(torso, outlines([(3.0, 2.2, 0, -5.0), (3.4, 2.7, 0, 0), (4.3, 3.1, 0, 4.2), (3.9, 3.0, 0, 7.4)], True), "rock", 0.4)
    # The furnace in its chest.
    torso.ellipsoid((0, 4.9, 2.7), (1.75, 1.75, 0.5), "iron")
    ring(torso, (0, 4.9, 3.05), 1.95, 0.3, "bronze", 10)
    # A belt of iron, with a buckle that shows the fire.
    hull(torso, outlines([(3.62, 2.9, 0, 0.55), (3.78, 3.0, 0, 1.75)], True), "iron", 0.16)
    hull(torso, [(x, y, z) for x in (-0.95, 0.95) for y in (0.4, 1.9) for z in (2.8, 3.25)], "bronze", 0.16)
    hull(torso, [(x * 0.5, 1.15 + y * 0.5, z) for x, y in ((-1, 0), (0, 1), (1, 0), (0, -1)) for z in (3.1, 3.4)], "hot", 0.05)
    torso.build()

    # Seen when its head goes up. Around the same origin as the head.
    neck = Part("Neck", (0, 0, 0))
    hull(neck, outlines([(2.3, 1.75, -0.1, -0.6), (1.75, 1.4, -0.1, 0.5), (1.6, 1.3, -0.2, 2.0)], True), "rock", 0.3)
    neck.build()

    shoulder = Part("Shoulder", (0, 0, 0))
    boulder(shoulder, (0.1, 0, 0), (2.2, 2.05, 2.1), "rock", 4)
    # The left one: out is +x. The other one is turned around.
    spike(shoulder, [(0.7, 1.3, 0), (1.3, 2.5, 0), (1.25, 3.3, 0)], 0.72)
    shoulder.build()

    head = Part("Head", (0, 0, 0))
    boulder(head, (0, 1.2, -0.3), (2.1, 1.7, 1.7), "rock", 21)
    head.ellipsoid((0, 1.25, 1.3), (2.15, 1.15, 1.9), "mouth")
    for side in (-1, 1):
        head.tube([(side * 1.15, 1.75, 3.15), (side * 1.15, 1.2, 3.3), (side * 1.1, 0.62, 3.3)], [0.4, 0.3, 0.05], "tooth", segments=8)
        spike(head, [(side * 2.0, 4.6, 0.5), (side * 3.5, 5.6, 0.6), (side * 2.75, 7.5, 0.9)], 0.95)
        boulder(head, (side * 2.95, 2.5, 0.7), (0.75, 1.15, 1.3), "rock", 30 + side, 18, 0.16)
    for x, high, size in ((-1.0, 6.5, 0.6), (0, 7.1, 0.75), (1.0, 6.5, 0.6)):
        spike(head, [(x, 4.9, 1.4), (x * 1.1, 5.9, 1.5), (x * 1.15, high, 1.1)], size)
    thing = head.build()

    # Of its own, as its eyes are on it.
    skull = Part("Skull", (0, 0, 0), thing)
    points = []
    for y, w, back, front in ((1.5, 2.45, -1.5, 3.3), (2.6, 3.15, -1.9, 3.65), (4.2, 3.05, -1.8, 3.5), (5.35, 2.0, -1.0, 2.6)):
        for x, z in ((0.62, 1), (1, 0.45), (1, -0.5), (0.6, -1), (-0.6, -1), (-1, -0.5), (-1, 0.45), (-0.62, 1)):
            middle, half = (back + front) / 2, (front - back) / 2
            points.append((x * w, y, middle + z * half))
    hull(skull, points, "face", 0.42)
    skull.build()

    for side, name in ((-1, "Left"), (1, "Right")):
        # As seen by the player: the left one is at -x.
        brow = Part("Brow" + name, (side * 1.3, 4.2, 3.4), thing)
        hull(brow, [(side * x, y, z) for x, y, z in ((0.25, 4.0, 3.3), (0.25, 4.5, 3.3), (0.25, 4.05, 4.1), (0.3, 4.45, 4.0), (1.5, 4.05, 3.2), (1.4, 4.8, 3.0), (1.5, 4.15, 4.15), (1.4, 4.75, 3.95),
            (2.7, 4.2, 2.2), (2.6, 4.7, 2.2), (2.65, 4.25, 3.2), (2.5, 4.7, 3.1))], "rock", 0.14)
        brow.build()

    jaw = Part("Jaw", (0, 0, 0), thing)
    points = []
    for y, w, back, front in ((-0.35, 1.5, 0.2, 2.9), (0.35, 2.45, -0.6, 3.6), (1.3, 2.6, -0.8, 3.5)):
        for x, z in ((0.6, 1), (1, 0.45), (1, -0.5), (0.6, -1), (-0.6, -1), (-1, -0.5), (-1, 0.45), (-0.6, 1)):
            points.append((x * w, y, (back + front) / 2 + z * (front - back) / 2))
    hull(jaw, points, "rock", 0.3)
    for side in (-1, 1):
        jaw.tube([(side * 2.0, 1.0, 3.0), (side * 2.15, 1.7, 3.25), (side * 2.0, 2.45, 3.45)], [0.5, 0.4, 0.05], "tooth", segments=8)
    jaw.build()

    for side, name in ((-1, "Left"), (1, "Right")):
        # Half of a round furnace door. Its straight edge is at the other half.
        door = Part("Door" + name, (0, 0, 0))
        edge = -side * 0.86
        arc = [(edge + side * 1.72 * cos(t), 1.72 * sin(t)) for t in (-pi / 2 + pi * k / 14 for k in range(15))]
        hull(door, [(x, y, z) for x, y in arc for z in (-0.25, 0.22)], "iron", 0.07)
        rim = [(edge + side * 1.6 * cos(t), 1.6 * sin(t), 0.25) for t in (-pi / 2 + pi * k / 20 for k in range(21))]
        door.tube(rim, [0.15] * 21, "bronze", wide=(0, 0, 1), segments=10)
        for y, reach in ((-0.72, 0.95), (0, 1.2), (0.72, 0.95)):
            hull(door, [(edge + side * x, y + h, z) for x in (0.2, reach) for h in (-0.15, 0.15) for z in (0.15, 0.3)], "hot", 0.05)
        door.build()
    finish()
    export(target)


def arm(target):
    start(1.0, 0.0, NAMES)
    length, fist = 14.2, 14.2 - 4.6
    thing = Part("Arm", (0, 0, 0))
    hull(thing, outlines([(1.2, 0.7, -0.7, 0), (1.5, 0.95, -0.95, 3.0), (1.5, 1.05, -1.05, fist + 1)], False), "rock", 0.18)
    boulder(thing, (0, -1.4, 0.7), (1.55, 1.36, 1.5), "rock", 8, 26, 0.22)
    # An iron cuff before the wrist, hardly higher than the arm.
    hull(thing, outlines([(1.72, 1.16, -1.13, 7.3), (1.78, 1.2, -1.17, 9.2)], False), "iron", 0.1)
    for z in (7.45, 9.05):
        hull(thing, outlines([(1.82, 1.23, -1.18, z - 0.17), (1.82, 1.23, -1.18, z + 0.17)], False), "bronze", 0.06)
    thing.build()

    hand = Part("Fist", (0, 0, 0))
    hull(hand, outlines([(1.7, 1.15, -1.15, fist), (2.3, 1.6, -1.6, fist + 1.0), (2.3, 1.6, -1.6, length - 0.9), (1.9, 1.2, -1.2, length)], False), "rock", 0.3)
    for i in range(4):
        x = -1.68 + 1.12 * i
        boulder(hand, (x, -2.75, 12.75), (0.6, 0.85, 1.3), "rock", 40 + i, 20, 0.16)
        boulder(hand, (x, -1.75, 13.75), (0.6, 0.95, 0.72), "rock", 50 + i, 20, 0.16)
    boulder(hand, (-2.2, -2.5, 11.3), (0.75, 0.8, 1.3), "rock", 60, 20, 0.18)
    hand.build()
    finish()
    export(target)


def upper_arm(target):
    """Stones between the shoulder and the elbow, each around its own middle, with the arm along z.
    golem_upper_arm.gd lines them up; their sizes are its RADII."""
    start(1.0, 0.0, NAMES)
    for i, r in enumerate((1.6, 1.5, 1.35, 1.2)):
        stone = Part("Stone%d" % (i + 1), (0, 0, 0))
        boulder(stone, (0, 0, 0), (r, r, r * 1.05), "rock", 70 + i, 26, 0.24, 3.2, 0.05)
        if i == 1:
            hull(stone, outlines([(r * 1.06, r * 1.06, 0, -0.45), (r * 1.06, r * 1.06, 0, 0.45)], False), "iron", 0.1)
            for z in (-0.45, 0.45):
                hull(stone, outlines([(r * 1.1, r * 1.1, 0, z - 0.13), (r * 1.1, r * 1.1, 0, z + 0.13)], False), "bronze", 0.05)
        stone.build()
    finish()
    export(target)


folder = sys.argv[sys.argv.index("--") + 1]
body(os.path.join(folder, "golem_body.glb"))
arm(os.path.join(folder, "golem_arm.glb"))
upper_arm(os.path.join(folder, "golem_upper_arm.glb"))
