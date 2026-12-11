class_name ProceduralPose
extends SkeletonModifier3D
# Procedural pose layer applied AFTER the AnimationPlayer pose, every frame.
# Used for:
#  - feminizing the HellBull model (bone scales, hiding male bones)
#  - the new HellBull scene: smooth sway/lean/hip/head/tail motion composed
#    on top of her own Idle/IdleNear/Surprised animations, instead of
#    reusing Mal0's paired Catch animations (different rig, would clip).
# All parameters ease toward their targets, so stage changes never pop.

var skel: Skeleton3D
var bone_idx := {}
var time := 0.0
var phase := 0.0
var feminize := false

var sway := 0.0
var lean := 0.0
var hip_sway := 0.0
var head_tilt := 0.0
var tail_sway := 0.25
var speed := 1.0

var t_sway := 0.0
var t_lean := 0.0
var t_hip_sway := 0.0
var t_head_tilt := 0.0
var t_tail_sway := 0.25
var t_speed := 1.0

# Manual two-bone CCD arm IK (CCDIK3D does not exist in Godot 4.3, using it
# broke the whole EnemyAI script and the characters vanished).
var grab_active := false
var grab_target_l := Vector3.ZERO # world space
var grab_target_r := Vector3.ZERO

const TRACKED_BONES := [
	"Pelvis", "Belly", "Spine1", "Spine2", "Spine3", "Neck", "Head",
	"Tail1", "Tail2", "Tail3", "Tail6", "Tail9",
	"Boob_L", "Boob_R", "Boob_L_001", "Boob_L_002", "Boob_R_001", "Boob_R_002",
	"Buttock_L", "Buttock_R", "Humerus_L", "Humerus_R",
	"Forearm_L", "Forearm_R", "Hand_L", "Hand_R",
	"Balls", "Pen1", "Pen2", "Pen3",
]

func setup(s: Skeleton3D, make_feminine: bool = false) -> void:
	skel = s
	feminize = make_feminine
	skel.add_child(self)
	for bone_name in TRACKED_BONES:
		var idx := skel.find_bone(bone_name)
		if idx != -1:
			bone_idx[bone_name] = idx

func set_pose(p_sway: float, p_lean: float, p_hip: float, p_head: float, p_tail: float, p_speed: float = 1.0) -> void:
	t_sway = p_sway
	t_lean = p_lean
	t_hip_sway = p_hip
	t_head_tilt = p_head
	t_tail_sway = p_tail
	t_speed = p_speed

func reset_pose() -> void:
	set_pose(0.0, 0.0, 0.0, 0.0, 0.25, 1.0)

func _add_rot(bone_name: String, euler: Vector3) -> void:
	if not bone_idx.has(bone_name):
		return
	var idx: int = bone_idx[bone_name]
	var q := skel.get_bone_pose_rotation(idx)
	skel.set_bone_pose_rotation(idx, q * Quaternion.from_euler(euler))

func _set_scale(bone_name: String, s: Vector3) -> void:
	if not bone_idx.has(bone_name):
		return
	skel.set_bone_pose_scale(bone_idx[bone_name], s)

func _apply_feminine_shape() -> void:
	# Futa female silhouette from the existing model. Note: the male body
	# mesh has NO vertices weighted to the Boob bones, so scaling them does
	# nothing -- the visible breasts are meshes attached in EnemyAI.
	# Here we shape what the mesh actually responds to: slimmer waist/belly,
	# fuller hips/butt, slimmer arms, and keep (slightly enlarge) her penis.
	_set_scale("Belly", Vector3(0.86, 1.0, 0.86))
	_set_scale("Spine1", Vector3(0.94, 1.0, 0.94))
	_set_scale("Spine2", Vector3(1.04, 1.0, 1.06))
	_set_scale("Buttock_L", Vector3(1.20, 1.12, 1.20))
	_set_scale("Buttock_R", Vector3(1.20, 1.12, 1.20))
	_set_scale("Pelvis", Vector3(1.12, 1.0, 1.08))
	_set_scale("Humerus_L", Vector3(0.86, 1.0, 0.86))
	_set_scale("Humerus_R", Vector3(0.86, 1.0, 0.86))
	_set_scale("Pen1", Vector3(1.22, 1.18, 1.22))
	_set_scale("Balls", Vector3.ONE)

func _process_modification() -> void:
	if skel == null:
		return
	var dt: float = clampf(get_process_delta_time(), 0.0001, 0.05)
	# Ease every parameter toward its target: no pops between stages.
	var k := clampf(dt * 3.0, 0.0, 1.0)
	sway = lerpf(sway, t_sway, k)
	lean = lerpf(lean, t_lean, k)
	hip_sway = lerpf(hip_sway, t_hip_sway, k)
	head_tilt = lerpf(head_tilt, t_head_tilt, k)
	tail_sway = lerpf(tail_sway, t_tail_sway, k)
	speed = lerpf(speed, t_speed, k)
	time += dt * speed

	if feminize:
		_apply_feminine_shape()

	var s := sin(time * 2.1 + phase)
	var c := cos(time * 2.1 + phase)
	# Hips lead, spine follows with a slight delay, head tilts into it.
	_add_rot("Pelvis", Vector3(lean * 0.35, s * hip_sway * 0.6, s * hip_sway))
	_add_rot("Spine1", Vector3(lean * 0.55, c * sway * 0.4, -s * sway * 0.7))
	_add_rot("Spine2", Vector3(lean * 0.65, c * sway * 0.5, -s * sway * 0.8))
	_add_rot("Spine3", Vector3(lean * 0.45, 0.0, -s * sway * 0.5))
	_add_rot("Neck", Vector3(lean * 0.30, s * sway * 0.35, head_tilt * 0.6 + c * sway * 0.3))
	_add_rot("Head", Vector3(lean * 0.25, s * sway * 0.30, head_tilt + c * sway * 0.25))
	# Tail keeps a life of its own, stronger during the scene.
	var tail_names := ["Tail1", "Tail2", "Tail3", "Tail6", "Tail9"]
	for i in range(tail_names.size()):
		var w := sin(time * 2.6 + phase - float(i) * 0.55) * tail_sway * (0.35 + float(i) * 0.16)
		_add_rot(tail_names[i], Vector3(0.0, w, w * 0.4))
	_apply_grab_ik()

func _aim_bone_at(bone_name: String, hand_name: String, target_local: Vector3) -> void:
	if not bone_idx.has(bone_name) or not bone_idx.has(hand_name):
		return
	var bone: int = bone_idx[bone_name]
	var hand: int = bone_idx[hand_name]
	var joint_pos := skel.get_bone_global_pose(bone).origin
	var hand_pos := skel.get_bone_global_pose(hand).origin
	var v1 := hand_pos - joint_pos
	var v2 := target_local - joint_pos
	if v1.length() < 0.0001 or v2.length() < 0.0001:
		return
	var q := Quaternion(v1.normalized(), v2.normalized())
	var pose := skel.get_bone_global_pose(bone)
	skel.set_bone_global_pose(bone, Transform3D(Basis(q) * pose.basis, pose.origin))

func _apply_grab_ik() -> void:
	if not grab_active:
		return
	var target_l := skel.to_local(grab_target_l)
	var target_r := skel.to_local(grab_target_r)
	for i in range(10):
		_aim_bone_at("Forearm_L", "Hand_L", target_l)
		_aim_bone_at("Humerus_L", "Hand_L", target_l)
		_aim_bone_at("Forearm_R", "Hand_R", target_r)
		_aim_bone_at("Humerus_R", "Hand_R", target_r)
