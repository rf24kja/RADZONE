extends SceneTree
## One-shot repair tool: the shipped weapon SpriteFrames were authored in the
## legacy dictionary format ("animations = {\"idle_S\": [...]}"), which Godot 4
## silently ignores on load (get_animation_names() returns []). This rebuilds
## each .tres from its own atlas texture + region data and re-saves it in the
## Godot 4 array format. Same textures, same regions, same animation names.
##
## Run: godot --headless --path . --script scripts/tools/fix_weapon_sprite_frames.gd --quit-after 600

var _repaired := 0
var _skipped := 0
var _failed := 0

func _initialize() -> void:
	var files := _find_tres("res://assets/weapons")
	for tier in range(1, 5):
		files.append_array(_find_tres("res://assets/characters").filter(func(f): return f.contains("armor_tier_%d_" % tier)))
	for path in files:
		_repair(path)
	print("RESULT: repaired=%d skipped=%d failed=%d" % [_repaired, _skipped, _failed])
	quit(0 if _failed == 0 else 1)

func _find_tres(dir_path: String) -> Array:
	var found := []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return found
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		var full := dir_path.path_join(entry)
		if dir.current_is_dir():
			if entry != "." and entry != "..":
				found.append_array(_find_tres(full))
		elif entry.ends_with("_sprite_frames.tres"):
			found.append(full)
		entry = dir.get_next()
	dir.list_dir_end()
	return found

func _repair(path: String) -> void:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty() or not text.contains("animations = {"):
		_skipped += 1
		return
	var atlas_path_match := RegEx.create_from_string('resource_path = "([^"]+)"').search(text)
	if atlas_path_match == null:
		_failed += 1
		printerr("No atlas path in: ", path)
		return
	var atlas_path := atlas_path_match.get_string(1).replace("\\", "/")
	var texture = load(atlas_path)
	if texture == null:
		_failed += 1
		printerr("Atlas failed to load: ", atlas_path, " (", path, ")")
		return

	var regions := {}
	var region_re := RegEx.create_from_string('\\[sub_resource type="AtlasTexture" id="([^"]+)"\\]\\s*\\n\\s*atlas = SubResource\\("([^"]+)"\\)\\s*\\n\\s*region = Rect2\\(([^)]+)\\)')
	for m in region_re.search_all(text):
		var parts := m.get_string(3).split(",")
		regions[m.get_string(1)] = Rect2(
			float(parts[0]), float(parts[1]), float(parts[2]), float(parts[3]))

	var sprite_frames := SpriteFrames.new()
	var anim_re := RegEx.create_from_string("\"([^\"]+)\": \\[([^\\]]*)\\]")
	var tex_re := RegEx.create_from_string("SubResource\\(\"([^\"]+)\"\\)")
	var anim_count := 0
	for m in anim_re.search_all(text):
		var anim_name := m.get_string(1)
		if not sprite_frames.has_animation(anim_name):
			sprite_frames.add_animation(anim_name)
		for t in tex_re.search_all(m.get_string(2)):
			var frame := AtlasTexture.new()
			frame.atlas = texture
			frame.region = regions.get(t.get_string(1), Rect2())
			sprite_frames.add_frame(anim_name, frame)
			anim_count += 1
	if anim_count == 0:
		_failed += 1
		printerr("No animations parsed in: ", path)
		return
	if sprite_frames.has_animation("default"):
		sprite_frames.remove_animation("default")
	var err := ResourceSaver.save(sprite_frames, path)
	if err != OK:
		_failed += 1
		printerr("Save failed (", err, "): ", path)
		return
	var check = load(path)
	if check == null or check.get_animation_names().size() != sprite_frames.get_animation_names().size():
		_failed += 1
		printerr("Reload mismatch: ", path)
		return
	_repaired += 1
	print("repaired: ", path, " (", sprite_frames.get_animation_names().size(), " animations)")
