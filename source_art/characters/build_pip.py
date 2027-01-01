"""Models Pip in Blender and exports her for the game.
Run: blender --background --python build_pip.py -- <pip.glb to write>

She's 412 units tall with her sprout; see chibi_parts.py for the units."""
import os
import sys
from math import cos, pi, radians, sin, sqrt

from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from chibi_parts import Part, export, face_front, lock, make_face, smooth_hair, start


def leaf(part, root, along, wide, length, width, material, vein=None, bend=(0, 0, 0), flat=0.2):
    """Flat, pointed at the end; `bend`: how far its middle is moved."""
    root, along, bend = Vector(root), Vector(along).normalized(), Vector(bend)
    steps = 12
    points = [root + along * length * i / steps + bend * sin(pi * i / steps) for i in range(steps + 1)]
    part.tube(points, [max(width * sin(pi * min(i / steps + 0.04, 1)) ** 0.75, 0.8) for i in range(steps + 1)], material, flat, wide, 14)
    if vein:
        # Shows on both sides.
        part.tube([p for p in points[1:-3]], [width * flat * 1.25] * (steps - 3), vein, 1.0, wide, 8)


def strand(hair, root, bend, tip, width, flat, wide):
    """Like a lock, with a round end."""
    a, b, c = Vector(root), Vector(bend), Vector(tip)
    points, radii = [], []
    for i in range(17):
        t = 1 - (1 - i / 16) ** 1.6
        points.append(a.lerp(b, t).lerp(b.lerp(c, t), t))
        radii.append(max(width * min(1, 0.6 + t) * sqrt(max(1 - max((t - 0.72) / 0.28, 0) ** 2, 0)), 0.8))
    hair.tube(points, radii, "hair", flat, wide, 16)


def make_head(body):
    head = make_face(body)
    # A flower in her hair, turned outwards.
    out = Vector((0.76, -0.2, 0.62)).normalized()
    side = out.cross(Vector((0, 1, 0))).normalized()
    up = out.cross(side)
    middle = Vector((83, -285, 62))
    for k in range(5):
        a = 2 * pi * k / 5
        along = side * sin(a) + up * cos(a)
        leaf(head, middle + along * 2, along, out.cross(along), 21, 9.5, "flower", flat=0.42)
    head.ellipsoid(tuple(middle + out * 4), (6.5, 6.5, 6.5), "pollen", 16, 10)
    return head


def make_hair(head):
    hair = Part("Hair", (0, -174, 0), head)
    # A bob, open at the front: height, half width, half depth, middle's depth, half the gap.
    hair.coat([(-355, 14, 14, -6, 0.1), (-351, 40, 38, -6, 0.1), (-340, 66, 62, -6, 0.1), (-322, 84, 80, -5, 0.1), (-300, 94, 90, -5, 0.1),
               (-284, 97, 93, -5, 30), (-266, 98, 93, -6, 66), (-240, 99, 93, -7, 76), (-215, 101, 93, -8, 79), (-196, 98, 89, -9, 82), (-184, 88, 79, -9, 78), (-178, 76, 68, -9, 70)], "hair", 15, 56)
    hair.ellipsoid((0, -345, -6), (34, 9, 32), "hair")
    # Strands around the back, curled in at the end.
    for turn in range(-84, 85, 28):
        a = radians(turn)
        x, d = sin(a), -cos(a)
        at = lambda reach, y: (x * reach, y, d * reach * 0.92 - 8)
        strand(hair, at(74, -290), at(122, -216), at(84, -157), 29, 0.62, (cos(a), 0, sin(a)))
    # At the sides of her face.
    for side in (-1, 1):
        strand(hair, (side * 62, -322, 30), (side * 110, -240, 52), (side * 78, -162, 32), 21, 0.62, (0.6, 0, -side * 0.8))
    # The fringe, swept from a parting: root, tip, half width.
    front = lambda x, y: sqrt(max(1 - (x / 100) ** 2, 0.05)) * (face_front(y) + 13)
    for top, x, y, w in ((-26, -76, -226, 20), (-10, -48, -243, 25), (8, -14, -246, 25), (22, 36, -247, 25), (34, 70, -236, 21)):
        bend_x = top + (x - top) * 0.55
        lock(hair, (top * 0.7, -344, 22), (bend_x * 1.15, -312, front(bend_x, -290) + 16), (x, y, front(x, y)), w, 0.5)
    return hair


def make_sprout(head):
    sprout = Part("Sprout", (0, -348, -4), head)
    sprout.tube([(0, -346, -4), (-2, -360, -4), (0, -376, -4)], [5, 4, 4], "leaf_dark")
    for side, length, tilt in ((-1, 50, 62), (1, 54, 57)):
        a = radians(tilt)
        along = Vector((side * sin(a), -cos(a), 0))
        leaf(sprout, (0, -374, -4), along, (side * cos(a), sin(a), 0.35), length, 17, "leaf", "leaf_dark", (0, -7, 0))
    return sprout


def make_body():
    body = Part("Body", (0, -84, 0))
    body.loft([(-184, 11, 11, -2), (-177, 20, 16, -1), (-168, 26, 20, 0), (-150, 30, 23, 0), (-130, 36, 28, 0), (-122, 37, 29, 0), (-116, 30, 24, 0)], "leaf")
    body.loft([(-130, 34, 26, 0), (-129, 38.5, 30.5, 0), (-119, 40, 32, 0), (-118, 34, 27, 0)], "cream")
    body.loft([(-122, 32, 25, 0), (-108, 41, 33, 0), (-88, 44, 36, 0), (-76, 38, 31, 0), (-72, 20, 16, 0)], "leaf_dark")
    # A skirt of petals, over white ones.
    for count, offset, length, reach, width, material in ((8, 0.5, 66, 46, 19, "cream"), (8, 0.0, 56, 50, 21, "leaf")):
        for k in range(count):
            a = 2 * pi * (k + offset) / count
            x, d = sin(a), cos(a) * 0.84
            points = []
            for i in range(11):
                t = i / 10
                r = 33 + (reach - 33) * sin(min(t * 1.45, 1) * pi / 2) - 5 * max(t - 0.7, 0) / 0.3
                points.append((x * r, -124 + length * t, d * r))
            radii = [max(width * (sin(pi * min(t / 10 * 0.86 + 0.14, 1)) ** 0.7), 1.0) for t in range(11)]
            body.tube(points, radii, material, 0.3, (cos(a), 0, -sin(a)), 14)
    # A collar and a button; a bow of leaves at the back.
    for side in (-1, 1):
        leaf(body, (side * 1, -169, 19), (side, 0.3, -0.42), (0, 1, 0.55), 36, 10, "cream", None, (0, 0, 7), 0.3)
        leaf(body, (side * 2, -124, -32), (side * 0.9, -0.5, -0.25), (0.5, side * 0.9, 0), 30, 10, "leaf", "leaf_dark")
    body.ellipsoid((0, -165, 23), (7, 7, 6), "pollen", 16, 10)
    return body


def make_wing(side, body):
    """Out to the side and back, below her hair."""
    wing = Part("Wing" + ("Left" if side > 0 else "Right"), (side * 9, -138, -24), body)
    leaf(wing, (side * 9, -140, -25), (side, 0.08, -0.34), (0, 1, 0), 108, 22, "wing", "wing_vein", (0, -3, 0), 0.14)
    leaf(wing, (side * 9, -134, -25), (side, 0.72, -0.34), (-side * 0.7, 1, 0), 76, 16, "wing", "wing_vein", (0, 3, 0), 0.14)
    return wing


def make_arm(side, body):
    """Side -1: the viewer's left, her right."""
    name = "Left" if side > 0 else "Right"
    x = side * 32
    arm = Part("Arm" + name, (x, -154, 0), body)
    arm.capsule((x, -152, 0), (x, -126, 0), 8.5, "skin", 8.5)
    arm.ellipsoid((x, -147, 0), (14, 17, 15), "leaf", 20, 14)
    upper = arm.build()
    hand = Part("Forearm" + name, (x, -126, 0), upper)
    hand.capsule((x, -126, 0), (x, -104, 0), 8.5, "skin", 8)
    hand.ellipsoid((x, -94, 1), (12, 13, 12.5), "skin", 20, 14)
    hand.ellipsoid((x - side * 7, -98, 10), (4.5, 6.5, 5.5), "skin", 14, 10)
    return hand


def make_leg(side, body):
    name = "Left" if side > 0 else "Right"
    x = side * 17
    leg = Part("Leg" + name, (x, -80, 0), body)
    leg.capsule((x, -80, 0), (x, -56, 0), 10, "skin", 9.5)
    upper = leg.build()
    foot = Part("Foot" + name, (x, -56, 0), upper)
    foot.capsule((x, -56, 0), (x, -36, 0), 9.5, "skin")
    foot.loft([(-38, 12, 12, 0), (-37, 15.5, 15.5, 0), (-26, 16.5, 18, 2), (-16, 18, 23, 5), (-7, 19, 26, 6), (-4, 19, 26, 6)], "hair", 28, 2.4, x)
    foot.loft([(-41, 12, 12, 0), (-40, 17, 17, 0), (-32, 17.5, 17.5, 0), (-31, 13, 13, 0)], "cream", 28, 2, x)
    foot.loft([(-8, 17, 24, 6), (-7, 20.5, 28, 6), (-1, 20.5, 28, 6), (0, 18, 25, 6)], "sole", 28, 2.4, x)
    return foot


def main():
    target = sys.argv[sys.argv.index("--") + 1]
    start(0.70 / 404, -0.315, ["face", "hair", "skin", "cream", "leaf", "leaf_dark", "wing", "wing_vein", "flower", "pollen", "sole"])
    body = make_body().build()
    head = make_head(body).build()
    smooth_hair(make_hair(head).build()[0], 0.04)
    make_sprout(head).build()
    for side in (-1, 1):
        make_wing(side, body).build()
        make_arm(side, body).build()
        make_leg(side, body).build()
    export(target)


main()
