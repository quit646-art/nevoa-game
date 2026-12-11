class_name PlayerController
extends CharacterBody3D

@export var walk_speed := 5.6
@export var sprint_speed := 9.4
@export var crouch_speed := 3.0
@export var jump_velocity := 6.6
@export var mouse_sensitivity := 0.0024

var gravity := 18.0
var was_on_floor := true
var stamina := 100.0
var exhausted := false
var battery := 100.0
var flashlight_on := true
var is_crouching := false
var is_sprinting := false
var speed_multiplier := 1.0
var infinite_battery := false
var controls_enabled := false

var cam_pivot: Node3D
var spring_arm: SpringArm3D
var camera: Camera3D
var flashlight: SpotLight3D
var body_visual: Node3D
var rat_body_shader_mat: ShaderMaterial
var cloth_parts := {} # part name -> Array of MeshInstance3D (top, bottom, hat, gloves, shoes, hair)
var anim_player: AnimationPlayer
var pose_modifier # ProceduralPose (preloaded below)
var current_anim := ""
var cam_yaw := 0.0
var cam_pitch := -0.22
var visual_yaw := 0.0
var sfx_step: AudioStreamPlayer
var sfx_click: AudioStreamPlayer
var step_timer := 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.65
	col.shape = cap
	col.position = Vector3(0, 0.85, 0)
	add_child(col)

	body_visual = Node3D.new()
	add_child(body_visual)

	var rat := AssetHelper.load_raw_glb("res://assets/characters/RatTest.glb", 1.15, 0.0)
	body_visual.add_child(rat)

	for cloth_def in [
		["top", "res://assets/characters/RatTop.glb"],
		["bottom", "res://assets/characters/RatJeans2.glb"],
		["hat", "res://assets/characters/RatHat.glb"],
		["gloves", "res://assets/characters/RatGloves.glb"],
		["shoes", "res://assets/characters/RatSlippers.glb"],
		["hair", "res://assets/characters/Hair11.glb"],
	]:
		var before_skel := AssetHelper.find_skeleton(rat)
		var before_nodes: Array = before_skel.get_children() if before_skel != null else []
		AssetHelper.attach_skinned_part(rat, cloth_def[1])
		var after_skel := AssetHelper.find_skeleton(rat)
		if after_skel != null:
			var added: Array = []
			for c in after_skel.get_children():
				if not before_nodes.has(c):
					added.append(c)
			cloth_parts[cloth_def[0]] = added

	_setup_rat_appearance(rat)
	var rat_skel := AssetHelper.find_skeleton(rat)
	if rat_skel != null:
		SoftBones.new().setup(rat_skel)
		pose_modifier = preload("res://scripts/ProceduralPose.gd").new()
		pose_modifier.setup(rat_skel, false)
		pose_modifier.phase = 0.6

	anim_player = AssetHelper.find_anim_player(rat)
	AssetHelper.configure_loops(anim_player, [
		"Idle", "IdleTool", "Run", "Sprint",
		"CatchMalo1", "CatchMalo2", "CatchMalo3", "CatchMalo4",
		"CatchMaloMale3", "CatchMaloMale4"
	], ["CatchMalo5", "CatchMaloMale1", "CatchMaloMale2", "CatchMaloMaleFinish"])
	play_anim("Idle", 0.0, true)

	# Face forward (-Z) initially
	visual_yaw = PI
	body_visual.rotation.y = visual_yaw

	var aura := OmniLight3D.new()
	aura.position = Vector3(0, 1.4, 0)
	aura.light_color = Color(0.75, 0.86, 1.0)
	aura.light_energy = 0.70
	aura.omni_range = 6.5
	add_child(aura)

	cam_pivot = Node3D.new()
	cam_pivot.position = Vector3(0, 1.55, 0)
	add_child(cam_pivot)

	spring_arm = SpringArm3D.new()
	spring_arm.spring_length = 4.2
	spring_arm.collision_mask = 1
	spring_arm.position = Vector3(0.42, 0.15, 0)
	cam_pivot.add_child(spring_arm)

	camera = Camera3D.new()
	camera.fov = 72.0
	camera.far = 220.0
	spring_arm.add_child(camera)

	flashlight = SpotLight3D.new()
	flashlight.light_color = Color(1.0, 0.96, 0.85)
	flashlight.light_energy = 5.5
	flashlight.spot_range = 28.0
	flashlight.spot_angle = 36.0
	flashlight.spot_attenuation = 0.8
	flashlight.shadow_enabled = true
	cam_pivot.add_child(flashlight)
	flashlight.position = Vector3(0.25, -0.1, -0.4)

	sfx_step = AudioStreamPlayer.new()
	sfx_step.volume_db = -10.0
	if ResourceLoader.exists("res://assets/sounds/footstep.wav"):
		sfx_step.stream = load("res://assets/sounds/footstep.wav")
	add_child(sfx_step)

	sfx_click = AudioStreamPlayer.new()
	sfx_click.volume_db = -6.0
	if ResourceLoader.exists("res://assets/sounds/flashlight_click.wav"):
		sfx_click.stream = load("res://assets/sounds/flashlight_click.wav")
	add_child(sfx_click)

func _setup_rat_appearance(rat_root: Node3D) -> void:
	var meshes: Array[MeshInstance3D] = []
	_collect_rat_meshes(rat_root, meshes)
	var hair_tex: Texture2D = null
	if ResourceLoader.exists("res://assets/characters/HairTextureNew2.png"):
		hair_tex = load("res://assets/characters/HairTextureNew2.png")

	for mi in meshes:
		if mi.mesh == null:
			continue
		var mname := mi.mesh.resource_name
		var scount := mi.mesh.get_surface_count()

		# Activate clothing/hat compression morph targets so body & hair do not clip
		_set_blend_shape(mi, "BoobCompress", 1.0)
		_set_blend_shape(mi, "NippleCompress", 1.0)
		_set_blend_shape(mi, "HairCompress", 1.0)

		if scount >= 4 and mi.find_blend_shape_by_name("BoobCompress") != -1:
			# Base RatTest body: [0]=RatMat, [1]=black (eyes/lashes), [2]=white, [3]=Tongue
			var mat_body := mi.mesh.surface_get_material(0)
			if mat_body is StandardMaterial3D:
				var base_tex := (mat_body as StandardMaterial3D).albedo_texture
				var sh := Shader.new()
				sh.code = """
shader_type spatial;
uniform sampler2D albedo_tex : source_color;
uniform sampler2D cum_tex1 : hint_default_black;
uniform sampler2D cum_tex2 : hint_default_black;
uniform sampler2D wet_tex : hint_default_black;
uniform float stain_amount : hint_range(0.0, 1.0) = 0.0;
uniform float wet_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 base_col = texture(albedo_tex, UV).rgb;
	float c1 = texture(cum_tex1, UV).r;
	float c2 = texture(cum_tex2, UV).r;
	float wet_mask = texture(wet_tex, UV).r;

	float phase2 = clamp((stain_amount - 0.5) * 2.0, 0.0, 1.0);
	float cum_mask = clamp(mix(c1, max(c1, c2), phase2) * clamp(stain_amount * 1.45, 0.0, 1.0), 0.0, 0.96);

	vec3 stain_col = vec3(0.95, 0.96, 0.99);
	ALBEDO = mix(base_col, stain_col, cum_mask);
	float wetness = clamp(wet_mask * wet_amount + cum_mask, 0.0, 1.0);
	ROUGHNESS = mix(0.86, 0.16, wetness);
	SPECULAR = mix(0.35, 0.75, wetness);
}
"""
				rat_body_shader_mat = ShaderMaterial.new()
				rat_body_shader_mat.shader = sh
				if base_tex != null:
					rat_body_shader_mat.set_shader_parameter("albedo_tex", base_tex)
				if ResourceLoader.exists("res://assets/characters/RatCumText.png"):
					rat_body_shader_mat.set_shader_parameter("cum_tex1", load("res://assets/characters/RatCumText.png"))
				if ResourceLoader.exists("res://assets/characters/RatCumText2.png"):
					rat_body_shader_mat.set_shader_parameter("cum_tex2", load("res://assets/characters/RatCumText2.png"))
				if ResourceLoader.exists("res://assets/characters/WetMapRat.png"):
					rat_body_shader_mat.set_shader_parameter("wet_tex", load("res://assets/characters/WetMapRat.png"))
				rat_body_shader_mat.set_shader_parameter("stain_amount", 0.0)
				rat_body_shader_mat.set_shader_parameter("wet_amount", 0.0)
				mi.set_surface_override_material(0, rat_body_shader_mat)

			var mat_black := StandardMaterial3D.new()
			mat_black.albedo_color = Color(0.02, 0.02, 0.02)
			mat_black.roughness = 0.25
			mi.set_surface_override_material(1, mat_black)

			var mat_white := StandardMaterial3D.new()
			mat_white.albedo_color = Color(0.95, 0.95, 0.95)
			mat_white.roughness = 0.40
			mi.set_surface_override_material(2, mat_white)

			var mat_tongue := StandardMaterial3D.new()
			mat_tongue.albedo_color = Color(0.80, 0.323, 0.323)
			mat_tongue.roughness = 0.50
			mi.set_surface_override_material(3, mat_tongue)
		elif mi.find_blend_shape_by_name("HairCompress") != -1 or mname.contains("Hair"):
			var mat_hair := StandardMaterial3D.new()
			mat_hair.albedo_color = Color(0.18, 0.16, 0.17)
			mat_hair.roughness = 0.80
			mat_hair.cull_mode = BaseMaterial3D.CULL_DISABLED
			if hair_tex != null:
				mat_hair.albedo_texture = hair_tex
				mat_hair.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mat_hair.alpha_scissor_threshold = 0.55
			mi.set_surface_override_material(0, mat_hair)
		else:
			for si in range(scount):
				var sm := mi.mesh.surface_get_material(si)
				if sm is StandardMaterial3D:
					var nsm := (sm as StandardMaterial3D).duplicate() as StandardMaterial3D
					nsm.roughness = 0.85
					nsm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					nsm.alpha_scissor_threshold = 0.50
					mi.set_surface_override_material(si, nsm)

func _collect_rat_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for c in node.get_children():
		_collect_rat_meshes(c, out)

func _set_blend_shape(mi: MeshInstance3D, shape_name: String, val: float) -> void:
	var idx := mi.find_blend_shape_by_name(shape_name)
	if idx != -1:
		mi.set_blend_shape_value(idx, val)

func set_capture_effects(stain_level: float, wet_level: float) -> void:
	if rat_body_shader_mat != null:
		rat_body_shader_mat.set_shader_parameter("stain_amount", clamp(stain_level, 0.0, 1.0))
		rat_body_shader_mat.set_shader_parameter("wet_amount", clamp(wet_level, 0.0, 1.0))

func set_procedural_pose(p_sway: float, p_lean: float, p_hip: float, p_head: float, p_tail: float, p_speed: float = 1.0) -> void:
	if pose_modifier != null:
		pose_modifier.set_pose(p_sway, p_lean, p_hip, p_head, p_tail, p_speed)

func reset_procedural_pose() -> void:
	if pose_modifier != null:
		pose_modifier.reset_pose()

func play_anim(anim_name: String, blend: float = 0.16, force: bool = false, speed: float = 1.0) -> void:
	if anim_player == null:
		return
	if not anim_player.has_animation(anim_name):
		return
	anim_player.speed_scale = speed
	if current_anim == anim_name and not force and anim_player.is_playing():
		return
	current_anim = anim_name
	anim_player.play(anim_name, blend)

func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		cam_yaw -= event.relative.x * mouse_sensitivity
		cam_pitch = clamp(cam_pitch - event.relative.y * mouse_sensitivity, -1.05, 0.75)
		cam_pivot.rotation = Vector3(cam_pitch, cam_yaw, 0.0)
	if event.is_action_pressed("flashlight"):
		if battery > 2.0 or flashlight_on:
			flashlight_on = not flashlight_on
			if sfx_click != null and sfx_click.stream != null:
				sfx_click.play()

func _physics_process(delta: float) -> void:
	if not controls_enabled:
		return

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	is_crouching = Input.is_action_pressed("crouch")
	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")

	# Move relative to camera yaw (UE5 ThirdPersonCharacter style!)
	var cam_basis := Basis(Vector3.UP, cam_yaw)
	var move_dir := (cam_basis * Vector3(input_vec.x, 0, input_vec.y)).normalized()

	# Stamina with exhaustion hysteresis (prevents Sprint/Run flickering!)
	if exhausted and stamina >= 25.0:
		exhausted = false

	var wants_sprint := Input.is_action_pressed("sprint") and move_dir.length() > 0.1 and not is_crouching and not exhausted
	is_sprinting = wants_sprint

	if is_sprinting:
		stamina = max(0.0, stamina - 20.0 * delta)
		if stamina <= 0.5:
			exhausted = true
			is_sprinting = false
	else:
		stamina = min(100.0, stamina + 18.0 * delta)

	var target_speed := walk_speed
	if is_crouching:
		target_speed = crouch_speed
	elif is_sprinting:
		target_speed = sprint_speed
	target_speed *= speed_multiplier

	if move_dir.length() > 0.05:
		velocity.x = lerp(velocity.x, move_dir.x * target_speed, 13.0 * delta)
		velocity.z = lerp(velocity.z, move_dir.z * target_speed, 13.0 * delta)
		# Smoothly orient character mesh toward movement direction
		var target_yaw := atan2(move_dir.x, move_dir.z)
		visual_yaw = lerp_angle(visual_yaw, target_yaw, 12.0 * delta)
		body_visual.rotation.y = visual_yaw

		var hspeed := Vector2(velocity.x, velocity.z).length()
		if is_sprinting:
			play_anim("Sprint", 0.18, false, clamp(hspeed / 8.5, 0.85, 1.45))
		elif is_crouching:
			play_anim("Run", 0.20, false, 0.65)
		else:
			play_anim("Run", 0.18, false, clamp(hspeed / 5.4, 0.8, 1.25))

		if is_on_floor():
			step_timer -= delta
			if step_timer <= 0.0:
				step_timer = 0.28 if is_sprinting else (0.52 if is_crouching else 0.39)
				if sfx_step != null and sfx_step.stream != null:
					sfx_step.pitch_scale = randf_range(0.88, 1.14)
					sfx_step.play()
	else:
		step_timer = 0.05
		velocity.x = lerp(velocity.x, 0.0, 12.0 * delta)
		velocity.z = lerp(velocity.z, 0.0, 12.0 * delta)
		play_anim("IdleTool" if flashlight_on else "Idle", 0.22, false, 1.0)

	var target_cam_y := 1.15 if is_crouching else 1.55
	cam_pivot.position.y = lerp(cam_pivot.position.y, target_cam_y, 10.0 * delta)
	body_visual.scale.y = lerp(body_visual.scale.y, 0.94 if is_crouching else 1.0, 10.0 * delta)

	if flashlight_on:
		if not infinite_battery:
			battery = max(0.0, battery - 3.0 * delta)
			if battery <= 0.1:
				flashlight_on = false
	else:
		battery = min(100.0, battery + 8.0 * delta)
	flashlight.visible = flashlight_on

	move_and_slide()

	var now_on_floor := is_on_floor()
	if not was_on_floor and now_on_floor:
		if sfx_step != null and sfx_step.stream != null:
			sfx_step.pitch_scale = randf_range(0.76, 0.88)
			sfx_step.play()
	was_on_floor = now_on_floor

	var max_r := 54.0
	if Vector2(global_position.x, global_position.z).length() > max_r:
		var clamped := Vector2(global_position.x, global_position.z).normalized() * max_r
		global_position.x = clamped.x
		global_position.z = clamped.y

func get_noise_detection_factor() -> float:
	var factor := 1.0
	if is_crouching:
		factor *= 0.52
	elif is_sprinting:
		factor *= 1.38
	if flashlight_on:
		factor *= 1.2
	return factor

func get_flashlight_forward() -> Vector3:
	return -camera.global_transform.basis.z.normalized()

func set_cloth_visible(part: String, on: bool) -> void:
	if not cloth_parts.has(part):
		return
	for m in cloth_parts[part]:
		if is_instance_valid(m):
			(m as MeshInstance3D).visible = on

func set_all_clothes_visible(on: bool) -> void:
	for part in ["top", "bottom", "hat", "gloves", "shoes"]:
		set_cloth_visible(part, on)
