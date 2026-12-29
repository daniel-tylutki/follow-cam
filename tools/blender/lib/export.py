"""glTF export with fixed settings, plus validation of what was written."""
import os
import bpy
from lib.glb_check import check

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "assets", "models"))


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def export(objects, name, skins=False):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=not skins,
                              export_texcoords=False, export_normals=True, export_tangents=False, export_materials="EXPORT",
                              export_vertex_color="NAME", export_vertex_color_name="Color", export_all_vertex_colors=False, export_animations=False, export_morph=False,
                              export_skins=skins, export_cameras=False, export_lights=False, export_extras=False)
    for o in objects:
        bpy.data.objects.remove(o, do_unlink=True)
    return check(path)
