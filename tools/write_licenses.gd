extends SceneTree
## Writes the licences of everything the published page contains into one file:
## godot --headless --path . --script tools/write_licenses.gd -- build/web/licenses.txt


func _init() -> void:
	var arguments := OS.get_cmdline_user_args()
	var file := FileAccess.open(arguments[0], FileAccess.WRITE) if arguments.size() == 1 else null
	if file == null:
		printerr("Give a writable output file after --")
		quit(1)
		return
	file.store_string(_text())
	file.close()
	quit()


func _text() -> String:
	const LINE := "\n\n----------------------------------------------------------------\n\n"
	var text := "Hyvää uutta vuotta 2027\nhttps://github.com/Ecculi/HappyNewYear2027\n\n"
	text += FileAccess.get_file_as_string("res://LICENSE").strip_edges()
	text += LINE + "Noto Emoji font\n  Copyright 2013 Google LLC\n  License: OFL-1.1"
	text += LINE + "This page is made with Godot Engine (https://godotengine.org)\n\n"
	text += Engine.get_license_text().strip_edges()
	text += LINE + "Third-party components of Godot Engine, including the Open Sans font\n"
	for component in Engine.get_copyright_info():
		text += "\n%s\n" % component.name
		for part in component.parts:
			for holder in part.copyright:
				text += "  Copyright (c) %s\n" % holder
			text += "  License: %s\n" % part.license
	var licenses := Engine.get_license_info()
	for license: String in licenses:
		text += LINE + "%s\n\n%s" % [license, licenses[license].strip_edges()]
	return text + "\n"
