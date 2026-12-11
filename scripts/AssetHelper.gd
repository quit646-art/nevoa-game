class_name AssetHelper
extends RefCounted

# Cache of measured model bounds per path: trees/props repeat dozens of
# times, and re-measuring every copy slowed down the first load.
static var _aabb_cache := {}

static func load_normalized_glb(path: String, target_height: float, yaw_deg: float = 0.0) -> Node3D:
	var wrapper := Node3D.new()
	if not ResourceLoader.exists(path):
		return wrapper
	var res = load(path)
	if res == null or not (res is PackedScene):
		return wrapper
	var inst: Node3D = res.instantiate()
	wrapper.add_child(inst)
	var aabb: AABB
	if _aabb_cache.has(path):
		aabb = _aabb_cache[path]
	else:
		aabb = _compute_combined_aabb(inst, Transform3D.IDENTITY)
		_aabb_cache[path] = aabb
	if aabb.size.y > 0.0001:
		var scale_factor := target_height / aabb.size.y
		inst.scale = Vector3.ONE * scale_factor
		var center_xz := aabb.position + aabb.size * 0.5
		inst.position = Vector3(-center_xz.x * scale_factor, -aabb.position.y * scale_factor, -center_xz.z * scale_factor)
	if yaw_deg != 0.0:
		wrapper.rotation_degrees.y = yaw_deg
	return wrapper

static func load_raw_glb(path: String, uniform_scale: float = 1.0, yaw_deg: float = 0.0) -> Node3D:
	var wrapper := Node3D.new()
	if not ResourceLoader.exists(path):
		return wrapper
	var res = load(path)
	if res == null or not (res is PackedScene):
		return wrapper
	var inst: Node3D = res.instantiate()
	inst.scale = Vector3.ONE * uniform_scale
	wrapper.add_child(inst)
	if yaw_deg != 0.0:
		wrapper.rotation_degrees.y = yaw_deg
	return wrapper

static func find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var found := find_skeleton(c)
		if found != null:
			return found
	return null

static func find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := find_anim_player(c)
		if found != null:
			return found
	return null

static func attach_skinned_part(base_wrapper: Node3D, part_path: String) -> void:
	if not ResourceLoader.exists(part_path):
		return
	var target_skel := find_skeleton(base_wrapper)
	var res = load(part_path)
	if res == null or not (res is PackedScene):
		return
	var part_inst: Node3D = res.instantiate()
	if target_skel != null:
		var meshes: Array[MeshInstance3D] = []
		_collect_meshes(part_inst, meshes)
		for mi in meshes:
			if mi.get_parent() != null:
				mi.get_parent().remove_child(mi)
			mi.owner = null
			mi.transform = Transform3D.IDENTITY
			target_skel.add_child(mi)
			mi.skeleton = NodePath("..")
		part_inst.queue_free()
	elif base_wrapper.get_child_count() > 0:
		var base_inst := base_wrapper.get_child(0) as Node3D
		part_inst.transform = base_inst.transform
		base_wrapper.add_child(part_inst)

static func configure_loops(ap: AnimationPlayer, loop_names: Array[String], pingpong_names: Array[String] = []) -> void:
	if ap == null:
		return
	# Duplicate default library so imported animations are writable & guaranteed to loop
	var orig_lib := ap.get_animation_library("")
	if orig_lib != null:
		var new_lib := AnimationLibrary.new()
		for aname in orig_lib.get_animation_list():
			var anim_dup := orig_lib.get_animation(aname).duplicate() as Animation
			if pingpong_names.has(String(aname)):
				anim_dup.loop_mode = Animation.LOOP_PINGPONG
			elif loop_names.has(String(aname)):
				anim_dup.loop_mode = Animation.LOOP_LINEAR
			else:
				anim_dup.loop_mode = Animation.LOOP_NONE
			new_lib.add_animation(aname, anim_dup)
		ap.remove_animation_library("")
		ap.add_animation_library("", new_lib)

static func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for c in node.get_children():
		_collect_meshes(c, out)

static func _compute_combined_aabb(node: Node, parent_xform: Transform3D) -> AABB:
	var has_aabb := false
	var result := AABB()
	var current_xform := parent_xform
	if node is Node3D:
		current_xform = parent_xform * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var local_aabb := mi.mesh.get_aabb()
			var world_aabb := _transform_aabb(local_aabb, current_xform)
			result = world_aabb
			has_aabb = true
	for child in node.get_children():
		var child_aabb := _compute_combined_aabb(child, current_xform)
		if child_aabb.size != Vector3.ZERO:
			if not has_aabb:
				result = child_aabb
				has_aabb = true
			else:
				result = result.merge(child_aabb)
	return result

static func _transform_aabb(aabb: AABB, xform: Transform3D) -> AABB:
	var corners := [
		Vector3(aabb.position.x, aabb.position.y, aabb.position.z),
		Vector3(aabb.end.x, aabb.position.y, aabb.position.z),
		Vector3(aabb.position.x, aabb.end.y, aabb.position.z),
		Vector3(aabb.position.x, aabb.position.y, aabb.end.z),
		Vector3(aabb.end.x, aabb.end.y, aabb.position.z),
		Vector3(aabb.end.x, aabb.position.y, aabb.end.z),
		Vector3(aabb.position.x, aabb.end.y, aabb.end.z),
		Vector3(aabb.end.x, aabb.end.y, aabb.end.z),
	]
	var out := AABB(xform * corners[0], Vector3.ZERO)
	for i in range(1, 8):
		out = out.expand(xform * corners[i])
	return out
