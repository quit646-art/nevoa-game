class_name SoftBones
extends SkeletonModifier3D
# Secondary-motion spring bones, driven by the bodies of the original RatTest_Physics asset (dumped via FarmExtractor --physics).
# Simulated bodies in the original: Boob_L/R, Belly, Buttock_L/R, Tail1/Tail3/Tail6, Ear_L/R (all constraints: limited cone/twist, UE defaults = 45 deg, no spring drive).
# Stiffness / damping are estimates (the asset stores UE defaults only); edit PRESETS to taste.
const SIM_BONES := ["Boob_L", "Boob_R", "Belly", "Buttock_L", "Buttock_R", "Tail1", "Tail3", "Tail6", "Ear_L", "Ear_R"]
const CONE_LIMIT_RAD := deg_to_rad(45.0)

# preset: [stiffness, damping, strength, max_offset_m, mode] ; mode: "rot" (chain with child) / "pos" (leaf displacement)
const PRESETS := {
	"tail":   [90.0, 0.90, 1.00, 0.35, "rot"],
	"ear":    [140.0, 0.88, 1.00, 0.05, "pos"],
	"chest":  [120.0, 0.90, 1.00, 0.045, "pos"],
	"belly":  [100.0, 0.90, 1.00, 0.030, "pos"],
	"hip":    [110.0, 0.90, 1.00, 0.035, "pos"],
}

class SB:
	var bone := -1
	var child := -1
	var kind := ""
	var stiff := 100.0
	var damp := 0.9
	var strength := 1.0
	var max_off := 0.05
	var rot_mode := false
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var init := false

var skel: Skeleton3D
var items: Array[SB] = []

func setup(s: Skeleton3D) -> void:
	skel = s
	skel.add_child(self)
	for i in range(skel.get_bone_count()):
		var raw_name := skel.get_bone_name(i)
		if not SIM_BONES.has(raw_name):
			continue
		var n := raw_name.to_lower()
		var kind := ""
		if n.begins_with("tail"):
			kind = "tail"
		elif n.begins_with("ear"):
			kind = "ear"
		elif n.begins_with("boob"):
			kind = "chest"
		elif n.begins_with("belly"):
			kind = "belly"
		elif n.begins_with("buttock"):
			kind = "hip"
		if kind == "":
			continue
		var p: Array = PRESETS[kind]
		var sb := SB.new()
		sb.bone = i
		sb.kind = kind
		sb.stiff = p[0]
		sb.damp = p[1]
		sb.strength = p[2]
		sb.max_off = p[3]
		sb.rot_mode = (p[4] == "rot")
		if sb.rot_mode:
			var kids := skel.get_bone_children(i)
			if kids.size() > 0:
				sb.child = kids[0]
			else:
				sb.rot_mode = false
		items.append(sb)
	items.sort_custom(func(a: SB, b: SB): return a.bone < b.bone)

func _process_modification() -> void:
	if skel == null:
		return
	var dt: float = clampf(get_process_delta_time(), 0.0001, 0.05)
	var to_world := skel.global_transform
	var to_local := to_world.affine_inverse()
	for sb in items:
		var pose := skel.get_bone_global_pose(sb.bone)
		var target_l: Vector3
		if sb.rot_mode:
			target_l = skel.get_bone_global_pose(sb.child).origin
		else:
			target_l = pose.origin
		var target_w := to_world * target_l
		if not sb.init:
			sb.pos = target_w
			sb.vel = Vector3.ZERO
			sb.init = true
		sb.vel += (target_w - sb.pos) * sb.stiff * dt
		sb.vel *= pow(sb.damp, dt * 60.0)
		sb.pos += sb.vel * dt
		var off := sb.pos - target_w
		if off.length() > sb.max_off:
			sb.pos = target_w + off.normalized() * sb.max_off
			off = sb.pos - target_w
		var sim_l := to_local * sb.pos
		if sb.rot_mode:
			var cur := target_l - pose.origin
			var want := sim_l - pose.origin
			if cur.length() > 0.0001 and want.length() > 0.0001:
				var q := Quaternion(cur.normalized(), want.normalized())
				q = Quaternion.IDENTITY.slerp(q, sb.strength)
				var ang := q.get_angle()
				if ang > CONE_LIMIT_RAD:
					q = Quaternion(q.get_axis(), CONE_LIMIT_RAD)
				skel.set_bone_global_pose(sb.bone, Transform3D(Basis(q) * pose.basis, pose.origin))
		else:
			var delta_l := (sim_l - target_l) * sb.strength
			skel.set_bone_global_pose(sb.bone, Transform3D(pose.basis, pose.origin + delta_l))
