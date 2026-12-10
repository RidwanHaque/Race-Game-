"""Bedroom Grand Prix: the room and the track, built from scratch in Blender.

Units are studs, Z up. Room is 900 x 720 x 260 so each point of interest owns a zone.
The track is three chunks; every gap between chunks is an airtime jump. Run with:

    blender --background --python tools/blender_bedroom.py

It renders four views to the temp folder and saves Bedroom Map.blend.
"""

import math

import bpy
from mathutils import Matrix, Vector

ROOM_X = 1080.0
ROOM_Y = 760.0
ROOM_Z = 260.0
WALL = 10.0

DECK_WIDTH = 26.0
DECK_THICK = 3.0
RAIL_HEIGHT = 6.0
RAIL_THICK = 2.0

# Zones along the front wall (y = +360): door on the left, wardrobe in the middle,
# window on the right. Nothing shares a footprint.
DOOR_X = -445.0
DOOR_W = 100.0
DOOR_H = 210.0
SILL_Z = DOOR_H + 28.0

WARDROBE_X = -190.0
WARDROBE_W = 240.0

WINDOW_X = 230.0
WINDOW_W = 150.0

# Right wall: desk at the back, bookshelf at the front, a gap between them.
DESK_Y = -105.0
SHELF_Y = 145.0

# Back wall: bed on the left, dresser on the right.
BED_X = -310.0
BED_Y = -195.0
DRESSER_X = 330.0
DRESSER_Y = -345.0

M = {}
MATERIALS = {
    "wall": ((0.80, 0.85, 0.87), 0.7),
    "wall_low": ((0.63, 0.72, 0.76), 0.7),
    "floor": ((0.52, 0.35, 0.21), 0.65),
    "wood": ((0.50, 0.31, 0.17), 0.6),
    "wood_light": ((0.73, 0.54, 0.32), 0.6),
    "white": ((0.94, 0.93, 0.89), 0.6),
    "duvet": ((0.12, 0.40, 0.60), 0.7),
    "sheet": ((0.96, 0.95, 0.91), 0.7),
    "rug_a": ((0.70, 0.21, 0.23), 0.8),
    "rug_b": ((0.86, 0.55, 0.22), 0.8),
    "red": ((0.60, 0.11, 0.10), 0.5),
    "teal": ((0.06, 0.28, 0.27), 0.5),
    "gold": ((0.85, 0.57, 0.11), 0.5),
    "green": ((0.25, 0.48, 0.22), 0.6),
    "pink": ((0.82, 0.45, 0.52), 0.7),
    "pages": ((0.95, 0.92, 0.82), 0.8),
    "plastic": ((0.15, 0.17, 0.19), 0.6),
    "screen": ((0.09, 0.15, 0.26), 0.25),
    "metal": ((0.55, 0.57, 0.60), 0.35),
    "track": ((0.09, 0.09, 0.11), 0.6),
    "rail": ((0.92, 0.34, 0.08), 0.45),
    "cap": ((0.96, 0.96, 0.93), 0.5),
}

MADE = []


def reset():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for block in (bpy.data.meshes, bpy.data.materials):
        for item in list(block):
            block.remove(item)


def mat(name, rgb, rough):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)
    b.inputs["Roughness"].default_value = rough
    return m


def build_materials():
    M.clear()
    for name, (rgb, rough) in MATERIALS.items():
        M[name] = mat(name, rgb, rough)


def slab(name, size, matrix, material):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.matrix_world = matrix @ Matrix.Diagonal(Vector((size[0], size[1], size[2], 1.0)))
    verts = [(x, y, z) for x in (-0.5, 0.5) for y in (-0.5, 0.5) for z in (-0.5, 0.5)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 2, 6, 4), (1, 5, 7, 3), (0, 4, 5, 1), (2, 3, 7, 6)]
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


def cyl(name, centre, radius, depth, material, axis="Z", yaw=0.0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=radius, depth=depth, location=centre)
    obj = bpy.context.active_object
    obj.name = name
    if axis == "X":
        obj.rotation_euler = (0, math.radians(90), 0)
    elif axis == "Y":
        obj.rotation_euler = (math.radians(90), 0, 0)
    if yaw:
        obj.rotation_euler.rotate_axis("Z", math.radians(yaw))
    obj.data.materials.append(material)
    MADE.append(obj)
    return obj


def torus(name, centre, major, minor, material, axis="Y"):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, location=centre,
                                     major_segments=32, minor_segments=10)
    obj = bpy.context.active_object
    obj.name = name
    if axis == "Y":
        obj.rotation_euler = (math.radians(90), 0, 0)
    elif axis == "X":
        obj.rotation_euler = (0, math.radians(90), 0)
    obj.data.materials.append(material)
    MADE.append(obj)
    return obj


def sphere(name, centre, radius, material, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=radius, location=centre)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(material)
    MADE.append(obj)
    return obj


def book(prefix, width, depth, thickness, colour, matrix):
    cover_t = max(2.5, thickness * 0.16)
    slab(prefix + "_cover_b", (width, depth, cover_t), matrix @ Matrix.Translation((0, 0, -thickness / 2 + cover_t / 2)), colour)
    slab(prefix + "_cover_t", (width, depth, cover_t), matrix @ Matrix.Translation((0, 0, thickness / 2 - cover_t / 2)), colour)
    slab(prefix + "_pages", (width - 8, depth - 6, thickness - cover_t * 2), matrix, M["pages"])


# --------------------------------------------------------------------------- room
def build_room():
    hx, hy = ROOM_X / 2, ROOM_Y / 2
    box("floor", (0, 0, -WALL / 2), (ROOM_X + 2 * WALL, ROOM_Y + 2 * WALL, WALL), M["floor"])
    for name, centre, size in (
        ("wall_back", (0, -hy - WALL / 2, ROOM_Z / 2), (ROOM_X, WALL, ROOM_Z)),
        ("wall_front", (0, hy + WALL / 2, ROOM_Z / 2), (ROOM_X, WALL, ROOM_Z)),
        ("wall_left", (-hx - WALL / 2, 0, ROOM_Z / 2), (WALL, ROOM_Y, ROOM_Z)),
        ("wall_right", (hx + WALL / 2, 0, ROOM_Z / 2), (WALL, ROOM_Y, ROOM_Z)),
    ):
        box(name, centre, size, M["wall"])
    for name, centre, size in (
        ("base_back", (0, -hy + 3, 12), (ROOM_X, 6, 24)),
        ("base_front", (0, hy - 3, 12), (ROOM_X, 6, 24)),
        ("base_left", (-hx + 3, 0, 12), (6, ROOM_Y, 24)),
        ("base_right", (hx - 3, 0, 12), (6, ROOM_Y, 24)),
    ):
        box(name, centre, size, M["wall_low"])

    # Door: the start line sits on top of its frame.
    box("door_frame_l", (DOOR_X - DOOR_W / 2 - 8, hy - 3, DOOR_H / 2 + 8), (16, 16, DOOR_H + 16), M["wood"])
    box("door_frame_r", (DOOR_X + DOOR_W / 2 + 8, hy - 3, DOOR_H / 2 + 8), (16, 16, DOOR_H + 16), M["wood"])
    box("door_lintel", (DOOR_X, hy - 3, DOOR_H + 14), (DOOR_W + 48, 16, 16), M["wood"])
    box("door_sill", (DOOR_X, hy - 10, DOOR_H + 24), (DOOR_W + 56, 26, 10), M["wood_light"])
    box("door_panel", (DOOR_X, hy - 18, DOOR_H / 2), (96, 10, DOOR_H - 8), M["wood_light"])
    box("door_knob", (DOOR_X + 34, hy - 26, 100), (8, 8, 8), M["metal"])

    # Window in its own zone on the right of the front wall.
    box("window_glass", (WINDOW_X, hy - 4, 160), (WINDOW_W, 6, 130), M["screen"])
    box("window_sill", (WINDOW_X, hy - 14, 88), (WINDOW_W + 20, 22, 10), M["white"])
    box("window_top", (WINDOW_X, hy - 14, 230), (WINDOW_W + 20, 22, 10), M["white"])
    for i in range(2):
        box("mullion_%d" % i, (WINDOW_X - WINDOW_W / 2 + i * WINDOW_W, hy - 6, 160), (6, 8, 130), M["white"])
    box("mullion_h", (WINDOW_X, hy - 6, 160), (WINDOW_W, 8, 6), M["white"])
    for side in (-1, 1):
        box("curtain_%d" % side, (WINDOW_X + side * (WINDOW_W / 2 + 30), hy - 26, 168), (44, 16, 184), M["duvet"])

    # Rug: the floor playground in the middle.
    box("rug", (0, -100, 0.8), (440, 360, 1.6), M["rug_a"])
    box("rug_inner", (0, -100, 1.4), (390, 310, 1.6), M["rug_b"])
    box("rug_centre", (0, -100, 2.0), (300, 230, 1.6), M["rug_a"])

    # Basketball hoop over the wardrobe's left end: the finish jump flies through it.
    HOOP_AT = (WARDROBE_X - WARDROBE_W / 2 - 45, hy - 40, SILL_Z + 6)
    box("hoop_board", (HOOP_AT[0], hy - 8, HOOP_AT[2]), (110, 8, 90), M["white"])
    box("hoop_board_in", (HOOP_AT[0], hy - 14, HOOP_AT[2]), (84, 3, 62), M["duvet"])
    torus("hoop_ring", HOOP_AT, 26, 3.4, M["rail"], axis="X")
    box("hoop_arm", (HOOP_AT[0], hy - 26, HOOP_AT[2]), (8, 30, 8), M["metal"])

    # Wall art and fittings.
    box("poster", (-120, -hy + 4, 150), (120, 4, 90), M["duvet"])
    box("poster_frame", (-120, -hy + 2, 150), (132, 4, 100), M["white"])
    box("poster_b", (200, -hy + 4, 222), (90, 4, 70), M["gold"])
    box("drawing", (30, -hy + 4, 175), (80, 4, 60), M["pink"])
    box("clock", (40, -hy + 6, 214), (44, 6, 44), M["white"])
    box("clock_face", (40, -hy + 10, 214), (34, 2, 34), M["plastic"])
    box("switch", (DOOR_X + 90, hy - 6, 110), (16, 4, 24), M["white"])



def soft(obj, width=2.0, segments=4):
    """Bevel a box so it reads as a made object. Faces stay flat: smoothing every face
    turned each bevelled box into a balloon (found by audit)."""
    dims = [d for d in obj.dimensions if d > 0.01]
    if not dims:
        return obj
    width = min(width, min(dims) * 0.28)
    mod = obj.modifiers.new("soft", "BEVEL")
    mod.width = width
    mod.segments = max(2, segments)
    mod.limit_method = "ANGLE"
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return obj


def puff(obj, levels=2):
    """Round a box into a soft volume with a subdivision surface."""
    mod = obj.modifiers.new("puff", "SUBSURF")
    mod.levels = levels
    mod.render_levels = levels
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def bevel_part(name):
    obj = bpy.data.objects.get(name)
    if obj:
        soft(obj, 2.0, 3)
    return obj


def build_bed():
    """Bed: frame, legs, mattress, fitted sheet, duvet with a rolled foot and a folded
    band, two pillows, headboard with rail and posts. Duvet tops at 57, pillows at 65,
    both under the deck at 61 and 68."""
    cx, cy = BED_X, BED_Y
    box("bed_base", (cx, cy, 18), (244, 344, 20), M["wood"])
    for i in range(4):
        box("bed_leg_%d" % i, (cx + (-104 if i % 2 else 104), cy + (-158 if i < 2 else 158), 5), (20, 20, 10), M["wood_light"])
    box("bed_mattress", (cx, cy, 36), (236, 336, 20), M["sheet"])
    box("bed_sheet", (cx, cy, 44), (240, 340, 6), M["sheet"])
    box("bed_duvet", (cx, cy + 46, 46), (242, 236, 21), M["duvet"])
    cyl("bed_roll", (cx, cy + 160, 46), 9, 240, M["duvet"], axis="X")
    box("bed_fold", (cx, cy - 30, 53), (242, 26, 7), M["duvet"])
    for side in (-1, 1):
        box("bed_pillow_%d" % side, (cx + side * 56, cy - 128, 54), (104, 56, 12), M["white"], yaw=side * 3)
    box("bed_headboard", (cx, cy - 172, 62), (250, 12, 96), M["wood"])
    cyl("bed_head_rail", (cx, cy - 172, 112), 7, 250, M["wood_light"], axis="X")
    for side in (-1, 1):
        cyl("bed_post_%d" % side, (cx + side * 118, cy - 172, 70), 6, 140, M["wood_light"])
        sphere("bed_knob_%d" % side, (cx + side * 118, cy - 172, 144), 9, M["wood"])
        box("slipper_%d" % side, (cx + 40, cy + 196 + side * 30, 12), (70, 40, 24), M["pink"], yaw=side * 8)


def build_desk():
    cx, cy = 470.0, DESK_Y
    box("desk_top", (cx, cy, 82), (110, 170, 6), M["wood_light"])
    for side in (-1, 1):
        box("desk_leg_%d" % side, (cx, cy + side * 76, 40), (96, 8, 80), M["wood"])
    box("desk_drawers", (cx - 4, cy - 58, 38), (88, 44, 76), M["wood"])
    for i in range(3):
        box("desk_drawer_%d" % i, (cx - 50, cy - 58, 16 + i * 24), (5, 36, 19), M["wood_light"])
        box("desk_knob_%d" % i, (cx - 54, cy - 58, 16 + i * 24), (4, 7, 4), M["metal"])
    box("monitor_stand", (cx - 20, cy - 30, 88), (24, 20, 8), M["plastic"])
    box("monitor_body", (cx - 20, cy - 36, 128), (96, 7, 56), M["plastic"])
    box("monitor_screen", (cx - 20, cy - 32, 128), (86, 3, 46), M["screen"])
    box("keyboard", (cx - 14, cy + 24, 86), (66, 22, 4), M["plastic"])
    box("mouse", (cx + 40, cy + 26, 87), (13, 19, 5), M["plastic"])
    box("mousepad", (cx + 30, cy + 26, 84), (40, 30, 2), M["duvet"])
    box("lamp_base", (cx + 34, cy - 60, 88), (24, 24, 5), M["teal"])
    cyl("lamp_stem", (cx + 34, cy - 60, 108), 2.6, 40, M["metal"])
    box("lamp_shade", (cx + 34, cy - 72, 132), (26, 26, 18), M["teal"], tilt=30)
    cyl("pen_cup", (cx - 40, cy - 46, 98), 9, 18, M["gold"])
    for i, tilt in enumerate((-12, 4, 14)):
        cyl("pen_%d" % i, (cx - 40 + i * 3, cy - 46, 112), 1.2, 26, [M["plastic"], M["red"], M["duvet"]][i], axis="Z").rotation_euler = (math.radians(tilt), 0, 0)
    box("ruler", (cx + 10, cy - 8, 86), (8, 94, 2.4), M["white"])
    for i in range(3):
        book("desk_book_%d" % i, 34, 46, 10, [M["red"], M["gold"], M["teal"]][i],
             Matrix.Translation((cx + 30, cy + 50 - i * 2, 88 + i * 10.5)) @ Matrix.Rotation(math.radians(i * 4 - 4), 4, "Z"))
    cyl("mug", (cx - 6, cy - 20, 92), 8, 14, M["white"])
    cyl("fan_base", (cx - 40, cy + 62, 86), 14, 4, M["plastic"])
    cyl("fan_guard", (cx - 40, cy + 62, 104), 20, 6, M["metal"])
    cyl("fan_blade", (cx - 40, cy + 56, 104), 16, 3, M["screen"])


def build_chair():
    cx, cy = 332.0, -34.0
    box("chair_seat", (cx, cy, 48), (70, 70, 8), M["duvet"])
    box("chair_back", (cx, cy - 32, 82), (70, 8, 62), M["duvet"])
    box("chair_post", (cx, cy, 26), (10, 10, 44), M["metal"])
    for i in range(5):
        angle = math.radians(i * 72)
        box("chair_base_%d" % i, (cx + math.cos(angle) * 26, cy + math.sin(angle) * 26, 10), (46, 8, 6), M["plastic"], yaw=math.degrees(angle))
    cyl("chair_wheel", (cx, cy, 6), 16, 6, M["plastic"])


def build_dresser():
    cx, cy = DRESSER_X, DRESSER_Y
    box("dresser_body", (cx, cy, 52), (220, 64, 104), M["wood"])
    for i in range(4):
        box("dresser_drawer_%d" % i, (cx, cy + 34, 18 + i * 24), (200, 4, 21), M["wood_light"])
        box("dresser_knob_%d" % i, (cx, cy + 38, 18 + i * 24), (12, 5, 5), M["metal"])
    box("dresser_top", (cx, cy, 106), (226, 70, 4), M["wood_light"])
    box("mirror", (cx - 40, cy - 20, 180), (90, 6, 120), M["screen"])
    box("mirror_frame", (cx - 40, cy - 22, 180), (102, 4, 132), M["wood_light"])
    box("robot_body", (cx - 80, cy, 118), (18, 14, 18), M["red"])
    box("robot_head", (cx - 80, cy, 134), (13, 12, 12), M["metal"])
    for side in (-1, 1):
        box("robot_arm_%d" % side, (cx - 80 + side * 13, cy, 118), (6, 8, 16), M["red"])
    cyl("piggy", (cx + 100, cy - 22, 116), 10, 14, M["pink"])


def build_wardrobe():
    """Front wall bay, built as walls rather than a solid block so the route can climb
    inside it without driving through solid geometry."""
    cx, cy = WARDROBE_X, 330.0
    depth = 66.0
    box("wardrobe_back", (cx, cy + depth / 2 - 3, 120), (WARDROBE_W, 6, 240), M["wood"])
    for side in (-1, 1):
        box("wardrobe_side_%d" % side, (cx + side * (WARDROBE_W / 2 - 3), cy, 120), (6, depth, 240), M["wood"])
    box("wardrobe_floor", (cx, cy, 4), (WARDROBE_W - 12, depth - 6, 8), M["wood"])
    box("wardrobe_top", (cx, cy, 242), (WARDROBE_W + 6, 72, 5), M["wood_light"])
    # Face frame, not swinging doors: open doors read as blades from the room cameras.
    box("wardrobe_face_l", (cx - WARDROBE_W / 2 + 4, cy - 33, 118), (8, 4, 228), M["wood_light"])
    box("wardrobe_face_r", (cx + WARDROBE_W / 2 - 4, cy - 33, 118), (8, 4, 228), M["wood_light"])
    box("wardrobe_face_t", (cx, cy - 33, 232), (WARDROBE_W - 8, 4, 6), M["wood_light"])
    cyl("wardrobe_rail", (cx, cy - 4, 200), 3, WARDROBE_W - 20, M["metal"], axis="X")
    for i in range(7):
        x = cx - 90 + i * 30
        box("hanger_%d" % i, (x, cy - 4, 196), (5, 6, 16), M["metal"])
        box("hanger_body_%d" % i, (x, cy - 4, 168), (24, 10, 44), [M["duvet"], M["red"], M["gold"]][i % 3])
    box("wardrobe_shelf", (cx - 50, cy - 4, 70), (WARDROBE_W - 130, 46, 5), M["wood_light"])


def build_shelf():
    cx, cy = 426.0, SHELF_Y
    box("shelf_back", (cx + 8, cy, 110), (5, 210, 220), M["wood_light"])
    box("shelf_side_l", (cx, cy - 104, 110), (46, 5, 220), M["wood_light"])
    box("shelf_side_r", (cx, cy + 104, 110), (46, 5, 220), M["wood_light"])
    for i in range(4):
        box("shelf_board_%d" % i, (cx, cy, 12 + i * 62), (44, 204, 5), M["wood_light"])
    for i in range(3):
        for j in range(6):
            colour = [M["red"], M["teal"], M["gold"], M["duvet"], M["white"], M["green"]][(i + j) % 6]
            book("shelf_book_%d_%d" % (i, j), 9, 28, 40, colour,
                 Matrix.Translation((cx - 4, cy - 78 + j * 30, 35 + i * 62 + 22)) @ Matrix.Rotation(math.radians((j % 2) * 5 - 2), 4, "Z"))
    box("boardgame_0", (cx - 4, cy - 60, 214), (30, 34, 18), M["red"])
    box("boardgame_1", (cx - 4, cy - 20, 212), (30, 30, 14), M["duvet"])
    cyl("trophy", (cx - 4, cy + 40, 218), 9, 18, M["gold"])


def build_toys():
    box("toychest_body", (60, 190, 30), (150, 100, 60), M["teal"])
    box("toychest_lid", (60, 190, 62), (156, 106, 8), M["gold"])
    sphere("beanbag", (-170, 150, 28), 50, M["rug_a"], scale=(1.1, 1.0, 0.6))
    box("teddy_body", (-230, -60, 66), (26, 22, 30), M["wood_light"])
    box("teddy_head", (-230, -60, 88), (20, 19, 19), M["wood_light"])
    for side in (-1, 1):
        box("teddy_ear_%d" % side, (-230 + side * 8, -60, 98), (7, 7, 7), M["wood_light"])
        box("teddy_arm_%d" % side, (-230 + side * 16, -60, 68), (8, 16, 10), M["wood_light"])
    box("giraffe_body", (-210, 60, 22), (40, 24, 18), M["gold"])
    box("giraffe_neck", (-228, 60, 44), (10, 14, 30), M["gold"])
    box("giraffe_head", (-232, 60, 62), (18, 14, 12), M["gold"])
    # Telescope in the free front-left corner.
    tx, ty = -500.0, 330.0
    for i in range(3):
        angle = math.radians(i * 120)
        box("tripod_leg_%d" % i, (tx + math.cos(angle) * 14, ty + math.sin(angle) * 14, 30), (6, 6, 64), M["metal"], yaw=math.degrees(angle))
    cyl("telescope_body", (tx, ty, 84), 9, 60, M["white"], axis="Y", yaw=20)
    cyl("telescope_lens", (tx, ty - 30, 84), 11, 8, M["screen"], axis="Y")
    # Laundry basket between the wardrobe and the window.
    cyl("laundry_basket", (150, 300, 40), 40, 80, M["white"])
    cyl("laundry_inside", (150, 300, 42), 35, 78, M["wall_low"])
    for i in range(5):
        sphere("laundry_%d" % i, (140 + i * 8, 290 + (i % 3) * 12, 76), 12, [M["duvet"], M["red"], M["sheet"], M["gold"], M["teal"]][i])
    # Guitar on the left wall, clear of the bed.
    gx, gy = -520.0, 100.0
    box("guitar_body", (gx, gy, 46), (16, 64, 84), M["wood_light"], tilt=8)
    box("guitar_neck", (gx, gy, 120), (8, 14, 76), M["wood"])
    box("guitar_head", (gx, gy, 160), (10, 20, 22), M["plastic"])
    cyl("guitar_hole", (gx, gy - 10, 60), 14, 4, M["plastic"], axis="X")
    # Toy garage on the open floor between the rug and the desk.
    box("garage_body", (250, 260, 34), (90, 70, 68), M["red"])
    box("garage_ramp", (250, 310, 26), (60, 50, 6), M["gold"], tilt=22)
    for i in range(3):
        box("garage_floor_%d" % i, (250, 260, 18 + i * 22), (94, 74, 4), M["white"])
    for i in range(9):
        box("brick_%d" % i, (60 + (i % 3) * 22, -40 + (i // 3) * 22, 8), (18, 12, 12),
            [M["red"], M["duvet"], M["gold"], M["green"]][i % 4], yaw=i * 17)
    for i in range(6):
        sphere("marble_%d" % i, (-170 + i * 14, -290, 5), 4, [M["duvet"], M["red"], M["gold"]][i % 3])
    for i in range(4):
        box("toycar_%d" % i, (450 + i * 26, -330, 8), (20, 12, 10), [M["red"], M["duvet"], M["gold"], M["green"]][i], yaw=i * 8)
    sphere("football", (-60, -300, 16), 16, M["white"])
    box("skateboard", (-40, -220, 6), (16, 76, 10), M["gold"], yaw=24)
    box("backpack", (430, 300, 32), (50, 34, 64), M["duvet"])
    for i in range(2):
        box("sneaker_%d" % i, (-470 + i * 40, 30, 10), (22, 40, 20), M["white"], yaw=i * 20)
    cyl("bin", (-510, -240, 40), 26, 80, M["metal"])
    cyl("plant_pot", (520, 340, 20), 22, 40, M["gold"])
    box("plant_leaves", (520, 340, 60), (40, 40, 44), M["green"])
    for i in range(5):
        box("book_floor_%d" % i, (-160 + i * 14, 250, 8 + (i % 2) * 12), (42, 34, 12),
            [M["red"], M["teal"], M["gold"]][i % 3], yaw=i * 23)


# --------------------------------------------------------------------------- book ramp
RAMP_LOW_Y = -132.0
RAMP_X = 0.0
RAMP_TILT = 26.0
RAMP_LEN = 92.0
RAMP_WIDTH = 62.0


def ramp_top(y):
    """Height of the big book's cover at world y (it climbs towards +Y)."""
    return (y - RAMP_LOW_Y) * math.tan(math.radians(RAMP_TILT))


def build_ramp_book():
    tilt = math.radians(RAMP_TILT)
    half = RAMP_LEN / 2
    deck_centre = Vector((RAMP_X, RAMP_LOW_Y + half * math.cos(tilt), half * math.sin(tilt)))
    body_centre = deck_centre - Vector((0, 0, 10 * math.cos(tilt)))
    m = Matrix.Translation(body_centre) @ Matrix.Rotation(math.radians(90), 4, "Z") @ Matrix.Rotation(tilt, 4, "X")
    book("ramp", RAMP_WIDTH, RAMP_LEN, 20, M["red"], m)
    pile = [(66, 50, 10, M["teal"], 5), (60, 46, 8, M["gold"], -8), (56, 42, 8, M["gold"], 3)]
    z = 0.0
    for i, (w, d, t, colour, yaw) in enumerate(pile):
        pm = Matrix.Translation((RAMP_X + 14, RAMP_LOW_Y + RAMP_LEN * 0.75, z + t / 2)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
        book("pile_%d" % i, w, d, t, colour, pm)
        z += t
    return ramp_top(RAMP_LOW_Y + RAMP_LEN)


# --------------------------------------------------------------------------- track
LOOP_CENTRE = Vector((150.0, 95.0, 0.0))
LOOP_RADIUS = 70.0
LOOP_YAW = 90.0


def ring_points(centre, radius, count, twist=0.0, floor_z=14.0, yaw=0.0):
    """Full vertical loop. Entry is at the bottom travelling along the loop's own
    forward: +Y at yaw 0, +X at yaw 90. The ring climbs in its own vertical plane."""
    pts = []
    turn = Matrix.Rotation(math.radians(yaw), 3, "Z")
    for i in range(count):
        t = -math.pi / 2 + (2 * math.pi) * i / (count - 1)
        local = Vector((twist * (i / (count - 1) - 0.5), -radius * math.cos(t), radius + radius * math.sin(t)))
        pts.append(Vector((centre.x, centre.y, floor_z)) + turn @ local)
    return pts


def catmull(points, per_span=9):
    pts = [Vector(p) for p in points]
    out = []
    for i in range(len(pts) - 1):
        p0 = pts[i - 1] if i > 0 else pts[i]
        p1, p2 = pts[i], pts[i + 1]
        p3 = pts[i + 2] if i + 2 < len(pts) else pts[i + 1]
        for s in range(per_span):
            t = s / per_span
            t2, t3 = t * t, t * t * t
            out.append(0.5 * (2 * p1 + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(pts[-1])
    return out


def frames_along(path):
    """One (position, right, up) frame per sample, carried along the path.

    Building the frame from `tangent cross worldUp` at every sample warps the mesh:
    that cross product swings on steep track and collapses on the loop. Here the
    frame is rotated by the smallest turn that takes one tangent to the next, so the
    deck twists only as much as the track really turns.
    """
    n = len(path)
    tangents = []
    for i in range(n):
        t = path[min(i + 1, n - 1)] - path[max(i - 1, 0)]
        tangents.append(t.normalized() if t.length > 1e-6 else Vector((0, 1, 0)))
    up = Vector((0, 0, 1))
    up = up - tangents[0] * up.dot(tangents[0])
    if up.length < 1e-5:
        up = Vector((1, 0, 0))
    up.normalize()
    right = tangents[0].cross(up).normalized()
    frames = []
    prev = tangents[0]
    for i in range(n):
        q = prev.rotation_difference(tangents[i])
        right = (q @ right).normalized()
        up = (q @ up).normalized()
        up = up - tangents[i] * up.dot(tangents[i])
        if up.length < 1e-5:
            up = Vector((0, 0, 1))
        up.normalize()
        right = tangents[i].cross(up).normalized()
        frames.append((path[i], right, up))
        prev = tangents[i]
    return frames


def add_ribbon(name, frames, offset, height, width, material):
    n = len(frames)
    verts, faces = [], []
    for i in range(n):
        p, right, up = frames[i]
        centre = p + right * offset
        a = centre - right * (width / 2)
        b = centre + right * (width / 2)
        verts += [tuple(a), tuple(b), tuple(a + up * height), tuple(b + up * height)]
    for i in range(n - 1):
        base, nxt = i * 4, (i + 1) * 4
        faces += [
            (base + 2, base + 3, nxt + 3, nxt + 2),
            (base, nxt, nxt + 2, base + 2),
            (base + 1, base + 3, nxt + 3, nxt + 1),
        ]
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material)
    MADE.append(obj)
    return obj


POST_SKIP = [
    (BED_X, BED_Y, 250, 350),
    (470, DESK_Y, 130, 190),
    (DRESSER_X, DRESSER_Y, 236, 80),
    (60, 190, 160, 110),
    (WARDROBE_X, 330, WARDROBE_W + 10, 80),
    (426, SHELF_Y, 55, 214),
    (332, -34, 80, 80),
    (250, 260, 100, 80),
]


def add_support(name, point, material):
    for cx, cy, sx, sy in POST_SKIP:
        if abs(point.x - cx) <= sx / 2 and abs(point.y - cy) <= sy / 2:
            return
    # Nothing inside the loop hole: posts there read as a cage.
    dx = abs(point.x - LOOP_CENTRE.x)
    dy = abs(point.y - LOOP_CENTRE.y)
    if dx < LOOP_RADIUS + 16 and dy < LOOP_RADIUS + 16 and point.z < 2 * LOOP_RADIUS + 80:
        return
    height = point.z - DECK_THICK
    if height < 22:
        return
    box("%s_post" % name, (point.x, point.y, height / 2), (5, 5, height), material)


def build_chunk(name, points, smooth=True):
    path = catmull(points, 9) if smooth else [Vector(p) for p in points]
    for p in path:
        p.z = max(p.z, 12.0)
    n = len(path)
    frames = frames_along(path)
    verts, faces = [], []
    for i in range(n):
        p, right, up = frames[i]
        a = p - right * (DECK_WIDTH / 2)
        b = p + right * (DECK_WIDTH / 2)
        down = up * -DECK_THICK
        verts += [tuple(a), tuple(b), tuple(a + down), tuple(b + down)]
    for i in range(n - 1):
        base, nxt = i * 4, (i + 1) * 4
        faces += [
            (base, nxt, nxt + 1, base + 1),
            (base + 2, base + 3, nxt + 3, nxt + 2),
            (base, base + 2, nxt + 2, nxt),
            (base + 1, nxt + 1, nxt + 3, base + 3),
        ]
    mesh = bpy.data.meshes.new(name + "_deck")
    obj = bpy.data.objects.new(name + "_deck", mesh)
    bpy.context.scene.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(M["track"])
    MADE.append(obj)
    for side in (-1, 1):
        add_ribbon(name + "_rail%d" % side, frames, side * (DECK_WIDTH / 2 + RAIL_THICK / 2), RAIL_HEIGHT, RAIL_THICK, M["rail"])
        add_ribbon(name + "_cap%d" % side, frames, side * (DECK_WIDTH / 2 + RAIL_THICK / 2), RAIL_HEIGHT + 0.6, 1.3, M["cap"])
    for i in range(6, n - 6, 9):
        add_support("%s_%d" % (name, i), path[i], M["metal"])
    return path


def add_bridges(paths):
    """Where two lanes cross at different heights, hang the upper one from a beam."""
    made = 0
    for ai in range(len(paths)):
        for bi in range(ai, len(paths)):
            path_a = paths[ai][1]
            path_b = paths[bi][1]
            hit = 0
            for i in range(0, len(path_a), 3):
                if hit >= 2:
                    break
                pa = path_a[i]
                for j in range(0, len(path_b), 3):
                    if ai == bi and abs(i - j) < 30:
                        continue
                    pb = path_b[j]
                    if abs(pa.x - pb.x) < 15 and abs(pa.y - pb.y) < 15 and abs(pa.z - pb.z) > 9:
                        upper = pa if pa.z > pb.z else pb
                        if (abs(upper.x - LOOP_CENTRE.x) < LOOP_RADIUS + 14
                                and abs(upper.y - LOOP_CENTRE.y) < LOOP_RADIUS + 14
                                and upper.z < 2 * LOOP_RADIUS + 80):
                            continue
                        box("bridge_%d_%d_%d" % (ai, bi, i), (upper.x, upper.y, upper.z - 9),
                            (DECK_WIDTH + 10, 7, 4), M["wood_light"])
                        for side in (-1, 1):
                            box("bridge_post_%d_%d_%d_%d" % (ai, bi, i, side),
                                (upper.x, upper.y + side * (DECK_WIDTH / 2 + 2), upper.z / 2),
                                (4, 4, upper.z), M["metal"])
                        made += 1
                        hit += 1
                        break
    return made


def track_chunks():
    launch = ramp_top(RAMP_LOW_Y + RAMP_LEN)

    chunk1 = [  # door, down the door, up the bed, across it, dresser, down, floor, book, launch
        (DOOR_X, 376, SILL_Z + 4),
        (DOOR_X, 340, 218),
        (DOOR_X - 6, 300, 176),
        (DOOR_X - 14, 262, 130),
        (DOOR_X - 22, 228, 82),
        (DOOR_X - 26, 200, 38),
        (DOOR_X - 26, 176, 16),
        (DOOR_X - 24, 150, 14),
        # book stairs up the foot of the bed
        (BED_X - 90, 110, 14),
        (BED_X - 76, 84, 18),
        (BED_X - 66, 56, 30),
        (BED_X - 58, 28, 42),
        (BED_X - 54, 4, 58),
        # across the bed
        (BED_X - 50, -60, 62),
        (BED_X - 44, -140, 62),
        (BED_X - 38, -220, 62),
        (BED_X - 20, -290, 68),
        (BED_X + 40, -330, 68),
        (BED_X + 100, -330, 62),
        (BED_X + 140, -310, 58),
        (BED_X + 155, -286, 30),
        (BED_X + 160, -258, 18),
        (BED_X + 160, -230, 14),
        # floor run along the back wall to the dresser stairs
        (-40, -222, 14),
        (40, -250, 16),
        (90, -272, 22),
        (150, -290, 30),
        (200, -300, 42),
        (245, -300, 62),
        (270, -296, 88),
        (295, -305, 106),
        # across the dresser top
        (300, -340, 118),
        (340, -345, 118),
        (390, -344, 118),
        # off the dresser, down its front
        (420, -308, 112),
        (428, -292, 76),
        (415, -274, 46),
        (398, -250, 26),
        (375, -228, 16),
        (330, -212, 14),
        (270, -204, 14),
        (200, -196, 14),
        (140, -188, 14),
        (80, -176, 14),
        (30, -160, 14),
        # up the big book, then launch
        (RAMP_X, RAMP_LOW_Y, ramp_top(RAMP_LOW_Y) + 10),
        (RAMP_X, RAMP_LOW_Y + 40, ramp_top(RAMP_LOW_Y + 40) + 10),
        (RAMP_X, RAMP_LOW_Y + RAMP_LEN, launch + 10),
    ]
    ring = ring_points(LOOP_CENTRE, LOOP_RADIUS, 60, twist=34, yaw=LOOP_YAW, floor_z=28.0)
    # Straight, tangent run in and out of the ring, all in one chunk, so the rails
    # flow through the loop with no seam and no pinch at the bottom.
    entry_x = LOOP_CENTRE.x - 17.0
    exit_x = LOOP_CENTRE.x + 17.0
    lead_in = [(entry_x - 190, LOOP_CENTRE.y, 14), (entry_x - 120, LOOP_CENTRE.y, 16), (entry_x - 55, LOOP_CENTRE.y, 23)]
    lead_out = [(exit_x + 55, LOOP_CENTRE.y, 21), (exit_x + 110, LOOP_CENTRE.y, 14)]
    chunk2 = catmull([
        (RAMP_X, RAMP_LOW_Y + RAMP_LEN + 88, 16),
        (30, 62, 14),
        (70, 84, 14),
        (100, 94, 14),
    ] + lead_in + [ring[0]], 9) + ring[1:] + lead_out + catmull([
        lead_out[-1],
        (250, 66, 14),
        (262, 10, 14),
        (270, -50, 16),
        (285, -110, 26),
        (320, -132, 40),
        (352, -124, 57),
        (376, -112, 67),
        (392, -124, 88),
        (400, -150, 92),
        (428, -170, 96),
        (456, -174, 96),
        (482, -162, 96),
        (500, -140, 96),
        (512, -112, 88),
        (518, -82, 58),
    ], 9)
    chunk3 = [  # floor, shelf ramp, shelf, front wall, wardrobe, hoop
        (520, -48, 22),
        (522, -10, 14),
        (520, 30, 16),
        (512, 70, 30),
        (504, 110, 58),
        (496, 140, 80),
        (494, 190, 80),
        (492, 240, 80),
        (482, 272, 70),
        (462, 302, 44),
        (435, 326, 22),
        (400, 344, 16),
        (350, 352, 16),
        (290, 358, 16),
        (220, 362, 16),
        (150, 362, 16),
        (80, 360, 16),
        (10, 356, 18),
        (-60, 350, 22),
        # into the open wardrobe, climb inside, out over the top
        (-100, 344, 34),
        (-115, 338, 70),
        (-125, 334, 120),
        (-140, 332, 170),
        (-155, 330, 214),
        (-175, 330, 247),
        (-200, 332, 254),
        (-250, 336, 254),
        (-300, 338, 250),
        (-330, 338, 248),
        (-355, 340, SILL_Z + 6),
    ]
    return [("chunk1", chunk1), ("chunk2", chunk2, False), ("chunk3", chunk3)]


def surfaces_from_scene():
    """Read each ridden surface's top and footprint off the object that was built, so a
    clearance number can never be quoted for geometry that no longer exists."""
    todo = [
        ("bed_mattress", "mattress"),
        ("desk_top", "desk top"),
        ("dresser_top", "dresser top"),
        ("ramp_cover_t", "ramp book"),
        ("shelf_board_1", "bookshelf"),
        ("wardrobe_top", "wardrobe top"),
        ("loop_plinth", "loop plinth"),
    ]
    rows = []
    for name, label in todo:
        obj = bpy.data.objects.get(name)
        if obj is None:
            continue
        corners = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
        lo = Vector((min(c.x for c in corners), min(c.y for c in corners), min(c.z for c in corners)))
        hi = Vector((max(c.x for c in corners), max(c.y for c in corners), max(c.z for c in corners)))
        rows.append((label, (lo.x + hi.x) / 2, (lo.y + hi.y) / 2, hi.x - lo.x, hi.y - lo.y, hi.z))
    rows.append(("floor", 0, 0, ROOM_X, ROOM_Y, 0))
    return rows


REFINE = [
    ("bed_base", 2.0, 3), ("bed_mattress", 3.0, 3), ("bed_sheet", 0.9, 2),
    ("bed_duvet", 3.0, 3), ("bed_fold", 2.0, 2), ("bed_pillow_-1", 3.0, 3),
    ("bed_pillow_1", 3.0, 3), ("bed_headboard", 2.0, 3),
    ("desk_top", 2.0, 3), ("desk_drawers", 1.5, 2), ("desk_leg_0", 1.0, 2),
    ("desk_leg_1", 1.0, 2), ("monitor_body", 0.8, 2), ("monitor_stand", 1.0, 2),
    ("keyboard", 0.8, 2), ("mouse", 0.6, 2),
    ("dresser_body", 2.0, 3), ("dresser_top", 1.5, 2),
    ("shelf_back", 0.6, 2), ("shelf_side_l", 1.0, 2), ("shelf_side_r", 1.0, 2),
    ("wardrobe_back", 0.8, 2), ("wardrobe_side_-1", 0.6, 2), ("wardrobe_side_1", 0.6, 2),
    ("wardrobe_floor", 1.0, 2), ("wardrobe_top", 1.5, 2),
    ("toychest_body", 2.0, 3), ("toychest_lid", 1.5, 2),
    ("chair_seat", 3.0, 3), ("chair_back", 3.0, 3),
    ("rug", 0.6, 2), ("rug_inner", 0.6, 2), ("loop_plinth", 1.5, 2),
]
for i in range(4):
    REFINE.append(("shelf_board_%d" % i, 0.8, 2))
    REFINE.append(("desk_drawer_%d" % i, 0.6, 2))
    REFINE.append(("dresser_drawer_%d" % i, 0.6, 2))
for side in (-1, 1):
    REFINE.append(("wardrobe_door_%d" % side, 0.4, 2))


def refine_models():
    """Bevel the furniture that is still a raw box, so it reads as a made object."""
    done = set()
    for name, width, segments in REFINE:
        if name in done:
            continue
        obj = bpy.data.objects.get(name)
        if obj is None:
            continue
        soft(obj, width, segments)
        done.add(name)
    return len(done)


def clip_report(paths, limit=14):
    """Name every prop the deck runs through. A sample inside a prop's box is a clip."""
    track = set()
    for name, _ in paths:
        for suffix in ("_deck", "_rail1", "_rail-1", "_cap1", "_cap-1"):
            track.add(name + suffix)
    boxes = []
    for obj in MADE:
        if obj.name in track or obj.name.endswith("_post") or obj.name.startswith("bridge"):
            continue
        corners = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
        lo = Vector((min(c.x for c in corners), min(c.y for c in corners), min(c.z for c in corners)))
        hi = Vector((max(c.x for c in corners), max(c.y for c in corners), max(c.z for c in corners)))
        boxes.append((obj.name, lo, hi))
    hits = {}
    for _, path in paths:
        for p in path[::3]:
            for name, lo, hi in boxes:
                if lo.x - 1 < p.x < hi.x + 1 and lo.y - 1 < p.y < hi.y + 1 and lo.z - 1 < p.z < hi.z + 1:
                    hits[name] = hits.get(name, 0) + 1
    ranked = sorted(hits.items(), key=lambda kv: -kv[1])[:limit]
    return ["%s: %d deck samples inside it" % (name, count) for name, count in ranked]


def audit(paths):
    rows = []
    for name, cx, cy, sx, sy, top in surfaces_from_scene():
        near = []
        for _, path in paths:
            near += [p for p in path if abs(p.x - cx) <= sx / 2 and abs(p.y - cy) <= sy / 2 and top - 1 <= p.z <= top + 70]
        if not near:
            rows.append("%s: nothing rides it" % name)
            continue
        lowest = min(p.z for p in near)
        rows.append("%s: %d samples ride it, lowest deck %.1f on %.1f top (%.1f clear)" % (name, len(near), lowest, top, lowest - top))
    return rows


# --------------------------------------------------------------------------- view
def look_at(cam, target):
    cam.rotation_mode = "QUATERNION"
    cam.rotation_quaternion = (target - cam.location).to_track_quat("-Z", "Y")


def render(name, location, target, lens=40, res=(1000, 640), samples=28, ortho=None):
    scene = bpy.context.scene
    data = bpy.data.cameras.get("cam_" + name) or bpy.data.cameras.new("cam_" + name)
    data.lens = lens
    data.clip_end = 6000.0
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

    print('AUDIT refined models: %d' % refine_models())
    box("loop_plinth", (LOOP_CENTRE.x, LOOP_CENTRE.y, 11), (74, 48, 22), M["metal"])
    for side in (-1, 1):
        box("loop_leg_%d" % side, (LOOP_CENTRE.x, LOOP_CENTRE.y + side * 30, 11), (14, 10, 22), M["rail"])
    paths = [(item[0], build_chunk(item[0], item[1], item[2] if len(item) > 2 else True)) for item in track_chunks()]
    bridges = add_bridges(paths)
    print("AUDIT bridges at crossings: %d" % bridges)

    sun_data = bpy.data.lights.new("Sun", type="SUN")
    sun_data.energy = 3.0
    sun_data.angle = math.radians(9)
    sun = bpy.data.objects.new("Sun", sun_data)
    bpy.context.scene.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(52), 0, math.radians(34))

    fill_data = bpy.data.lights.new("Fill", type="AREA")
    fill_data.energy = 900000.0
    fill_data.size = 700
    fill = bpy.data.objects.new("Fill", fill_data)
    bpy.context.scene.collection.objects.link(fill)
    fill.location = (0, 240, 420)
    fill.rotation_euler = (math.radians(18), 0, 0)

    rim_data = bpy.data.lights.new("Rim", type="AREA")
    rim_data.energy = 600000.0
    rim_data.size = 500
    rim_data.color = (0.72, 0.82, 1.0)
    rim = bpy.data.objects.new("Rim", rim_data)
    bpy.context.scene.collection.objects.link(rim)
    rim.location = (-260, -330, 380)
    rim.rotation_euler = (math.radians(-38), 0, math.radians(-32))
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.58, 0.65, 0.72, 1)
    bpy.context.scene.world = world

    files = [
        render("top", (0, 0, 1050), (0, 0, 0), ortho=1180, res=(920, 760)),
        render("overview", (-420, 330, 300), (0, -120, 40), lens=24),
        render("book", (110, 90, 120), (0, -80, 30), lens=28),
        render("loop", (300, 300, 190), (150, 95, 50), lens=26),
        render("wardrobe", (60, 90, 210), (-200, 350, 165), lens=26),
        render("bed", (BED_X + 300, BED_Y + 180, 190), (BED_X, BED_Y - 30, 50), lens=38),
    ]

    for row in audit(paths):
        print("AUDIT " + row)
    for row in clip_report(paths):
        print("CLIP " + row)
    gaps = []
    chunks = track_chunks()
    for i in range(len(chunks)):
        a = Vector(chunks[i][1][-1])
        b = Vector(chunks[(i + 1) % len(chunks)][1][0])
        gaps.append(round((a - b).length, 1))
    print("AUDIT jumps: %s studs" % gaps)

    if save:
        bpy.ops.wm.save_as_mainfile(filepath="C:/Users/ridwa/Documents/Roblox Blender Projects/Racing Project Models/Bedroom Map.blend")
    return {
        "objects": len(MADE),
        "chunks": [len(p) for _, p in paths],
        "top_high": round(max(p.z for _, path in paths for p in path), 1),
        "renders": files,
    }


if __name__ == "__main__":
    print(main())
