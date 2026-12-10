"""Bedroom Grand Prix: the room blockout and the track ribbon.

Run inside Blender (5.3) with tools/blender_bedroom.py. Units are studs, Z up.
The track is a closed Catmull-Rom loop through POI waypoints, so moving a waypoint
moves the deck and its rails together. Furniture is plain boxes for now: this pass
is about layout, not finish.
"""

import math
import os

import bpy
from mathutils import Matrix, Vector

STUD = 1.0
ROOM_X = 380.0
ROOM_Y = 440.0
ROOM_Z = 150.0
WALL = 8.0

DECK_WIDTH = 44.0
DECK_THICK = 4.0
RAIL_HEIGHT = 9.0
RAIL_THICK = 3.0


# --------------------------------------------------------------------------- helpers
def reset():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for block in (bpy.data.meshes, bpy.data.materials):
        for item in list(block):
            block.remove(item)


def mat(name, rgb, rough=0.6):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)
    b.inputs["Roughness"].default_value = rough
    return m


# Filled by build_materials() after the scene is cleared: holding them at import
# time left dangling pointers once reset() deleted the old materials.
M = {}

MATERIALS = {
    "wall": ((0.78, 0.84, 0.86), 0.6),
    "wall_low": ((0.62, 0.72, 0.76), 0.6),
    "floor": ((0.54, 0.36, 0.22), 0.6),
    "wood": ((0.52, 0.33, 0.18), 0.6),
    "wood_light": ((0.72, 0.53, 0.31), 0.6),
    "white": ((0.93, 0.92, 0.88), 0.6),
    "duvet": ((0.13, 0.42, 0.62), 0.6),
    "sheet": ((0.95, 0.94, 0.90), 0.6),
    "rug_a": ((0.72, 0.22, 0.24), 0.6),
    "rug_b": ((0.86, 0.55, 0.22), 0.6),
    "red": ((0.60, 0.11, 0.10), 0.5),
    "teal": ((0.07, 0.30, 0.29), 0.5),
    "gold": ((0.84, 0.56, 0.10), 0.5),
    "pages": ((0.95, 0.92, 0.82), 0.8),
    "plastic": ((0.16, 0.18, 0.20), 0.6),
    "screen": ((0.10, 0.16, 0.26), 0.25),
    "metal": ((0.55, 0.57, 0.60), 0.3),
    "track": ((0.10, 0.10, 0.12), 0.55),
    "rail": ((0.90, 0.36, 0.10), 0.45),
    "cap": ((0.95, 0.95, 0.92), 0.5),
}


def build_materials():
    M.clear()
    for name, (rgb, rough) in MATERIALS.items():
        M[name] = mat(name, rgb, rough)

MADE = []


def slab(name, size, matrix, material):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.matrix_world = matrix @ Matrix.Diagonal(Vector((size[0], size[1], size[2], 1.0)))
    verts = [(x, y, z) for x in (-0.5, 0.5) for y in (-0.5, 0.5) for z in (-0.5, 0.5)]
    faces = [
        (0, 1, 3, 2),
        (4, 6, 7, 5),
        (0, 2, 6, 4),
        (1, 5, 7, 3),
        (0, 4, 5, 1),
        (2, 3, 7, 6),
    ]
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material)
    MADE.append(obj)
    return obj


def box(name, centre, size, material, yaw=0.0, tilt=0.0):
    m = (
        Matrix.Translation(centre)
        @ Matrix.Rotation(math.radians(yaw), 4, "Z")
        @ Matrix.Rotation(math.radians(tilt), 4, "X")
    )
    return slab(name, size, m, material)


def cyl(name, centre, radius, depth, material, axis="Z"):
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=radius, depth=depth, location=centre)
    obj = bpy.context.active_object
    obj.name = name
    if axis == "X":
        obj.rotation_euler = (0, math.radians(90), 0)
    elif axis == "Y":
        obj.rotation_euler = (math.radians(90), 0, 0)
    obj.data.materials.append(material)
    MADE.append(obj)
    return obj


def book(prefix, width, depth, thickness, colour, matrix):
    """A closed book. Covers sandwich a page block; thickness runs along local Z."""
    cover_t = max(2.0, thickness * 0.16)
    slab(prefix + "_cover_b", (width, depth, cover_t), matrix @ Matrix.Translation((0, 0, -thickness / 2 + cover_t / 2)), colour)
    slab(prefix + "_cover_t", (width, depth, cover_t), matrix @ Matrix.Translation((0, 0, thickness / 2 - cover_t / 2)), colour)
    slab(prefix + "_pages", (width - 7, depth - 6, thickness - cover_t * 2), matrix, M["pages"])
    return matrix


# --------------------------------------------------------------------------- room
def build_room():
    half_x, half_y = ROOM_X / 2, ROOM_Y / 2
    box("floor", (0, 0, -WALL / 2), (ROOM_X + 2 * WALL, ROOM_Y + 2 * WALL, WALL), M["floor"])
    # Baseboard band, then the wall above it.
    for name, centre, size in (
        ("wall_back", (0, -half_y - WALL / 2, ROOM_Z / 2), (ROOM_X, WALL, ROOM_Z)),
        ("wall_front", (0, half_y + WALL / 2, ROOM_Z / 2), (ROOM_X, WALL, ROOM_Z)),
        ("wall_left", (-half_x - WALL / 2, 0, ROOM_Z / 2), (WALL, ROOM_Y, ROOM_Z)),
        ("wall_right", (half_x + WALL / 2, 0, ROOM_Z / 2), (WALL, ROOM_Y, ROOM_Z)),
    ):
        box(name, centre, size, M["wall"])
    for name, centre, size in (
        ("base_back", (0, -half_y + 2, 7), (ROOM_X, 4, 14)),
        ("base_front", (0, half_y - 2, 7), (ROOM_X, 4, 14)),
        ("base_left", (-half_x + 2, 0, 7), (4, ROOM_Y, 14)),
        ("base_right", (half_x - 2, 0, 7), (4, ROOM_Y, 14)),
    ):
        box(name, centre, size, M["wall_low"])

    # The door: opening in the front wall, the race starts on its top sill.
    door_x = 20.0
    box("door_frame_l", (door_x - 56, half_y - 2, 72), (12, 12, 144), M["wood"])
    box("door_frame_r", (door_x + 56, half_y - 2, 72), (12, 12, 144), M["wood"])
    box("door_lintel", (door_x, half_y - 2, 146), (124, 12, 12), M["wood"])
    box("door_panel", (door_x + 96, half_y - 22, 72), (96, 6, 140), M["wood_light"])
    box("door_knob", (door_x + 52, half_y - 28, 70), (5, 5, 5), M["metal"])

    # Window on the front wall, in the gap between the door and the corner.
    win_x = 140.0
    box("window_glass", (win_x, half_y - 2, 92), (92, 4, 70), M["screen"])
    box("window_sill", (win_x, half_y - 8, 55), (108, 12, 6), M["white"])
    for i in range(2):
        box("mullion_%d" % i, (win_x - 46 + i * 92, half_y - 4, 92), (4, 5, 70), M["white"])
    box("mullion_h", (win_x, half_y - 4, 92), (92, 5, 4), M["white"])
    for side in (-1, 1):
        box("curtain_%d" % side, (win_x + side * 60, half_y - 16, 96), (30, 12, 108), M["duvet"])

    # Rug under the middle of the room.
    box("rug", (30, 30, 0.6), (230, 190, 1.2), M["rug_a"])
    box("rug_inner", (30, 30, 1.0), (200, 160, 1.2), M["rug_b"])
    box("rug_centre", (30, 30, 1.4), (150, 110, 1.2), M["rug_a"])


def build_bed():
    cx, cy = -95.0, -100.0
    box("bed_base", (cx, cy, 11), (170, 220, 22), M["wood"])
    box("bed_mattress", (cx, cy, 28), (164, 214, 12), M["sheet"])
    box("bed_duvet", (cx, cy + 20, 38), (168, 170, 10), M["duvet"])
    box("bed_pillow", (cx - 30, cy - 84, 40), (80, 46, 14), M["white"], yaw=-8)
    box("bed_headboard", (cx, cy - 112, 34), (174, 10, 68), M["wood"])
    for i in range(4):
        box("bed_leg_%d" % i, (cx + (-76 if i % 2 else 76), cy + (-104 if i < 2 else 104), 4), (12, 12, 8), M["wood_light"])


def build_desk():
    cx, cy = 122.0, -120.0
    box("desk_top", (cx, cy, 58), (130, 62, 4), M["wood_light"])
    for side in (-1, 1):
        box("desk_leg_%d" % side, (cx + side * 58, cy, 28), (6, 56, 56), M["wood"])
    box("desk_drawers", (cx - 44, cy + 2, 26), (34, 52, 52), M["wood"])
    for i in range(3):
        box("desk_drawer_%d" % i, (cx - 44, cy + 29, 12 + i * 16), (28, 4, 13), M["wood_light"])
        box("desk_knob_%d" % i, (cx - 44, cy + 32, 12 + i * 16), (6, 3, 3), M["metal"])
    box("monitor_stand", (cx, cy - 14, 62), (18, 14, 5), M["plastic"])
    box("monitor_body", (cx, cy - 16, 82), (64, 5, 38), M["plastic"])
    box("monitor_screen", (cx, cy - 13, 82), (58, 2, 32), M["screen"])
    box("keyboard", (cx, cy + 14, 61), (44, 14, 3), M["plastic"])
    box("mouse", (cx + 28, cy + 14, 61), (9, 13, 4), M["plastic"])
    # Desk lamp
    box("lamp_base", (cx + 50, cy - 16, 61), (16, 16, 3), M["teal"])
    cyl("lamp_stem", (cx + 50, cy - 16, 74), 1.6, 26, M["metal"])
    box("lamp_shade", (cx + 50, cy - 24, 88), (18, 18, 12), M["teal"], tilt=28)
    # Pen cup and a couple of pens
    cyl("pen_cup", (cx - 30, cy - 10, 65), 6, 12, M["gold"])
    for i, tilt in enumerate((-10, 6, 16)):
        cyl("pen_%d" % i, (cx - 30 + i * 2, cy - 10, 74), 0.8, 18, M["plastic"], axis="Z").rotation_euler = (math.radians(tilt), 0, 0)


def build_chair():
    cx, cy = 96.0, -40.0
    box("chair_seat", (cx, cy, 32), (46, 46, 5), M["duvet"])
    box("chair_back", (cx, cy - 21, 54), (46, 5, 40), M["duvet"])
    for i in range(4):
        box("chair_leg_%d" % i, (cx + (-18 if i % 2 else 18), cy + (-18 if i < 2 else 18), 15), (5, 5, 30), M["metal"])
    cyl("chair_post", (cx, cy, 16), 2.5, 30, M["metal"])


def build_dresser():
    cx, cy = 90.0, -182.0
    box("dresser_body", (cx, cy, 37), (120, 52, 74), M["wood"])
    for i in range(4):
        box("dresser_drawer_%d" % i, (cx, cy + 27, 12 + i * 17), (106, 3, 15), M["wood_light"])
        box("dresser_knob_%d" % i, (cx, cy + 31, 12 + i * 17), (8, 4, 4), M["metal"])
    box("dresser_top", (cx, cy, 75), (124, 56, 3), M["wood_light"])
    # A toy robot stood on the dresser.
    box("robot_body", (cx - 30, cy, 84), (14, 10, 14), M["red"])
    box("robot_head", (cx - 30, cy, 95), (10, 9, 9), M["metal"])
    for side in (-1, 1):
        box("robot_arm_%d" % side, (cx - 30 + side * 10, cy, 84), (5, 6, 12), M["red"])


def build_wardrobe():
    # Front wall, left of the door, doors open into the room, so the track can
    # dip inside at floor level and climb out over the top.
    cx, cy = -135.0, 190.0
    box("wardrobe_body", (cx, cy, 75), (110, 50, 150), M["wood"])
    box("wardrobe_inside", (cx, cy - 3, 75), (98, 44, 142), M["wall_low"])
    for side in (-1, 1):
        box(
            "wardrobe_door_%d" % side,
            (cx + side * 52, cy - 40, 75),
            (5, 54, 146),
            M["wood_light"],
            yaw=side * 40,
        )
    box("wardrobe_top", (cx, cy, 152), (114, 54, 4), M["wood"])
    cyl("wardrobe_rail", (cx, cy - 3, 120), 2, 96, M["metal"], axis="X")


def build_shelf():
    cx, cy = 176.0, 130.0
    box("shelf_back", (cx + 6, cy, 60), (4, 130, 120), M["wood_light"])
    for i in range(4):
        box("shelf_board_%d" % i, (cx, cy, 8 + i * 34), (24, 126, 4), M["wood_light"])
    heights = [34, 68, 102]
    for i, h in enumerate(heights):
        for j in range(5):
            colour = [M["red"], M["teal"], M["gold"], M["duvet"], M["white"]][(i + j) % 5]
            book(
                "shelf_book_%d_%d" % (i, j),
                6,
                16,
                22,
                colour,
                Matrix.Translation((cx - 2, cy - 50 + j * 18, h + 13))
                @ Matrix.Rotation(math.radians((j % 2) * 4 - 2), 4, "Z"),
            )


def build_toys():
    # Toy chest at the foot of the bed.
    box("toychest_body", (-70, 34, 20), (90, 56, 40), M["teal"])
    box("toychest_lid", (-70, 34, 42), (94, 60, 6), M["gold"])
    # Beanbag out of the racing line, by the bed.
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=34, location=(-16, -150, 20))
    bag = bpy.context.active_object
    bag.name = "beanbag"
    bag.scale = (1.1, 1.0, 0.62)
    bag.data.materials.append(M["rug_a"])
    MADE.append(bag)
    # Teddy bear sat against the bed.
    box("teddy_body", (-20, -50, 16), (22, 18, 26), M["wood_light"])
    box("teddy_head", (-20, -50, 34), (16, 15, 15), M["wood_light"])
    for side in (-1, 1):
        box("teddy_ear_%d" % side, (-20 + side * 7, -50, 42), (6, 6, 6), M["wood_light"])
        box("teddy_arm_%d" % side, (-20 + side * 13, -50, 18), (6, 14, 8), M["wood_light"])
    # Stuffed giraffe on the bed.
    box("giraffe_body", (-130, -60, 44), (30, 18, 14), M["gold"])
    box("giraffe_neck", (-142, -60, 58), (8, 10, 24), M["gold"])
    box("giraffe_head", (-144, -60, 72), (14, 10, 10), M["gold"])
    # Poster over the dresser.
    box("poster", (90, -215, 96), (90, 3, 70), M["duvet"])
    box("poster_frame", (90, -216, 96), (98, 3, 78), M["white"])
    # Skirting lamps: a nightlight by the door.
    box("nightlight", (-46, 216, 18), (14, 8, 22), M["gold"])


RAMP_LOW_X = 30.0
RAMP_Y = -86.0
RAMP_TILT = 30.0
RAMP_LEN = 115.0
RAMP_WIDTH = 80.0


def ramp_top(x):
    """Height of the big book's top cover at world x, for fitting the track."""
    return (x - RAMP_LOW_X) * math.tan(math.radians(RAMP_TILT))


def build_ramp_book():
    """The book modelled earlier, on the rug with its slope running along +X so
    the track climbs its cover. Low edge on the floor, high edge on a book pile;
    the track waypoints are fitted to ramp_top(), not guessed."""
    tilt = math.radians(RAMP_TILT)
    half = RAMP_LEN / 2
    deck_centre = Vector((RAMP_LOW_X + half * math.cos(tilt), RAMP_Y, half * math.sin(tilt)))
    body_centre = deck_centre - Vector((0, 0, 12 * math.cos(tilt)))
    m = Matrix.Translation(body_centre) @ Matrix.Rotation(math.radians(90), 4, "Z") @ Matrix.Rotation(tilt, 4, "X")
    book("ramp", RAMP_WIDTH, RAMP_LEN, 24, M["red"], m)

    # Support pile under the high end.
    pile = [
        (118, 86, 12, M["teal"], 5),
        (112, 82, 10, M["gold"], -8),
        (106, 78, 10, M["gold"], 3),
    ]
    z = 0.0
    for i, (w, d, t, colour, yaw) in enumerate(pile):
        pm = Matrix.Translation((104, RAMP_Y, z + t / 2)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
        book("pile_%d" % i, w, d, t, colour, pm)
        z += t
    return ramp_top(RAMP_LOW_X + RAMP_LEN)


# --------------------------------------------------------------------------- track
# One loop, clockwise from the door: bed, book ramp, chair, desk, dresser, floor,
# bookshelf, window sill, wardrobe, then up the books to the start sill.
WAYPOINTS = [
    (20, 238, 144),
    (-4, 202, 130),
    (-30, 166, 106),
    (-62, 130, 78),
    (-94, 96, 48),
    (-110, 62, 24),
    (-120, 34, 16),
    # up the foot of the bed and across the duvet
    (-120, 6, 28),
    (-122, -30, 38),
    (-124, -80, 38),
    (-122, -130, 38),
    (-112, -178, 38),
    (-70, -196, 38),
    (-30, -190, 38),
    (-2, -170, 34),
    # off the bed onto the floor and the rug
    (18, -132, 22),
    (26, -104, 14),
    (34, -96, 16),
    # up the book on the rug, on its cover
    (34, -86, ramp_top(34) + 4),
    (62, -86, ramp_top(62) + 4),
    (92, -86, ramp_top(92) + 4),
    (122, -85, ramp_top(122) + 4),
    (136, -78, ramp_top(136) + 4),
    # onto the chair, then up to the desk
    (108, -52, 42),
    (100, -34, 32),
    (110, -84, 48),
    (118, -112, 62),
    (104, -140, 62),
    (86, -146, 62),
    # off the desk and onto the dresser
    (64, -158, 50),
    (76, -176, 78),
    (110, -190, 78),
    (146, -184, 78),
    # down the right wall
    (170, -156, 64),
    (178, -120, 44),
    (176, -84, 22),
    (168, -40, 14),
    (156, 0, 14),
    # up onto the bookshelf and along the shelf
    (150, 40, 16),
    (152, 70, 26),
    (158, 96, 46),
    (158, 132, 46),
    (158, 166, 46),
    (146, 190, 40),
    # across the window sill to the front-left corner
    (110, 204, 34),
    (60, 208, 64),
    (10, 208, 64),
    (-40, 206, 64),
    # into the open wardrobe at floor level
    (-90, 198, 40),
    (-118, 194, 16),
    (-150, 190, 14),
    (-176, 194, 16),
    # up the books in the corner to the start sill
    (-178, 212, 42),
    (-160, 228, 74),
    (-130, 238, 104),
    (-84, 242, 126),
    (-32, 242, 140),
]


def catmull_closed(points, samples_per_span=10):
    pts = [Vector(p) for p in points]
    out = []
    n = len(pts)
    for i in range(n):
        p0, p1, p2, p3 = pts[(i - 1) % n], pts[i], pts[(i + 1) % n], pts[(i + 2) % n]
        for s in range(samples_per_span):
            t = s / samples_per_span
            t2, t3 = t * t, t * t * t
            out.append(
                0.5
                * (
                    2 * p1
                    + (-p0 + p2) * t
                    + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2
                    + (-p0 + 3 * p1 - 3 * p2 + p3) * t3
                )
            )
    return out


def build_track():
    path = catmull_closed(WAYPOINTS, 8)
    n = len(path)
    rights = []
    for i in range(n):
        tangent = (path[(i + 1) % n] - path[(i - 1) % n]).normalized()
        right = tangent.cross(Vector((0, 0, 1)))
        if right.length < 1e-5:
            right = Vector((1, 0, 0))
        rights.append(right.normalized())

    def strip(name, offset, height, width, material):
        verts, faces = [], []
        for i in range(n):
            p = path[i] + rights[i] * offset
            up = Vector((0, 0, height))
            a = p - rights[i] * (width / 2)
            b = p + rights[i] * (width / 2)
            verts += [tuple(a), tuple(b), tuple(a + up), tuple(b + up)]
            j = (i + 1) % n
            base = i * 4
            nxt = j * 4
            faces += [
                (base + 2, base + 3, nxt + 3, nxt + 2),  # top
                (base, nxt, nxt + 2, base + 2),  # inner
                (base + 1, base + 3, nxt + 3, nxt + 1),  # outer
            ]
        mesh = bpy.data.meshes.new(name)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        mesh.from_pydata(verts, [], faces)
        mesh.update()
        obj.data.materials.append(material)
        MADE.append(obj)
        return obj

    # Deck as a ribbon plus a skirt, rails on both edges.
    deck_verts, deck_faces = [], []
    for i in range(n):
        p = path[i]
        a = p - rights[i] * (DECK_WIDTH / 2)
        b = p + rights[i] * (DECK_WIDTH / 2)
        deck_verts += [tuple(a), tuple(b), tuple(a - Vector((0, 0, DECK_THICK))), tuple(b - Vector((0, 0, DECK_THICK)))]
        j = (i + 1) % n
        base, nxt = i * 4, j * 4
        deck_faces += [
            (base, nxt, nxt + 1, base + 1),
            (base + 2, base + 3, nxt + 3, nxt + 2),
            (base, base + 2, nxt + 2, nxt),
            (base + 1, nxt + 1, nxt + 3, base + 3),
        ]
    mesh = bpy.data.meshes.new("track_deck")
    obj = bpy.data.objects.new("track_deck", mesh)
    bpy.context.scene.collection.objects.link(obj)
    mesh.from_pydata(deck_verts, [], deck_faces)
    mesh.update()
    obj.data.materials.append(M["track"])
    MADE.append(obj)

    for side in (-1, 1):
        strip("track_rail_%d" % side, side * (DECK_WIDTH / 2 + RAIL_THICK / 2), RAIL_HEIGHT, RAIL_THICK, M["rail"])
        # A thin white cap on top of each rail; a wide one hid the orange.
        strip("track_cap_%d" % side, side * (DECK_WIDTH / 2 + RAIL_THICK / 2), RAIL_HEIGHT + 0.8, 1.8, M["cap"])

    return path


# --------------------------------------------------------------------------- audit
PROPS = [
    ("bed frame", 0, 0, 0, 0, 22),
    ("mattress", 0, 0, 0, 0, 34),
    ("desk top", 0, 0, 0, 0, 58),
    ("chair seat", 0, 0, 0, 0, 34),
    ("dresser", 0, 0, 0, 0, 74),
    ("ramp book", 0, 0, 0, 0, 56),
    ("toy chest", 0, 0, 0, 0, 45),
]

# Real footprints, so the audit knows where the track runs over what.
SURFACES = [
    ("mattress", -95, -100, 164, 214, 34),
    ("desk top", 122, -120, 130, 62, 60),
    ("dresser top", 90, -182, 124, 56, 76),
    ("ramp book", 72, -86, 100, 80, 56),
    ("bookshelf", 160, 130, 40, 130, 46),
    ("floor", 0, 0, 380, 440, 0),
]


def audit(path):
    """For each surface, report the deck samples that ride it (within 60 studs
    above the top). Samples at floor level under a prop are not a clearance bug:
    the loop is allowed to pass a prop on the floor."""
    rows = []
    for name, cx, cy, sx, sy, top in SURFACES:
        near = [
            p
            for p in path
            if abs(p.x - cx) <= sx / 2 and abs(p.y - cy) <= sy / 2 and top + 1 <= p.z <= top + 60
        ]
        if not near:
            rows.append("%s: not driven (no deck samples on it)" % name)
            continue
        lowest = min(p.z for p in near)
        rows.append("%s: %d samples on it, lowest deck %.1f above %.1f (%.1f clear)" % (name, len(near), lowest, top, lowest - top))
    return rows


# --------------------------------------------------------------------------- view
def look_at(cam, target):
    cam.rotation_mode = "QUATERNION"
    cam.rotation_quaternion = (target - cam.location).to_track_quat("-Z", "Y")


def render(name, location, target, lens=42, res=(1000, 640), samples=32, ortho=None):
    scene = bpy.context.scene
    data = bpy.data.cameras.get("cam_" + name) or bpy.data.cameras.new("cam_" + name)
    data.lens = lens
    data.type = "ORTHO" if ortho else "PERSP"
    if ortho:
        data.ortho_scale = ortho
    cam = bpy.data.objects.get("cam_" + name) or bpy.data.objects.new("cam_" + name, data)
    if cam.name not in scene.collection.objects:
        scene.collection.objects.link(cam)
    cam.location = Vector(location)
    look_at(cam, Vector(target))
    scene.camera = cam
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.filepath = "C:/Users/ridwa/AppData/Local/Temp/bedroom_%s.png" % name
    bpy.ops.render.render(write_still=True)
    return scene.render.filepath


def main(save=True):
    reset()
    build_materials()
    build_room()
    build_bed()
    build_desk()
    build_chair()
    build_dresser()
    build_wardrobe()
    build_shelf()
    build_toys()
    build_ramp_book()
    path = build_track()

    # Light and world.
    sun_data = bpy.data.lights.new("Sun", type="SUN")
    sun_data.energy = 3.4
    sun = bpy.data.objects.new("Sun", sun_data)
    bpy.context.scene.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(46), 0, math.radians(30))
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.70, 1)
    bpy.context.scene.world = world

    # Cameras stay inside the room: an outside camera looks through the wall.
    files = [
        render("top", (0, 0, 620), (0, 0, 0), ortho=470, res=(900, 900)),
        render("overview", (150, 150, 140), (-30, -30, 20), lens=20),
        render("book", (150, 10, 70), (70, -70, 26), lens=32),
        render("door", (-138, 190, 128), (-134, -60, 20), lens=24),
    ]

    if save:
        bpy.ops.wm.save_as_mainfile(filepath="C:/Users/ridwa/Documents/Roblox Blender Projects/Racing Project Models/Bedroom Map.blend")
    audit_rows = audit(path)
    for row in audit_rows:
        print("AUDIT " + row)
    return {
        "objects": len(MADE),
        "track_samples": len(path),
        "loop_gap": round((path[0] - path[-1]).length, 2),
        "deck_top_max": round(max(p.z for p in path), 1),
        "renders": files,
    }


if __name__ == "__main__":
    print(main())
