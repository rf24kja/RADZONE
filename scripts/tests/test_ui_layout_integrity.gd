extends SceneTree
## Regression test for UI scene layout integrity (RADZONE UI integration).
##
## Source-level pass (parsed from .tscn text, no _ready side effects):
##   1. every node with anchors_preset != 0 also has anchor_left/top/right/bottom materialized
##   2. every scene under res://scenes loads as a PackedScene
##
## Runtime pass (every scene instantiated into the tree, 2 layout frames, then freed):
##   3. every parent= is root-relative ("." or "A/B/C", never "/abs" or "../")
##   4. every declared node path (root-relative parent chain) resolves via get_node_or_null
##   5. every unique_name_in_owner node resolves via "%Name" (count printed per scene)
##   6. anchors_preset 15 / 10 stay materialized at runtime (anchor_right / anchor_bottom ...)
##   7. trade_ui + character_creation_ui: root Control, main panels and ScrollContainers
##      have non-zero size after layout
##   8. trade_ui + character_creation_ui: main panel global rects are inside the viewport
##      (1 px tolerance)
##   9. trade_ui + character_creation_ui: visible SIBLING Buttons do not overlap
##      (intersection area > 4 px^2). Scope: siblings only (same parent) -- layered
##      stepper buttons such as the SPECIAL +/- pairs are intentionally stacked and
##      different parents are never compared.
##  10. every script resource declared in a .tscn is actually attached at runtime
##  11. root-script node refs: "@onready var x = $Path" resolves after _ready, and nodes
##      pulled with get_node*() match the member's declared native type
##  12. called_shot_panel: every hit-location button has a 'pressed' connection after _ready
##  13. safe area: topmost panel offset_top respects DisplayServer.get_display_safe_area();
##      SKIP (not PASS) when headless returns an empty safe area.
##
## called_shot_panel.tscn keeps its explicit %Name list check.
##
## Usage: godot --headless --path . --script scripts/tests/test_ui_layout_integrity.gd --quit-after 300

const TRADE_SCENE := "res://scenes/ui/trade_ui.tscn"
const CREATION_SCENE := "res://scenes/ui/character_creation_ui.tscn"
const CALLED_SHOT_SCENE := "res://scenes/ui/called_shot_panel.tscn"
const CALLED_SHOT_BUTTONS := [
	"CloseButton", "HeadButton", "TorsoButton", "LeftArmButton", "RightArmButton",
	"LeftLegButton", "RightLegButton", "GroinButton", "EyesButton",
]
const LAYOUT_FRAMES := 2
const OVERLAP_EPSILON := 4.0

var _fail_count := 0
var _checks := 0
var _pass := 0
var _skip_count := 0
var _groups := {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var scenes := _collect_scenes("res://scenes")
	print("SCENES=%d" % scenes.size())

	for path in scenes:
		var ps: PackedScene = load(path)
		if ps == null:
			_fail("LOAD", path, "PackedScene failed to load")
			continue

		var text := FileAccess.get_file_as_string(path)
		var lines := text.split("\n")

		var i := 0
		while i < lines.size():
			var line := lines[i]
			if line.begins_with("[node "):
				var block_lines := []
				block_lines.append(line)
				i += 1
				while i < lines.size() and not lines[i].begins_with("["):
					block_lines.append(lines[i])
					i += 1
				var block := ""
				for j in range(block_lines.size()):
					if j > 0:
						block += "\n"
					block += block_lines[j]
				_check_node_block(path, block)
			else:
				i += 1

	print("CHECKS=%d FAILURES=%d" % [_checks, _fail_count])

	# called_shot_panel %Name runtime check
	var csp: PackedScene = load("res://scenes/ui/called_shot_panel.tscn")
	if csp != null:
		var inst := csp.instantiate()
		var NAMES := [
			"Background", "CloseButton", "Title", "BodySilhouette", "HitChanceLabel",
			"APCostLabel", "EffectLabel", "HeadButton", "TorsoButton", "LeftArmButton",
			"RightArmButton", "LeftLegButton", "RightLegButton", "GroinButton", "EyesButton",
		]
		for n in NAMES:
			_checks += 1
			if inst.get_node_or_null("%" + n) == null:
				_fail("UNIQUE_NAME", "res://scenes/ui/called_shot_panel.tscn",
						"'%%%s' did not resolve" % n)
			else:
				_pass += 1
		inst.queue_free()

	print("CHECKS=%d FAILURES=%d" % [_checks, _fail_count])

	# ------------------------------------------------------- runtime layout pass
	var safe := Rect2i(0, 0, 0, 0)
	if DisplayServer.has_method("get_display_safe_area"):
		safe = DisplayServer.get_display_safe_area()
	print("SAFE_AREA_RAW=%s" % str(safe))

	var parsed := {}
	for path in scenes:
		parsed[path] = _parse_scene_nodes(path)

	for path in scenes:
		var ps: PackedScene = load(path)
		var inst: Node = null
		if ps != null:
			inst = ps.instantiate()
		_check("INSTANTIATE", path, inst != null, "instantiate() returned null")
		if inst == null:
			continue
		root.add_child(inst)
		await _frames(LAYOUT_FRAMES)

		var nodes: Array = parsed.get(path, [])

		# (d) every declared, root-relative node path resolves at runtime
		for nd in nodes:
			var np: String = nd["node_path"]
			if np == "":
				continue
			_check("NODE_PATH", path, inst.get_node_or_null(np) != null,
					"declared path '%s' (node '%s') did not resolve" % [np, nd["name"]])

		# script resources declared in the .tscn must actually be attached at runtime
		# (catches a script whose native base type does not match the node type)
		for nd in nodes:
			var spath: String = nd["script"]
			if spath == "":
				continue
			var snp: String = nd["node_path"]
			var snode: Node = inst if snp == "" else inst.get_node_or_null(snp)
			if snode == null:
				continue  # already reported by NODE_PATH
			_check("SCRIPT_ATTACH", path, snode.get_script() != null,
					"node '%s' declares script '%s' but no script is attached at runtime (native base type mismatch)" % [nd["name"], spath])

		# (e) anchors_preset materialized at runtime (same presets the source check covers)
		for nd in nodes:
			var preset: int = nd["preset"]
			var np: String = nd["node_path"]
			if preset != 15 and preset != 10:
				continue
			var node_ref: Node = inst if np == "" else inst.get_node_or_null(np)
			if node_ref != null and node_ref.get_parent() is Container:
				# A Container drives its children's rects and forces child anchors to 0, so the
				# anchor_* values are not the layout contract there: verify the container-driven
				# size instead (the source-level anchor materialization check still applies).
				var cc := node_ref as Control
				_check("ANCHOR_RT", path, cc != null and cc.size.x > 0.0 and cc.size.y > 0.0,
						"node '%s' preset %d: parent '%s' is a Container; container-driven size=%s" % [
							nd["name"], preset, node_ref.get_parent().name,
							str(cc.size) if cc != null else "<not a Control>"])
				continue
			var ctrl := node_ref as Control
			if ctrl == null:
				_check("ANCHOR_RT", path, false,
						"node '%s' has preset %d in source but is not a Control at runtime" % [nd["name"], preset])
				continue
			var ok := false
			if preset == 15:
				ok = is_equal_approx(ctrl.anchor_left, 0.0) and is_equal_approx(ctrl.anchor_top, 0.0) \
						and is_equal_approx(ctrl.anchor_right, 1.0) and is_equal_approx(ctrl.anchor_bottom, 1.0)
			else:
				ok = is_equal_approx(ctrl.anchor_left, 0.0) and is_equal_approx(ctrl.anchor_right, 1.0) \
						and is_equal_approx(ctrl.anchor_top, 0.0) and is_equal_approx(ctrl.anchor_bottom, 0.0)
			_check("ANCHOR_RT", path, ok,
					"node '%s' preset %d runtime anchors L=%.2f T=%.2f R=%.2f B=%.2f" % [
						nd["name"], preset, ctrl.anchor_left, ctrl.anchor_top,
						ctrl.anchor_right, ctrl.anchor_bottom])

		# (c) unique_name_in_owner -> %Name resolution for EVERY instantiated scene
		# %Name is scoped to the owner scene: nodes owned by a *nested* instanced scene
		# (e.g. combat_ui.tscn embeds called_shot_panel.tscn) belong to that sub-scene's
		# unique-name map and are addressed by the parent through a node path, so they
		# are reported as SKIP with the reason, never silently dropped.
		var by_owner := {}
		_collect_unique(inst, inst, by_owner)
		var total_unique := 0
		for o in by_owner.keys():
			total_unique += (by_owner[o] as Array).size()
		print("UNIQUE[%s] declared=%d owners=%d" % [path, total_unique, by_owner.size()])
		for o in by_owner.keys():
			var owner_node: Node = o
			for u in by_owner[o]:
				var uname := String(u.name)
				if owner_node != inst:
					_skip("UNIQUE_NAME", path,
							"'%%%s' owned by nested scene root '%s' (scoped to that sub-scene; parent addresses it by path)" % [uname, owner_node.name])
					continue
				var resolved := inst.get_node_or_null("%" + uname)
				_check("UNIQUE_NAME", path, resolved == u,
						"'%%%s' resolved to %s instead of %s" % [uname, str(resolved), str(u)])

		# root-script node references: @onready $Paths must resolve after _ready,
		# and nodes assigned with get_node*() must match their declared member type
		_check_script_refs(path, inst)

		# (a)(b)(f)(g) critical-panel geometry for the two gameplay-critical UIs
		if path == TRADE_SCENE:
			var trade_panel := inst.get_node_or_null("TradePanel") as Panel
			if trade_panel:
				# trade_ui._ready() hides the panel until EventBus.trade_requested
				# (scripts/ui/trade_ui.gd:43); the harness makes it visible so the
				# overlap scan sees the real button rects.
				trade_panel.visible = true
				await _frames(LAYOUT_FRAMES)
			_check_root_size(path, inst)
			_check_panel_sizes(path, inst,
					["TradePanel", "TradePanel/MerchantPane", "TradePanel/PlayerPane"],
					["TradePanel/MerchantPane/ScrollContainer", "TradePanel/PlayerPane/ScrollContainer"])
			_check_viewport_bounds(path, inst,
					["TradePanel", "TradePanel/MerchantPane", "TradePanel/PlayerPane"])
			_check_button_overlap(path, inst, "TradePanel")
			_check_safe_area(path, inst, safe, "TradePanel")
		elif path == CREATION_SCENE:
			_check_root_size(path, inst)
			_check_panel_sizes(path, inst,
					["SafeArea", "SafeArea/ContentMargin", "SafeArea/ContentMargin/RootBox"],
					["SafeArea/ContentMargin/RootBox/Scroll"])
			_check_viewport_bounds(path, inst,
					["SafeArea", "SafeArea/ContentMargin"])
			_check_button_overlap(path, inst, "SafeArea/ContentMargin/RootBox")
			_check_safe_area(path, inst, safe, "SafeArea")
		elif path == CALLED_SHOT_SCENE:
			for bname in CALLED_SHOT_BUTTONS:
				var b := inst.get_node_or_null("%" + bname) as BaseButton
				if b == null:
					_check("BUTTON_SIGNAL", path, false, "'%%%s' missing" % bname)
					continue
				var conns := b.get_signal_connection_list("pressed")
				_check("BUTTON_SIGNAL", path, conns.size() > 0,
						"'%%%s' has no 'pressed' connection after _ready (%d connections)" % [bname, conns.size()])

		inst.queue_free()
		await _frames(1)

	print("---------------------------------------------")
	for kind in _groups.keys():
		var g: Dictionary = _groups[kind]
		print("GROUP %-15s checks=%d pass=%d fail=%d skip=%d" % [
			kind, int(g["checks"]), int(g["pass"]), int(g["fail"]), int(g["skip"])])
	print("CHECKS=%d PASS=%d FAIL=%d SKIP=%d" % [_checks, _pass, _fail_count, _skip_count])
	print("CHECKS=%d FAILURES=%d" % [_checks, _fail_count])
	if _fail_count == 0:
		print("RESULT: ALL PASS")
		quit(0)
	else:
		print("RESULT: FAIL")
		quit(1)


func _check_node_block(path: String, block: String) -> void:
	var name := _get_attr(block, "name")
	var ntype := _get_attr(block, "type")

	# check anchors materialized
	var ap := _get_int_attr(block, "anchors_preset")
	if ap != 0 and ap != -1:
		_checks += 1
		if not _has_attr(block, "anchor_left") or not _has_attr(block, "anchor_top") or \
		   not _has_attr(block, "anchor_right") or not _has_attr(block, "anchor_bottom"):
			_fail("ANCHOR", path, "node '%s' (%s) has anchors_preset=%d but no anchor_* materialized" % [name, ntype, ap])
		else:
			_pass += 1


## Parses every [node ...] block of a .tscn, checks that parent= is root-relative,
## and returns [{name, type, parent, node_path, preset}, ...] for runtime checks.
func _parse_scene_nodes(path: String) -> Array:
	var out: Array = []
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		return out
	var lines := text.split("\n")
	var ext_scripts := {}
	for ln in lines:
		if ln.begins_with("[ext_resource ") and _get_attr(ln, "type") == "Script":
			ext_scripts[_get_attr(ln, "id")] = _get_attr(ln, "path")
	var i := 0
	var is_root := true
	while i < lines.size():
		var line := lines[i]
		if line.begins_with("[node "):
			var block_lines := [line]
			i += 1
			while i < lines.size() and not lines[i].begins_with("["):
				block_lines.append(lines[i])
				i += 1
			var block := ""
			for j in range(block_lines.size()):
				if j > 0:
					block += "\n"
				block += block_lines[j]
			var nm := _get_attr(block, "name")
			var parent := _get_attr(block, "parent")
			var node_path := ""
			if is_root:
				is_root = false
			else:
				# (3) parent= must be root-relative: "." or "A/B/C" -- never "/abs" or "../"
				var rel_ok := parent == "." or (parent != "" and not parent.begins_with("/") and not parent.contains(".."))
				_check("PARENT_REL", path, rel_ok,
						"node '%s' parent='%s' is not root-relative" % [nm, parent])
				node_path = nm if parent == "." else parent.path_join(nm)
			out.append({
				"name": nm,
				"type": _get_attr(block, "type"),
				"parent": parent,
				"node_path": node_path,
				"preset": _get_int_attr(block, "anchors_preset"),
				"script": _block_script_path(block, ext_scripts),
			})
		else:
			i += 1
	return out


func _collect_scenes(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(dir_path)
	if d == null:
		return out
	d.set_include_hidden(false)
	d.set_include_navigational(false)
	var names := d.get_files()
	names.sort()
	for n in names:
		if n.ends_with(".tscn"):
			out.append(dir_path.path_join(n))
	var subdirs := d.get_directories()
	subdirs.sort()
	for s in subdirs:
		if s.begins_with("."):
			continue
		out.append_array(_collect_scenes(dir_path.path_join(s)))
	return out


func _collect_unique(node: Node, root_node: Node, by_owner: Dictionary) -> void:
	if node.is_unique_name_in_owner():
		var owner_node: Node = node.owner if node.owner != null else root_node
		if not by_owner.has(owner_node):
			by_owner[owner_node] = []
		by_owner[owner_node].append(node)
	for c in node.get_children():
		_collect_unique(c, root_node, by_owner)


func _collect_buttons(node: Node, by_parent: Dictionary) -> void:
	if node is Button:
		var key: Node = node.get_parent()
		if not by_parent.has(key):
			by_parent[key] = []
		by_parent[key].append(node)
	for c in node.get_children():
		_collect_buttons(c, by_parent)


func _check_root_size(path: String, inst: Node) -> void:
	var ctrl := inst as Control
	if ctrl == null:
		for ch in inst.get_children():
			if ch is Control:
				ctrl = ch
				break
	if ctrl == null:
		_check("ROOT_SIZE", path, false, "no Control root and no Control child")
		return
	_check("ROOT_SIZE", path, ctrl.size.x > 0.0 and ctrl.size.y > 0.0,
			"root '%s' size=%s" % [ctrl.name, str(ctrl.size)])


func _check_panel_sizes(path: String, inst: Node, panel_paths: Array, scroll_paths: Array) -> void:
	for p in panel_paths:
		var c := inst.get_node_or_null(String(p)) as Control
		if c == null:
			_check("PANEL_SIZE", path, false, "panel '%s' missing" % p)
			continue
		_check("PANEL_SIZE", path, c.size.x > 0.0 and c.size.y > 0.0,
				"panel '%s' size=%s" % [p, str(c.size)])
	for p in scroll_paths:
		var s := inst.get_node_or_null(String(p)) as Control
		if s == null:
			_check("SCROLL_SIZE", path, false, "scroll '%s' missing" % p)
			continue
		_check("SCROLL_SIZE", path, s.size.y > 0.0,
				"scroll '%s' size=%s" % [p, str(s.size)])


func _check_viewport_bounds(path: String, inst: Node, panel_paths: Array) -> void:
	var vp: Rect2 = root.get_visible_rect()
	for p in panel_paths:
		var c := inst.get_node_or_null(String(p)) as Control
		if c == null:
			_check("VIEWPORT", path, false, "panel '%s' missing" % p)
			continue
		var r := c.get_global_rect()
		var ok := r.position.x >= vp.position.x - 1.0 and r.position.y >= vp.position.y - 1.0 \
				and r.end.x <= vp.end.x + 1.0 and r.end.y <= vp.end.y + 1.0
		_check("VIEWPORT", path, ok, "panel '%s' rect=%s viewport=%s" % [p, str(r), str(vp)])


func _check_button_overlap(path: String, inst: Node, from_path: String) -> void:
	var base: Control = inst if from_path == "" else (inst.get_node_or_null(from_path) as Control)
	if base == null:
		_check("BUTTON_OVERLAP", path, false, "'%s' missing" % from_path)
		return
	var by_parent := {}
	_collect_buttons(base, by_parent)
	var pairs := 0
	var overlapping := 0
	for key in by_parent.keys():
		var arr: Array = by_parent[key]
		for i in range(arr.size()):
			for j in range(i + 1, arr.size()):
				var a: Button = arr[i]
				var b: Button = arr[j]
				if not a.is_visible_in_tree() or not b.is_visible_in_tree():
					continue
				pairs += 1
				var ra := a.get_global_rect()
				var rb := b.get_global_rect()
				var inter := ra.intersection(rb)
				var area := inter.size.x * inter.size.y
				var ok := area <= OVERLAP_EPSILON
				if not ok:
					overlapping += 1
				_check("BUTTON_OVERLAP", path, ok,
						"sibling buttons '%s' and '%s' intersect area=%.1f px^2 (rects %s / %s)" % [
							a.name, b.name, area, str(ra), str(rb)])
	print("OVERLAP[%s] sibling_pairs=%d overlapping=%d" % [path, pairs, overlapping])


func _check_safe_area(path: String, inst: Node, safe: Rect2i, panel_path: String) -> void:
	if safe.size.x <= 0 or safe.size.y <= 0:
		_skip("SAFE_AREA", path,
				"DisplayServer.get_display_safe_area()=%s (empty) under --headless; insets not verifiable" % str(safe))
		return
	var c := inst.get_node_or_null(panel_path) as Control
	if c == null:
		_check("SAFE_AREA", path, false, "'%s' missing" % panel_path)
		return
	_check("SAFE_AREA", path, c.offset_top >= float(safe.position.y) - 1.0,
			"'%s' offset_top=%.1f safe_area.position.y=%d safe_area=%s" % [
				panel_path, c.offset_top, safe.position.y, str(safe)])


func _block_script_path(block: String, ext_scripts: Dictionary) -> String:
	var marker := "script = ExtResource("
	var si := block.find(marker)
	if si == -1:
		return ""
	var after := block.substr(si + marker.length())
	var close := after.find(")")
	if close == -1:
		return ""
	var sid := after.substr(0, close).strip_edges().trim_prefix("\"").trim_suffix("\"")
	return String(ext_scripts.get(sid, ""))


## Verifies, for the instantiated scene's root script:
##  - every "@onready var x = $Path" resolves right after _ready
##  - every node pulled with get_node*() matches the member's declared type
##    (a mismatch is a runtime SCRIPT ERROR in the game, e.g. Label <- RichTextLabel)
func _check_script_refs(path: String, inst: Node) -> void:
	var script_obj = inst.get_script()
	if script_obj == null:
		return
	var src: String = script_obj.resource_path
	if src == "" or not FileAccess.file_exists(src):
		return
	var text := FileAccess.get_file_as_string(src)
	if text == "":
		return
	var declared := {}
	for ln in text.split("\n"):
		var t := ln.strip_edges()
		if not t.begins_with("var "):
			continue
		var head := t.substr(4)
		var colon := head.find(":")
		if colon <= 0:
			continue
		var vname := head.substr(0, colon).strip_edges()
		var rest := head.substr(colon + 1)
		var veq := rest.find("=")
		var tname := (rest.substr(0, veq) if veq != -1 else rest).strip_edges()
		if vname != "" and tname != "":
			declared[vname] = tname

	var seen := {}
	for ln in text.split("\n"):
		var t := ln.strip_edges()
		if t.begins_with("#"):
			continue
		var onready := t.begins_with("@onready ")
		if onready:
			t = t.substr(9).strip_edges()
		if not t.begins_with("var "):
			# plain assignment inside a function: "member = get_node_or_null("Path")"
			var eqi := t.find("=")
			if eqi <= 0:
				continue
			var name_part := t.substr(0, eqi).strip_edges()
			if name_part == "" or name_part.contains(" ") or name_part.contains(".") \
					or not t.substr(eqi + 1).strip_edges().begins_with("get_node"):
				continue
			t = "var " + t
		var eq := t.find("=")
		if eq == -1:
			continue
		var lhs := t.substr(4, eq - 4).strip_edges()
		var rhs := t.substr(eq + 1).strip_edges()
		var vname2 := lhs
		var tname2 := ""
		var c2 := lhs.find(":")
		if c2 != -1:
			vname2 = lhs.substr(0, c2).strip_edges()
			tname2 = lhs.substr(c2 + 1).strip_edges()
		if tname2 == "" and declared.has(vname2):
			tname2 = String(declared[vname2])
		var nodepath := ""
		if rhs.begins_with("$"):
			var raw := rhs.substr(1)
			if raw.begins_with("\""):
				var q := raw.find("\"", 1)
				nodepath = raw.substr(1, q - 1) if q != -1 else ""
			else:
				nodepath = raw
		elif rhs.begins_with("get_node(") or rhs.begins_with("get_node_or_null("):
			var q1 := rhs.find("\"")
			if q1 != -1:
				var q2 := rhs.find("\"", q1 + 1)
				if q2 != -1:
					nodepath = rhs.substr(q1 + 1, q2 - q1 - 1)
		if nodepath == "" or nodepath.begins_with("/") or nodepath.begins_with("%"):
			continue
		if not rhs.begins_with("get_node"):
			# bare $Path: cut accessor suffixes such as ".text"
			var cut := -1
			for ch in [".", " ", "(", "["]:
				var pi := nodepath.find(ch)
				if pi != -1 and (cut == -1 or pi < cut):
					cut = pi
			if cut != -1:
				nodepath = nodepath.substr(0, cut)
		if nodepath == "" or seen.has(nodepath):
			continue
		seen[nodepath] = true
		var target: Node = inst.get_node_or_null(nodepath)
		if onready:
			_check("READY_ONREADY", path, target != null,
					"@onready '%s' = $%s does not resolve in '%s' (%s)" % [vname2, nodepath, inst.name, src])
		if target == null or tname2 == "":
			continue
		var verdict := _type_ok(target, tname2)
		if verdict < 0:
			continue
		_check("TYPED_REF", path, verdict == 1,
				"'%s' declared as %s but $%s is %s (%s)" % [vname2, tname2, nodepath, target.get_class(), src])


## 1 = compatible, 0 = mismatch, -1 = not verifiable (non-native class)
func _type_ok(node: Object, tname: String) -> int:
	if not ClassDB.class_exists(tname):
		return -1
	var ncls := node.get_class()
	if ncls == tname:
		return 1
	# ClassDB.is_parent_class(a, b) is true when 'a' derives from 'b' (verified empirically)
	return 1 if ClassDB.is_parent_class(ncls, tname) else 0


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _get_attr(block_text: String, attr: String) -> String:
	# handle both "attr=value" and "attr = value" formats
	var search1 := attr + "="
	var search2 := attr + " ="
	var idx := block_text.find(search1)
	if idx == -1:
		idx = block_text.find(search2)
		if idx == -1:
			return ""
		idx += search2.length()
	else:
		idx += search1.length()
	if idx < block_text.length() and block_text[idx] == '"':
		idx += 1
		var end := block_text.find('"', idx)
		if end != -1:
			return block_text.substr(idx, end - idx)
		return ""
	var end := block_text.find("\n", idx)
	if end == -1:
		end = block_text.length()
	return block_text.substr(idx, end - idx).strip_edges()


func _get_int_attr(block_text: String, attr: String) -> int:
	var val := _get_attr(block_text, attr)
	if val == "":
		return -1
	return int(val)


func _has_attr(block_text: String, attr: String) -> bool:
	return block_text.find(attr + " =") != -1 or block_text.find(attr + "=") != -1

func _fail(kind: String, path: String, detail: String) -> void:
	_fail_count += 1
	_group_bump(kind, "fail")
	print("FAIL[%s] %s: %s" % [kind, path, detail])


func _check(kind: String, path: String, ok: bool, detail: String) -> void:
	_checks += 1
	_group_bump(kind, "checks")
	if ok:
		_pass += 1
		_group_bump(kind, "pass")
	else:
		_fail_count += 1
		_group_bump(kind, "fail")
		print("FAIL[%s] %s: %s" % [kind, path, detail])


func _skip(kind: String, path: String, detail: String) -> void:
	_checks += 1
	_skip_count += 1
	_group_bump(kind, "checks")
	_group_bump(kind, "skip")
	print("SKIP[%s] %s: %s" % [kind, path, detail])


func _group_bump(kind: String, field: String) -> void:
	if not _groups.has(kind):
		_groups[kind] = {"checks": 0, "pass": 0, "fail": 0, "skip": 0}
	_groups[kind][field] = int(_groups[kind][field]) + 1
