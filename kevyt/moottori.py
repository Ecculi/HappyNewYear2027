# Godot's build options for a web engine with only what this page uses.
# scons platform=web target=template_release profile=<path of this file>
production = "yes"
threads = "no"

disable_3d = "yes"
disable_physics_2d = "yes"
disable_navigation_2d = "yes"
minizip = "no"

# Every module is left out unless named here.
modules_enabled_by_default = "no"
module_gdscript_enabled = "yes"
module_freetype_enabled = "yes"  # fonts
module_text_server_adv_enabled = "yes"  # combined emoji
module_webp_enabled = "yes"  # imported pictures
module_noise_enabled = "yes"  # smoke of the sky
module_regex_enabled = "yes"  # shared links
