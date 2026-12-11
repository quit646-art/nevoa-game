extends Node3D

var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var menu_camera: Camera3D
var player: PlayerController
var hud: GameHUD
var forest_map: ForestMap
var mal0: EnemyAI
var mal0_pos := ForestMap.MAL0_POS
var hellbull: EnemyAI
var hellbull_pos := ForestMap.HELLBULL_POS
var dialogue_step := 0
var dialogue_npc: EnemyAI
var dialogue_lines: Array = []
var dialogue_refused_text := ""
var dialogue_again_text := ""
var refused_once := {} # enemy_type -> bool
var cutscene_consensual := false
var is_transitioning := false
var choreo_tween: Tween
var choreo_bob := 0.0
var choreo_thrust := 0.0
var cutscene_choreo: Array = []
var grab_hand_l: Node3D
var grab_hand_r: Node3D
var choreo_hand_l := Vector3(0.34, 1.24, 0.30) # forward, height, left
var choreo_hand_r := Vector3(0.34, 1.24, -0.30)

var enemies: Array[EnemyAI] = []

var game_state := "MENU" # MENU, PLAYING, PAUSED, DIALOGUE, TRANSITION, CUTSCENE, ENDED
var cutscene_camera: Camera3D
var cutscene_light: OmniLight3D
var cutscene_particles: CPUParticles3D
var cutscene_splash_particles: CPUParticles3D
var cutscene_enemy: EnemyAI
var cutscene_stages: Array = []
var cutscene_stage_idx := 0
var cutscene_stage_timer := 0.0
var cutscene_orbit := 0.0
var cutscene_shake := 0.0
var cutscene_pulse := 0.0
var cutscene_cam_dist := 2.65
var cutscene_cam_height := 1.42
var cutscene_stage_duration := 0.0
var cutscene_center := Vector3.ZERO
var cutscene_enemy_name := ""
var sfx_ambience: AudioStreamPlayer
var sfx_one_shot: AudioStreamPlayer
var sfx_heartbeat: AudioStreamPlayer
var heartbeat_timer := 0.0
var god_mode := false
var bright_mode := false
var current_time_preset := "clear_night"
var elapsed_time := 0.0
var menu_orbit_angle := 0.0
var guide_beam: MeshInstance3D
var guide_timer := 0.0

func _ready() -> void:
	_build_environment()
	# Animated forest glade (swaying trees/flowers, fireflies, falling
	# leaves, flickering campfire) replaces the old sanctuary map.
	forest_map = ForestMap.new()
	forest_map.build(self)
	_build_guide_beam()
	_build_player()
	forest_map.follow_target = player
	_build_enemies()
	_build_menu_camera()
	_build_audio()
	_build_hud()
	apply_time_preset("clear_night")
	# Arrive through the fog: start covered, then reveal the menu.
	hud.cover_screen()
	hud.fade_in(0.9)

func _build_audio() -> void:
	sfx_ambience = AudioStreamPlayer.new()
	sfx_ambience.volume_db = -11.0
	if ResourceLoader.exists("res://assets/sounds/ambience_night.wav"):
		var st: Resource = load("res://assets/sounds/ambience_night.wav")
		if st is AudioStreamWAV:
			var wav := st as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_end = int(wav.get_length() * wav.mix_rate)
			sfx_ambience.stream = wav
	add_child(sfx_ambience)
	if sfx_ambience.stream != null:
		sfx_ambience.play()

	sfx_one_shot = AudioStreamPlayer.new()
	sfx_one_shot.volume_db = -4.0
	add_child(sfx_one_shot)

	sfx_heartbeat = AudioStreamPlayer.new()
	sfx_heartbeat.volume_db = -6.0
	if ResourceLoader.exists("res://assets/sounds/danger_pulse.wav"):
		sfx_heartbeat.stream = load("res://assets/sounds/danger_pulse.wav")
	add_child(sfx_heartbeat)

func _play_sfx(path: String, vol_db: float = -4.0) -> void:
	if sfx_one_shot != null and ResourceLoader.exists(path):
		sfx_one_shot.stream = load(path)
		sfx_one_shot.volume_db = vol_db
		sfx_one_shot.play()

func _make_droplet_texture() -> ImageTexture:
	var w := 20
	var h := 36
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(h):
		var v := float(y) / (h - 1) # 0 top, 1 bottom
		var half_w: float = lerpf(0.18, 0.92, pow(v, 0.7)) * (1.0 - pow(maxf(0.0, (v - 0.75) / 0.25), 2.0) * 0.45)
		for x in range(w):
			var nx: float = abs(float(x) / (w - 1) * 2.0 - 1.0)
			if nx <= half_w:
				var edge: float = 1.0 - (nx / maxf(0.01, half_w))
				var vert: float = smoothstep(0.0, 0.15, v) * (1.0 - smoothstep(0.85, 1.0, v))
				var alpha: float = clampf(pow(edge, 0.65) * vert, 0.0, 1.0)
				img.set_pixel(x, y, Color(0.98, 0.99, 1.0, alpha * 0.95))
	return ImageTexture.create_from_image(img)

func _make_heart_texture() -> ImageTexture:
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(sz):
		for x in range(sz):
			var nx := (float(x) / (sz - 1) * 2.0 - 1.0) * 1.25
			var ny := -(float(y) / (sz - 1) * 2.0 - 1.0) * 1.25 + 0.12
			var f := pow(nx * nx + ny * ny - 1.0, 3.0) - nx * nx * ny * ny * ny
			if f <= 0.0:
				var alpha: float = clamp(-f * 4.5, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 0.32, 0.55, alpha * 0.9))
	return ImageTexture.create_from_image(img)

func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.06, 0.10, 0.18)
	sky_mat.sky_horizon_color = Color(0.14, 0.20, 0.30)
	sky_mat.ground_bottom_color = Color(0.05, 0.07, 0.10)
	sky_mat.ground_horizon_color = Color(0.12, 0.16, 0.22)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.40, 0.56)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.18
	env.glow_enabled = true
	env.glow_intensity = 0.75
	env.glow_bloom = 0.28
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.04
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.06
	env.fog_enabled = true
	env.fog_light_color = Color(0.16, 0.22, 0.32)
	env.fog_density = 0.011
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-42, 35, 0)
	sun_light.light_color = Color(0.68, 0.78, 1.0)
	sun_light.light_energy = 0.85
	sun_light.shadow_enabled = true
	add_child(sun_light)

func _build_guide_beam() -> void:
	guide_beam = MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.18, 0.12, 3.0)
	guide_beam.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(1.0, 0.55, 0.68)
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.55, 0.68)
	gmat.emission_energy_multiplier = 3.0
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	guide_beam.material_override = gmat
	guide_beam.visible = false
	add_child(guide_beam)

func _build_player() -> void:
	player = PlayerController.new()
	# Start of the dirt path; the clearing (and Mal0) is straight ahead (-Z).
	player.position = Vector3(0, 0.2, 10.5)
	add_child(player)

func _build_enemies() -> void:
	# Mal0 no longer hunts the player. She waits, standing still in the
	# clearing beside the campfire, and only turns to face whoever
	# approaches her. Talking to her is handled in _process/_start_dialogue.
	mal0 = EnemyAI.new()
	add_child(mal0)
	mal0.setup(
		"Mal0", "mal0",
		["res://assets/characters/MalO.glb"],
		2.35,
		[mal0_pos],
		0.0, 0.0, 0.0, false, Color(1.0, 0.42, 0.52)
	)
	mal0.player_ref = player
	mal0.set_stationary(mal0_pos, 0.0) # facing the path (+Z), toward arrivals
	enemies.append(mal0)

	# HellBull (female version) waits at her own spot, west branch.
	# Same deal: standing still, turns to face whoever approaches.
	hellbull = EnemyAI.new()
	add_child(hellbull)
	hellbull.setup(
		"HellBull", "hellbull",
		[
			"res://assets/characters/HellbullBodyMale.glb",
			"res://assets/characters/HellbullHead.glb",
			"res://assets/characters/HellbullHorns.glb",
		],
		2.72,
		[hellbull_pos],
		0.0, 0.0, 0.0, false, Color(1.0, 0.62, 0.25)
	)
	hellbull.player_ref = player
	hellbull.set_feminine()
	hellbull.set_stationary(hellbull_pos, PI * 0.5) # facing east, toward the trail
	enemies.append(hellbull)

func _build_menu_camera() -> void:
	menu_camera = Camera3D.new()
	menu_camera.fov = 65.0
	menu_camera.current = true
	add_child(menu_camera)

	cutscene_camera = Camera3D.new()
	cutscene_camera.fov = 56.0
	add_child(cutscene_camera)

	grab_hand_l = Node3D.new()
	add_child(grab_hand_l)
	grab_hand_r = Node3D.new()
	add_child(grab_hand_r)

	cutscene_light = OmniLight3D.new()
	cutscene_light.light_color = Color(1.0, 0.84, 0.74)
	cutscene_light.light_energy = 1.6
	cutscene_light.omni_range = 10.0
	cutscene_light.visible = false
	add_child(cutscene_light)

	cutscene_particles = CPUParticles3D.new()
	cutscene_particles.amount = 24
	cutscene_particles.lifetime = 1.8
	cutscene_particles.emitting = false
	cutscene_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cutscene_particles.emission_sphere_radius = 0.85
	cutscene_particles.direction = Vector3(0, 1, 0)
	cutscene_particles.spread = 36.0
	cutscene_particles.initial_velocity_min = 0.40
	cutscene_particles.initial_velocity_max = 0.95
	cutscene_particles.gravity = Vector3(0, 0.18, 0)
	cutscene_particles.scale_amount_min = 0.65
	cutscene_particles.scale_amount_max = 1.25
	var pm := QuadMesh.new()
	pm.size = Vector2(0.20, 0.20)
	var pmat := StandardMaterial3D.new()
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pmat.albedo_texture = _make_heart_texture()
	pmat.albedo_color = Color(1.0, 0.45, 0.65, 0.85)
	pmat.emission_enabled = true
	pmat.emission = Color(1.0, 0.32, 0.55)
	pmat.emission_energy_multiplier = 1.4
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.material = pmat
	cutscene_particles.mesh = pm
	add_child(cutscene_particles)

	cutscene_splash_particles = CPUParticles3D.new()
	cutscene_splash_particles.amount = 48
	cutscene_splash_particles.lifetime = 0.65
	cutscene_splash_particles.emitting = false
	cutscene_splash_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cutscene_splash_particles.emission_sphere_radius = 0.07
	cutscene_splash_particles.direction = Vector3(0.0, -1.0, 0.18)
	cutscene_splash_particles.spread = 42.0
	cutscene_splash_particles.initial_velocity_min = 0.65
	cutscene_splash_particles.initial_velocity_max = 1.95
	cutscene_splash_particles.gravity = Vector3(0.0, -9.8, 0.0)
	cutscene_splash_particles.scale_amount_min = 0.70
	cutscene_splash_particles.scale_amount_max = 1.65
	var sm := QuadMesh.new()
	sm.size = Vector2(0.09, 0.16)
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.albedo_texture = _make_droplet_texture()
	smat.albedo_color = Color(0.98, 0.99, 1.0, 0.92)
	smat.emission_enabled = true
	smat.emission = Color(0.92, 0.95, 1.0)
	smat.emission_energy_multiplier = 0.75
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = smat
	cutscene_splash_particles.mesh = sm
	add_child(cutscene_splash_particles)

func _build_hud() -> void:
	hud = GameHUD.new()
	add_child(hud)
	hud.start_clicked.connect(_start_game)
	hud.resume_clicked.connect(_resume_game)
	hud.restart_clicked.connect(_restart_level)
	hud.main_menu_clicked.connect(_return_to_menu)
	hud.quit_clicked.connect(func(): get_tree().quit())
	hud.time_preset_changed.connect(apply_time_preset)
	hud.bright_mode_toggled.connect(func(on):
		bright_mode = on
		apply_time_preset(current_time_preset)
	)
	hud.god_mode_toggled.connect(func(on): god_mode = on)
	hud.clothing_toggled.connect(func(part, on): player.set_cloth_visible(part, on))
	hud.clothing_all_toggled.connect(func(on): player.set_all_clothes_visible(on))
	hud.speed_boost_toggled.connect(func(on): player.speed_multiplier = 2.0 if on else 1.0)
	hud.inf_battery_toggled.connect(func(on): player.infinite_battery = on)
	hud.reveal_relic_clicked.connect(func():
		_resume_game()
		_activate_guide_beam()
	)
	hud.test_capture_clicked.connect(func():
		_resume_game()
		if mal0 != null:
			_begin_cutscene(mal0, 0, true)
	)
	hud.test_capture_alt_clicked.connect(func():
		_resume_game()
		if mal0 != null:
			_begin_cutscene(mal0, 1, true)
	)
	hud.skip_cutscene_clicked.connect(_advance_cutscene_stage)
	hud.dialogue_choice.connect(_on_dialogue_choice)

func _start_game() -> void:
	if game_state != "MENU" or is_transitioning:
		return
	is_transitioning = true
	game_state = "TRANSITION"
	await hud.fade_out(0.55, "A névoa se abre para a floresta...")
	menu_camera.current = false
	player.camera.current = true
	for e in enemies:
		e.active = true
	hud.show_gameplay()
	hud.set_objective("OBJETIVO: FALE COM A MAL0 OU COM A HELLBULL")
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	await hud.fade_in(0.7)
	player.controls_enabled = true
	game_state = "PLAYING"
	is_transitioning = false
	hud.show_toast("Siga a trilha: a Mal0 espera na clareira e a HellBull no caminho a oeste [E].", 5.0)

func _pause_game() -> void:
	game_state = "PAUSED"
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	hud.show_pause()

func _resume_game() -> void:
	game_state = "PLAYING"
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	hud.show_gameplay()

func _restart_level() -> void:
	_reload_with_transition()

func _return_to_menu() -> void:
	_reload_with_transition()

func _reload_with_transition() -> void:
	if is_transitioning:
		return
	is_transitioning = true
	game_state = "TRANSITION"
	get_tree().paused = false
	player.controls_enabled = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	await hud.fade_out(0.5, "A névoa cobre tudo de novo...")
	get_tree().reload_current_scene()

const MAL0_LINES := [
	"Você veio até a minha clareira... Eu senti você chegando muito antes de te ver entre as árvores.",
	"Não precisa fingir que veio só passear. Seu coração está batendo tão alto que a floresta inteira consegue ouvir.",
	"Chega mais perto. Se você aceitar, eu paro de provocar de longe... e mostro exatamente o que eu quero fazer com você.",
]
const MAL0_REFUSED := "Hm. Recusando... ou só querendo que eu insista mais um pouco? Tudo bem. Estarei aqui, esperando você criar coragem."
const MAL0_AGAIN := "Voltou. Eu sabia que voltaria. Então... vai aceitar dessa vez, ou vai continuar só me olhando?"

const HELLBULL_LINES := [
	"Você veio até o meu canto da floresta... Corajoso. A Mal0 fica com a fogueira, eu fico com quem tem coragem de chegar perto de mim.",
	"Olha só para você, tentando não encarar. Eu percebo tudo, inclusive esse coração acelerado aí.",
	"Se aceitar, eu te mostro que força também sabe ser carinhosa... do meu jeito. Vem, sem medo. Eu não mordo. Quase nunca.",
]
const HELLBULL_REFUSED := "Hm, fugindo de mim? Tudo bem, a grandona aqui sabe esperar. Mas não demora muito, ou eu vou ficar entediada."
const HELLBULL_AGAIN := "Voltou para mim. Sabia que a curiosidade ia vencer. Então, vai aceitar dessa vez?"

func _start_dialogue(npc: EnemyAI) -> void:
	if game_state != "PLAYING" or npc == null:
		return
	game_state = "DIALOGUE"
	dialogue_npc = npc
	dialogue_step = 0
	if npc.enemy_type == "hellbull":
		dialogue_lines = HELLBULL_LINES
		dialogue_refused_text = HELLBULL_REFUSED
		dialogue_again_text = HELLBULL_AGAIN
	else:
		dialogue_lines = MAL0_LINES
		dialogue_refused_text = MAL0_REFUSED
		dialogue_again_text = MAL0_AGAIN
	player.controls_enabled = false
	player.velocity = Vector3.ZERO
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	hud.lbl_prompt.visible = false
	hud.set_objective("OBJETIVO: CONVERSE COM A %s" % npc.enemy_title.to_upper())
	if refused_once.get(npc.enemy_type, false):
		# Shorter, teasing version on repeat talks: straight to the choice.
		dialogue_step = dialogue_lines.size() - 1
		hud.show_dialogue(npc.enemy_title.to_upper(), dialogue_again_text, true)
	else:
		hud.show_dialogue(npc.enemy_title.to_upper(), dialogue_lines[0], false)

func _on_dialogue_choice(choice: String) -> void:
	if game_state != "DIALOGUE" or dialogue_npc == null:
		return
	match choice:
		"next":
			if dialogue_step >= dialogue_lines.size():
				_end_dialogue()
				return
			dialogue_step += 1
			if dialogue_step >= dialogue_lines.size() - 1:
				hud.show_dialogue(dialogue_npc.enemy_title.to_upper(), dialogue_lines[dialogue_lines.size() - 1], true)
			else:
				hud.show_dialogue(dialogue_npc.enemy_title.to_upper(), dialogue_lines[dialogue_step], false)
		"refuse":
			refused_once[dialogue_npc.enemy_type] = true
			dialogue_step = dialogue_lines.size()
			hud.show_dialogue(dialogue_npc.enemy_title.to_upper(), dialogue_refused_text, false)
		"accept":
			hud.hide_dialogue()
			_begin_cutscene(dialogue_npc, 0, true)

func _end_dialogue() -> void:
	hud.hide_dialogue()
	hud.set_objective("OBJETIVO: FALE COM A MAL0 OU COM A HELLBULL")
	game_state = "PLAYING"
	player.controls_enabled = true
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _begin_cutscene(enemy: EnemyAI, variant: int, consensual: bool) -> void:
	# Animated fog transition into the scene, wherever we came from
	# (dialogue choice or the pause-menu test buttons).
	if is_transitioning or enemy == null:
		return
	is_transitioning = true
	cutscene_consensual = consensual
	game_state = "TRANSITION"
	player.controls_enabled = false
	player.velocity = Vector3.ZERO
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var caption := "Ela sorri... e a névoa se fecha ao redor de vocês." if consensual else ""
	await hud.fade_out(0.65, caption)
	_start_capture_cutscene(enemy, variant)
	await hud.fade_in(0.75)
	is_transitioning = false

func _on_player_caught(enemy: EnemyAI) -> void:
	if god_mode or game_state != "PLAYING":
		return
	_start_capture_cutscene(enemy, randi() % 2)

func _start_capture_cutscene(enemy: EnemyAI, variant: int = 0) -> void:
	game_state = "CUTSCENE"
	cutscene_enemy = enemy
	cutscene_enemy_name = enemy.enemy_title
	player.controls_enabled = false
	player.flashlight_on = false
	player.flashlight.visible = false
	player.velocity = Vector3.ZERO
	for e in enemies:
		e.active = false
		e.velocity = Vector3.ZERO
	if enemy.eye_light != null:
		enemy.eye_light.light_energy = 0.85

	var yaw := player.cam_yaw
	if enemy.enemy_type == "hellbull":
		# Her own grab scene at her spot: she picks the player up and holds
		# him against her body (arm IK to his hips/thighs, procedural hips,
		# spine, head and tail, synchronized bounce/thrust). Same origin and
		# facing so his held poses register against her torso.
		cutscene_center = hellbull_pos
		yaw = PI * 0.5
		enemy.global_position = cutscene_center + Vector3(-0.06, 0, 0)
		enemy.rotation = Vector3(0, PI * 0.5, 0)
		if enemy.visual_root != null:
			enemy.visual_root.scale = Vector3(0.84, 0.88, 0.86)
		player.global_position = cutscene_center + Vector3(0.10, 0, 0)
		player.rotation = Vector3(0, PI * 0.5, 0)
		grab_hand_l.global_position = cutscene_center + Vector3(0.34, 1.24, -0.30)
		grab_hand_r.global_position = cutscene_center + Vector3(0.34, 1.24, 0.30)
		enemy.setup_grab_ik(grab_hand_l, grab_hand_r)
	else:
		# Align enemy and player at the exact same UE origin & armature orientation
		cutscene_center = Vector3(player.global_position.x, 0.0, player.global_position.z)
		enemy.global_position = cutscene_center
		enemy.rotation = Vector3(0, yaw, 0)
		player.global_position = cutscene_center
		player.rotation = Vector3(0, yaw, 0)
	player.body_visual.rotation = Vector3.ZERO
	player.body_visual.scale = Vector3.ONE
	if enemy.visual_root != null:
		enemy.visual_root.position.y = 0.0
	player.body_visual.position.y = 0.0
	choreo_bob = 0.0
	choreo_thrust = 0.0

	cutscene_stages.clear()
	cutscene_choreo.clear()
	match enemy.enemy_type:
		"mal0":
			# [enemy_anim, player_anim, fov_target, shake_amount, duration_sec, cam_dist, cam_height, blend_sec]
			if variant == 1:
				cutscene_stages = [
					["CatchMale1", "CatchMaloMale1", 52.0, 0.12, 0.0, 2.65, 1.32, 0.10],
					["CatchMale2", "CatchMaloMale2", 50.0, 0.08, 0.0, 2.55, 1.28, 0.10],
					["CatchMale3", "CatchMaloMale3", 48.0, 0.05, 0.0, 2.40, 1.24, 0.12],
					["CatchMale4", "CatchMaloMale4", 46.0, 0.06, 0.0, 2.30, 1.20, 0.12],
					["CatchMaleFinish", "CatchMaloMaleFinish", 44.0, 0.12, 0.0, 2.20, 1.16, 0.12],
				]
			else:
				cutscene_stages = [
					["Catch1", "CatchMalo1", 52.0, 0.12, 0.0, 2.65, 1.32, 0.10],
					["Catch2", "CatchMalo2", 50.0, 0.08, 0.0, 2.55, 1.28, 0.10],
					["Catch3", "CatchMalo3", 48.0, 0.04, 0.0, 2.45, 1.24, 0.12],
					["Catch4", "CatchMalo4", 46.0, 0.05, 0.0, 2.35, 1.20, 0.12],
					["Catch5", "CatchMalo5", 44.0, 0.12, 0.0, 2.25, 1.16, 0.12],
				]
		"hellbull":
			# Her own scene, different from Mal0's: she grabs and lifts the
			# player, holds him with arm IK on his hips/thighs, and drives the
			# motion with her hips/spine/head/tail + synchronized bounce and
			# thrust. His held poses are re-staged in a new order/combination
			# so the contact registers against her body without clipping.
			cutscene_stages = [
				["IdleNear", "CatchMalo1", 54.0, 0.03, 3.6, 3.40, 1.62, 0.25],
				["IdleNear", "CatchMalo3", 52.0, 0.02, 5.0, 3.00, 1.55, 0.35],
				["Idle", "CatchMalo4", 52.0, 0.03, 5.0, 3.40, 1.65, 0.35],
				["IdleNear", "CatchMaloMale4", 50.0, 0.02, 5.5, 2.90, 1.50, 0.35],
				["IdleNear", "CatchMalo5", 48.0, 0.04, 0.0, 2.80, 1.45, 0.40],
			]
			# hand_l/hand_r: where her hands hold him (world offsets from her
			# spot, x = in front of her). e_pose/p_pose: ProceduralPose params.
			cutscene_choreo = [
				{"e_off": Vector3(-0.06, 0, 0), "p_off": Vector3(0.10, 0, 0), "e_yaw": PI * 0.5, "p_yaw": PI * 0.5,
					"hand_l": Vector3(0.34, 1.24, 0.30), "hand_r": Vector3(0.34, 1.24, -0.30),
					"e_pose": [0.05, 0.14, 0.06, 0.14, 0.80, 1.0], "p_pose": [0.03, 0.04, 0.04, 0.08, 0.60, 1.0], "bob": 0.025, "thrust": 0.025, "spin": false},
				{"e_off": Vector3(-0.06, 0, 0), "p_off": Vector3(0.10, 0, 0), "e_yaw": PI * 0.5, "p_yaw": PI * 0.5,
					"hand_l": Vector3(0.44, 1.06, 0.34), "hand_r": Vector3(0.44, 1.06, -0.34),
					"e_pose": [0.09, 0.10, 0.11, 0.16, 0.95, 1.10], "p_pose": [0.07, 0.06, 0.08, 0.10, 0.75, 1.10], "bob": 0.055, "thrust": 0.055, "spin": false},
				{"e_off": Vector3(-0.06, 0, 0), "p_off": Vector3(0.10, 0, 0), "e_yaw": PI * 0.5, "p_yaw": PI * 0.5,
					"hand_l": Vector3(0.36, 1.16, 0.32), "hand_r": Vector3(0.36, 1.16, -0.32),
					"e_pose": [0.11, 0.08, 0.12, 0.12, 1.05, 1.25], "p_pose": [0.09, 0.05, 0.10, 0.09, 0.85, 1.25], "bob": 0.065, "thrust": 0.045, "spin": true},
				{"e_off": Vector3(-0.04, 0, 0), "p_off": Vector3(0.12, 0, 0), "e_yaw": PI * 0.5, "p_yaw": PI * 0.5,
					"hand_l": Vector3(0.38, 1.12, 0.32), "hand_r": Vector3(0.38, 1.12, -0.32),
					"e_pose": [0.08, 0.18, 0.10, 0.20, 0.90, 0.95], "p_pose": [0.06, 0.08, 0.07, 0.12, 0.70, 0.95], "bob": 0.045, "thrust": 0.075, "spin": false},
				{"e_off": Vector3(-0.04, 0, 0), "p_off": Vector3(0.12, 0, 0), "e_yaw": PI * 0.5, "p_yaw": PI * 0.5,
					"hand_l": Vector3(0.36, 1.18, 0.30), "hand_r": Vector3(0.36, 1.18, -0.30),
					"e_pose": [0.06, 0.14, 0.07, 0.18, 0.75, 0.70], "p_pose": [0.05, 0.06, 0.06, 0.12, 0.60, 0.70], "bob": 0.030, "thrust": 0.035, "spin": false},
			]
		"spider":
			cutscene_stages = [
				["PlayerCatch", "CatchMalo1", 50.0, 0.16, 0.0, 2.55, 1.32, 0.10],
			]
		_:
			cutscene_stages = [
				["Surprised", "CatchMalo1", 50.0, 0.12, 0.0, 2.55, 1.32, 0.10],
			]

	cutscene_stage_idx = 0
	cutscene_stage_timer = 0.0
	cutscene_orbit = yaw + 0.72
	cutscene_pulse = 0.0
	cutscene_cam_dist = float(cutscene_stages[0][5])
	cutscene_cam_height = float(cutscene_stages[0][6])
	player.camera.current = false
	cutscene_camera.current = true
	cutscene_camera.fov = 52.0
	cutscene_light.visible = true
	cutscene_particles.global_position = cutscene_center + Vector3(0, 1.05, 0)
	cutscene_particles.emitting = true
	cutscene_splash_particles.global_position = cutscene_center + Vector3(0, 0.85, 0)
	cutscene_splash_particles.emitting = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	hud.trigger_capture_flash(Color(0.85, 0.12, 0.28), 0.38)
	_play_sfx("res://assets/sounds/capture_hit.wav", -3.0)
	_play_cutscene_stage(0)

func _play_cutscene_stage(idx: int) -> void:
	if idx >= cutscene_stages.size():
		_finish_capture_cutscene()
		return
	cutscene_stage_idx = idx
	cutscene_stage_timer = 0.0
	var st = cutscene_stages[idx]
	var e_anim: String = st[0]
	var p_anim: String = st[1]
	cutscene_shake = float(st[3])
	cutscene_stage_duration = float(st[4])
	var blend := float(st[7])

	if cutscene_enemy != null:
		cutscene_enemy.play_anim(e_anim, blend, true)
	player.play_anim(p_anim, blend, true, 1.0)
	var is_final := (cutscene_stages.size() > 1 and idx == cutscene_stages.size() - 1)
	var is_hellbull := cutscene_enemy != null and cutscene_enemy.enemy_type == "hellbull"
	if is_hellbull:
		player.set_capture_effects(0.0, 0.05)
		_apply_choreo_stage(idx)
	elif idx <= 1:
		player.set_capture_effects(0.0, 0.10 if idx == 0 else 0.25)
	elif idx == 2:
		player.set_capture_effects(0.45, 0.55)
	elif idx == 3:
		player.set_capture_effects(0.78, 0.82)
	else:
		player.set_capture_effects(1.0, 1.0)

	cutscene_particles.emitting = is_hellbull or not is_final
	cutscene_splash_particles.emitting = (not is_hellbull and cutscene_stages.size() > 1 and idx >= 3)
	var scene_label: String = ("CENA COM A %s" % cutscene_enemy_name.to_upper()) if cutscene_consensual else ("CAPTURA (%s)" % cutscene_enemy_name)
	hud.show_cutscene("%s — Estágio %d/%d | [Espaço] Próximo | [A/D] Câmera | [1-5] | [E] Sair" % [
		scene_label, idx + 1, cutscene_stages.size()
	])
	if idx == 0 or is_final:
		hud.trigger_capture_flash(Color(0.75, 0.18, 0.45), 0.25)
		if is_final:
			_play_sfx("res://assets/sounds/danger_pulse.wav", -4.0)

func _apply_choreo_stage(idx: int) -> void:
	# Smooth root choreography for the HellBull scene: positions and facing
	# ease into each stage, procedural pose parameters ease on their own.
	if idx >= cutscene_choreo.size() or cutscene_enemy == null:
		return
	var ch: Dictionary = cutscene_choreo[idx]
	choreo_bob = float(ch.get("bob", 0.0))
	choreo_thrust = float(ch.get("thrust", 0.0))
	if ch.has("hand_l"):
		choreo_hand_l = ch["hand_l"]
	if ch.has("hand_r"):
		choreo_hand_r = ch["hand_r"]
	var e_pose: Array = ch["e_pose"]
	var p_pose: Array = ch["p_pose"]
	cutscene_enemy.set_procedural_pose(e_pose[0], e_pose[1], e_pose[2], e_pose[3], e_pose[4], e_pose[5])
	player.set_procedural_pose(p_pose[0], p_pose[1], p_pose[2], p_pose[3], p_pose[4], p_pose[5])

	if choreo_tween != null and choreo_tween.is_valid():
		choreo_tween.kill()
	var spin := bool(ch.get("spin", false))
	var e_yaw := float(ch["e_yaw"])
	var p_yaw := float(ch["p_yaw"])
	if spin:
		# Normalize first so the full turn always plays from the same facing.
		cutscene_enemy.rotation.y = e_yaw
		player.rotation.y = p_yaw
	choreo_tween = create_tween()
	choreo_tween.set_parallel(true)
	choreo_tween.set_trans(Tween.TRANS_SINE)
	choreo_tween.set_ease(Tween.EASE_IN_OUT)
	var dur := 1.7 if spin else 1.35
	choreo_tween.tween_property(cutscene_enemy, "global_position", cutscene_center + (ch["e_off"] as Vector3), dur)
	choreo_tween.tween_property(player, "global_position", cutscene_center + (ch["p_off"] as Vector3), dur)
	choreo_tween.tween_property(cutscene_enemy, "rotation:y", e_yaw + (TAU if spin else 0.0), dur)
	choreo_tween.tween_property(player, "rotation:y", p_yaw + (TAU if spin else 0.0), dur)

func _advance_cutscene_stage() -> void:
	if game_state != "CUTSCENE" or is_transitioning:
		return
	if cutscene_stage_idx + 1 >= cutscene_stages.size():
		_finish_capture_cutscene()
		return
	# Short fog dip between animation stages.
	is_transitioning = true
	await hud.fade_out(0.22)
	_play_cutscene_stage(cutscene_stage_idx + 1)
	await hud.fade_in(0.32)
	is_transitioning = false

func _get_cutscene_focus_point() -> Vector3:
	if cutscene_enemy != null and cutscene_enemy.enemy_type == "hellbull":
		var mid := (cutscene_enemy.global_position + player.global_position) * 0.5
		return mid + Vector3(0, 1.35, 0)
	if cutscene_enemy != null:
		var skel := AssetHelper.find_skeleton(cutscene_enemy)
		if skel != null:
			var b := skel.find_bone("Hips")
			if b == -1:
				b = skel.find_bone("Pelvis")
			if b != -1:
				return skel.to_global(skel.get_bone_global_pose(b).origin)
	return cutscene_center + Vector3(0, 1.02, 0)

func _finish_capture_cutscene() -> void:
	if game_state != "CUTSCENE" or is_transitioning:
		return
	is_transitioning = true
	game_state = "TRANSITION"
	if choreo_tween != null and choreo_tween.is_valid():
		choreo_tween.kill()
	choreo_bob = 0.0
	choreo_thrust = 0.0
	if cutscene_enemy != null:
		cutscene_enemy.reset_procedural_pose()
		cutscene_enemy.set_grab_ik_active(false)
		if cutscene_enemy.visual_root != null:
			cutscene_enemy.visual_root.position = Vector3.ZERO
			if cutscene_enemy.enemy_type == "hellbull":
				cutscene_enemy.visual_root.scale = Vector3(0.93, 0.99, 0.95)
	player.reset_procedural_pose()
	player.body_visual.position = Vector3.ZERO
	await hud.fade_out(0.6, "A névoa guarda o resto para ela...")
	game_state = "ENDED"
	cutscene_light.visible = false
	cutscene_particles.emitting = false
	cutscene_splash_particles.emitting = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if cutscene_consensual:
		hud.show_end(true, "Você aceitou, e a %s conseguiu exatamente o que queria. Aperte R ou clique em Reiniciar Fase para viver de novo." % cutscene_enemy_name, elapsed_time, "A %s TE PEGOU" % cutscene_enemy_name.to_upper())
	else:
		hud.show_end(false, "%s te capturou na névoa. Aperte R ou clique em Reiniciar Fase." % cutscene_enemy_name, elapsed_time)
	await hud.fade_in(0.7)
	is_transitioning = false

func apply_time_preset(preset: String) -> void:
	current_time_preset = preset
	var env := world_env.environment
	var sky_mat := env.sky.sky_material as ProceduralSkyMaterial
	var bonus_amb := 0.85 if bright_mode else 0.0
	var bonus_exp := 0.45 if bright_mode else 0.0

	match preset:
		"morning":
			sky_mat.sky_top_color = Color(0.24, 0.48, 0.82)
			sky_mat.sky_horizon_color = Color(0.68, 0.80, 0.92)
			sun_light.rotation_degrees = Vector3(-52, 25, 0)
			sun_light.light_color = Color(1.0, 0.96, 0.86)
			sun_light.light_energy = 1.65
			env.ambient_light_color = Color(0.60, 0.68, 0.78)
			env.ambient_light_energy = 1.05 + bonus_amb
			env.fog_light_color = Color(0.62, 0.72, 0.82)
			env.fog_density = 0.004 if bright_mode else 0.007
			env.tonemap_exposure = 1.1 + bonus_exp
		"afternoon":
			sky_mat.sky_top_color = Color(0.28, 0.22, 0.36)
			sky_mat.sky_horizon_color = Color(0.82, 0.48, 0.28)
			sun_light.rotation_degrees = Vector3(-24, -40, 0)
			sun_light.light_color = Color(1.0, 0.72, 0.46)
			sun_light.light_energy = 1.35
			env.ambient_light_color = Color(0.54, 0.44, 0.42)
			env.ambient_light_energy = 0.95 + bonus_amb
			env.fog_light_color = Color(0.58, 0.38, 0.30)
			env.fog_density = 0.005 if bright_mode else 0.010
			env.tonemap_exposure = 1.15 + bonus_exp
		"dark_night":
			sky_mat.sky_top_color = Color(0.02, 0.03, 0.07)
			sky_mat.sky_horizon_color = Color(0.06, 0.08, 0.14)
			sun_light.rotation_degrees = Vector3(-38, 35, 0)
			sun_light.light_color = Color(0.45, 0.55, 0.80)
			sun_light.light_energy = 0.45
			env.ambient_light_color = Color(0.18, 0.22, 0.34)
			env.ambient_light_energy = 0.55 + bonus_amb
			env.fog_light_color = Color(0.08, 0.10, 0.16)
			env.fog_density = 0.006 if bright_mode else 0.020
			env.tonemap_exposure = 1.05 + bonus_exp
		_: # clear_night (default: atmospheric AND readable!)
			sky_mat.sky_top_color = Color(0.07, 0.12, 0.22)
			sky_mat.sky_horizon_color = Color(0.16, 0.24, 0.38)
			sun_light.rotation_degrees = Vector3(-42, 35, 0)
			sun_light.light_color = Color(0.70, 0.82, 1.0)
			sun_light.light_energy = 0.95
			env.ambient_light_color = Color(0.36, 0.45, 0.62)
			env.ambient_light_energy = 0.95 + bonus_amb
			env.fog_light_color = Color(0.18, 0.25, 0.36)
			env.fog_density = 0.004 if bright_mode else 0.010
			env.tonemap_exposure = 1.22 + bonus_exp

func _activate_guide_beam() -> void:
	guide_timer = 7.0
	guide_beam.visible = true
	hud.show_toast("A luz aponta para a clareira onde a Mal0 espera.", 3.0)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		if game_state == "PLAYING":
			_pause_game()
		elif game_state == "PAUSED":
			_resume_game()
	elif event.is_action_pressed("quick_restart"):
		if game_state == "PLAYING" or game_state == "ENDED" or game_state == "CUTSCENE":
			_restart_level()
	elif event.is_action_pressed("interact") and game_state == "DIALOGUE":
		# [E] advances lines; the accept/refuse choice itself is by mouse/keyboard focus.
		if hud.btn_dialogue_next.visible:
			_on_dialogue_choice("next")
	elif event.is_action_pressed("jump") and game_state == "CUTSCENE":
		_advance_cutscene_stage()
	elif event.is_action_pressed("interact") and game_state == "CUTSCENE":
		_finish_capture_cutscene()
	elif game_state == "CUTSCENE" and not is_transitioning and event is InputEventKey and event.pressed:
		var kc: int = event.keycode
		if kc >= KEY_1 and kc <= KEY_5:
			var target_stage := kc - KEY_1
			if target_stage < cutscene_stages.size():
				_play_cutscene_stage(target_stage)
	elif event.is_action_pressed("toggle_light") and game_state == "PLAYING":
		bright_mode = not bright_mode
		hud.btn_bright.button_pressed = bright_mode
		apply_time_preset(current_time_preset)
		hud.show_toast("Luz Clara do Jogo: " + ("ATIVADA" if bright_mode else "NORMAL"), 2.0)

func _process(delta: float) -> void:
	if game_state == "MENU" or game_state == "TRANSITION":
		# Slow orbit around the clearing: campfire, fireflies and Mal0 waiting.
		if game_state == "MENU":
			menu_orbit_angle += delta * 0.16
		var center := Vector3(1.2, 0.0, -7.8)
		menu_camera.position = center + Vector3(cos(menu_orbit_angle) * 11.0, 4.6, sin(menu_orbit_angle) * 11.0)
		menu_camera.look_at(Vector3(1.2, 1.5, -7.8))
		if game_state == "MENU":
			return

	if game_state == "CUTSCENE":
		cutscene_stage_timer += delta
		if cutscene_stage_duration > 0.0 and cutscene_stage_timer >= cutscene_stage_duration:
			_advance_cutscene_stage()
			return

		if Input.is_action_pressed("move_left"):
			cutscene_orbit -= delta * 1.4
		if Input.is_action_pressed("move_right"):
			cutscene_orbit += delta * 1.4

		cutscene_pulse += delta * 4.5
		# Synchronized bounce + thrust for the HellBull grab scene.
		if cutscene_enemy != null and cutscene_enemy.enemy_type == "hellbull":
			var bob_y := absf(sin(cutscene_pulse * 0.85)) * choreo_bob
			var thrust_off := sin(cutscene_pulse * 1.7) * choreo_thrust
			if cutscene_enemy.visual_root != null:
				cutscene_enemy.visual_root.position.y = bob_y
				cutscene_enemy.visual_root.position.z = thrust_off
			player.body_visual.position.y = bob_y * 0.9
			player.body_visual.position.z = -thrust_off * 0.35
			var eyaw := cutscene_enemy.rotation.y
			var fwd := Vector3(sin(eyaw), 0.0, cos(eyaw))
			var left := Vector3(cos(eyaw), 0.0, -sin(eyaw))
			var base := cutscene_enemy.global_position
			var want_l := base + fwd * choreo_hand_l.x + Vector3(0, choreo_hand_l.y, 0) + left * choreo_hand_l.z
			var want_r := base + fwd * choreo_hand_r.x + Vector3(0, choreo_hand_r.y, 0) + left * choreo_hand_r.z
			grab_hand_l.global_position = grab_hand_l.global_position.lerp(want_l, clampf(delta * 6.0, 0.0, 1.0))
			grab_hand_r.global_position = grab_hand_r.global_position.lerp(want_r, clampf(delta * 6.0, 0.0, 1.0))
		cutscene_shake = max(0.0, cutscene_shake - delta * 0.32)
		var shake_off := Vector3(
			sin(cutscene_pulse * 9.0) * cutscene_shake,
			cos(cutscene_pulse * 11.0) * cutscene_shake * 0.6,
			0.0
		)
		var focus := _get_cutscene_focus_point()
		if cutscene_stage_idx < cutscene_stages.size():
			var st = cutscene_stages[cutscene_stage_idx]
			cutscene_camera.fov = lerp(cutscene_camera.fov, float(st[2]), 3.5 * delta)
			cutscene_cam_dist = lerp(cutscene_cam_dist, float(st[5]), 3.2 * delta)
			cutscene_cam_height = lerp(cutscene_cam_height, float(st[6]), 3.2 * delta)

		var orbit_sway := cutscene_orbit + sin(cutscene_pulse * 0.25) * 0.04
		var cam_dist := cutscene_cam_dist + sin(cutscene_pulse * 0.4) * 0.04
		var cam_pos := Vector3(focus.x, cutscene_center.y, focus.z) + Vector3(
			cos(orbit_sway) * cam_dist,
			cutscene_cam_height + sin(cutscene_pulse * 0.5) * 0.02,
			sin(orbit_sway) * cam_dist
		) + shake_off
		cutscene_camera.global_position = cam_pos
		cutscene_camera.look_at(focus)
		cutscene_light.global_position = focus + Vector3(cos(orbit_sway + 0.9) * 2.2, 0.85, sin(orbit_sway + 0.9) * 2.2)
		cutscene_particles.global_position = focus
		cutscene_splash_particles.global_position = focus - Vector3(0.0, 0.12, 0.0)
		return

	if game_state != "PLAYING":
		return

	elapsed_time += delta

	# Guide beam pointing to Mal0's clearing
	if guide_timer > 0.0:
		guide_timer -= delta
		var target := mal0_pos
		var start := player.global_position + Vector3(0, 1.35, 0)
		var dir := (target - start)
		dir.y = 0.0
		if dir.length() > 0.5:
			dir = dir.normalized()
			guide_beam.global_position = start + dir * 2.6
			guide_beam.look_at(guide_beam.global_position + dir, Vector3.UP)
		if guide_timer <= 0.0:
			guide_beam.visible = false

	# Check interactions
	var prompt := ""
	var ppos := player.global_position

	# Both wait at their spots; neither chases. Talk to them with [E].
	var danger := 0
	for npc in [mal0, hellbull]:
		if npc == null:
			continue
		var npc_dist := ppos.distance_to(npc.global_position)
		if npc_dist < 14.0:
			danger = 1
		if npc_dist < 3.6:
			prompt = "[E] Conversar com a %s" % npc.enemy_title
			if Input.is_action_just_pressed("interact"):
				_start_dialogue(npc)

	hud.update_hud(0, 0, player.stamina, player.battery, danger, elapsed_time, prompt)
