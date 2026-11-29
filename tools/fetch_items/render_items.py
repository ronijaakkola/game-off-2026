"""Renders the things The Boss has the player fetch, their briefcase and their bow tie, in
the portraits' two-tone look to transparent PNGs, for the marker over where each waits
(FetchMarkers).

  Blender -b --factory-startup --python tools/fetch_items/render_items.py [-- <out>]

Blender 5.2. Each is the part of The Boss's model (game/transmissions/models/head_boss.glb)
they wear or carry once it is fetched, alone, seen from a little to the side and above. They
go to game/stargate/items/ as <item>.png, or to <out>.
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

REPO = Path(__file__).resolve().parents[2]
ARGS = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
OUT = Path(ARGS[0]) if ARGS else REPO / "game/stargate/items"
OUT.mkdir(parents=True, exist_ok=True)
BOSS_GLB = str(REPO / "game/transmissions/models/head_boss.glb")

# Each file by the start of the names of the model's parts it shows.
ITEMS = {"briefcase": "BossBriefcase", "bowtie": "BossTie"}
# Pixels per side: four times the 28 px the marker shows it at, so it stays sharp when the
# UI scales up in fullscreen.
RES = 112
# How much of the picture's side the item's longer side takes.
FILL = 0.9
YAW, PITCH = math.radians(-24), math.radians(16)
# Camera direction from the model: front (-Y in Blender), a little to its right and above.
VIEW_DIR = Vector((math.sin(YAW) * math.cos(PITCH), -math.cos(YAW) * math.cos(PITCH), math.sin(PITCH)))
# The night side multiplies by this (linear), as shared/two_tone_light.gdshaderinc.
SHADOW = (0.5, 0.45, 0.78)


def load(prefix):
    """An empty scene with only the model's parts named from [prefix]."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = scene.render.resolution_y = RES
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    scene.eevee.taa_render_samples = 64
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0, 0, 0, 1)
    scene.world = world
    bpy.ops.import_scene.gltf(filepath=BOSS_GLB)
    for o in list(scene.objects):
        if o.type == "MESH" and not o.name.startswith(prefix):
            bpy.data.objects.remove(o)


def frame():
    """An orthographic camera on the parts, and the portraits' light."""
    scene = bpy.context.scene
    bpy.context.view_layer.update()
    rot = (-VIEW_DIR).to_track_quat("-Z", "Y")
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.type = "ORTHO"
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    inv = rot.to_matrix().inverted()
    pts = []
    for o in scene.objects:
        if o.type == "MESH":
            pts += [inv @ (o.matrix_world @ v.co) for v in o.data.vertices]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    cam_data.ortho_scale = max(hi.x - lo.x, hi.y - lo.y) / FILL
    cam.location = rot.to_matrix() @ ((lo + hi) / 2) + VIEW_DIR * 30
    cam.rotation_euler = rot.to_euler()
    cam_data.clip_end = 100
    # AlienPortrait.LIGHT_DIRECTION, from Godot's axes to Blender's.
    light_dir = Vector((-0.48, -0.64, 0.6)).normalized()
    sun_data = bpy.data.lights.new("Sun", "SUN")
    sun_data.energy = math.pi
    sun_data.use_shadow = False
    sun = bpy.data.objects.new("Sun", sun_data)
    scene.collection.objects.link(sun)
    sun.rotation_euler = (-light_dir).to_track_quat("-Z", "Y").to_euler()


def two_tone(m):
    """The material in its own colour on the lit side, and tinted on the night side."""
    base = tuple(m.diffuse_color)
    bsdf = m.node_tree.nodes.get("Principled BSDF") if m.use_nodes else None
    if bsdf:
        base = tuple(bsdf.inputs["Base Color"].default_value)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(emit.outputs[0], out.inputs[0])
    diff = nt.nodes.new("ShaderNodeBsdfDiffuse")
    diff.inputs["Color"].default_value = (1, 1, 1, 1)
    s2r = nt.nodes.new("ShaderNodeShaderToRGB")
    nt.links.new(diff.outputs[0], s2r.inputs[0])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    dark, lit = ramp.color_ramp.elements
    dark.position, dark.color = 0.0, (*SHADOW, 1)
    lit.position, lit.color = 0.004, (1, 1, 1, 1)
    nt.links.new(s2r.outputs["Color"], ramp.inputs["Fac"])
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs["Factor"].default_value = 1.0
    nt.links.new(ramp.outputs["Color"], mul.inputs[6])
    mul.inputs[7].default_value = base
    nt.links.new(mul.outputs[2], emit.inputs["Color"])


for item, prefix in ITEMS.items():
    load(prefix)
    frame()
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            for m in o.data.materials:
                two_tone(m)
    bpy.context.scene.render.filepath = str(OUT / f"{item}.png")
    bpy.ops.render.render(write_still=True)
