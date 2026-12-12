class_name ForestMap
extends Node3D
# Animated enchanted-forest glade: swaying trees/flowers, fireflies, falling leaves, flickering campfire.

const CLEARING_CENTER := Vector3(0.0, 0.0, -6.0)
const FIRE_POS := Vector3(3.4, 0.0, -7.6)
const MAL0_POS := Vector3(0.6, 0.0, -9.0) # where Mal0 stands waiting
const MOO0_POS := Vector3(-13.0, 0.0, 3.5) # Moo0's own spot, west branch

var sway_items: Array = [] # {node, phase, amp, yaw, speed}
var fire_light: OmniLight3D
var fire_base_energy := 3.2
var spot_ring: MeshInstance3D
var spot_mat: StandardMaterial3D
var hell_ring: MeshInstance3D
var hell_mat: StandardMaterial3D
var leaves: CPUParticles3D
var night_sky_nodes: Array[Node3D] = []
var follow_target: Node3D
var t := 0.0
var _noise_seed := 0

func build(owner_gm: Node3D) -> void:
	owner_gm.add_child(self)
	_build_ground()
	_build_trees_and_props()
	_build_campfire()
	_build_mal0_spot()
	_build_moo0_spot()
	_build_path_lanterns()
	_build_sky_props()
	_build_fireflies()
	_build_leaves()

func _add_collider(pos: Vector3, size: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.position = pos
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	sb.add_child(cs)
	add_child(sb)

func _register_sway(n: Node3D, amp: float, yaw: float, speed: float = 1.0) -> void:
	sway_items.append({"node": n, "phase": randf() * TAU, "amp": amp, "yaw": yaw, "speed": speed})

func _build_ground() -> void:
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	add_child(ground)

	var g_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(140, 140)
	g_mesh.mesh = plane
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.02
	var ntex := NoiseTexture2D.new()
	ntex.noise = nz
	ntex.width = 256
	ntex.height = 256
	ntex.seamless = true
	var g_mat := StandardMaterial3D.new()
	g_mat.albedo_texture = ntex
	g_mat.albedo_color = Color(0.22, 0.44, 0.26)
	g_mat.uv1_scale = Vector3(18, 18, 1)
	g_mat.roughness = 0.95
	g_mesh.material_override = g_mat
	ground.add_child(g_mesh)

	var g_col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(140, 1.0, 140)
	g_col.shape = box
	g_col.position = Vector3(0, -0.5, 0)
	ground.add_child(g_col)

	# Dirt clearing around the fire
	var clear := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 8.5
	cyl.bottom_radius = 8.8
	cyl.height = 0.04
	clear.mesh = cyl
	var c_mat := StandardMaterial3D.new()
	c_mat.albedo_color = Color(0.32, 0.24, 0.15)
	c_mat.roughness = 0.97
	clear.material_override = c_mat
	clear.position = CLEARING_CENTER + Vector3(1.0, 0.02, -1.0)
	add_child(clear)

	# Winding dirt path from the start to the clearing
	for i in range(9):
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.6, 0.03, 3.2)
		seg.mesh = bm
		seg.material_override = c_mat
		var z := 9.5 - float(i) * 2.0
		seg.position = Vector3(sin(float(i) * 0.7) * 1.4, 0.018, z)
		seg.rotation.y = cos(float(i) * 0.7) * 0.35
		add_child(seg)

func _build_trees_and_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var tree_paths := [
		"res://assets/env/SpruceTree2.glb",
		"res://assets/env/SpruceTree3.glb",
		"res://assets/env/Tree1.glb",
		"res://assets/env/TreeBasic.glb",
	]

	# Outer ring
	for i in range(32):
		var ang := (TAU / 32.0) * i + rng.randf_range(-0.05, 0.05)
		var dist := rng.randf_range(42.0, 56.0)
		var pos := Vector3(cos(ang) * dist, 0, sin(ang) * dist)
		var yaw := rng.randf_range(0.0, TAU)
		var tr := AssetHelper.load_normalized_glb(tree_paths[i % tree_paths.size()], rng.randf_range(10.0, 14.5), 0.0)
		tr.position = pos
		tr.rotation.y = yaw
		add_child(tr)
		_register_sway(tr, 0.010, yaw, 0.7)

	# Inner scattered trees (keep the path and clearing open)
	var placed := 0
	var guard := 0
	while placed < 34 and guard < 400:
		guard += 1
		var ang2 := rng.randf_range(0.0, TAU)
		var dist2 := rng.randf_range(11.0, 42.0)
		var p := Vector3(cos(ang2) * dist2, 0, sin(ang2) * dist2)
		if Vector2(p.x, p.z).distance_to(Vector2(CLEARING_CENTER.x, CLEARING_CENTER.z)) < 11.5:
			continue
		if abs(p.x) < 4.0 and p.z > -4.0 and p.z < 14.0:
			continue
		if p.distance_to(MOO0_POS) < 8.5:
			continue
		if p.z > 1.0 and p.z < 6.5 and p.x < 1.0 and p.x > -16.0:
			continue
		var yaw2 := rng.randf_range(0.0, TAU)
		var h := rng.randf_range(7.5, 12.0)
		var t2 := AssetHelper.load_normalized_glb(tree_paths[placed % tree_paths.size()], h, 0.0)
		t2.position = p
		t2.rotation.y = yaw2
		add_child(t2)
		_register_sway(t2, 0.012, yaw2, rng.randf_range(0.6, 1.0))
		_add_collider(p + Vector3(0, 1.5, 0), Vector3(0.9, 3.0, 0.9))
		placed += 1

	# Bushes, flowers, saplings, rocks, logs
	var small := [
		["res://assets/env/Bush.glb", 1.3, 0.05],
		["res://assets/env/FoliageFlower.glb", 0.55, 0.09],
		["res://assets/env/SmolSapling.glb", 1.0, 0.07],
		["res://assets/env/Rock2.glb", 1.4, 0.0],
		["res://assets/env/Rock3.glb", 1.1, 0.0],
		["res://assets/env/TreeLog.glb", 1.0, 0.0],
	]
	for i in range(72):
		var ang3 := rng.randf_range(0.0, TAU)
		var dist3 := rng.randf_range(6.0, 44.0)
		var sp := Vector3(cos(ang3) * dist3, 0, sin(ang3) * dist3)
		if abs(sp.x) < 1.6 and sp.z > -4.0 and sp.z < 13.0:
			continue
		if sp.distance_to(FIRE_POS) < 2.2 or sp.distance_to(CLEARING_CENTER) < 1.8 or sp.distance_to(MAL0_POS) < 2.4 or sp.distance_to(MOO0_POS) < 2.8:
			continue
		var d: Array = small[i % small.size()]
		var yaw3 := rng.randf_range(0.0, TAU)
		var obj := AssetHelper.load_normalized_glb(d[0], float(d[1]) * rng.randf_range(0.8, 1.3), 0.0)
		obj.position = sp
		obj.rotation.y = yaw3
		add_child(obj)
		if float(d[2]) > 0.0:
			_register_sway(obj, float(d[2]), yaw3, rng.randf_range(1.2, 2.0))

func _build_campfire() -> void:
	var fire := Node3D.new()
	fire.position = FIRE_POS
	add_child(fire)

	for i in range(5):
		var rock := AssetHelper.load_normalized_glb("res://assets/env/Rock2.glb", 0.45, i * 72.0)
		var a := (TAU / 5.0) * i
		rock.position = Vector3(cos(a) * 0.9, 0, sin(a) * 0.9)
		fire.add_child(rock)
	for i in range(3):
		var log := AssetHelper.load_normalized_glb("res://assets/env/TreeLog.glb", 0.4, i * 60.0 + 20.0)
		log.position = Vector3(0, 0.05, 0)
		fire.add_child(log)

	# Seat logs around the fire
	var seat := AssetHelper.load_normalized_glb("res://assets/env/TreeLog.glb", 0.6, 70.0)
	seat.position = FIRE_POS + Vector3(-2.6, 0, 1.4)
	add_child(seat)

	var flame := CPUParticles3D.new()
	flame.amount = 46
	flame.lifetime = 0.95
	flame.position = Vector3(0, 0.25, 0)
	flame.direction = Vector3(0, 1, 0)
	flame.spread = 14.0
	flame.initial_velocity_min = 0.9
	flame.initial_velocity_max = 1.8
	flame.gravity = Vector3(0, 0.6, 0)
	flame.scale_amount_min = 0.5
	flame.scale_amount_max = 1.1
	var fm := QuadMesh.new()
	fm.size = Vector2(0.55, 0.55)
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fmat.particles_anim_h_frames = 1
	fmat.particles_anim_v_frames = 1
	fmat.vertex_color_use_as_albedo = true
	fmat.albedo_texture = _soft_dot_texture()
	fm.material = fmat
	flame.mesh = fm
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1.0, 0.95, 0.55, 0.9), Color(1.0, 0.55, 0.15, 0.6), Color(0.7, 0.15, 0.05, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	flame.color_ramp = g
	fire.add_child(flame)

	var sparks := CPUParticles3D.new()
	sparks.amount = 16
	sparks.lifetime = 2.2
	sparks.position = Vector3(0, 0.4, 0)
	sparks.direction = Vector3(0, 1, 0)
	sparks.spread = 30.0
	sparks.initial_velocity_min = 1.2
	sparks.initial_velocity_max = 2.6
	sparks.gravity = Vector3(0, -0.4, 0)
	var sm := QuadMesh.new()
	sm.size = Vector2(0.05, 0.05)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(1.0, 0.7, 0.25)
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.material = smat
	sparks.mesh = sm
	fire.add_child(sparks)

	fire_light = OmniLight3D.new()
	fire_light.position = Vector3(0, 1.0, 0)
	fire_light.light_color = Color(1.0, 0.62, 0.28)
	fire_light.light_energy = fire_base_energy
	fire_light.omni_range = 13.0
	fire_light.shadow_enabled = true
	fire.add_child(fire_light)

func _build_mal0_spot() -> void:
	# Soft glowing ring on the ground marking where Mal0 waits,
	# so the player reads the spot as "go talk to her here".
	spot_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.45
	tm.outer_radius = 1.62
	tm.rings = 48
	tm.ring_segments = 8
	spot_ring.mesh = tm
	# TorusMesh already lies flat (XZ plane), like a ring on the ground.
	spot_ring.position = MAL0_POS + Vector3(0, 0.06, 0)
	spot_mat = StandardMaterial3D.new()
	spot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spot_mat.albedo_color = Color(1.0, 0.45, 0.60, 0.55)
	spot_mat.emission_enabled = true
	spot_mat.emission = Color(1.0, 0.40, 0.55)
	spot_mat.emission_energy_multiplier = 1.8
	spot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spot_ring.material_override = spot_mat
	add_child(spot_ring)

	# A few glowing mushrooms around her spot.
	for i in range(7):
		var a := (TAU / 7.0) * i + 0.4
		var shroom := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.11
		sm.height = 0.16
		shroom.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.55, 0.95, 0.85)
		m.emission_enabled = true
		m.emission = Color(0.35, 0.95, 0.80)
		m.emission_energy_multiplier = 2.2
		shroom.material_override = m
		shroom.position = MAL0_POS + Vector3(cos(a) * 1.9, 0.08, sin(a) * 1.9)
		add_child(shroom)

func _make_spot_ring(pos: Vector3, col: Color) -> Array:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.55
	tm.outer_radius = 1.72
	tm.rings = 48
	tm.ring_segments = 8
	ring.mesh = tm
	ring.position = pos + Vector3(0, 0.06, 0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(col.r, col.g, col.b, 0.55)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.8
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	add_child(ring)
	return [ring, mat]

func _build_moo0_spot() -> void:
	# Moo0's corner: amber ring, dirt patch, lanterns, logs and rocks,
	# at the end of a branch path heading west from the main trail.
	var dirt := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 5.2
	cyl.bottom_radius = 5.5
	cyl.height = 0.04
	dirt.mesh = cyl
	var d_mat := StandardMaterial3D.new()
	d_mat.albedo_color = Color(0.32, 0.24, 0.15)
	d_mat.roughness = 0.97
	dirt.material_override = d_mat
	dirt.position = MOO0_POS + Vector3(0, 0.02, 0)
	add_child(dirt)

	# Branch path from the main trail to her spot.
	var path_mat := StandardMaterial3D.new()
	path_mat.albedo_color = Color(0.32, 0.24, 0.15)
	path_mat.roughness = 0.97
	for i in range(7):
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.8, 0.03, 2.4)
		seg.mesh = bm
		seg.material_override = path_mat
		var fx := -1.5 - float(i) * 1.75
		seg.position = Vector3(fx, 0.018, 3.8 + sin(float(i) * 0.8) * 0.5)
		seg.rotation.y = cos(float(i) * 0.8) * 0.22
		add_child(seg)

	var made := _make_spot_ring(MOO0_POS, Color(1.0, 0.62, 0.25))
	hell_ring = made[0]
	hell_mat = made[1]

	for i in range(7):
		var a := (TAU / 7.0) * i + 0.2
		var shroom := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.12
		sm.height = 0.17
		shroom.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.72, 0.35)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.60, 0.22)
		m.emission_energy_multiplier = 2.2
		shroom.material_override = m
		shroom.position = MOO0_POS + Vector3(cos(a) * 2.05, 0.08, sin(a) * 2.05)
		add_child(shroom)

	# Seat logs and rocks around her.
	var seat := AssetHelper.load_normalized_glb("res://assets/env/TreeLog.glb", 0.65, 25.0)
	seat.position = MOO0_POS + Vector3(2.9, 0, 1.6)
	add_child(seat)
	for i in range(4):
		var a2 := (TAU / 4.0) * i + 0.7
		var rock := AssetHelper.load_normalized_glb("res://assets/env/Rock3.glb", 0.9, i * 80.0)
		rock.position = MOO0_POS + Vector3(cos(a2) * 3.6, 0, sin(a2) * 3.6)
		add_child(rock)

	_add_lantern(MOO0_POS + Vector3(2.4, 0, -2.2), true)
	_add_lantern(MOO0_POS + Vector3(-2.6, 0, 2.0), false)

func _add_lantern(pos: Vector3, with_light: bool) -> void:
	var lantern := AssetHelper.load_normalized_glb("res://assets/env/Lantern.glb", 1.55, randf() * 360.0)
	lantern.position = pos
	add_child(lantern)
	if with_light:
		var light := OmniLight3D.new()
		light.position = pos + Vector3(0, 1.35, 0)
		light.light_color = Color(1.0, 0.68, 0.34)
		light.light_energy = 1.7
		light.omni_range = 8.5
		add_child(light)

func _build_path_lanterns() -> void:
	_add_lantern(Vector3(2.0, 0, 8.0), true)
	_add_lantern(Vector3(-2.1, 0, 2.5), false)
	_add_lantern(Vector3(2.0, 0, -2.5), true)
	_add_lantern(Vector3(-6.0, 0, 5.6), false)

func _build_sky_props() -> void:
	# Big pale moon with a soft halo, plus a field of stars.
	var moon := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 3.2
	sm.height = 6.4
	moon.mesh = sm
	var m_mat := StandardMaterial3D.new()
	m_mat.albedo_color = Color(0.92, 0.95, 1.0)
	m_mat.emission_enabled = true
	m_mat.emission = Color(0.85, 0.90, 1.0)
	m_mat.emission_energy_multiplier = 1.6
	m_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_mat.disable_fog = true
	moon.material_override = m_mat
	moon.position = Vector3(-42, 36, -62)
	add_child(moon)
	night_sky_nodes.append(moon)

	var halo := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(20, 20)
	halo.mesh = qm
	var h_mat := StandardMaterial3D.new()
	h_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	h_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	h_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	h_mat.albedo_texture = _soft_dot_texture()
	h_mat.albedo_color = Color(0.65, 0.75, 1.0, 0.35)
	h_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	h_mat.disable_fog = true
	qm.material = h_mat
	halo.position = moon.position
	add_child(halo)
	night_sky_nodes.append(halo)

	var stars := CPUParticles3D.new()
	stars.amount = 240
	stars.lifetime = 12.0
	stars.position = Vector3(0, 42, -10)
	stars.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	stars.emission_box_extents = Vector3(70, 6, 70)
	stars.direction = Vector3(0, 1, 0)
	stars.spread = 0.0
	stars.initial_velocity_min = 0.0
	stars.initial_velocity_max = 0.0
	stars.gravity = Vector3.ZERO
	stars.scale_amount_min = 0.5
	stars.scale_amount_max = 1.3
	var stm := QuadMesh.new()
	stm.size = Vector2(0.22, 0.22)
	var st_mat := StandardMaterial3D.new()
	st_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	st_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	st_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	st_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	st_mat.vertex_color_use_as_albedo = true
	st_mat.albedo_texture = _soft_dot_texture()
	st_mat.disable_fog = true
	stm.material = st_mat
	stars.mesh = stm
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	stars.color_ramp = g
	add_child(stars)
	night_sky_nodes.append(stars)

func set_daylight(is_day: bool) -> void:
	for n in night_sky_nodes:
		if is_instance_valid(n):
			n.visible = not is_day

func _soft_dot_texture() -> ImageTexture:
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var nx := float(x) / (sz - 1) * 2.0 - 1.0
			var ny := float(y) / (sz - 1) * 2.0 - 1.0
			var d := sqrt(nx * nx + ny * ny)
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)

func _build_fireflies() -> void:
	var ff := CPUParticles3D.new()
	ff.amount = 90
	ff.lifetime = 7.0
	ff.position = Vector3(0, 1.6, -2.0)
	ff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ff.emission_box_extents = Vector3(34, 1.8, 34)
	ff.direction = Vector3(0, 0.2, 0)
	ff.spread = 180.0
	ff.initial_velocity_min = 0.15
	ff.initial_velocity_max = 0.5
	ff.gravity = Vector3.ZERO
	ff.scale_amount_min = 0.6
	ff.scale_amount_max = 1.4
	var m := QuadMesh.new()
	m.size = Vector2(0.12, 0.12)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.particles_anim_h_frames = 1
	mat.particles_anim_v_frames = 1
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _soft_dot_texture()
	m.material = mat
	ff.mesh = m
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.9, 1.0, 0.4, 0.0), Color(0.95, 1.0, 0.5, 1.0), Color(0.9, 1.0, 0.4, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	ff.color_ramp = g
	add_child(ff)

func _build_leaves() -> void:
	leaves = CPUParticles3D.new()
	leaves.amount = 42
	leaves.lifetime = 10.0
	leaves.position = Vector3(0, 12.0, 0)
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaves.emission_box_extents = Vector3(22, 0.5, 22)
	leaves.direction = Vector3(0.3, -1, 0.1)
	leaves.spread = 25.0
	leaves.initial_velocity_min = 0.2
	leaves.initial_velocity_max = 0.7
	leaves.gravity = Vector3(0.25, -0.9, 0.1)
	leaves.angle_min = 0.0
	leaves.angle_max = 360.0
	leaves.angular_velocity_min = -90.0
	leaves.angular_velocity_max = 90.0
	leaves.scale_amount_min = 0.7
	leaves.scale_amount_max = 1.5
	var m := QuadMesh.new()
	m.size = Vector2(0.16, 0.11)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.particles_anim_h_frames = 1
	mat.particles_anim_v_frames = 1
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material = mat
	leaves.mesh = m
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.85, 0.55, 0.15), Color(0.65, 0.75, 0.2), Color(0.8, 0.35, 0.1)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	leaves.color_ramp = g
	add_child(leaves)

func _process(delta: float) -> void:
	t += delta
	for it in sway_items:
		var n: Node3D = it["node"]
		var a: float = it["amp"]
		var ph: float = it["phase"]
		var sp: float = it["speed"]
		n.rotation = Vector3(
			sin(t * 0.9 * sp + ph) * a,
			float(it["yaw"]),
			cos(t * 0.7 * sp + ph * 1.3) * a
		)
	if fire_light != null:
		fire_light.light_energy = fire_base_energy + sin(t * 17.0) * 0.35 + sin(t * 9.3 + 1.7) * 0.28 + randf_range(-0.12, 0.12)
	if spot_ring != null and spot_mat != null:
		var pulse := 0.5 + 0.5 * sin(t * 2.4)
		var s := 1.0 + pulse * 0.05
		spot_ring.scale = Vector3(s, 1.0, s)
		spot_mat.albedo_color.a = 0.38 + pulse * 0.30
		spot_mat.emission_energy_multiplier = 1.4 + pulse * 1.1
	if hell_ring != null and hell_mat != null:
		var pulse2 := 0.5 + 0.5 * sin(t * 2.1 + 1.4)
		var s2 := 1.0 + pulse2 * 0.05
		hell_ring.scale = Vector3(s2, 1.0, s2)
		hell_mat.albedo_color.a = 0.38 + pulse2 * 0.30
		hell_mat.emission_energy_multiplier = 1.4 + pulse2 * 1.1
	if leaves != null and follow_target != null:
		leaves.global_position = follow_target.global_position + Vector3(0, 12.0, 0)
