"""Models the Warden's armor in Blender and exports it for the game.
Run: blender --background --python build_warden.py -- <folder to write warden.glb to>

Uses the tools of the characters (chibi_parts.py), but in the game's own coordinates:
metres, y up and z ahead of it. Every part is an object of its own with its origin at the
joint of WardenBody that it hangs from; limbs hang straight down, with their front at z.
Its eyes are drawn by a shader (warden_face.gdshader), and its cape is made in the game."""
import os
import sys
from math import asin, cos, pi, sin

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "characters"))
sys.dont_write_bytecode = True
import chibi_parts
from chibi_parts import MATERIALS, Part, export, start

chibi_parts.place = lambda x, y, z: Vector((x, -z, y))
ORIGIN = (0, 0, 0)


def hull(part, points, material, bevel=0.05):
    """A plate around the points, with worn edges."""
    bm = bmesh.new()
    for p in points:
        bm.verts.new(chibi_parts.place(*p))
    made = bmesh.ops.convex_hull(bm, input=list(bm.verts))
    bmesh.ops.delete(bm, geom=list({v for v in made["geom_interior"] + made["geom_unused"] if isinstance(v, bmesh.types.BMVert)}), context="VERTS")
    bmesh.ops.dissolve_limit(bm, angle_limit=0.03, verts=bm.verts, edges=bm.edges)
    if bevel:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, profile=0.5, affect="EDGES", clamp_overlap=True)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    known = {v: part.bm.verts.new(v.co) for v in bm.verts}
    for f in bm.faces:
        face = part.bm.faces.new([known[v] for v in f.verts])
        face.material_index = MATERIALS.index(material)
        face.smooth = True
    bm.free()


def bend(a, b, c, steps=12):
    a, b, c = Vector(a), Vector(b), Vector(c)
    return [a * (1 - t) ** 2 + b * 2 * t * (1 - t) + c * t * t for t in (i / steps for i in range(steps + 1))]


def horn(part, points, radius, material, power=0.8, segments=10):
    pts = bend(*points)
    part.tube(pts, [max(radius * (1 - i / 12) ** power, 0.015) for i in range(13)], material, segments=segments)


def hoop(part, y, rx, rz, thick, material, d=0.0, tall=1.0, segments=36):
    """A band around something upright."""
    rows = []
    for k in range(segments + 1):
        t = 2 * pi * k / segments
        rows.append([((rx + thick * cos(s)) * cos(t), y + thick * tall * sin(s), d + (rz + thick * cos(s)) * sin(t)) for s in (2 * pi * j / 8 for j in range(8))])
    part.grid(rows, material, caps=False)


def almond(part, c, wide, high, thick, material, facing="z"):
    """An eye's outline, with a point on both sides."""
    points = []
    for k in range(-6, 7):
        x = k / 6
        y = (1 - abs(x) ** 1.7) * high
        for up in (-1, 1):
            for deep, grow in ((-thick, 1.0), (thick * 0.4, 1.0), (thick, 0.82)):
                at = (x * wide * grow, y * up * grow, deep)
                points.append((c[0] + at[0], c[1] + at[1], c[2] + at[2]) if facing == "z" else (c[0] + at[2], c[1] + at[1], c[2] + at[0]))
    hull(part, points, material, 0.02)


def finish():
    for thing in bpy.context.scene.objects:
        bpy.context.view_layer.objects.active = thing
        modifier = thing.modifiers.new("Normals", "WEIGHTED_NORMAL")
        modifier.keep_sharp = True
        bpy.ops.object.modifier_apply(modifier=modifier.name)


# ---------------------------------------------------------------- head
# (height, half width, half depth, half of the opening in front)
HELMET = [(0.0, 0.98, 0.98, 0.1), (0.1, 1.1, 1.1, 0.12), (0.4, 1.33, 1.32, 0.17), (0.62, 1.44, 1.42, 0.24), (0.8, 1.5, 1.47, 0.5),
          (0.95, 1.53, 1.5, 1.05), (1.15, 1.56, 1.52, 1.24), (1.5, 1.57, 1.53, 1.25), (1.72, 1.55, 1.52, 1.16)]


def head():
    void = Part("Face", ORIGIN)
    void.ellipsoid((0, 1.18, 0.0), (1.42, 1.25, 1.4), "face", 40, 26)
    void.build()
    helmet = Part("Helmet", ORIGIN)
    helmet.coat([(y, rx, rz, 0, gap) for y, rx, rz, gap in HELMET], "steel", 0.16, 56)
    # Gold around the opening.
    for side in (-1, 1):
        edge = []
        for y, rx, rz, gap in HELMET:
            t = pi / 2 - side * asin(gap / rx)
            edge.append((rx * cos(t) * 0.99, y, rz * sin(t) * 1.0))
        helmet.tube(edge, [0.085] * len(edge), "gold", segments=8)
    helmet.loft([(1.66, 1.5, 1.47, 0), (1.72, 1.63, 1.6, 0), (1.84, 1.64, 1.61, 0), (2.1, 1.5, 1.47, 0), (2.38, 1.18, 1.16, 0), (2.56, 0.76, 0.75, 0), (2.64, 0.3, 0.3, 0)], "steel", 44, 2.15)
    # A comb over the top, back to the neck.
    comb = [(0, y, z) for y, z in ((2.1, 1.46), (2.36, 1.19), (2.57, 0.74), (2.67, 0.3), (2.69, 0), (2.67, -0.3), (2.57, -0.74), (2.36, -1.19), (2.1, -1.5), (1.84, -1.62), (1.5, -1.56), (1.0, -1.53), (0.5, -1.38), (0.1, -1.1))]
    helmet.tube(comb, [0.12] * len(comb), "gold", segments=8)
    hoop(helmet, 0.06, 1.06, 1.06, 0.1, "gold")
    for side in (-1, 1):
        # Where its horns will break through.
        helmet.ellipsoid((side * 1.47, 1.75, 0.0), (0.24, 0.42, 0.42), "iron", 18, 10)
        helmet.ellipsoid((side * 1.63, 1.75, 0.0), (0.12, 0.2, 0.2), "gold", 14, 8)
        for k in range(3):
            helmet.box((side * (0.62 + k * 0.21), 0.42, 1.19 - k * 0.15), (0.07, 0.3, 0.14), 0.03, "iron")
    helmet.build()
    crown = Part("Crown", ORIGIN)
    crown.loft([(1.83, 1.62, 1.6, 0), (1.87, 1.74, 1.72, 0), (2.17, 1.72, 1.7, 0), (2.21, 1.52, 1.5, 0)], "gold", 44, 2.05)
    for k in range(7):
        t = 2 * pi * k / 7 + pi / 2
        tall = 1.15 if k == 0 else 0.8
        wide = 0.4 if k == 0 else 0.33
        out, aside = Vector((cos(t), 0, sin(t))), Vector((-sin(t), 0, cos(t)))
        points = []
        for share, lift in ((1.0, 0.0), (0.95, 0.3), (0.06, 1.0)):
            for s in (-1, 1):
                for deep in (-0.09, 0.09):
                    p = out * (1.6 + 0.3 * lift + deep * (1 - 0.7 * lift)) + aside * s * wide * share
                    points.append((p.x, 2.1 + tall * lift, p.z))
        hull(crown, points, "gold", 0.03)
        if k:
            crown.ellipsoid(tuple(out * 1.76 + Vector((0, 2.02, 0))), (0.11, 0.11, 0.11), "iron", 12, 8)
    almond(crown, (0, 2.24, 1.76), 0.34, 0.36, 0.12, "iron")
    crown.ellipsoid((0, 2.24, 1.84), (0.2, 0.25, 0.13), "glow", 18, 12)
    crown.build()
    for side, name in ((-1, "BrowL"), (1, "BrowR")):
        brow = Part(name, ORIGIN)
        # Thick toward its nose.
        points = []
        for x, low, high, z in ((-0.6, -0.17, 0.2, 0.06), (0.1, -0.1, 0.2, 0.0), (0.68, 0.02, 0.17, -0.3)):
            for deep in (-0.1, 0.1):
                points += [(x * side, low, z + deep), (x * side, high, z + deep)]
        hull(brow, points, "gold", 0.05)
        brow.build()
    for side, name in ((-1, "HornL"), (1, "HornR")):
        long = Part(name, ORIGIN)
        for material, a, b in (("iron", 0, 9), ("gold", 9, 12)):
            pts = bend((side * 0.05, 0, 0), (side * 1.15, 0.3, 0.05), (side * 0.5, 2.55, 0.25))
            radii = [0.42 * (1 - i / 12) ** 0.75 + 0.02 for i in range(13)]
            long.tube(pts[a:b + 1], radii[a:b + 1], material, segments=14)
        pts = bend((side * 0.05, 0, 0), (side * 1.15, 0.3, 0.05), (side * 0.5, 2.55, 0.25))
        for i in (2, 4, 6):
            ridge = [pts[i], pts[i] + (pts[i + 1] - pts[i]) * 0.45]
            long.tube(ridge, [0.42 * (1 - i / 12) ** 0.75 + 0.07] * 2, "gold", segments=14)
        long.build()
    stump = Part("HornStump", ORIGIN)
    pts = bend((0.05, 0, 0), (1.15, 0.3, 0.05), (0.5, 2.55, 0.25))[:5]
    stump.tube(pts, [0.42 * (1 - i / 12) ** 0.75 + 0.02 for i in range(5)], "iron", segments=9)
    stump.tube([pts[2], pts[2].lerp(pts[3], 0.45)], [0.43, 0.43], "gold", segments=14)
    tip = pts[-1]
    for k in range(5):
        t = 2 * pi * k / 5
        horn(stump, (tip + Vector((cos(t) * 0.16, -0.08, sin(t) * 0.16)), tip + Vector((cos(t) * 0.17, 0.05, sin(t) * 0.17)), tip + Vector((cos(t) * 0.2, 0.2 + 0.12 * (k % 2), sin(t) * 0.2))), 0.12, "iron", 1.0, 5)
    stump.build()


# ---------------------------------------------------------------- torso
CHEST = [(0.5, 1.08, 1.0), (0.56, 1.2, 1.1), (0.95, 1.36, 1.24), (1.5, 1.72, 1.5), (2.05, 1.93, 1.62), (2.5, 1.86, 1.52), (2.8, 1.55, 1.24), (2.98, 1.05, 0.9)]


def torso():
    core = Part("Core", ORIGIN)
    for k in range(4):
        y = 0.2 + k * 0.27
        core.loft([(y - 0.17, 0.82, 0.76, 0), (y - 0.1, 0.98, 0.9, 0), (y + 0.1, 0.98, 0.9, 0), (y + 0.17, 0.82, 0.76, 0)], "iron", 28, 2.2)
    core.capsule((-1.75, 2.5, -0.15), (1.75, 2.5, -0.15), 0.42, "iron")
    core.loft([(2.6, 0.9, 0.8, 0), (3.0, 0.72, 0.68, 0), (3.5, 0.66, 0.64, 0)], "iron", 24)
    # A cage, open in front.
    for k in range(3):
        y = 1.25 + k * 0.5
        r = (1.12, 1.27, 1.22)[k]
        for side in (-1, 1):
            pts = []
            for i in range(13):
                t = -pi / 2 + side * 0.15 + side * (pi - 0.62) * i / 12
                pts.append((r * cos(t), y + 0.16 * sin(pi * i / 12), r * 0.95 * sin(t)))
            core.tube(pts, [0.14 * (1 - 0.6 * (i / 12) ** 3) for i in range(13)], "gold" if k == 1 else "iron", segments=8)
    core.build()
    back = Part("Back", ORIGIN)
    share = (0.96, 1.0, 0.86, 0.99, 0.84, 0.98, 0.9, 0.97)
    back.coat([(y, rx * 0.95, rz * 0.95, 0, rx * 0.95 * s) for (y, rx, rz), s in zip(CHEST, share)], "steel", 0.14, 30)
    back.build()
    plate = Part("Breastplate", ORIGIN)
    plate.loft([(y, rx, rz, 0) for y, rx, rz in CHEST], "steel", 44, 2.3)
    hoop(plate, 0.6, 1.22, 1.12, 0.14, "gold", tall=1.3)
    # Edges that run down from its shoulders to its belt, and its eye between them.
    for side in (-1, 1):
        pts = []
        for i in range(13):
            t = i / 12
            y = 2.72 - 2.05 * t
            (ya, xa, za), (yb, xb, zb) = next((a, b) for a, b in zip(CHEST, CHEST[1:]) if a[0] <= y <= b[0])
            s = (y - ya) / (yb - ya)
            rx, rz = xa + (xb - xa) * s, za + (zb - za) * s
            x = side * (1.22 * (1 - t) ** 0.8 + 0.12)
            pts.append((x, y, rz * max(1 - (abs(x) / rx) ** 2.3, 0.0) ** (1 / 2.3)))
        plate.tube(pts, [0.09] * 13, "gold", segments=8)
    almond(plate, (0, 1.95, 1.6), 0.86, 0.62, 0.17, "gold")
    almond(plate, (0, 1.95, 1.7), 0.66, 0.43, 0.12, "iron")
    plate.ellipsoid((0, 1.95, 1.74), (0.36, 0.36, 0.2), "glow", 24, 14)
    almond(plate, (0, 1.95, 1.9), 0.07, 0.26, 0.05, "iron")
    plate.build()
    collar = Part("Collar", ORIGIN)
    collar.loft([(2.62, 1.66, 1.38, 0), (2.68, 1.76, 1.48, 0), (2.84, 1.74, 1.46, 0), (3.06, 1.36, 1.22, 0), (3.2, 1.28, 1.2, 0), (3.22, 1.05, 1.0, 0)], "gold", 44, 2.2)
    for k in range(9):
        t = pi / 2 + (k - 4) * 0.34
        out = Vector((cos(t) * 1.66, 0, sin(t) * 1.4))
        aside = Vector((-sin(t), 0, cos(t)))
        points = []
        for y, wide, more in ((2.82, 0.24, 0.02), (2.5, 0.2, 0.06), (2.28, 0.03, 0.04)):
            for s in (-1, 1):
                for deep in (-0.06, 0.08):
                    p = out * (1 + (more + deep) / 1.6) + aside * s * wide
                    points.append((p.x, y, p.z))
        hull(collar, points, "gold", 0.03)
    collar.build()
    belt = Part("Belt", ORIGIN)
    belt.ellipsoid((0, 0, 0), (1.08, 1.0, 1.02), "iron", 28, 16)
    belt.loft([(0.2, 1.5, 1.5, 0), (0.26, 1.68, 1.68, 0), (0.44, 1.64, 1.64, 0), (0.5, 1.35, 1.35, 0), (0.66, 1.12, 1.1, 0)], "gold", 40, 2.0)
    almond(belt, (0, 0.34, 1.66), 0.5, 0.36, 0.14, "iron")
    belt.ellipsoid((0, 0.34, 1.76), (0.2, 0.2, 0.12), "glow", 16, 10)
    belt.build()
    # The plates around its waist: widths and lengths as in WardenBody.
    for name, width, length, material in (("PlateFront", 0.8, 1.75, "steel"), ("PlateSide", 1.35, 1.75, "steel"), ("PlateInner", 1.2, 1.25, "iron")):
        plate = Part(name, ORIGIN)
        w = width * 0.5
        rows = [(0.0, 0.86), (-length * 0.45, 0.97), (-length * 0.8, 1.0), (-length * 0.93, 0.72), (-length, 0.28)]
        for grow, deep, color in ((1.0, 0.045, "gold"), (0.8, 0.09, material)):
            points = []
            for y, share in rows:
                y = y if grow == 1.0 else y * 0.9 - 0.02
                for s in (-1, 1):
                    points += [(s * w * share * (grow if grow == 1.0 else 1 - 0.1 / w), y, -deep), (s * w * share * (grow if grow == 1.0 else 1 - 0.1 / w), y, deep)]
                points.append((0, y, deep + 0.06))
            hull(plate, points, color, 0.025)
        plate.build()


# ---------------------------------------------------------------- limbs
def arms():
    for side, name in ((-1, "L"), (1, "R")):
        # A dome, two plates below it, and a horn.
        pauldron = Part("Pauldron" + name, ORIGIN)
        x = side * 0.2
        pauldron.ellipsoid((x, 0.1, 0), (1.18, 1.1, 1.22), "steel", 36, 22)
        rows = []
        for k in range(41):
            t = 2 * pi * k / 40
            rows.append([(x + (1.17 + 0.11 * cos(s)) * cos(t), -0.08 + 0.15 * sin(s), (1.21 + 0.11 * cos(s)) * sin(t)) for s in (2 * pi * j / 8 for j in range(8))])
        pauldron.grid(rows, "gold", caps=False)
        pauldron.loft([(-0.95, 0.95, 1.0, 0), (-0.9, 1.06, 1.1, 0), (-0.45, 1.14, 1.18, 0), (-0.3, 1.0, 1.0, 0)], "iron", 32, 2.2, x * 0.7)
        horn(pauldron, ((side * 0.8, 0.65, 0), (side * 1.55, 1.15, 0), (side * 1.5, 2.0, 0)), 0.42, "gold", 0.85, 12)
        hoop_at = Vector((side * 0.84, 0.74, 0))
        pauldron.ellipsoid(tuple(hoop_at), (0.52, 0.34, 0.52), "iron", 20, 10)
        for k in (-1, 1):
            horn(pauldron, ((side * 0.95, 0.4, k * 0.66), (side * 1.45, 0.65, k * 0.86), (side * 1.55, 1.1, k * 0.9)), 0.24, "gold", 0.9, 9)
        pauldron.build()
    upper = Part("UpperArm", ORIGIN)
    upper.ellipsoid((0, 0, 0), (0.72, 0.72, 0.72), "iron", 24, 14)
    for k in range(4):
        y = -0.55 - k * 0.4
        r = 0.62 - 0.02 * k
        upper.loft([(y - 0.25, r - 0.1, r - 0.1, 0), (y - 0.16, r, r, 0), (y + 0.14, r, r, 0), (y + 0.25, r - 0.1, r - 0.1, 0)], "iron", 22, 2.0)
    upper.build()
    # The same for both arms: the front is where the elbow points.
    fore = Part("Forearm", ORIGIN)
    fore.ellipsoid((0, 0, 0), (0.64, 0.64, 0.64), "gold", 24, 14)
    horn(fore, ((0, 0.05, 0.42), (0, 0.12, 0.76), (0, 0.38, 0.9)), 0.28, "gold", 0.9, 9)
    fore.loft([(-1.86, 0.7, 0.7, 0), (-1.8, 0.82, 0.82, 0), (-1.5, 0.8, 0.8, 0), (-0.75, 0.67, 0.67, 0), (-0.3, 0.64, 0.64, 0), (-0.2, 0.5, 0.5, 0)], "steel", 28, 2.2)
    hoop(fore, -1.76, 0.82, 0.82, 0.09, "gold", tall=1.5, segments=28)
    hoop(fore, -0.5, 0.68, 0.68, 0.07, "gold", segments=24)
    points = []
    for y, w, z in ((-0.62, 0.05, 0.72), (-1.1, 0.32, 0.8), (-1.58, 0.05, 0.87)):
        for s in (-1, 1):
            points += [(s * w, y, z - 0.15), (s * w * 0.8, y, z + 0.06)]
    hull(fore, points, "iron", 0.03)
    fore.build()
    # A fist, with its knuckles in front.
    fist = Part("Fist", ORIGIN)
    fist.ellipsoid((0, -2.38, -0.02), (0.68, 0.64, 0.62), "iron", 24, 14)
    for k in range(4):
        x = (k - 1.5) * 0.32
        fist.capsule((x, -2.3, 0.42), (x, -2.78, 0.3), 0.19, "iron")
        fist.capsule((x, -2.84, 0.22), (x, -2.84, -0.22), 0.18, "iron")
        fist.ellipsoid((x, -2.34, 0.58), (0.15, 0.2, 0.13), "steel", 12, 8)
    fist.build()


def legs():
    thigh = Part("Thigh", ORIGIN)
    thigh.loft([(-2.05, 0.5, 0.5, 0), (-1.8, 0.62, 0.64, 0), (-1.1, 0.7, 0.72, 0), (-0.4, 0.68, 0.7, 0), (0.0, 0.5, 0.5, 0)], "iron", 26, 2.2)
    thigh.loft([(-1.72, 0.66, 0.66, 0.04), (-1.66, 0.72, 0.74, 0.04), (-0.9, 0.76, 0.78, 0.02), (-0.5, 0.72, 0.74, 0), (-0.45, 0.6, 0.6, 0)], "steel", 26, 2.3)
    thigh.build()
    shin = Part("Shin", ORIGIN)
    shin.ellipsoid((0, 0, 0), (0.56, 0.56, 0.56), "iron", 20, 12)
    for k in range(4):
        y = -0.5 - k * 0.42
        shin.loft([(y - 0.25, 0.42, 0.42, 0), (y - 0.15, 0.52, 0.52, 0), (y + 0.15, 0.52, 0.52, 0), (y + 0.25, 0.42, 0.42, 0)], "iron", 20, 2.0)
    shin.build()
    greave = Part("Greave", ORIGIN)
    greave.loft([(-2.1, 0.78, 0.8, 0), (-2.0, 0.92, 0.94, 0), (-1.7, 0.88, 0.9, 0), (-1.0, 0.8, 0.84, 0), (-0.4, 0.8, 0.86, 0), (-0.2, 0.72, 0.76, 0), (-0.14, 0.55, 0.58, 0)], "steel", 32, 2.3)
    # Dark inside, for when it flies off.
    greave.loft([(-2.12, 0.72, 0.74, 0), (-2.06, 0.74, 0.76, 0)], "iron", 32, 2.3)
    hoop(greave, -1.94, 0.9, 0.92, 0.1, "gold", tall=1.4, segments=30)
    greave.ellipsoid((0, 0.0, 0.3), (0.74, 0.66, 0.6), "gold", 26, 16)
    horn(greave, ((0, 0.15, 0.6), (0, 0.35, 1.0), (0, 0.72, 1.1)), 0.28, "gold", 0.9, 9)
    points = []
    for y, w, z in ((-0.5, 0.16, 0.86), (-1.2, 0.13, 0.86), (-1.8, 0.04, 0.95)):
        for s in (-1, 1):
            points += [(s * w, y, z - 0.15), (s * w * 0.3, y, z + 0.12)]
    hull(greave, points, "gold", 0.03)
    greave.build()
    # Origin: the sole.
    foot = Part("Foot", ORIGIN)
    foot.loft([(0.0, 0.76, 1.22, 0.38), (0.06, 0.82, 1.3, 0.38), (0.22, 0.82, 1.3, 0.38), (0.28, 0.72, 1.2, 0.36)], "iron", 32, 2.6)
    for k in range(3):
        z = 0.95 - k * 0.48
        high = 0.62 + k * 0.13
        foot.loft([(0.2, 0.74, 0.52, z), (0.34, 0.77, 0.54, z), (high - 0.16, 0.66, 0.46, z - 0.03), (high, 0.36, 0.26, z - 0.06)], "steel", 24, 2.3)
    foot.ellipsoid((0, 0.34, 1.34), (0.62, 0.34, 0.42), "gold", 24, 14)
    foot.loft([(0.4, 0.62, 0.62, 0.0), (0.72, 0.64, 0.64, 0.0), (0.86, 0.5, 0.5, 0.0)], "iron", 24, 2.0)
    foot.build()


# ---------------------------------------------------------------- sword
def blade_points(grow):
    """Its outline: (along, half height). The blade runs along z, its edges are up and down."""
    return [(0.95 - grow, 0.5 + grow), (1.5, 0.72 + grow), (2.2, 0.56 + grow), (4.6, 0.52 + grow), (6.9, 0.62 + grow), (7.35, 0.6 + grow), (8.5 + grow, 0.02 + grow * 0.3)]


def blade(part, grow, thick, material, bevel):
    rings = blade_points(grow)
    rows = []
    for z, h in rings:
        t = thick * min(1.0, h / 0.35)
        rows.append([(0, h, z), (t, h * 0.62, z), (t, -h * 0.62, z), (0, -h, z), (-t, -h * 0.62, z), (-t, h * 0.62, z)])
    part.grid(rows, material)


def sword():
    grip = Part("Grip", ORIGIN)
    grip.tube([(0, 0, -1.7), (0, 0, 0.7)], [0.19, 0.19], "iron", segments=14)
    for k in range(7):
        grip.tube([(0, 0, -1.45 + k * 0.28), (0, 0, -1.35 + k * 0.28)], [0.225, 0.225], "gold" if k in (0, 6) else "iron", segments=14)
    grip.ellipsoid((0, 0, -1.8), (0.34, 0.34, 0.3), "gold", 18, 12)
    grip.ellipsoid((0, 0, -2.02), (0.22, 0.22, 0.2), "glow", 16, 10)
    # Two wings, and an eye between them, on both sides of the blade.
    for up in (-1, 1):
        pts = bend((0, up * 0.25, 0.75), (0, up * 1.2, 0.5), (0, up * 1.5, 1.6))
        grip.tube(pts, [0.3 * (1 - i / 12) ** 0.7 + 0.02 for i in range(13)], "gold", flat=1.0, segments=10)
        pts = bend((0, up * 0.5, 0.75), (0, up * 1.0, 0.9), (0, up * 0.98, 1.65))
        grip.tube(pts, [0.2 * (1 - i / 12) ** 0.8 + 0.015 for i in range(13)], "gold", segments=8)
    almond(grip, (0, 0, 0.98), 0.78, 0.55, 0.3, "gold", "x")
    almond(grip, (0, 0, 0.98), 0.78, 0.55, -0.3, "gold", "x")
    grip.build()
    eye = Part("SwordEye", ORIGIN)
    eye.ellipsoid((0, 0, 0.98), (0.39, 0.37, 0.45), "sword_eye", 26, 16)
    eye.build()
    steel = Part("Blade", ORIGIN)
    blade(steel, 0.0, 0.17, "steel", 0.0)
    steel.build()
    groove = Part("Fuller", ORIGIN)
    rows = []
    for z, h in ((1.4, 0.05), (1.6, 0.16), (4.6, 0.13), (6.7, 0.1), (7.0, 0.02)):
        rows.append([(0.2, h, z), (0.2, -h, z), (-0.2, -h, z), (-0.2, h, z)])
    groove.grid(rows, "iron")
    groove.build()
    edge = Part("Edge", ORIGIN)
    blade(edge, 0.08, 0.185, "danger", 0.0)
    edge.build()


start(1.0, 0.0, ["steel", "iron", "gold", "glow", "face", "sword_eye", "danger"])
head()
torso()
arms()
legs()
sword()
finish()
export(os.path.join(sys.argv[sys.argv.index("--") + 1], "warden.glb"))
