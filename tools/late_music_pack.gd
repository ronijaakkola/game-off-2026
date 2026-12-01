extends SceneTree
## Writes the itch.io build's second pack, the music it fetches after it starts
## ([LateMusic]): `-- <pack> <folder>...` packs every imported file of each folder, as the
## export would have. Run by `uv run tools/check.py export`, which also checks that the
## Web preset leaves those folders out of the first pack.


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var packer := PCKPacker.new()
	var failed := args.size() < 2 or packer.pck_start(args[0]) != OK
	var files := 0
	for folder: String in args.slice(1):
		for file: String in DirAccess.get_files_at("res://" + folder):
			if failed or file.get_extension() != "import":
				continue
			# A file is its .import, which says where the imported one is.
			var source := "res://%s/%s" % [folder, file]
			var import := ConfigFile.new()
			failed = import.load(source) != OK
			var imported: String = import.get_value("remap", "path", "")
			failed = failed or packer.add_file(source, source) != OK
			failed = failed or packer.add_file(imported, imported) != OK
			files += 1
	failed = failed or files == 0 or packer.flush() != OK
	print("late music pack: %d files%s" % [files, ", failed" if failed else ""])
	quit(1 if failed else 0)
