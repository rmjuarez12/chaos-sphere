"""Models the giant serpent's head in Blender and exports it for the game.
Run: blender --background --python build_serpent.py -- <serpent_head.glb to write>

Uses the tools of the characters, see chibi_parts.py for its coordinates; here a unit is
a centimetre and the origin is the middle of the head. Its eyes are drawn by a shader, see
serpent_head.tscn. Jaw, brows, jewel and feathers are objects of their own, which
serpent_head.gd moves."""
import os
import sys
from math import cos, radians, sin

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "characters"))
sys.dont_write_bytecode = True
from chibi_parts import MATERIALS, Part, export, start


def smooth(thing, material, voxel=0.045, keep=0.3):
    """One soft skin over all of its pieces."""
    bpy.context.view_layer.objects.active = thing
    thing.select_set(True)
    for kind, settings in (("REMESH", dict(mode="VOXEL", voxel_size=voxel, use_smooth_shade=True)), ("SMOOTH", dict(factor=0.5, iterations=14)), ("DECIMATE", dict(ratio=keep))):
        modifier = thing.modifiers.new(kind, kind)
        for key, value in settings.items():
            setattr(modifier, key, value)
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    thing.data.validate()
    for face in thing.data.polygons:
        face.material_index = MATERIALS.index(material)
        face.use_smooth = True
    thing.select_set(False)


def feather(part, root, along, wide, length, width, bend, material, core):
    """Flat, with a round end and a stripe down its middle."""
    root, along, bend = Vector(root), Vector(along).normalized(), Vector(bend)
    steps = 16
    middle = lambda t: root + along * length * t + bend * t * t
    radii = [max(width * (0.42 + 0.58 * sin(min(t * 1.25, 1) * 1.5708)) * (1 - max((t - 0.62) / 0.38, 0) ** 2.4) ** 0.5, 0.8) for t in (i / steps for i in range(steps + 1))]
    part.tube([middle(i / steps) for i in range(steps + 1)], radii, material, 0.24, wide, 16)
    part.tube([middle(0.1 + 0.68 * i / 10) for i in range(11)], [max(width * 0.34 * (1 - (i / 10) ** 3), 0.8) for i in range(11)], core, 1.05, wide, 10)


def rounded(points, radii, steps=14):
    """More points on a smooth curve through these."""
    pts = [Vector((*p, r)) for p, r in zip(points, radii)]
    ends = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
    out = []
    for i in range(steps + 1):
        t = i / steps * (len(pts) - 1)
        k = min(int(t), len(pts) - 2)
        t -= k
        a, b, c, d = ends[k:k + 4]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return [p.to_3d() for p in out], [max(p.w * min(1, 0.45 + 4 * min(i, steps - i) / steps), 0.8) for i, p in enumerate(out)]


def main():
    target = sys.argv[sys.argv.index("--") + 1]
    start(0.01, 0.0, ["skin", "dark", "belly", "mouth", "tongue", "teeth", "coral", "gold", "teal", "blush", "ink", "jewel", "shine"])

    skull = Part("Skull", (0, 0, 0))
    skull.ellipsoid((0, -46, -30), (126, 104, 128), "skin")
    skull.ellipsoid((0, 12, 86), (94, 42, 104), "skin")
    skull.ellipsoid((0, -6, 40), (104, 54, 110), "skin")
    for side in (-1, 1):
        skull.ellipsoid((side * 72, 2, 10), (56, 50, 70), "skin")
        skull.ellipsoid((side * 30, -16, 158), (24, 17, 24), "skin")
    skull = skull.build()
    smooth(skull[0], "skin")

    face = Part("Face", (0, 0, 0), skull)
    face.ellipsoid((0, 14, 72), (80, 44, 106), "mouth")
    for side in (-1, 1):
        face.ellipsoid((side * 29, -27, 174), (7, 6, 7), "ink", 14, 8)
        face.ellipsoid((side * 104, 0, 66), (13, 13, 24), "blush", 20, 10)
        face.tube([(side * 52, 30, 136), (side * 53, 58, 143), (side * 50, 80, 144), (side * 47, 93, 142)], [18, 15, 8.5, 1.5], "teeth")
        face.tube([(side * 74, 30, 84), (side * 74, 50, 86), (side * 72, 64, 86)], [11, 8, 1.2], "teeth")
    rim = Vector((0, -126, 52))
    face.ellipsoid(tuple(rim), (38, 30, 36), "gold")
    face.build()

    jewel = Part("Jewel", tuple(rim + Vector((0, -13, 9))), skull)
    jewel.ellipsoid(tuple(rim + Vector((0, -13, 9))), (29, 25, 28), "jewel", 24, 14)
    jewel.ellipsoid(tuple(rim + Vector((-10, -32, 20))), (7, 5, 6), "shine", 12, 8)
    jewel.build()

    jaw = Part("Jaw", (0, 12, -35), skull)
    jaw.ellipsoid((0, 34, 58), (86, 30, 126), "belly")
    jaw.ellipsoid((0, 22, 60), (71, 21, 108), "mouth")
    tongue = Part("Tongue", (0, 14, 20), None)
    tongue.tube(*rounded([(0, 14, 20), (0, 4, 80), (0, -2, 130), (0, 2, 160)], [22, 24, 22, 16]), "tongue", 0.36)
    for side in (-1, 1):
        tongue.tube(*rounded([(side * 5, 0, 148), (side * 12, 3, 178), (side * 22, 0, 202), (side * 33, -10, 218)], [14, 10.5, 8, 2]), "tongue", 0.5)
        jaw.tube([(side * 48, 20, 138), (side * 49, 2, 142), (side * 47, -12, 143)], [11, 7.5, 1.2], "teeth")
    tongue.parent = jaw.build()
    tongue.build()

    for side, name in ((1, "Left"), (-1, "Right")):
        # Left and right as seen from behind it, like all in the game.
        brow = Part("Brow" + name, (side * 72, -136, 84), skull)
        points = [(side * 24, -116, 104), (side * 48, -131, 102), (side * 78, -137, 84), (side * 106, -124, 50)]
        brow.tube(*rounded(points, [5, 14, 16, 5]), "dark", 0.75)
        brow.build()

    # A fan from ear to ear.
    colors = [("coral", "gold"), ("teal", "gold"), ("gold", "coral")]
    for i in range(9):
        turn = radians(-96 + 24 * i)
        out = Vector((sin(turn), -cos(turn), 0))
        root = Vector((0, -50, -78)) + Vector((out.x * 92, out.y * 74, 0))
        along = out + Vector((0, 0, -0.62))
        part = Part("Feather%d" % (i + 1), tuple(root), skull)
        color, core = colors[min(i, 8 - i) % 3]
        feather(part, root, along, out.cross(Vector((0, 0, 1))), 158 if i % 2 == 0 else 128, 31, (0, 16, -34), color, core)
        part.build()
    export(target)


main()
