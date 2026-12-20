extends Node

# Load a verified, complete script patch before Godot reads main.tscn.
const BASE_BUILD=506
const PATCH_DIR="user://frostline-05"
func _init():
	if "--server" in OS.get_cmdline_user_args() or OS.has_feature("editor"): return
	# A development build must not mount old releases from another installation.
	if not FileAccess.file_exists("res://deployment.cfg"): return
	if not DirAccess.dir_exists_absolute(PATCH_DIR): return
	var best=BASE_BUILD
	var selected=""
	for file in DirAccess.get_files_at(PATCH_DIR):
		var fields=file.split(".")
		if fields.size()!=3 or fields[2]!="pck" or not fields[0].is_valid_int(): continue
		var number=int(fields[0])
		if number<=best or fields[1].length()!=64: continue
		var path=PATCH_DIR.path_join(file)
		if FileAccess.get_sha256(path)!=fields[1]: continue
		selected=path
		best=number
	if selected!="" and not ProjectSettings.load_resource_pack(selected,true):
		push_warning("Frostline patch unavailable. Starting bundled version.")
