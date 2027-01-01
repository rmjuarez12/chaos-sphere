"""Models Bolt in Blender and exports him for the game.
Run: blender --background --python build_bolt.py -- <bolt.glb to write>

He's 404 units tall with his hair; see chibi_parts.py for the units."""
import os
import sys
from math import cos, radians, sin, sqrt

import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from chibi_parts import Part, export, face_front, lock, make_face, place, smooth_hair, start


def make_head(body):
    head = make_face(body)
    for side in (-1, 1):
        head.ellipsoid((side * 92, -234, 2), (17, 27, 26), "metal")
        head.ellipsoid((side * 101, -234, 2), (13, 17, 16), "glow")
    return head


def make_hair(head):
    hair = Part("Hair", (0, -174, 0), head)
    mid = Vector((0, -262, -8))
    hair.ellipsoid(tuple(mid), (92, 92, 88), "hair", 40, 24)
    # Cut it free of his face and neck.
    a, b = place(0, -296, 80), place(0, -186, -75)
    along = (b - a).normalized()
    normal = along.cross(Vector((1, 0, 0))).normalized()
    if normal.z > 0:
        normal = -normal
    cut = bmesh.ops.bisect_plane(hair.bm, geom=hair.bm.verts[:] + hair.bm.edges[:] + hair.bm.faces[:], plane_co=a, plane_no=normal, clear_outer=True)
    bmesh.ops.contextual_create(hair.bm, geom=[e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge)])
    # Spikes in rows from the front to the back: turn from straight up, reach.
    for back, spikes in (
        (-30, [(-58, 108), (-22, 120), (16, 122), (52, 110)]),
        (4, [(-88, 126), (-62, 132), (-36, 133), (-6, 144), (26, 138), (56, 133), (84, 124)]),
        (36, [(-76, 130), (-40, 135), (0, 139), (38, 136), (74, 128)]),
        (68, [(-84, 126), (-30, 134), (30, 134), (84, 126)]),
    ):
        for turn, reach in spikes:
            a, e = radians(turn), radians(back)
            out = Vector((sin(a) * cos(e * 0.9), -cos(a) * cos(e), -sin(e)))
            out.normalize()
            # They all swing a little to the same side.
            swing = Vector((cos(a), sin(a), 0)) * 20
            wide = out.cross(Vector((0, 0, 1)) if back < 60 else Vector((0, 1, 0)))
            # The ones at the back hang.
            droop = Vector((0, 30 * sin(e) ** 2, 0))
            lock(hair, mid + out * 44 - droop * 0.4, mid + out * (reach * 0.74) - swing * 0.35 - droop * 0.3, mid + out * reach + swing * 0.55 + droop, 38 if back < 60 else 44, 0.8, tuple(wide))
    # Down the back of his neck.
    for x, y, d, w in ((-74, -184, -38, 24), (-46, -176, -66, 25), (-14, -164, -78, 26), (20, -162, -78, 26), (50, -174, -66, 25), (76, -186, -38, 24)):
        lock(hair, (x * 0.8, -246, d * 0.8), (x * 1.12, -212, d * 1.2), (x * 0.92, y, d * 0.98), w, 0.6)
    # The fringe, just in front of his face: top, tip, half width.
    for top, x, y, w in ((-70, -86, -200, 15), (-52, -62, -240, 17), (-28, -30, -243, 20), (4, 15, -242, 20), (34, 52, -242, 18), (62, 68, -248, 14), (72, 87, -198, 15)):
        front = lambda px, py: sqrt(max(1 - (px / 96) ** 2, 0.05)) * (face_front(py) + 13)
        lock(hair, (top * 0.62, -338, 22), (top * 1.06, -316 + 46 * (top / 72) ** 2, front(top, -284) + 12 - 7 * (top / 72) ** 2), (x, y, front(x, y) - 1), w, 0.5)
    return hair


# ---------------------------------------------------------------- body
def make_body():
    body = Part("Body", (0, -84, 0))
    body.loft([(-182, 12, 11, -1), (-176, 19, 15, -1), (-166, 27, 20, 0), (-140, 31, 24, 0), (-105, 34, 27, 0), (-84, 33, 26, 0), (-76, 22, 18, 0)], "suit")
    body.coat([(-178, 24, 20, -2, 7), (-170, 33, 25, -1, 9), (-155, 38, 29, 0, 12), (-130, 41, 32, 0, 15), (-105, 44, 34, 0, 17), (-88, 45, 35, 0, 18), (-84, 43, 33, 0, 18)], "jacket")
    body.coat([(-105, 46.5, 36.5, 0, 17.5), (-95, 47, 37, 0, 18)], "cream", 4)
    body.coat([(-188, 27, 24, -4, 6), (-183, 33, 30, -4, 10), (-172, 39, 34, -2, 13), (-167, 37, 32, -1, 14)], "cream", 8)
    body.ellipsoid((0, -136, 25), (12, 12, 7), "glow", 20, 12)
    body.box((0, -134, -40), (52, 50, 22), 8, "metal")
    body.flash((0, -134, -52), 0.66, 6)
    return body


def make_arm(side, body):
    """Side -1: the viewer's left, his right."""
    name = "Left" if side > 0 else "Right"
    x = side * 36
    arm = Part("Arm" + name, (x, -158, 0), body)
    arm.capsule((x, -158, 0), (x, -128, 0), 13, "jacket", 12)
    upper = arm.build()
    hand = Part("Forearm" + name, (x, -128, 0), upper)
    hand.capsule((x, -128, 0), (x, -108, 0), 12, "jacket", 13)
    hand.loft([(-113, 12, 12, 0), (-112, 16, 16, 0), (-103, 16, 16, 0), (-102, 12, 12, 0)], "cream", 20, 2, x)
    hand.ellipsoid((x, -90, 1), (16, 16, 17), "metal")
    hand.ellipsoid((x - side * 9, -95, 14), (6, 8, 7), "metal", 16, 10)
    return hand


def make_leg(side, body):
    name = "Left" if side > 0 else "Right"
    x = side * 19
    leg = Part("Leg" + name, (x, -84, 0), body)
    leg.capsule((x, -82, 0), (x, -58, 0), 13, "suit", 12)
    upper = leg.build()
    foot = Part("Foot" + name, (x, -58, 0), upper)
    foot.capsule((x, -58, 0), (x, -40, 0), 12, "suit")

    def ring(rows, material, power=2.4):
        foot.loft(rows, material, 28, power, x)

    ring([(-46, 15, 15, 0), (-38, 18, 18, 0), (-28, 19.5, 21, 2), (-18, 21, 27, 6), (-8, 22, 30, 7), (-5, 22, 30, 7)], "jacket")
    ring([(-50, 15, 15, 0), (-49, 19, 19, 0), (-39, 20, 20, 0), (-38, 16, 16, 0)], "metal", 2)
    ring([(-9, 20, 27, 7), (-8, 23.5, 32, 7), (-1, 23.5, 32, 7), (0, 21, 29, 7)], "sole")
    foot.ellipsoid((x, -23, 27), (6, 6, 5), "glow", 16, 10)
    return foot


def main():
    target = sys.argv[sys.argv.index("--") + 1]
    start(0.76 / 404, -0.34, ["face", "hair", "jacket", "suit", "metal", "glow", "spark", "cream", "sole"])
    body = make_body().build()
    head = make_head(body).build()
    hair = make_hair(head).build()
    smooth_hair(hair[0])
    antenna = Part("Antenna", (-0 + 94, -256, -2), head)
    antenna.tube([(94, -256, -2), (98, -272, -2), (105, -298, -2)], [4.5, 3.5, 3], "metal")
    antenna.flash((110, -318, -2), 0.95, 9, turn=radians(10))
    antenna.build()
    for side in (-1, 1):
        make_arm(side, body).build()
        make_leg(side, body).build()
    export(target)


main()
