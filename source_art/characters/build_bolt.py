"""Models Bolt in Blender and exports him for the game.
Run: blender --background --python build_bolt.py -- <bolt.glb to write>

Everything is measured in the units of his character sheet: x to the viewer's right when
he faces us, y downwards with his soles at 0, and d towards us. He's 404 units tall with
his hair. The game wants him facing -Z with the origin at the middle of his body.
Each part that moves is an object of its own, with its origin at the joint; arms and legs
hang straight down, so that their rotation is their pose (see bolt_animations.gd)."""
import sys
from math import asin, atan2, cos, pi, radians, sin, sqrt

import bmesh
import bpy
from mathutils import Matrix, Vector

SIZE = 0.76 / 404
SOLES = -0.34
MATERIALS = ["face", "hair", "jacket", "suit", "metal", "glow", "spark", "cream", "sole"]


def place(x, y, d):
    return Vector((-x * SIZE, d * SIZE, -y * SIZE + SOLES))


class Part:
    """A mesh in the making; every piece gets a material."""

    def __init__(self, name, joint, parent=None):
        self.name, self.joint, self.parent = name, joint, parent
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def grid(self, rows, material, closed=True, caps=True):
        """Rows of points, each joined to the next."""
        verts = [[self.bm.verts.new(place(*p)) for p in row] for row in rows]
        n = len(rows[0])
        faces = []
        for a, b in zip(verts, verts[1:]):
            for i in range(n if closed else n - 1):
                faces.append(self.bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i])))
        if caps:
            for row in (verts[0], verts[-1]):
                faces.append(self.bm.faces.new(row))
        self.finish(faces, material)
        return faces

    def finish(self, faces, material):
        for face in faces:
            face.material_index = MATERIALS.index(material)
            face.smooth = True
        bmesh.ops.recalc_face_normals(self.bm, faces=faces)

    def ellipsoid(self, c, r, material, segments=28, rings=16):
        rows = []
        for i in range(rings + 1):
            a = pi * min(max(i / rings, 0.004), 0.996)
            rows.append([(c[0] + r[0] * sin(a) * cos(t), c[1] - r[1] * cos(a), c[2] + r[2] * sin(a) * sin(t))
                         for t in (2 * pi * k / segments for k in range(segments))])
        return self.grid(rows, material)

    def loft(self, rings, material, segments=28, power=2.4, x0=0):
        """Rings (y, half width, half depth, middle's d), a little squarer than ellipses."""
        rows = []
        for y, rx, rd, d in rings:
            row = []
            for k in range(segments):
                t = 2 * pi * k / segments
                x, z = cos(t), sin(t)
                row.append((x0 + rx * abs(x) ** (2 / power) * (1 if x >= 0 else -1), y, d + rd * abs(z) ** (2 / power) * (1 if z >= 0 else -1)))
            rows.append(row)
        return self.grid(rows, material)

    def coat(self, rings, material, thick=5, segments=40):
        """Like loft, open at the front: rings (y, half width, half depth, d, half gap)."""
        rows = []
        for y, rx, rd, d, gap in rings:
            start = asin(min(gap / rx, 1.0))
            outer, inner = [], []
            for k in range(segments + 1):
                t = pi / 2 + start + (2 * pi - 2 * start) * k / segments
                outer.append((rx * cos(t), y, d + rd * sin(t)))
                inner.append(((rx - thick) * cos(t), y, d + (rd - thick) * sin(t)))
            rows.append(outer + inner[::-1])
        return self.grid(rows, material, caps=False) + self._lids(rows, material)

    def _lids(self, rows, material):
        faces = []
        for row in (rows[0], rows[-1]):
            v = [self.bm.verts.new(place(*p)) for p in row]
            n = len(v)
            faces += [self.bm.faces.new((v[i], v[i + 1], v[n - 2 - i], v[n - 1 - i])) for i in range(n // 2 - 1)]
        self.finish(faces, material)
        return faces

    def tube(self, points, radii, material, flat=1.0, wide=(1, 0, 0), segments=16):
        """Along the points; `flat`: thickness across `wide`, as a share of the radius."""
        pts = [Vector(p) for p in points]
        rows = []
        for i, p in enumerate(pts):
            along = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            side = Vector(wide) - along * along.dot(Vector(wide))
            side.normalize()
            up = along.cross(side)
            rows.append([tuple(p + side * cos(t) * radii[i] + up * sin(t) * radii[i] * flat) for t in (2 * pi * k / segments for k in range(segments))])
        return self.grid(rows, material)

    def capsule(self, a, b, r, material, r2=None):
        """Round ends, for limbs."""
        a, b, r2 = Vector(a), Vector(b), r if r2 is None else r2
        along = (b - a).normalized()
        pts, radii = [], []
        for k in range(6):
            t = pi / 2 * min(max(k / 5, 0.03), 1)
            pts.append(a - along * r * cos(t)); radii.append(r * sin(t))
        for k in range(6):
            t = pi / 2 * min(k / 5, 0.97)
            pts.append(b + along * r2 * sin(t)); radii.append(r2 * cos(t))
        return self.tube(pts, radii, material, wide=(1, 0, 0) if abs(along.x) < 0.9 else (0, 1, 0), segments=20)

    def box(self, c, size, bevel, material):
        made = bmesh.ops.create_cube(self.bm, size=1.0)["verts"]
        m = Matrix.Translation(place(*c)) @ Matrix.Diagonal((size[0] * SIZE, size[2] * SIZE, size[1] * SIZE, 1))
        bmesh.ops.transform(self.bm, matrix=m, verts=made)
        edges = list({e for v in made for e in v.link_edges})
        known = set(self.bm.faces) - {f for v in made for f in v.link_faces}
        bmesh.ops.bevel(self.bm, geom=edges, offset=bevel * SIZE, segments=4, profile=0.5, affect="EDGES")
        self.finish([f for f in self.bm.faces if f not in known], material)

    def flash(self, c, scale, thick, material="spark", turn=0.0, axis="d"):
        """A lightning bolt, flat towards us."""
        shape = [(6, -30), (-16, 4), (-2, 4), (-8, 30), (16, -6), (3, -6)]
        rows = []
        for layer, grow in ((-0.5, 0.78), (-0.25, 1.0), (0.25, 1.0), (0.5, 0.78)):
            row = []
            for x, y in shape:
                x, y = x * grow * scale, y * grow * scale
                row.append((c[0] + x * cos(turn) - y * sin(turn), c[1] + x * sin(turn) + y * cos(turn), c[2] + layer * thick))
            rows.append(row)
        self.grid(rows, material)

    def build(self):
        mesh = bpy.data.meshes.new(self.name)
        origin = place(*self.joint)
        bmesh.ops.translate(self.bm, verts=self.bm.verts, vec=-origin)
        self.bm.to_mesh(mesh)
        for name in MATERIALS:
            mesh.materials.append(bpy.data.materials[name])
        thing = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(thing)
        if self.parent:
            thing.parent = self.parent[0]
            thing.location = origin - self.parent[1]
        else:
            thing.location = origin
        return thing, origin


# ---------------------------------------------------------------- head
def face_width(y):
    """Half the width of his face at a height, as on the sheet: full cheeks, small chin."""
    steps = [(-330, 2), (-324, 30), (-312, 50), (-294, 68), (-270, 79), (-245, 82), (-222, 79), (-205, 69), (-190, 51), (-180, 32), (-173, 10), (-171, 2)]
    for (a, wa), (b, wb) in zip(steps, steps[1:]):
        if a <= y <= b:
            return wa + (wb - wa) * (y - a) / (b - a)
    return 2


def face_front(y):
    return 74 * min(1.0, (face_width(y) / 80) ** 0.55)


def make_head(body):
    head = Part("Head", (0, -174, 0), body)
    rows = []
    for i in range(33):
        y = -330 + 159 * (0.5 - 0.5 * cos(pi * i / 32))
        w, front = face_width(y), face_front(y)
        row = []
        for k in range(48):
            t = 2 * pi * k / 48
            d = sin(t)
            row.append((w * cos(t), y, d * (front if d > 0 else min(front, w) * 0.98)))
        rows.append(row)
    for face in head.grid(rows, "face"):
        in_front = face.calc_center_median().y > 0
        for loop in face.loops:
            at = loop.vert.co
            x, y = -at.x / SIZE, -(at.z - SOLES) / SIZE
            # The picture is seen from the front; the back of his head gets plain skin.
            u, v = ((x + 96) / 192, (y + 324) / 192) if in_front else (0.02, 0.02)
            loop[head.uv].uv = (min(max(u, 0.01), 0.99), 1 - min(max(v, 0.01), 0.99))
    for side in (-1, 1):
        head.ellipsoid((side * 92, -234, 2), (17, 27, 26), "metal")
        head.ellipsoid((side * 101, -234, 2), (13, 17, 16), "glow")
    return head


def lock(hair, root, bend, tip, width, flat=0.6, wide=(1, 0, 0)):
    """One lock of hair: thick at the root, then to a point."""
    a, b, c = Vector(root), Vector(bend), Vector(tip)
    pts, radii = [], []
    for i in range(13):
        t = i / 12
        pts.append(a.lerp(b, t).lerp(b.lerp(c, t), t))
        radii.append(max(width * (1 - t ** 1.9), 0.9))
    hair.tube(pts, radii, "hair", flat, wide, 14)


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


def smooth_hair(thing):
    """One skin over all the locks."""
    bpy.context.view_layer.objects.active = thing
    thing.select_set(True)
    for kind, settings in (("REMESH", dict(mode="VOXEL", voxel_size=1.5 * SIZE, use_smooth_shade=True)), ("SMOOTH", dict(factor=0.5, iterations=5)), ("DECIMATE", dict(ratio=0.045))):
        modifier = thing.modifiers.new(kind, kind)
        for key, value in settings.items():
            setattr(modifier, key, value)
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    thing.data.validate()
    for face in thing.data.polygons:
        face.material_index = MATERIALS.index("hair")
        face.use_smooth = True
    thing.select_set(False)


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
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name in MATERIALS:
        bpy.data.materials.new("bolt_" + name).name = name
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
    for thing in bpy.context.scene.objects:
        # Only the materials it uses.
        used = sorted({p.material_index for p in thing.data.polygons})
        indices = [used.index(p.material_index) for p in thing.data.polygons]
        names = [thing.data.materials[i] for i in used]
        thing.data.materials.clear()
        for material in names:
            thing.data.materials.append(material)
        for polygon, index in zip(thing.data.polygons, indices):
            polygon.material_index = index
        print(thing.name, len(thing.data.polygons))
    bpy.ops.export_scene.gltf(filepath=target, export_format="GLB", export_yup=True, export_animations=False, export_apply=True)


main()
