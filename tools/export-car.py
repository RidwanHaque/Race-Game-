"""Inspect a car .blend and export it as GLB, without touching the user's Blender session.

Run headless:
    blender -b --python tools/export-car.py -- "path/to/Car.blend" "path/to/out.glb"

Prints one JSON line with everything the import needs to be verified against later:
mesh count, triangle counts, metres, materials with their base colours and images,
and the world-space extents used to tell which way the model faces.
"""

import json
import sys

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1 :]
blend_path, glb_path = argv[0], argv[1]

bpy.ops.wm.open_mainfile(filepath=blend_path)

meshes = []
mins = Vector((float("inf"),) * 3)
maxs = Vector((float("-inf"),) * 3)

depsgraph = bpy.context.evaluated_depsgraph_get()

for obj in bpy.data.objects:
    if obj.type != "MESH":
        continue

    evaluated = obj.evaluated_get(depsgraph)
    mesh = evaluated.to_mesh()
    tris = sum(max(0, len(poly.vertices) - 2) for poly in mesh.polygons)

    low = Vector((float("inf"),) * 3)
    high = Vector((float("-inf"),) * 3)
    for vert in mesh.vertices:
        world = obj.matrix_world @ vert.co
        for axis in range(3):
            low[axis] = min(low[axis], world[axis])
            high[axis] = max(high[axis], world[axis])
    for axis in range(3):
        mins[axis] = min(mins[axis], low[axis])
        maxs[axis] = max(maxs[axis], high[axis])

    meshes.append(
        {
            "name": obj.name,
            "triangles": tris,
            "vertices": len(mesh.vertices),
            "materials": [slot.material.name if slot.material else None for slot in obj.material_slots],
            "dimensions": [round(high[i] - low[i], 4) for i in range(3)],
            "origin": [round(obj.location[i], 4) for i in range(3)],
            "scale": [round(obj.scale[i], 4) for i in range(3)],
            "rotation_euler": [round(obj.rotation_euler[i], 4) for i in range(3)],
        }
    )
    evaluated.to_mesh_clear()

materials = []
for mat in bpy.data.materials:
    entry = {"name": mat.name, "base_color": None, "images": []}
    if mat.use_nodes:
        for node in mat.node_tree.nodes:
            if node.type == "BSDF_PRINCIPLED":
                entry["base_color"] = [round(c, 4) for c in node.inputs["Base Color"].default_value]
            if node.type == "TEX_IMAGE" and node.image:
                image = node.image
                entry["images"].append(
                    {
                        "name": image.name,
                        "size": list(image.size),
                        "packed": image.packed_file is not None,
                        "filepath": image.filepath,
                    }
                )
    materials.append(entry)

bpy.ops.export_scene.gltf(
    filepath=glb_path,
    export_format="GLB",
    export_apply=True,
    use_selection=False,
    export_cameras=False,
    export_lights=False,
    export_yup=True,
)

size = [round(maxs[i] - mins[i], 4) for i in range(3)]
print(
    "EXPORT_JSON "
    + json.dumps(
        {
            "blend": blend_path,
            "glb": glb_path,
            "mesh_count": len(meshes),
            "meshes": meshes,
            "materials": materials,
            "scene_metres": size,
            "extents": {
                "min": [round(v, 4) for v in mins],
                "max": [round(v, 4) for v in maxs],
            },
            "expected_studs": [round(v / 0.28, 2) for v in size],
        }
    )
)
