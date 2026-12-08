"""Render a car .blend from a fixed three-quarter view, for checking shape and facing.

Run headless:
    blender -b "Car.blend" --python tools/render-car.py -- <out.png> [yaw_degrees]

Blender's +Y is the car's "forward" axis in the models this project uses; a render
from yaw 0 shows the +X side with +Y to the right of frame, so the nose end is
obvious without opening the GUI. Cycles on CPU because background EEVEE has no GPU
context.
"""

import math
import sys

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1 :]
out_path = argv[0]
yaw = math.radians(float(argv[1]) if len(argv) > 1 else 0.0)

scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 48
scene.render.resolution_x = 900
scene.render.resolution_y = 600
scene.render.film_transparent = False
scene.render.filepath = out_path
scene.render.image_settings.file_format = "PNG"

min_v = Vector((float("inf"),) * 3)
max_v = Vector((float("-inf"),) * 3)
for obj in bpy.data.objects:
    if obj.type != "MESH":
        continue
    for corner in obj.bound_box:
        world = obj.matrix_world @ Vector(corner)
        for axis in range(3):
            min_v[axis] = min(min_v[axis], world[axis])
            max_v[axis] = max(max_v[axis], world[axis])

centre = (min_v + max_v) / 2
size = max_v - min_v
reach = max(size) * 2.6

cam_data = bpy.data.cameras.new("PreviewCam")
cam_data.lens = 50
cam = bpy.data.objects.new("PreviewCam", cam_data)
scene.collection.objects.link(cam)
direction = Vector((math.cos(yaw), math.sin(yaw) * 0.85, 0.55)).normalized()
cam.location = centre + direction * reach
cam.rotation_mode = "QUATERNION"
cam.rotation_quaternion = (centre - cam.location).to_track_quat("-Z", "Y")
scene.camera = cam

light_data = bpy.data.lights.new("PreviewSun", type="SUN")
light_data.energy = 4.0
light = bpy.data.objects.new("PreviewSun", light_data)
scene.collection.objects.link(light)
light.rotation_euler = (math.radians(52), 0, math.radians(35))

world = bpy.data.worlds.new("PreviewWorld")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.25, 0.28, 0.34, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 1.0
scene.world = world

bpy.ops.render.render(write_still=True)
print("RENDERED " + out_path)
