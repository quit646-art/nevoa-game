class_name EnemyAI
extends CharacterBody3D

signal player_caught(enemy: EnemyAI)

@export var enemy_title := "Mal0"
@export var enemy_type := "mal0" # mal0, hellbull, spider
@export var patrol_speed := 3.4
@export var chase_speed := 6.8
@export var base_detect_range := 16.5
@export var catch_distance := 1.65
@export var vulnerable_to_flashlight := true

var waypoints: Array[Vector3] = []
var wp_index := 0
var state := "PATROL" # PATROL, CHASE, FLEE
var flee_timer := 0.0
var flash_exposure := 0.0
var visual_root: Node3D
var anim_player: AnimationPlayer
var current_anim := ""
var eye_light: OmniLight3D
var player_ref: PlayerController
var active := false
var stationary := false
var home_position := Vector3.ZERO
var home_yaw := 0.0
var pose_modifier # ProceduralPose (preloaded below)
var main_model: Node3D

func setup(title: String, etype: String, model_paths: Array[String], target_height: float, pts: Array[Vector3], p_speed: float, c_speed: float, detect: float, flash_vuln: bool, glow_color: Color) -> void:
	enemy_title = title
	enemy_type = etype
	waypoints = pts
	patrol_speed = p_speed
	chase_speed = c_speed
	base_detect_range = detect
	vulnerable_to_flashlight = flash_vuln

	collision_layer = 4
	collision_mask = 1

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = max(1.5, target_height * 0.85)
	col.shape = cap
	col.position = Vector3(0, cap.height * 0.5, 0)
	add_child(col)

	visual_root = Node3D.new()
	add_child(visual_root)

	if etype == "mal0":
		# Keep exact same scale (1.15) and UE origin (0,0,0) as Rat for 1:1 paired capture animations
		main_model = AssetHelper.load_raw_glb(model_paths[0], 1.15, 0.0)
	else:
		main_model = AssetHelper.load_normalized_glb(model_paths[0], target_height, 0.0)
	visual_root.add_child(main_model)

	for i in range(1, model_paths.size()):
		AssetHelper.attach_skinned_part(main_model, model_paths[i])

	anim_player = AssetHelper.find_anim_player(main_model)
	AssetHelper.configure_loops(anim_player, [
		"Idle", "IdleNear", "Walk", "Run", "Open", "FacingWindow",
		"Catch1", "Catch2", "Catch3", "Catch4", "PlayerCatch",
		"CatchMale3", "CatchMale4"
	], ["Catch5", "CatchMale1", "CatchMale2", "CatchMaleFinish"])

	# Procedural pose layer (sway/lean/tail, and HellBull's female shape).
	var skel := AssetHelper.find_skeleton(main_model)
	if skel != null:
		pose_modifier = preload("res://scripts/ProceduralPose.gd").new()
		pose_modifier.setup(skel, false)
	_play_locomotion_anim("PATROL")

	eye_light = OmniLight3D.new()
	eye_light.position = Vector3(0, target_height * 0.82, 0.35)
	eye_light.light_color = glow_color
	eye_light.light_energy = 2.4
	eye_light.omni_range = 7.5
	add_child(eye_light)

	if waypoints.size() > 0:
		global_position = waypoints[0]

func play_anim(anim_name: String, blend: float = 0.15, force: bool = false) -> void:
	if anim_player == null or not anim_player.has_animation(anim_name):
		return
	if current_anim == anim_name and not force and anim_player.is_playing():
		return
	current_anim = anim_name
	anim_player.play(anim_name, blend)

func _play_locomotion_anim(mode: String) -> void:
	if anim_player == null:
		return
	match enemy_type:
		"mal0":
			if mode == "CHASE" or mode == "FLEE":
				play_anim("Run", 0.15)
			elif mode == "PATROL":
				play_anim("Walk", 0.2)
			else:
				play_anim("Idle", 0.2)
		"hellbull":
			if mode == "CHASE" or mode == "NEAR":
				play_anim("IdleNear", 0.25)
			else:
				play_anim("Idle", 0.25)
		"spider":
			if mode == "CHASE":
				play_anim("Open", 0.15)
			else:
				play_anim("Close", 0.2)

func set_feminine() -> void:
	# Female HellBull: slimmer overall silhouette + bone-shape layer.
	if visual_root != null:
		visual_root.scale = Vector3(0.93, 0.99, 0.95)
	if pose_modifier != null:
		pose_modifier.feminize = true
		pose_modifier.phase = 1.3

func set_procedural_pose(p_sway: float, p_lean: float, p_hip: float, p_head: float, p_tail: float, p_speed: float = 1.0) -> void:
	if pose_modifier != null:
		pose_modifier.set_pose(p_sway, p_lean, p_hip, p_head, p_tail, p_speed)

func reset_procedural_pose() -> void:
	if pose_modifier != null:
		pose_modifier.reset_pose()

func set_stationary(pos: Vector3, yaw: float) -> void:
	# NPC mode: stays at a fixed spot, never patrols/chases/flees.
	# She only turns her body toward the player when they get close.
	stationary = true
	home_position = pos
	home_yaw = yaw
	global_position = pos
	rotation = Vector3(0.0, yaw, 0.0)
	velocity = Vector3.ZERO
	state = "IDLE"
	_play_locomotion_anim("IDLE")

func repel(duration: float = 5.5) -> void:
	if stationary:
		return
	state = "FLEE"
	flee_timer = duration
	flash_exposure = 0.0

func _physics_process(delta: float) -> void:
	if not active or player_ref == null:
		return

	var to_player := player_ref.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()

	if stationary:
		velocity = Vector3.ZERO
		global_position = home_position
		var target_yaw := home_yaw
		if dist > 0.1 and dist < 9.0:
			target_yaw = atan2(to_player.x, to_player.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 2.2 * delta)
		if dist < 6.0:
			_play_locomotion_anim("NEAR")
			set_procedural_pose(0.035, 0.03, 0.03, 0.05, 0.45, 0.9)
		else:
			_play_locomotion_anim("IDLE")
			reset_procedural_pose()
		return

	if vulnerable_to_flashlight and player_ref.flashlight_on and dist < 15.0 and state != "FLEE":
		var dir_from_player := (global_position - player_ref.global_position).normalized()
		var aim_dot := player_ref.get_flashlight_forward().dot(dir_from_player)
		if aim_dot > 0.84:
			flash_exposure += delta
			eye_light.light_energy = 5.0
			if flash_exposure >= 1.15:
				repel(5.5)
		else:
			flash_exposure = max(0.0, flash_exposure - delta * 1.5)
			eye_light.light_energy = 2.4
	else:
		flash_exposure = max(0.0, flash_exposure - delta * 1.5)
		eye_light.light_energy = 1.2 if state == "FLEE" else 2.4

	var eff_detect := base_detect_range * player_ref.get_noise_detection_factor()

	if state == "FLEE":
		flee_timer -= delta
		if flee_timer <= 0.0:
			state = "PATROL"
	elif dist <= eff_detect:
		state = "CHASE"
	elif state == "CHASE" and dist > eff_detect * 1.55:
		state = "PATROL"

	var move_target := global_position
	var spd := patrol_speed

	if state == "FLEE":
		var away := (-to_player.normalized()) if dist > 0.1 else Vector3.FORWARD
		move_target = global_position + away * 10.0
		spd = chase_speed * 1.15
	elif state == "CHASE":
		move_target = player_ref.global_position
		spd = chase_speed
	elif waypoints.size() > 0:
		move_target = waypoints[wp_index]
		if Vector2(move_target.x - global_position.x, move_target.z - global_position.z).length() < 1.8:
			wp_index = (wp_index + 1) % waypoints.size()
			move_target = waypoints[wp_index]

	var dir := move_target - global_position
	dir.y = 0.0
	if dir.length() > 0.1:
		dir = dir.normalized()
		velocity.x = lerp(velocity.x, dir.x * spd, 6.0 * delta)
		velocity.z = lerp(velocity.z, dir.z * spd, 6.0 * delta)
		var target_yaw := atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 7.0 * delta)
		_play_locomotion_anim(state)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		_play_locomotion_anim("IDLE")

	velocity.y = 0.0
	move_and_slide()
	global_position.y = 0.0

	if state == "CHASE" and dist <= catch_distance:
		emit_signal("player_caught", self)
