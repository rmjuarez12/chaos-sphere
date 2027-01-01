"""What the characters' models have in common; build_bolt.py and build_pip.py use it in Blender.

Everything is measured in the units of the character sheets: x to the viewer's right when
the character faces us, y downwards with the soles at 0, and d towards us. The game wants
them facing -Z with the origin at the middle of the body.
Each part that moves is an object of its own, with its origin at the joint; arms and legs
hang straight down, so that their rotation is their pose (see chibi_clips.gd)."""
from math import asin, cos, pi, sin

import bmesh
import bpy
from mathutils import Matrix, Vector

SIZE = 1.0
SOLES = 0.0
MATERIALS = []


def start(size, soles, materials):
    """Before anything else. `size`: metres per unit; `soles`: where they are, in metres."""
    global SIZE, SOLES
    SIZE, SOLES = size, soles
    MATERIALS[:] = materials
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name in materials:
        bpy.data.materials.new(name)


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
    """Half the width of the face at a height, as on the sheet: full cheeks, small chin."""
    steps = [(-330, 2), (-324, 30), (-312, 50), (-294, 68), (-270, 79), (-245, 82), (-222, 79), (-205, 69), (-190, 51), (-180, 32), (-173, 10), (-171, 2)]
    for (a, wa), (b, wb) in zip(steps, steps[1:]):
        if a <= y <= b:
            return wa + (wb - wa) * (y - a) / (b - a)
    return 2


def face_front(y):
    return 74 * min(1.0, (face_width(y) / 80) ** 0.55)


def make_face(body):
    """The head, without hair. Add to it before it's built."""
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
            # The picture is seen from the front; the back of the head gets plain skin.
            u, v = ((x + 96) / 192, (y + 324) / 192) if in_front else (0.02, 0.02)
            loop[head.uv].uv = (min(max(u, 0.01), 0.99), 1 - min(max(v, 0.01), 0.99))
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


def smooth_hair(thing, keep=0.045):
    """One skin over all the locks."""
    bpy.context.view_layer.objects.active = thing
    thing.select_set(True)
    for kind, settings in (("REMESH", dict(mode="VOXEL", voxel_size=1.5 * SIZE, use_smooth_shade=True)), ("SMOOTH", dict(factor=0.5, iterations=5)), ("DECIMATE", dict(ratio=keep))):
        modifier = thing.modifiers.new(kind, kind)
        for key, value in settings.items():
            setattr(modifier, key, value)
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    thing.data.validate()
    for face in thing.data.polygons:
        face.material_index = MATERIALS.index("hair")
        face.use_smooth = True
    thing.select_set(False)


def export(target):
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

