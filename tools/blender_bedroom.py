"""Bedroom Grand Prix: the room and the track, built from scratch in Blender.

Units are studs, Z up. The room is 620 x 720 x 260. The track is a chain of open
chunks; the gap between two chunks is an airtime jump. Run inside Blender 5.3:

    blender --background --python tools/blender_bedroom.py

It renders four views to the temp folder and saves Bedroom Map.blend.
"""

import math

import bpy
from mathutils import Matrix, Vector

ROOM_X = 620.0
ROOM_Y = 720.0
ROOM_Z = 260.0
WALL = 10.0

DECK_WIDTH = 26.0
DECK_THICK = 3.0
RAIL_HEIGHT = 6.0
RAIL_THICK = 2.0

DOOR_X = 40.0
DOOR_W = 100.0
DOOR_H = 210.0
SILL_Z = DOOR_H + 28.0  # 238: the start line sits on top of the door frame

# --------------------------------------------------------------------------- helpers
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


def torus(name, centre, major, minor, material):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, location=centre,
                                     major_segments=32, minor_segments=10)
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = (math.radians(90), 0, 0)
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
    """A closed book. Covers sandwich a page block; thickness runs along local Z."""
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
        ("base_back", (0, -hy + 3, 16), (ROOM_X, 6, 24)),
        ("base_front", (0, hy - 3, 16), (ROOM_X, 6, 24)),
        ("base_left", (-hx + 3, 0, 16), (6, ROOM_Y, 24)),
        ("base_right", (hx - 3, 0, 16), (6, ROOM_Y, 24)),
    ):
        box(name, centre, size, M["wall_low"])

    # Door on the front wall: the start line sits on its frame.
    box("door_frame_l", (DOOR_X - DOOR_W / 2 - 8, hy - 3, DOOR_H / 2 + 8), (16, 16, DOOR_H + 16), M["wood"])
    box("door_frame_r", (DOOR_X + DOOR_W / 2 + 8, hy - 3, DOOR_H / 2 + 8), (16, 16, DOOR_H + 16), M["wood"])
    box("door_lintel", (DOOR_X, hy - 3, DOOR_H + 14), (DOOR_W + 48, 16, 16), M["wood"])
    box("door_sill", (DOOR_X, hy - 10, DOOR_H + 24), (DOOR_W + 56, 26, 10), M["wood_light"])
    box("door_panel", (DOOR_X + 118, hy - 34, DOOR_H / 2), (140, 8, DOOR_H - 6), M["wood_light"])
    box("door_knob", (DOOR_X + 62, hy - 42, 96), (8, 8, 8), M["metal"])

    # Window beside the door.
    win_x = 190.0
    box("window_glass", (win_x, hy - 4, 160), (150, 6, 130), M["screen"])
    box("window_sill", (win_x, hy - 14, 88), (170, 22, 10), M["white"])
    box("window_top", (win_x, hy - 14, 230), (170, 22, 10), M["white"])
    for i in range(2):
        box("mullion_%d" % i, (win_x - 75 + i * 150, hy - 6, 160), (6, 8, 130), M["white"])
    box("mullion_h", (win_x, hy - 6, 160), (150, 8, 6), M["white"])
    for side in (-1, 1):
        box("curtain_%d" % side, (win_x + side * 92, hy - 26, 168), (44, 16, 184), M["duvet"])

    # Rug in the middle of the room.
    box("rug", (40, -30, 0.8), (360, 320, 1.6), M["rug_a"])
    box("rug_inner", (40, -30, 1.4), (320, 280, 1.6), M["rug_b"])
    box("rug_centre", (40, -30, 2.0), (250, 210, 1.6), M["rug_a"])

    # Basketball hoop above the door: the finish jump goes through it.
    box("hoop_board", (DOOR_X, hy - 18, 320), (150, 8, 90), M["white"])
    box("hoop_board_in", (DOOR_X, hy - 24, 320), (120, 3, 62), M["duvet"])
    torus("hoop_ring", (DOOR_X, hy - 62, SILL_Z + 2), 26, 3.4, M["rail"])
    box("hoop_arm", (DOOR_X, hy - 24, SILL_Z + 2), (8, 26, 8), M["metal"])

    # Drawings and posters.
    box("poster", (DOOR_X - 170, -hy + 4, 150), (120, 4, 90), M["duvet"])
    box("poster_frame", (DOOR_X - 170, -hy + 2, 150), (132, 4, 100), M["white"])
    box("drawing", (-30, -hy + 4, 170), (80, 4, 60), M["gold"])
    box("clock", (150, -hy + 6, 190), (44, 6, 44), M["white"])
    box("clock_face", (150, -hy + 10, 190), (34, 2, 34), M["plastic"])
    box("switch", (DOOR_X + 90, hy - 6, 110), (16, 4, 24), M["white"])


def build_bed():
    cx, cy = -180.0, -175.0
    box("bed_base", (cx, cy, 18), (240, 350, 36), M["wood"])
    box("bed_mattress", (cx, cy, 36), (232, 342, 16), M["sheet"])
    box("bed_duvet", (cx, cy + 30, 50), (238, 270, 16), M["duvet"])
    box("bed_pillow", (cx - 5, cy - 128, 54), (150, 76, 20), M["white"], yaw=-6)
    box("bed_headboard", (cx, cy - 178, 60), (248, 12, 120), M["wood"])
    for i in range(4):
        box("bed_leg_%d" % i, (cx + (-100 if i % 2 else 100), cy + (-160 if i < 2 else 160), 9), (20, 20, 18), M["wood_light"])
    # Under-bed: a slipper tunnel and a torch glow the track runs through later.
    box("tunnel_glow", (cx + 60, cy + 40, 6), (60, 40, 2), M["gold"])
    for side in (-1, 1):
        box("slipper_%d" % side, (cx - 40, cy + 130 + side * 30, 14), (70, 40, 28), M["pink"], yaw=side * 8)


def build_desk():
    cx, cy = 205.0, -210.0
    box("desk_top", (cx, cy, 82), (170, 100, 6), M["wood_light"])
    for side in (-1, 1):
        box("desk_leg_%d" % side, (cx + side * 76, cy, 40), (8, 92, 80), M["wood"])
    box("desk_drawers", (cx - 60, cy + 4, 38), (44, 84, 76), M["wood"])
    for i in range(3):
        box("desk_drawer_%d" % i, (cx - 60, cy + 48, 16 + i * 24), (36, 5, 19), M["wood_light"])
        box("desk_knob_%d" % i, (cx - 60, cy + 52, 16 + i * 24), (7, 4, 4), M["metal"])
    box("monitor_stand", (cx - 20, cy - 30, 88), (24, 20, 8), M["plastic"])
    box("monitor_body", (cx - 20, cy - 32, 128), (96, 7, 56), M["plastic"])
    box("monitor_screen", (cx - 20, cy - 28, 128), (86, 3, 46), M["screen"])
    box("keyboard", (cx - 10, cy + 20, 86), (66, 22, 4), M["plastic"])
    box("mouse", (cx + 44, cy + 22, 87), (13, 19, 5), M["plastic"])
    box("mousepad", (cx + 34, cy + 22, 84), (40, 30, 2), M["duvet"])
    # Desk lamp.
    box("lamp_base", (cx + 70, cy - 26, 88), (24, 24, 5), M["teal"])
    cyl("lamp_stem", (cx + 70, cy - 26, 108), 2.6, 40, M["metal"])
    box("lamp_shade", (cx + 70, cy - 38, 132), (26, 26, 18), M["teal"], tilt=30)
    # Pen cup, ruler, books, mug.
    cyl("pen_cup", (cx - 70, cy - 12, 98), 9, 18, M["gold"])
    for i, tilt in enumerate((-12, 4, 14)):
        cyl("pen_%d" % i, (cx - 70 + i * 3, cy - 12, 112), 1.2, 26, [M["plastic"], M["red"], M["duvet"]][i], axis="Z").rotation_euler = (math.radians(tilt), 0, 0)
    box("ruler", (cx + 10, cy - 40, 86), (94, 8, 2.4), M["white"])
    for i in range(3):
        book("desk_book_%d" % i, 34, 46, 10, [M["red"], M["gold"], M["teal"]][i],
             Matrix.Translation((cx + 62, cy + 40 - i * 2, 88 + i * 10.5)) @ Matrix.Rotation(math.radians(i * 4 - 4), 4, "Z"))
    cyl("mug", (cx + 20, cy - 12, 92), 8, 14, M["white"])
    cyl("mug_handle", (cx + 28, cy - 12, 92), 5, 4, M["white"], axis="Y")
    # Desk fan: a crosswind on the desk straight.
    cyl("fan_base", (cx - 90, cy + 36, 86), 14, 4, M["plastic"])
    cyl("fan_guard", (cx - 90, cy + 36, 104), 20, 6, M["metal"])
    cyl("fan_blade", (cx - 90, cy + 30, 104), 16, 3, M["screen"])


def build_chair():
    cx, cy = 205.0, -110.0
    box("chair_seat", (cx, cy, 48), (70, 70, 8), M["duvet"])
    box("chair_back", (cx, cy - 32, 82), (70, 8, 62), M["duvet"])
    box("chair_post", (cx, cy, 26), (10, 10, 44), M["metal"])
    for i in range(5):
        angle = math.radians(i * 72)
        box("chair_base_%d" % i, (cx + math.cos(angle) * 26, cy + math.sin(angle) * 26, 10), (46, 8, 6), M["plastic"], yaw=math.degrees(angle))
    cyl("chair_wheel", (cx, cy, 6), 16, 6, M["plastic"])


def build_dresser():
    cx, cy = 180.0, -318.0
    box("dresser_body", (cx, cy, 52), (220, 64, 104), M["wood"])
    for i in range(4):
        box("dresser_drawer_%d" % i, (cx, cy + 34, 18 + i * 24), (200, 4, 21), M["wood_light"])
        box("dresser_knob_%d" % i, (cx, cy + 38, 18 + i * 24), (12, 5, 5), M["metal"])
    box("dresser_top", (cx, cy, 106), (226, 70, 4), M["wood_light"])
    box("mirror", (cx - 40, cy - 20, 180), (90, 6, 120), M["screen"])
    box("mirror_frame", (cx - 40, cy - 22, 180), (102, 4, 132), M["wood_light"])
    box("robot_body", (cx + 50, cy, 118), (18, 14, 18), M["red"])
    box("robot_head", (cx + 50, cy, 134), (13, 12, 16), M["metal"])
    for side in (-1, 1):
        box("robot_arm_%d" % side, (cx + 50 + side * 13, cy, 118), (6, 8, 16), M["red"])
    cyl("piggy", (cx + 95, cy, 116), 10, 14, M["pink"])


def build_wardrobe():
    cx, cy = 0.0, 330.0
    box("wardrobe_body", (cx, cy, 120), (240, 66, 240), M["wood"])
    box("wardrobe_inside", (cx, cy - 2, 120), (226, 58, 230), M["wall_low"])
    box("wardrobe_top", (cx, cy, 242), (246, 72, 5), M["wood_light"])
    for side in (-1, 1):
        box("wardrobe_door_%d" % side, (cx + side * 112, cy - 54, 120), (5, 96, 232), M["wood_light"], yaw=side * 46)
    cyl("wardrobe_rail", (cx, cy - 4, 200), 3, 220, M["metal"], axis="X")
    for i in range(7):
        x = -90 + i * 30
        box("hanger_%d" % i, (x, cy - 4, 196), (5, 6, 16), M["metal"])
        box("hanger_body_%d" % i, (x, cy - 4, 168), (24, 10, 44), [M["duvet"], M["red"], M["gold"], M["green"]][i % 4])
    box("wardrobe_shelf", (cx, cy - 4, 70), (210, 46, 5), M["wood_light"])


def build_shelf():
    cx, cy = 282.0, 150.0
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
    # Board games and a trophy on the top shelf.
    box("boardgame_0", (cx - 4, cy - 60, 214), (30, 34, 18), M["red"])
    box("boardgame_1", (cx - 4, cy - 20, 212), (30, 30, 14), M["duvet"])
    cyl("trophy", (cx - 4, cy + 40, 218), 9, 18, M["gold"])


def build_toys():
    # Toy chest at the side of the bed.
    box("toychest_body", (-100, 130, 30), (150, 100, 60), M["teal"])
    box("toychest_lid", (-100, 130, 62), (156, 106, 8), M["gold"])
    # Beanbag by the bed.
    sphere("beanbag", (-80, -250, 28), 50, M["rug_a"], scale=(1.1, 1.0, 0.6))
    # Teddy and giraffe on the bed.
    box("teddy_body", (-120, -70, 66), (26, 22, 30), M["wood_light"])
    box("teddy_head", (-120, -70, 88), (20, 19, 19), M["wood_light"])
    for side in (-1, 1):
        box("teddy_ear_%d" % side, (-120 + side * 8, -70, 98), (7, 7, 7), M["wood_light"])
        box("teddy_arm_%d" % side, (-120 + side * 16, -70, 68), (8, 16, 10), M["wood_light"])
    box("giraffe_body", (-230, -40, 60), (40, 24, 18), M["gold"])
    box("giraffe_neck", (-248, -40, 82), (10, 14, 30), M["gold"])
    box("giraffe_head", (-252, -40, 100), (18, 14, 16), M["gold"])
    # Telescope on its tripod in the back corner.
    tx, ty = -260.0, 250.0
    for i in range(3):
        angle = math.radians(i * 120)
        box("tripod_leg_%d" % i, (tx + math.cos(angle) * 14, ty + math.sin(angle) * 14, 30), (6, 6, 64), M["metal"], yaw=math.degrees(angle))
    cyl("telescope_body", (tx, ty, 84), 9, 60, M["white"], axis="Y", yaw=20)
    cyl("telescope_lens", (tx, ty - 30, 84), 11, 8, M["screen"], axis="Y")
    # Laundry basket with clothes.
    cyl("laundry_basket", (60, 250, 40), 40, 80, M["white"])
    cyl("laundry_inside", (60, 250, 42), 35, 78, M["wall_low"])
    for i in range(5):
        sphere("laundry_%d" % i, (50 + i * 8, 240 + (i % 3) * 12, 76), 12, [M["duvet"], M["red"], M["sheet"], M["gold"], M["teal"]][i])
    # Guitar leaning on the left wall.
    gx, gy = -290.0, 30.0
    box("guitar_body", (gx, gy, 46), (16, 64, 84), M["wood_light"], yaw=0, tilt=8)
    box("guitar_neck", (gx, gy, 120), (8, 14, 76), M["wood"])
    box("guitar_head", (gx, gy, 160), (10, 20, 22), M["plastic"])
    cyl("guitar_hole", (gx, gy - 10, 60), 14, 4, M["plastic"], axis="X")
    # Toy garage on the floor, right of the rug.
    box("garage_body", (-40, -20, 34), (90, 70, 68), M["red"])
    box("garage_ramp", (-40, 30, 26), (60, 50, 6), M["gold"], tilt=22)
    for i in range(3):
        box("garage_floor_%d" % i, (-40, -20, 18 + i * 22), (94, 74, 4), M["white"])
    # Building bricks and marbles on the rug, clear of the racing line.
    for i in range(9):
        box("brick_%d" % i, (130 + (i % 3) * 22, -120 + (i // 3) * 22, 8), (18, 12, 16),
            [M["red"], M["duvet"], M["gold"], M["green"]][i % 4], yaw=i * 17)
    for i in range(6):
        sphere("marble_%d" % i, (-150 + i * 14, -300, 5), 4, [M["duvet"], M["red"], M["gold"]][i % 3])
    # Toy cars parked under the desk.
    for i in range(4):
        box("toycar_%d" % i, (150 + i * 26, -300, 8), (20, 12, 10), [M["red"], M["duvet"], M["gold"], M["green"]][i], yaw=i * 8)
    # Football, skateboard, backpack, sneakers, bin, plant.
    sphere("football", (-190, -300, 16), 16, M["white"])
    box("skateboard", (-60, -150, 6), (16, 76, 10), M["gold"], yaw=24)
    box("backpack", (250, 40, 32), (50, 34, 64), M["duvet"])
    for i in range(2):
        box("sneaker_%d" % i, (300 - i * 40, -60, 10), (22, 40, 20), M["white"], yaw=i * 20)
    cyl("bin", (-300, -180, 40), 26, 80, M["metal"])
    cyl("plant_pot", (280, -60, 20), 22, 40, M["gold"])
    box("plant_leaves", (280, -60, 60), (40, 40, 44), M["green"])
    for i in range(5):
        box("book_floor_%d" % i, (-220 + i * 14, 190, 8 + (i % 2) * 12), (42, 34, 16),
            [M["red"], M["teal"], M["gold"]][i % 3], yaw=i * 23)


# --------------------------------------------------------------------------- book ramp
RAMP_LOW_Y = 120.0
RAMP_X = -40.0
RAMP_TILT = 26.0
RAMP_LEN = 92.0
RAMP_WIDTH = 62.0


def ramp_top(y):
    """Height of the big book's cover at world y (it slopes towards -Y)."""
    return (RAMP_LOW_Y - y) * math.tan(math.radians(RAMP_TILT))


def build_ramp_book():
    tilt = math.radians(RAMP_TILT)
    half = RAMP_LEN / 2
    deck_centre = Vector((RAMP_X, RAMP_LOW_Y - half * math.cos(tilt), half * math.sin(tilt)))
    body_centre = deck_centre - Vector((0, 0, 10 * math.cos(tilt)))
    m = Matrix.Translation(body_centre) @ Matrix.Rotation(math.radians(90), 4, "Z") @ Matrix.Rotation(-tilt, 4, "X")
    book("ramp", RAMP_WIDTH, RAMP_LEN, 20, M["red"], m)
    pile = [(66, 50, 10, M["teal"], 5), (60, 46, 8, M["gold"], -8), (56, 42, 8, M["gold"], 3)]
    z = 0.0
    for i, (w, d, t, colour, yaw) in enumerate(pile):
        pm = Matrix.Translation((RAMP_X + 14, RAMP_LOW_Y - RAMP_LEN * 0.75, z + t / 2)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
        book("pile_%d" % i, w, d, t, colour, pm)
        z += t
    return ramp_top(RAMP_LOW_Y - RAMP_LEN)


# --------------------------------------------------------------------------- track
LOOP_CENTRE = Vector((120.0, 100.0, 0.0))
LOOP_RADIUS = 52.0


def ring_points(centre, radius, count, twist=0.0, floor_z=14.0):
    """A full vertical loop: enter at the bottom heading +Y, invert at the top.
    The bottom of the ring sits at `floor_z`, which is where the entry lane is, so
    the ring never folds into its own approach."""
    pts = []
    for i in range(count):
        t = -math.pi / 2 + (2 * math.pi) * i / (count - 1)
        x = centre.x + twist * (i / (count - 1) - 0.5)
        pts.append(Vector((x, centre.y + radius * math.cos(t), floor_z + radius + radius * math.sin(t))))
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

    Building the frame from `tangent cross worldUp` at every sample is what made the
    old mesh warp: the cross product swings hard on steep track and collapses on the
    loop. Here the frame is rotated by the smallest turn that takes one sample's
    tangent to the next, so the deck twists only as much as the track really turns.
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
        a2 = a + up * height
        b2 = b + up * height
        verts += [tuple(a), tuple(b), tuple(a2), tuple(b2)]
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
    (-180, -175, 250, 360),  # bed
    (205, -210, 180, 110),  # desk
    (180, -318, 236, 80),  # dresser
    (-100, 130, 160, 110),  # toy chest
    (0, 330, 250, 80),  # wardrobe
    (282, 150, 50, 210),  # bookshelf
    (205, -110, 80, 80),  # chair
]


def add_support(name, point, material):
    for cx, cy, sx, sy in POST_SKIP:
        if abs(point.x - cx) <= sx / 2 and abs(point.y - cy) <= sy / 2:
            return
    # Nothing stands inside the loop: posts there read as a cage and block the hole.
    if abs(point.x - LOOP_CENTRE.x) < LOOP_RADIUS + 20 and abs(point.y - LOOP_CENTRE.y) < LOOP_RADIUS + 20:
        return
    height = point.z - DECK_THICK
    if height < 22:
        return
    box("%s_post" % name, (point.x, point.y, height / 2), (5, 5, height), material)


def build_chunk(name, points):
    path = catmull(points, 9)
    # The spline can dip a stud below the control points; the deck never goes
    # under the floor.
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
    # Posts under the elevated parts, so the deck reads as held up. Posts never go
    # through furniture: that furniture carries the deck instead.
    for i in range(6, n - 6, 9):
        add_support("%s_%d" % (name, i), path[i], M["metal"])
    return path


def track_chunks():
    # The big book's cover, climbed towards -Y and launched into the bed.
    book_launch = ramp_top(RAMP_LOW_Y - RAMP_LEN)

    chunk1 = [  # door sill down the door, across the rug, up the book
        (DOOR_X, 356, SILL_Z),
        (DOOR_X - 6, 330, 226),
        (DOOR_X - 22, 300, 192),
        (DOOR_X - 44, 268, 148),
        (DOOR_X - 62, 236, 104),
        (DOOR_X - 60, 200, 62),
        (DOOR_X - 50, 172, 24),
        (DOOR_X - 52, 150, 14),
        (DOOR_X - 54, RAMP_LOW_Y + 8, 16),
        (RAMP_X, RAMP_LOW_Y, ramp_top(RAMP_LOW_Y) + 6),
        (RAMP_X, RAMP_LOW_Y - 40, ramp_top(RAMP_LOW_Y - 40) + 6),
        (RAMP_X, RAMP_LOW_Y - RAMP_LEN, book_launch + 6),
    ]
    chunk2 = [  # land on the mattress, cross it, drop off the side into the under-bed tunnel
        (-40, -55, 46),
        (-46, -20, 46),
        (-56, 0, 46),
        (-60, -60, 46),
        (-80, -140, 46),
        (-96, -230, 46),
        (-60, -300, 46),
        (10, -290, 46),
        (46, -250, 44),
        (40, -215, 30),
        (30, -190, 18),
        (6, -170, 16),
        (0, -150, 16),
        (10, -110, 16),
        (40, -80, 16),
    ]
    chunk3 = [  # floor, book stairs up the dresser, ruler bridge to the desk, off the desk edge
        (70, -90, 16),
        (90, -140, 16),
        (95, -190, 16),
        (100, -230, 24),
        (110, -255, 44),
        (125, -278, 68),
        (145, -292, 92),
        (170, -306, 112),
        (210, -306, 112),
        (238, -290, 112),
        (252, -262, 100),
        (258, -240, 88),
        (250, -215, 86),
        (230, -200, 86),
        (210, -188, 86),
        (196, -176, 86),
    ]
    chunk4 = [  # chair landing, chair back kicker, floor, the vertical loop, floor right
        (205, -110, 56),
        (214, -96, 62),
        (212, -70, 44),
        (204, -46, 26),
        (188, -24, 16),
        (160, -6, 14),
        (132, 12, 14),
        (116, 44, 14),
        (105, 76, 14),
        # straight in, heading +Y, so the loop has no kink at its base
        (LOOP_CENTRE.x - 17, LOOP_CENTRE.y - 24, 14),
    ] + ring_points(LOOP_CENTRE, LOOP_RADIUS, 30, twist=34) + [
        (150, 138, 14),
        (170, 168, 14),
        (200, 190, 24),
        (232, 206, 40),
        (256, 216, 70),
    ]
    chunk5 = [  # shelf ramp, shelf run, off the shelf, window sill, front wall, wardrobe, hoop jump
        (266, 214, 80),
        (268, 190, 80),
        (268, 150, 80),
        (266, 110, 80),
        (262, 76, 78),
        (252, 52, 58),
        (244, 24, 36),
        (236, -6, 16),
        (232, -50, 14),
        # back wall, then up the left of the room in front of the bed
        (222, -100, 14),
        (214, -150, 14),
        (208, -190, 14),
        (200, -230, 14),
        (190, -270, 14),
        (176, -300, 14),
        (150, -320, 14),
        (110, -330, 14),
        (70, -320, 14),
        (30, -290, 14),
        (-20, -240, 14),
        (-70, -190, 14),
        (-110, -140, 14),
        (-150, -80, 14),
        (-178, -20, 14),
        (-196, 50, 14),
        (-220, 130, 14),
        (-232, 200, 16),
        (-210, 255, 26),
        (-150, 288, 40),
        (-80, 300, 60),
        (-20, 312, 90),
        (0, 322, 130),
        (0, 330, 170),
        (0, 330, 205),
        (2, 330, 232),
        (6, 328, 250),
        (12, 322, 256),
        (18, 306, 242),
        (30, 300, 242),
        # through the hoop above the door, then the jump to the start sill
        (DOOR_X, 296, SILL_Z + 2),
    ]
    return [("chunk1", chunk1), ("chunk2", chunk2), ("chunk3", chunk3), ("chunk4", chunk4), ("chunk5", chunk5)]


def add_bridges(paths):
    """Where two lanes cross at different heights, hang the upper one from a beam so
    the crossing reads as a bridge instead of two decks floating through each other."""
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


# --------------------------------------------------------------------------- audit
SURFACES = [
    ("mattress", -180, -175, 232, 342, 44),
    ("desk top", 205, -210, 170, 100, 85),
    ("dresser top", 180, -318, 226, 70, 108),
    ("ramp book", RAMP_X, RAMP_LOW_Y - RAMP_LEN / 2, RAMP_WIDTH, RAMP_LEN, 40),
    ("bookshelf", 282, 150, 44, 204, 74),
    ("chair seat", 205, -110, 70, 70, 52),
    ("wardrobe top", 0, 330, 246, 72, 248),
    ("floor", 0, 0, ROOM_X, ROOM_Y, 0),
]


def audit(paths):
    rows = []
    for name, cx, cy, sx, sy, top in SURFACES:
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

    paths = [(name, build_chunk(name, points)) for name, points in track_chunks()]
    bridges = add_bridges(paths)
    print("AUDIT bridges at crossings: %d" % bridges)

    sun_data = bpy.data.lights.new("Sun", type="SUN")
    sun_data.energy = 3.2
    sun = bpy.data.objects.new("Sun", sun_data)
    bpy.context.scene.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(44), 0, math.radians(28))
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.58, 0.65, 0.72, 1)
    bpy.context.scene.world = world

    files = [
        render("top", (0, 0, 900), (0, 0, 0), ortho=760, res=(880, 880)),
        render("overview", (260, 250, 250), (-40, -60, 40), lens=22),
        render("book", (40, 260, 120), (-40, 60, 40), lens=30),
        render("loop", (215, 275, 165), (115, 90, 55), lens=30),
    ]

    rows = audit(paths)
    for row in rows:
        print("AUDIT " + row)
    gap = (Vector(track_chunks()[0][1][-1]) - Vector(track_chunks()[1][1][0])).length
    print("AUDIT jump one: %.1f studs" % gap)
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
