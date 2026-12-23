"""Test helper: re-save a DWAB sky as ZIP exr, which Godot can decode."""
import bpy, sys
for n in sys.argv[1:]:
    img = bpy.data.images.load("//" + n if False else f"assets/sky/{n}.exr")
    s = bpy.context.scene.render.image_settings
    s.file_format, s.color_mode, s.color_depth, s.exr_codec = "OPEN_EXR", "RGB", "16", "ZIP"
    bpy.context.scene.view_settings.view_transform = "Standard"
    img.save_render(f"tests/car_sky_{n}.exr", scene=bpy.context.scene)
