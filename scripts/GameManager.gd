extends Node3D

var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var menu_camera: Camera3D
var player: PlayerController
var hud: GameHUD

var enemies: Array[EnemyAI] = []
var relics: Array[Dictionary] = [] # {node, pos, activated, light, crystal, beam}
var portal_node: Node3D
var portal_light: OmniLight3D
var portal_beam: MeshInstance3D
var portal_active := false
var crow_node: Node3D
var crow_anim: AnimationPlayer
var crow_pos := Vector3(3.2, 0.0, 2.2)

var game_state := "MENU" # MENU, PLAYING, PAUSED, CUTSCENE, ENDED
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
var relics_activated := 0
var menu_orbit_angle := 0.0
var guide_beam: MeshInstance3D
var guide_timer := 0.0

func _ready() -> void:
	_build_environment()
	_build_terrain_and_props()
	_build_relics_and_portal()
	_build_crow_guide()
	_build_player()
	_build_enemies()
	_build_menu_camera()
	_build_audio()
	_build_hud()
	apply_time_preset("clear_night")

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
	env.glow_intensity = 0.55
	env.glow_bloom = 0.22
	env.fog_enabled = true
	env.fog_light_color = Color(0.16, 0.22, 0.32)
	env.fog_density = 0.014
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-42, 35, 0)
	sun_light.light_color = Color(0.68, 0.78, 1.0)
	sun_light.light_energy = 0.85
	sun_light.shadow_enabled = true
	add_child(sun_light)

func _build_terrain_and_props() -> void:
	# Ground plane with physics
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	add_child(ground)

	var g_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(140, 140)
	plane.subdivide_width = 12
	plane.subdivide_depth = 12
	g_mesh.mesh = plane
	var g_mat := StandardMaterial3D.new()
	g_mat.albedo_color = Color(0.13, 0.18, 0.14)
	g_mat.roughness = 0.92
	g_mesh.material_override = g_mat
	ground.add_child(g_mesh)

	var g_col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(140, 1.0, 140)
	g_col.shape = box
	g_col.position = Vector3(0, -0.5, 0)
	ground.add_child(g_col)

	# Central Sanctuary Stone Plaza
	var plaza := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 7.5
	cyl.bottom_radius = 8.2
	cyl.height = 0.18
	plaza.mesh = cyl
	var p_mat := StandardMaterial3D.new()
	p_mat.albedo_color = Color(0.24, 0.26, 0.30)
	p_mat.roughness = 0.85
	plaza.material_override = p_mat
	plaza.position = Vector3(0, 0.09, 0)
	add_child(plaza)

	# Landmark: WaterTower near north-center
	var wt := AssetHelper.load_normalized_glb("res://assets/env/WaterTower.glb", 13.0, 20.0)
	wt.position = Vector3(-12, 0, -14)
	add_child(wt)
	_add_simple_collider(Vector3(-12, 2.5, -14), Vector3(3.2, 5.0, 3.2))

	# Electric poles along a misty path
	for px in [-24.0, -8.0, 10.0, 26.0]:
		var pole := AssetHelper.load_normalized_glb("res://assets/env/ElectricPole_Cylinder_001.glb", 8.5, 0.0)
		pole.position = Vector3(px, 0, -5.5)
		add_child(pole)
		_add_simple_collider(Vector3(px, 2.0, -5.5), Vector3(0.6, 4.0, 0.6))

	# Outer forest ring + scattered trees, rocks, logs, bushes (deterministic seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = 420682
	var tree_paths := [
		"res://assets/env/SpruceTree2.glb",
		"res://assets/env/SpruceTree3.glb",
		"res://assets/env/Tree1.glb",
	]
	# Perimeter ring (keeps valley enclosed naturally)
	for i in range(44):
		var ang := (TAU / 44.0) * i
		var dist := rng.randf_range(48.0, 56.0)
		var pos := Vector3(cos(ang) * dist, 0, sin(ang) * dist)
		var tp: String = tree_paths[i % tree_paths.size()]
		var t := AssetHelper.load_normalized_glb(tp, rng.randf_range(9.0, 13.5), rng.randf_range(0, 360))
		t.position = pos
		add_child(t)

	# Mid-forest trees (avoiding center plaza and relic spots)
	for i in range(36):
		var ang := rng.randf_range(0, TAU)
		var dist := rng.randf_range(13.0, 44.0)
		var pos := Vector3(cos(ang) * dist, 0, sin(ang) * dist)
		if pos.length() < 12.0:
			continue
		var tp: String = tree_paths[i % tree_paths.size()]
		var t := AssetHelper.load_normalized_glb(tp, rng.randf_range(7.0, 11.0), rng.randf_range(0, 360))
		t.position = pos
		add_child(t)
		_add_simple_collider(pos + Vector3(0, 1.5, 0), Vector3(0.9, 3.0, 0.9))

	# Rocks & logs for cover
	var prop_paths := ["res://assets/env/Rock2.glb", "res://assets/env/Rock3.glb", "res://assets/env/TreeLog.glb", "res://assets/env/Bush.glb"]
	for i in range(28):
		var ang := rng.randf_range(0, TAU)
		var dist := rng.randf_range(10.0, 42.0)
		var pos := Vector3(cos(ang) * dist, 0, sin(ang) * dist)
		var pp: String = prop_paths[i % prop_paths.size()]
		var h := 1.4 if pp.contains("Bush") else rng.randf_range(1.1, 2.4)
		var pr := AssetHelper.load_normalized_glb(pp, h, rng.randf_range(0, 360))
		pr.position = pos
		add_child(pr)

func _add_simple_collider(pos: Vector3, size: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.position = pos
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	sb.add_child(cs)
	add_child(sb)

func _build_relics_and_portal() -> void:
	var relic_positions := [
		Vector3(24, 0, 18),
		Vector3(-28, 0, 20),
		Vector3(-30, 0, -24),
		Vector3(26, 0, -26),
		Vector3(0, 0, -38),
	]

	for i in range(relic_positions.size()):
		var pos: Vector3 = relic_positions[i]
		var shrine := Node3D.new()
		shrine.position = pos
		add_child(shrine)

		var base_prop := AssetHelper.load_normalized_glb("res://assets/env/Generator.glb", 1.15, i * 60.0)
		shrine.add_child(base_prop)

		var crystal := MeshInstance3D.new()
		var cm := PrismMesh.new()
		cm.size = Vector3(0.6, 1.0, 0.6)
		crystal.mesh = cm
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.95, 0.65, 0.25)
		cmat.emission_enabled = true
		cmat.emission = Color(1.0, 0.60, 0.18)
		cmat.emission_energy_multiplier = 2.6
		crystal.material_override = cmat
		crystal.position = Vector3(0, 1.9, 0)
		shrine.add_child(crystal)

		var beam := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.08
		bm.bottom_radius = 0.18
		bm.height = 18.0
		beam.mesh = bm
		var bmat := StandardMaterial3D.new()
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.albedo_color = Color(1.0, 0.68, 0.25, 0.22)
		bmat.emission_enabled = true
		bmat.emission = Color(1.0, 0.65, 0.20)
		bmat.emission_energy_multiplier = 1.5
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam.material_override = bmat
		beam.position = Vector3(0, 9.0, 0)
		shrine.add_child(beam)

		var light := OmniLight3D.new()
		light.position = Vector3(0, 2.2, 0)
		light.light_color = Color(1.0, 0.72, 0.32)
		light.light_energy = 2.6
		light.omni_range = 13.0
		shrine.add_child(light)

		relics.append({
			"node": shrine,
			"pos": pos,
			"activated": false,
			"light": light,
			"crystal": crystal,
			"beam": beam,
		})

	# Escape Portal at center plaza
	portal_node = Node3D.new()
	portal_node.position = Vector3(0, 0, -2.5)
	add_child(portal_node)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.65
	tm.outer_radius = 2.15
	ring.mesh = tm
	ring.rotation_degrees.x = 90.0
	ring.position = Vector3(0, 2.2, 0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.25, 0.30, 0.38)
	rmat.emission_enabled = true
	rmat.emission = Color(0.18, 0.32, 0.45)
	rmat.emission_energy_multiplier = 0.8
	ring.material_override = rmat
	portal_node.add_child(ring)

	portal_beam = MeshInstance3D.new()
	var pbm := CylinderMesh.new()
	pbm.top_radius = 1.5
	pbm.bottom_radius = 1.5
	pbm.height = 24.0
	portal_beam.mesh = pbm
	var pbmat := StandardMaterial3D.new()
	pbmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pbmat.albedo_color = Color(0.25, 0.95, 1.0, 0.30)
	pbmat.emission_enabled = true
	pbmat.emission = Color(0.25, 0.95, 1.0)
	pbmat.emission_energy_multiplier = 3.0
	pbmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	portal_beam.material_override = pbmat
	portal_beam.position = Vector3(0, 12.0, 0)
	portal_beam.visible = false
	portal_node.add_child(portal_beam)

	portal_light = OmniLight3D.new()
	portal_light.position = Vector3(0, 2.3, 0)
	portal_light.light_color = Color(0.35, 0.85, 1.0)
	portal_light.light_energy = 1.4
	portal_light.omni_range = 14.0
	portal_node.add_child(portal_light)

	# Crow guidance arrow beam
	guide_beam = MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.18, 0.12, 3.0)
	guide_beam.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.35, 1.0, 0.85)
	gmat.emission_enabled = true
	gmat.emission = Color(0.35, 1.0, 0.85)
	gmat.emission_energy_multiplier = 3.0
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	guide_beam.material_override = gmat
	guide_beam.visible = false
	add_child(guide_beam)

func _build_crow_guide() -> void:
	crow_node = Node3D.new()
	crow_node.position = crow_pos
	add_child(crow_node)

	var crow_model := AssetHelper.load_normalized_glb("res://assets/characters/croww.glb", 0.72, -135.0)
	crow_node.add_child(crow_model)
	crow_anim = AssetHelper.find_anim_player(crow_model)
	AssetHelper.configure_loops(crow_anim, ["Idle", "Flight"])
	if crow_anim != null and crow_anim.has_animation("Idle"):
		crow_anim.play("Idle")

	var cl := OmniLight3D.new()
	cl.position = Vector3(0, 0.9, 0)
	cl.light_color = Color(0.55, 0.95, 1.0)
	cl.light_energy = 1.6
	cl.omni_range = 6.0
	crow_node.add_child(cl)

func _build_player() -> void:
	player = PlayerController.new()
	player.position = Vector3(0, 0.2, 5.5)
	add_child(player)

func _build_enemies() -> void:
	# 1. Mal0 — Fast stalker patrolling the relics, vulnerable to flashlight
	var mal0 := EnemyAI.new()
	add_child(mal0)
	mal0.setup(
		"Mal0", "mal0",
		["res://assets/characters/MalO.glb"],
		2.35,
		[Vector3(20, 0, 12), Vector3(-20, 0, 16), Vector3(-24, 0, -20), Vector3(22, 0, -22)],
		3.8, 7.1, 18.0, true, Color(1.0, 0.28, 0.22)
	)
	mal0.player_ref = player
	mal0.player_caught.connect(_on_player_caught)
	enemies.append(mal0)

	# 2. HellBull — Heavy guardian patrolling the northern sanctuary
	var bull := EnemyAI.new()
	add_child(bull)
	bull.setup(
		"HellBull", "hellbull",
		[
			"res://assets/characters/HellbullBodyMale.glb",
			"res://assets/characters/HellbullHead.glb",
			"res://assets/characters/HellbullHorns.glb",
			"res://assets/characters/HellbullCloth.glb",
			"res://assets/characters/HellbullBodyChains.glb",
		],
		2.85,
		[Vector3(-16, 0, -18), Vector3(14, 0, -18), Vector3(0, 0, -34)],
		2.6, 5.4, 14.5, false, Color(1.0, 0.45, 0.15)
	)
	bull.player_ref = player
	bull.player_caught.connect(_on_player_caught)
	enemies.append(bull)

	# 3. Spider — Lurker guarding the eastern ruins, vulnerable to flashlight
	var spider := EnemyAI.new()
	add_child(spider)
	spider.setup(
		"Aranha das Sombras", "spider",
		["res://assets/characters/SpiderArms.glb"],
		1.65,
		[Vector3(24, 0, -6), Vector3(28, 0, 14), Vector3(18, 0, 22)],
		3.1, 6.2, 13.0, true, Color(0.85, 0.30, 1.0)
	)
	spider.player_ref = player
	spider.player_caught.connect(_on_player_caught)
	enemies.append(spider)

func _build_menu_camera() -> void:
	menu_camera = Camera3D.new()
	menu_camera.fov = 65.0
	menu_camera.current = true
	add_child(menu_camera)

	cutscene_camera = Camera3D.new()
	cutscene_camera.fov = 56.0
	add_child(cutscene_camera)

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
		if enemies.size() > 0:
			_start_capture_cutscene(enemies[0])
	)
	hud.test_capture_alt_clicked.connect(func():
		_resume_game()
		if enemies.size() > 0:
			_start_capture_cutscene(enemies[0], 1)
	)
	hud.skip_cutscene_clicked.connect(_advance_cutscene_stage)

func _start_game() -> void:
	game_state = "PLAYING"
	menu_camera.current = false
	player.camera.current = true
	player.controls_enabled = true
	for e in enemies:
		e.active = true
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	hud.show_gameplay()
	hud.show_toast("Acenda as 5 Reliquias de Luz! Fale com o Corvo [E] se precisar de direcao.", 4.5)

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
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().reload_current_scene()

func _return_to_menu() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().reload_current_scene()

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

	# Align enemy and player at the exact same UE origin & armature orientation
	cutscene_center = Vector3(player.global_position.x, 0.0, player.global_position.z)
	var yaw := player.cam_yaw
	enemy.global_position = cutscene_center
	enemy.rotation = Vector3(0, yaw, 0)
	player.global_position = cutscene_center
	player.rotation = Vector3(0, yaw, 0)
	player.body_visual.rotation = Vector3.ZERO
	player.body_visual.scale = Vector3.ONE

	cutscene_stages.clear()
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
	if idx <= 1:
		player.set_capture_effects(0.0, 0.10 if idx == 0 else 0.25)
	elif idx == 2:
		player.set_capture_effects(0.45, 0.55)
	elif idx == 3:
		player.set_capture_effects(0.78, 0.82)
	else:
		player.set_capture_effects(1.0, 1.0)

	cutscene_particles.emitting = not is_final
	cutscene_splash_particles.emitting = (cutscene_stages.size() > 1 and idx >= 3)
	hud.show_cutscene("CAPTURA (%s) — Estagio %d/%d | [Espaco] Proximo | [A/D] Camera | [1-5] | [E] Sair" % [
		cutscene_enemy_name, idx + 1, cutscene_stages.size()
	])
	if idx == 0 or is_final:
		hud.trigger_capture_flash(Color(0.75, 0.18, 0.45), 0.25)
		if is_final:
			_play_sfx("res://assets/sounds/danger_pulse.wav", -4.0)

func _advance_cutscene_stage() -> void:
	if game_state != "CUTSCENE":
		return
	_play_cutscene_stage(cutscene_stage_idx + 1)

func _get_cutscene_focus_point() -> Vector3:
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
	if game_state != "CUTSCENE":
		return
	game_state = "ENDED"
	cutscene_light.visible = false
	cutscene_particles.emitting = false
	cutscene_splash_particles.emitting = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	hud.show_end(false, "%s te capturou na nevoa. Aperte R ou clique em Reiniciar Fase." % cutscene_enemy_name, elapsed_time)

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
			env.fog_density = 0.004 if bright_mode else 0.013
			env.tonemap_exposure = 1.22 + bonus_exp

func _activate_guide_beam() -> void:
	guide_timer = 7.0
	guide_beam.visible = true
	if crow_anim != null and crow_anim.has_animation("Warning"):
		crow_anim.play("Warning", 0.1)
	_play_sfx("res://assets/sounds/crow_call.wav", -4.0)
	hud.show_toast("O Corvo revelou a direcao da proxima Reliquia!", 3.0)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		if game_state == "PLAYING":
			_pause_game()
		elif game_state == "PAUSED":
			_resume_game()
	elif event.is_action_pressed("quick_restart"):
		if game_state == "PLAYING" or game_state == "ENDED" or game_state == "CUTSCENE":
			_restart_level()
	elif event.is_action_pressed("jump") and game_state == "CUTSCENE":
		_advance_cutscene_stage()
	elif event.is_action_pressed("interact") and game_state == "CUTSCENE":
		_finish_capture_cutscene()
	elif game_state == "CUTSCENE" and event is InputEventKey and event.pressed:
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
	# Animate crystals
	for r in relics:
		var cr: MeshInstance3D = r["crystal"]
		cr.rotate_y(delta * (2.5 if r["activated"] else 1.2))

	if game_state == "MENU":
		menu_orbit_angle += delta * 0.22
		menu_camera.position = Vector3(cos(menu_orbit_angle) * 16.0, 7.5, sin(menu_orbit_angle) * 16.0)
		menu_camera.look_at(Vector3(0, 1.8, -2.0))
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

	# Guide beam pointing to nearest unlit relic (or portal)
	if guide_timer > 0.0:
		guide_timer -= delta
		var target := _get_nearest_objective()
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

	# Crow interaction
	if ppos.distance_to(crow_pos) < 3.4:
		prompt = "[E] Falar com o Corvo Guia (revela proxima Reliquia)"
		if Input.is_action_just_pressed("interact"):
			_activate_guide_beam()

	# Relic interaction
	for r in relics:
		if not r["activated"] and ppos.distance_to(r["pos"]) < 3.4:
			prompt = "[E] Acender Reliquia de Luz"
			if Input.is_action_just_pressed("interact"):
				_activate_relic(r)
			break

	# Portal check
	if portal_active and ppos.distance_to(portal_node.global_position) < 3.0:
		game_state = "ENDED"
		player.controls_enabled = false
		for e in enemies:
			e.active = false
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		hud.show_end(true, "Voce acendeu todas as 5 Reliquias e escapou do Santuario da Nevoa!", elapsed_time)
		return

	# Danger level + heartbeat sound when chased
	var danger := 0
	for e in enemies:
		if e.state == "CHASE":
			danger = 2
			break
		elif ppos.distance_to(e.global_position) < 18.0:
			danger = max(danger, 1)

	if danger == 2:
		heartbeat_timer -= delta
		if heartbeat_timer <= 0.0:
			heartbeat_timer = 0.85
			if sfx_heartbeat != null and sfx_heartbeat.stream != null:
				sfx_heartbeat.play()
	else:
		heartbeat_timer = 0.1

	hud.update_hud(relics_activated, relics.size(), player.stamina, player.battery, danger, elapsed_time, prompt)

func _activate_relic(r: Dictionary) -> void:
	r["activated"] = true
	relics_activated += 1
	var cr: MeshInstance3D = r["crystal"]
	var mat := cr.material_override as StandardMaterial3D
	mat.albedo_color = Color(0.35, 0.95, 1.0)
	mat.emission = Color(0.35, 0.95, 1.0)
	mat.emission_energy_multiplier = 4.0

	var beam: MeshInstance3D = r["beam"]
	var bmat := beam.material_override as StandardMaterial3D
	bmat.albedo_color = Color(0.30, 0.95, 1.0, 0.32)
	bmat.emission = Color(0.30, 0.95, 1.0)

	var light: OmniLight3D = r["light"]
	light.light_color = Color(0.45, 0.95, 1.0)
	light.light_energy = 4.2
	light.omni_range = 20.0

	# Repel nearby enemies in a burst of light
	for e in enemies:
		if e.global_position.distance_to(r["pos"]) < 24.0:
			e.repel(6.0)

	# Brighten valley slightly with each relic
	world_env.environment.ambient_light_energy += 0.08

	if relics_activated >= relics.size():
		portal_active = true
		portal_beam.visible = true
		portal_light.light_energy = 5.5
		_play_sfx("res://assets/sounds/portal_open.wav", -2.0)
		hud.show_toast("TODAS AS 5 RELIQUIAS ACESAS! Corra para o Portal azul no centro!", 6.0)
	else:
		_play_sfx("res://assets/sounds/relic_activate.wav", -3.0)
		hud.show_toast("Reliquia %d / %d acesa! Os guardioes recuaram com a luz." % [relics_activated, relics.size()], 3.5)

func _get_nearest_objective() -> Vector3:
	if portal_active:
		return portal_node.global_position
	var best := Vector3.ZERO
	var best_d := 99999.0
	for r in relics:
		if not r["activated"]:
			var d := player.global_position.distance_to(r["pos"])
			if d < best_d:
				best_d = d
				best = r["pos"]
	return best
