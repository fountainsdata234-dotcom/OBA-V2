extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player_controller.gd")
const HUD_SCRIPT = preload("res://scripts/mobile_hud.gd")

const WORLD_SIZE := 420.0
const TERRAIN_CELLS := 280
const TERRAIN_MATERIAL := Color(0.32, 0.36, 0.29)
const ROAD_MATERIAL := Color(0.12, 0.15, 0.17)
const DARK_METAL := Color(0.055, 0.085, 0.12)
const METAL := Color(0.16, 0.23, 0.27)
const CYAN := Color(0.04, 0.68, 0.78)
const WARM_LIGHT := Color(1.0, 0.43, 0.16)

const SIDE_OFFSETS: Array[float] = [-1.0, 1.0]
const WINDOW_X_OFFSETS: Array[float] = [-6.4, 6.4]
const WINDOW_Z_OFFSETS: Array[float] = [-3.7, 2.2]
const LIGHT_X_OFFSETS: Array[float] = [-5.5, 5.5]
const TOWER_BELT_LEVELS: Array[float] = [0.24, 0.52, 0.80]
const SETTLEMENT_PADS: Array[Vector3] = [
	Vector3(18.0, 0.0, 96.0), Vector3(-92.0, 0.0, 24.0),
	Vector3(150.0, 0.0, 112.0), Vector3(-168.0, 0.0, 72.0),
	Vector3(164.0, 0.0, -24.0), Vector3(-94.0, 0.0, -14.0),
	Vector3(76.0, 0.0, -184.0), Vector3(-18.0, 0.0, 154.0)
]
const WRECK_PADS: Array[Vector3] = [
	Vector3(132.0, 0.0, 28.0), Vector3(-132.0, 0.0, 18.0),
	Vector3(28.0, 0.0, 174.0), Vector3(-174.0, 0.0, -4.0)
]

var rng := RandomNumberGenerator.new()
var patrol_drones: Array[Node3D] = []
var patrol_centers: Array[Vector3] = []
var patrol_phases: Array[float] = []
var patrol_rotors: Array[Array] = []
var drone_clock := 0.0
var cloud_nodes: Array[Node3D] = []
var cloud_speeds: Array[float] = []
var bird_groups: Array[Node3D] = []
var bird_wings: Array[Array] = []
var bird_clock := 0.0
var shield_meshes: Array[MeshInstance3D] = []
var shield_materials: Array[StandardMaterial3D] = []
var animated_fans: Array[Node3D] = []
var flying_asset_nodes: Array[Node3D] = []
var flying_asset_origins: Array[Vector3] = []
var helicopter_main_rotors: Array[Node3D] = []
var helicopter_tail_rotors: Array[Node3D] = []
var imported_environment_model_count := 0

func _ready() -> void:
	rng.seed = 240517
	_setup_environment()
	_create_open_terrain()
	_create_road_network()
	_create_landmarks()
	_create_major_sci_fi_complex()
	_scatter_world_details()
	# Imported meshes replace the earlier primitive drone and settlement placeholders.
	_create_imported_environment_assets()
	_create_helicopter_landing_pads()
	print("OBA V2 — imported environment model instances: %d" % imported_environment_model_count)
	# Imported generators and turrets now provide the industrial machinery.
	_create_shield_fields()
	_create_grass_fields()
	_create_cloud_layers()
	_create_bird_flocks()
	_spawn_player()
	_spawn_hud()
	print("OBA V2 — open-world frontier loaded.")



func _process(delta: float) -> void:
	drone_clock += delta
	bird_clock += delta
	for i in range(cloud_nodes.size()):
		var cloud := cloud_nodes[i]
		cloud.position.x += cloud_speeds[i] * delta
		if cloud.position.x > 260.0:
			cloud.position.x = -260.0
	for i in range(bird_groups.size()):
		var flock := bird_groups[i]
		var phase := bird_clock * 0.34 + float(i) * 1.7
		flock.position.x += cos(phase) * delta * 2.2
		flock.position.z += sin(phase) * delta * 2.2
		for wing_pair in bird_wings[i]:
			var wings := wing_pair as Array
			var flap := sin(bird_clock * 7.0 + float(i)) * 0.42
			(wings[0] as Node3D).rotation.z = flap
			(wings[1] as Node3D).rotation.z = -flap
	for i in range(shield_materials.size()):
		var pulse := 0.5 + 0.5 * sin(drone_clock * 1.3 + float(i))
		var material := shield_materials[i]
		material.albedo_color.a = 0.075 + pulse * 0.045
		material.emission_energy_multiplier = 0.55 + pulse * 0.55
	for fan in animated_fans:
		fan.rotation.y += delta * 1.8
	for rotor in helicopter_main_rotors:
		rotor.rotation.y += delta * 28.0
	for rotor in helicopter_tail_rotors:
		rotor.rotation.x += delta * 24.0
	for i in range(flying_asset_nodes.size()):
		var craft := flying_asset_nodes[i]
		var origin := flying_asset_origins[i]
		craft.position.y = origin.y + sin(drone_clock * 1.1 + float(i)) * 1.15
		craft.rotation.y += delta * 0.035
	for i in range(patrol_drones.size()):
		var drone: Node3D = patrol_drones[i]
		var center: Vector3 = patrol_centers[i]
		var phase: float = patrol_phases[i]
		var angle: float = drone_clock * 0.22 + phase
		drone.position = Vector3(
			center.x + cos(angle) * 18.0,
			center.y + sin(drone_clock * 1.4 + phase) * 1.1,
			center.z + sin(angle) * 18.0
		)
		drone.rotation.y = -angle
		for rotor in patrol_rotors[i]:
			var rotor_node := rotor as Node3D
			rotor_node.rotation.y += delta * 24.0

func _setup_environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.025, 0.075, 0.15)
	sky_material.sky_horizon_color = Color(0.48, 0.59, 0.66)
	sky_material.ground_bottom_color = Color(0.12, 0.16, 0.15)
	sky_material.ground_horizon_color = Color(0.35, 0.43, 0.40)
	sky.sky_material = sky_material
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.78, 0.80)
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.22, 0.34, 0.46)
	env.fog_density = 0.0014
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -32, 0)
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.light_energy = 1.25
	sun.shadow_enabled = false
	add_child(sun)

func _raw_terrain_height(x: float, z: float) -> float:
	var broad := sin(x * 0.014) * 3.2 + cos(z * 0.016) * 2.7
	var rolling := sin((x + z * 0.7) * 0.027) * 1.15 + cos((x - z) * 0.023) * 0.9
	var detail := sin((x + z) * 0.071) * 0.22 + cos((x - z) * 0.063) * 0.18
	var hill_a := 13.0 * exp(-((x - 128.0) * (x - 128.0) + (z - 62.0) * (z - 62.0)) / 2500.0)
	var hill_b := 10.0 * exp(-((x + 118.0) * (x + 118.0) + (z + 34.0) * (z + 34.0)) / 2100.0)
	var hill_c := 15.0 * exp(-((x - 42.0) * (x - 42.0) + (z + 158.0) * (z + 158.0)) / 2900.0)
	var spawn_distance := Vector2(x, z - 12.0).length()
	var spawn_flatten: float = clampf(spawn_distance / 15.0, 0.0, 1.0)
	return (broad + rolling + detail + hill_a + hill_b + hill_c) * spawn_flatten

func _terrain_height(x: float, z: float) -> float:
	var height := _raw_terrain_height(x, z)
	# Level engineered construction pads into the terrain instead of balancing
	# structures on a single sampled point. Smooth edges preserve natural slopes.
	height = _blend_flat_site(height, x, z, 30.0, -30.0, 19.0, _raw_terrain_height(30.0, -30.0))
	height = _blend_flat_site(height, x, z, -48.0, -72.0, 32.0, _raw_terrain_height(-48.0, -72.0))
	height = _blend_flat_site(height, x, z, 58.0, 54.0, 32.0, _raw_terrain_height(58.0, 54.0))
	height = _blend_flat_site(height, x, z, -145.0, -142.0, 58.0, _raw_terrain_height(-145.0, -142.0))
	height = _blend_flat_site(height, x, z, 112.0, -132.0, 39.0, _raw_terrain_height(112.0, -132.0))
	height = _blend_flat_site(height, x, z, 30.0, -30.0, 66.0, _raw_terrain_height(30.0, -30.0))
	height = _blend_flat_site(height, x, z, 30.0, -86.0, 22.0, _raw_terrain_height(30.0, -86.0))
	height = _blend_flat_site(height, x, z, -132.0, 88.0, 21.0, _raw_terrain_height(-132.0, 88.0))
	height = _blend_flat_site(height, x, z, 138.0, 132.0, 22.0, _raw_terrain_height(138.0, 132.0))
	height = _blend_flat_site(height, x, z, 166.0, -96.0, 21.0, _raw_terrain_height(166.0, -96.0))
	height = _blend_flat_site(height, x, z, -165.0, -170.0, 32.0, _raw_terrain_height(-165.0, -170.0))
	height = _blend_flat_site(height, x, z, -118.0, -170.0, 34.0, _raw_terrain_height(-118.0, -170.0))
	height = _blend_flat_site(height, x, z, -145.0, -108.0, 32.0, _raw_terrain_height(-145.0, -108.0))
	height = _blend_flat_site(height, x, z, 105.0, 50.0, 34.0, _raw_terrain_height(105.0, 50.0))
	height = _blend_flat_site(height, x, z, -90.0, 145.0, 34.0, _raw_terrain_height(-90.0, 145.0))
	height = _blend_flat_site(height, x, z, -70.0, 112.0, 34.0, _raw_terrain_height(-70.0, 112.0))
	height = _blend_flat_site(height, x, z, 145.0, -110.0, 30.0, _raw_terrain_height(145.0, -110.0))
	height = _blend_flat_site(height, x, z, -190.0, 0.0, 20.0, _raw_terrain_height(-190.0, 0.0))
	height = _blend_flat_site(height, x, z, 165.0, 75.0, 30.0, _raw_terrain_height(165.0, 75.0))
	height = _blend_flat_site(height, x, z, -160.0, 145.0, 64.0, _raw_terrain_height(-160.0, 145.0))
	height = _blend_flat_site(height, x, z, 80.0, 155.0, 24.0, _raw_terrain_height(80.0, 155.0))
	height = _blend_flat_site(height, x, z, 136.0, 30.0, 9.0, _raw_terrain_height(136.0, 30.0))
	height = _blend_flat_site(height, x, z, -138.0, 20.0, 9.0, _raw_terrain_height(-138.0, 20.0))
	height = _blend_flat_site(height, x, z, 92.0, 112.0, 10.0, _raw_terrain_height(92.0, 112.0))
	for site in SETTLEMENT_PADS:
		height = _blend_flat_site(height, x, z, site.x, site.z, 15.0, _raw_terrain_height(site.x, site.z))
	for site in WRECK_PADS:
		height = _blend_flat_site(height, x, z, site.x, site.z, 11.0, _raw_terrain_height(site.x, site.z))
	return height

func _blend_flat_site(height: float, x: float, z: float, center_x: float, center_z: float, radius: float, target_y: float) -> float:
	var distance := Vector2(x - center_x, z - center_z).length()
	if distance >= radius:
		return height
	var inner_radius := radius * 0.72
	var t: float = clampf((distance - inner_radius) / (radius - inner_radius), 0.0, 1.0)
	var blend: float = t * t * (3.0 - 2.0 * t)
	return lerpf(target_y, height, blend)

func _terrain_color(height: float, x: float, z: float) -> Color:
	var variation := sin(x * 0.11 + z * 0.07) * 0.035 + cos(z * 0.13 - x * 0.04) * 0.025
	var slope_tint := clampf(abs(height) / 18.0, 0.0, 0.12)
	var base := Color(0.34, 0.39, 0.29)
	if _is_dry_zone(x, z):
		base = Color(0.48, 0.39, 0.25)
	elif _is_grass_zone(x, z):
		base = Color(0.25, 0.36, 0.22)
	if height > 7.0 and not _is_dry_zone(x, z):
		base = Color(0.39, 0.37, 0.31)
	elif height < -2.0:
		base = Color(0.28, 0.33, 0.27)
	return Color(
		clampf(base.r + variation + slope_tint, 0.0, 1.0),
		clampf(base.g + variation * 0.7, 0.0, 1.0),
		clampf(base.b + variation * 0.45, 0.0, 1.0)
	)

func _create_open_terrain() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := WORLD_SIZE * 0.5
	var step := WORLD_SIZE / float(TERRAIN_CELLS)

	for z_index in range(TERRAIN_CELLS):
		for x_index in range(TERRAIN_CELLS):
			var x0 := -half + float(x_index) * step
			var x1 := x0 + step
			var z0 := -half + float(z_index) * step
			var z1 := z0 + step
			var ha := _terrain_height(x0, z0)
			var hb := _terrain_height(x0, z1)
			var hc := _terrain_height(x1, z0)
			var hd := _terrain_height(x1, z1)
			var a := Vector3(x0, ha, z0)
			var b := Vector3(x0, hb, z1)
			var c := Vector3(x1, hc, z0)
			var d := Vector3(x1, hd, z1)
			surface.set_color(_terrain_color(ha, x0, z0))
			surface.add_vertex(a)
			surface.set_color(_terrain_color(hb, x0, z1))
			surface.add_vertex(b)
			surface.set_color(_terrain_color(hc, x1, z0))
			surface.add_vertex(c)
			surface.set_color(_terrain_color(hc, x1, z0))
			surface.add_vertex(c)
			surface.set_color(_terrain_color(hb, x0, z1))
			surface.add_vertex(b)
			surface.set_color(_terrain_color(hd, x1, z1))
			surface.add_vertex(d)

	# Weld duplicated triangle vertices before generating normals. This removes
	# visible hard triangle seams and gives the landscape a continuous surface.
	surface.index()
	surface.generate_normals()
	var terrain_mesh := surface.commit()
	var terrain := MeshInstance3D.new()
	terrain.name = "OpenWorldTerrain"
	terrain.mesh = terrain_mesh
	var terrain_material := StandardMaterial3D.new()
	# Vertex colours already contain the complete terrain palette. Multiplying
	# them by the old dark albedo made the surface muddy and under-lit.
	terrain_material.albedo_color = Color.WHITE
	terrain_material.roughness = 1.0
	terrain_material.vertex_color_use_as_albedo = true
	terrain_material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	terrain_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	terrain_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	terrain.material_override = terrain_material
	add_child(terrain)

	# Use a heightmap collider for the walkable landscape. A concave trimesh
	# made from thousands of independent triangles was the regression from the
	# earlier working arena floor: it could leave CharacterBody movement trapped
	# against triangle seams on some physics configurations.
	var terrain_body := StaticBody3D.new()
	terrain_body.name = "TerrainCollision"
	terrain_body.collision_layer = 1
	terrain_body.collision_mask = 1
	var heightmap := HeightMapShape3D.new()
	heightmap.map_width = TERRAIN_CELLS + 1
	heightmap.map_depth = TERRAIN_CELLS + 1
	var height_samples := PackedFloat32Array()
	height_samples.resize((TERRAIN_CELLS + 1) * (TERRAIN_CELLS + 1))
	for z_index in range(TERRAIN_CELLS + 1):
		for x_index in range(TERRAIN_CELLS + 1):
			var sample_x := -half + float(x_index) * step
			var sample_z := -half + float(z_index) * step
			height_samples[z_index * (TERRAIN_CELLS + 1) + x_index] = _terrain_height(sample_x, sample_z) / step
	heightmap.map_data = height_samples
	var terrain_collision := CollisionShape3D.new()
	terrain_collision.shape = heightmap
	# GodotPhysics3D does not support non-uniformly scaled heightmaps.
	# Keep X/Y/Z scale uniform and pre-scale the height samples above.
	# The old (step, 1, step) scale made the visible ground and collider disagree.
	terrain_body.scale = Vector3(step, step, step)
	terrain_body.add_child(terrain_collision)
	add_child(terrain_body)

	# A solid sub-base closes the terrain underside and acts as a final safety
	# catch beneath the heightfield. Its top remains below the lowest terrain
	# sample, so it never replaces or flattens the walkable landscape.
	var terrain_subbase := StaticBody3D.new()
	terrain_subbase.name = "TerrainSolidSubbase"
	terrain_subbase.collision_layer = 1
	terrain_subbase.collision_mask = 1
	terrain_subbase.position = Vector3(0.0, -11.0, 0.0)
	var subbase_mesh := MeshInstance3D.new()
	var subbase_box := BoxMesh.new()
	subbase_box.size = Vector3(WORLD_SIZE + 2000.0, 1.0, WORLD_SIZE + 2000.0)
	subbase_mesh.mesh = subbase_box
	subbase_mesh.material_override = _material(Color(0.16, 0.19, 0.17), 1.0, 0.0)
	terrain_subbase.add_child(subbase_mesh)
	var subbase_collision := CollisionShape3D.new()
	var subbase_shape := BoxShape3D.new()
	subbase_shape.size = subbase_box.size
	subbase_collision.shape = subbase_shape
	terrain_subbase.add_child(subbase_collision)
	add_child(terrain_subbase)

	# Keep the playable area inside the finite heightfield. These invisible
	# collision-only walls stop the player at the terrain edge without adding
	# visible perimeter walls to the world.
	var boundary_height := 80.0
	var boundary_thickness := 2.0
	var boundary_y := 0.0
	var boundary_offset := half - boundary_thickness * 0.5
	_add_world_boundary_wall(
		Vector3(-boundary_offset, boundary_y, 0.0),
		Vector3(boundary_thickness, boundary_height, WORLD_SIZE)
	)
	_add_world_boundary_wall(
		Vector3(boundary_offset, boundary_y, 0.0),
		Vector3(boundary_thickness, boundary_height, WORLD_SIZE)
	)
	_add_world_boundary_wall(
		Vector3(0.0, boundary_y, -boundary_offset),
		Vector3(WORLD_SIZE, boundary_height, boundary_thickness)
	)
	_add_world_boundary_wall(
		Vector3(0.0, boundary_y, boundary_offset),
		Vector3(WORLD_SIZE, boundary_height, boundary_thickness)
	)


func _add_world_boundary_wall(wall_position: Vector3, wall_size: Vector3) -> void:
	var wall_body := StaticBody3D.new()
	wall_body.name = "WorldBoundaryCollision"
	wall_body.collision_layer = 1
	wall_body.collision_mask = 1
	wall_body.position = wall_position
	var wall_collision := CollisionShape3D.new()
	var wall_shape := BoxShape3D.new()
	wall_shape.size = wall_size
	wall_collision.shape = wall_shape
	wall_body.add_child(wall_collision)
	add_child(wall_body)


func _terrain_surface_height(x: float, z: float) -> float:
	# Sample the exact triangle interpolation used by OpenWorldTerrain. Road
	# ribbons therefore sit on the rendered surface rather than sampling the
	# smoother analytic height function and slipping below the mesh between cells.
	var half := WORLD_SIZE * 0.5
	var step := WORLD_SIZE / float(TERRAIN_CELLS)
	var gx := clampf((x + half) / step, 0.0, float(TERRAIN_CELLS) - 0.0001)
	var gz := clampf((z + half) / step, 0.0, float(TERRAIN_CELLS) - 0.0001)
	var ix := int(floor(gx))
	var iz := int(floor(gz))
	var u := gx - float(ix)
	var v := gz - float(iz)
	var x0 := -half + float(ix) * step
	var z0 := -half + float(iz) * step
	var ha := _terrain_height(x0, z0)
	var hb := _terrain_height(x0, z0 + step)
	var hc := _terrain_height(x0 + step, z0)
	var hd := _terrain_height(x0 + step, z0 + step)
	if u + v <= 1.0:
		return ha * (1.0 - u - v) + hb * v + hc * u
	return hc * (1.0 - v) + hb * (1.0 - u) + hd * (u + v - 1.0)


func _create_road_network() -> void:
	_add_road(Vector3(0, 0, -65), Vector3(17.0, 0.12, 310.0))
	_add_road(Vector3(-72, 0, -18), Vector3(150.0, 0.12, 14.0))
	_add_road(Vector3(72, 0, 68), Vector3(130.0, 0.12, 12.0))
	_add_road(Vector3(0, 0, 75), Vector3(12.0, 0.12, 110.0))
	_add_road(Vector3(15.0, 0.0, -65.0), Vector3(30.0, 0.12, 12.0))
	_add_road(Vector3(30.0, 0.0, -76.0), Vector3(12.0, 0.12, 22.0))

func _add_road(center: Vector3, dimensions: Vector3) -> void:
	# Asphalt is tessellated both along and across the road so every vertex
	# follows the heightfield. This prevents the road from cutting through
	# slopes or hovering above them as one broad flat strip.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var is_vertical := dimensions.x < dimensions.z
	var length := dimensions.z if is_vertical else dimensions.x
	var width := dimensions.x if is_vertical else dimensions.z
	var segments := maxi(2, int(ceil(length / 1.5)))
	var across_segments := maxi(2, int(ceil(width / 1.5)))
	for i in range(segments):
		var t0 := float(i) / float(segments)
		var t1 := float(i + 1) / float(segments)
		for j in range(across_segments):
			var side0 := -width * 0.5 + float(j) * width / float(across_segments)
			var side1 := -width * 0.5 + float(j + 1) * width / float(across_segments)
			var a: Vector3
			var b: Vector3
			var c: Vector3
			var d: Vector3
			if is_vertical:
				var z0 := center.z - length * 0.5 + t0 * length
				var z1 := center.z - length * 0.5 + t1 * length
				var x0 := center.x + side0
				var x1 := center.x + side1
				a = Vector3(x0, _terrain_surface_height(x0, z0) + 0.035, z0)
				b = Vector3(x0, _terrain_surface_height(x0, z1) + 0.035, z1)
				c = Vector3(x1, _terrain_surface_height(x1, z0) + 0.035, z0)
				d = Vector3(x1, _terrain_surface_height(x1, z1) + 0.035, z1)
			else:
				var x0 := center.x - length * 0.5 + t0 * length
				var x1 := center.x - length * 0.5 + t1 * length
				var z0 := center.z + side0
				var z1 := center.z + side1
				a = Vector3(x0, _terrain_surface_height(x0, z0) + 0.035, z0)
				b = Vector3(x0, _terrain_surface_height(x0, z1) + 0.035, z1)
				c = Vector3(x1, _terrain_surface_height(x1, z0) + 0.035, z0)
				d = Vector3(x1, _terrain_surface_height(x1, z1) + 0.035, z1)
			surface.add_vertex(a)
			surface.add_vertex(b)
			surface.add_vertex(c)
			surface.add_vertex(c)
			surface.add_vertex(b)
			surface.add_vertex(d)
	surface.generate_normals()
	var road_instance := MeshInstance3D.new()
	road_instance.name = "TerrainConformingCoalAsphalt"
	road_instance.mesh = surface.commit()
	road_instance.material_override = _material(Color(0.025, 0.032, 0.038), 0.88, 0.02)
	add_child(road_instance)
	_create_road_surface_details(center, dimensions, is_vertical, length, width)

func _create_landmarks() -> void:
	_create_pyramid(Vector3(112, 0, -132), 36.0, 32.0)


func _create_explorable_building(origin: Vector3) -> void:
	# First fully walkable structure: a compact frontier command post.
	var ground_y := _terrain_height(origin.x, origin.z)
	var center := Vector3(origin.x, ground_y, origin.z)
	var width := 18.0
	var depth := 14.0
	var wall_height := 8.0
	var wall_y := wall_height * 0.5

	# Foundation and a continuous interior floor.
	_add_box(center + Vector3(0, 0.16, 0), Vector3(width + 1.2, 0.32, depth + 1.2), DARK_METAL, true)
	_add_box(center + Vector3(0, 0.36, 0), Vector3(width, 0.24, depth), METAL, true)

	# Front wall is split around a wide, unobstructed doorway.
	_add_box(center + Vector3(-5.4, wall_y, -depth * 0.5), Vector3(7.2, wall_height, 0.5), DARK_METAL, true)
	_add_box(center + Vector3(5.4, wall_y, -depth * 0.5), Vector3(7.2, wall_height, 0.5), DARK_METAL, true)
	_add_box(center + Vector3(0, 7.0, -depth * 0.5), Vector3(3.6, 2.0, 0.5), DARK_METAL, true)

	# Rear and side walls enclose the interior while retaining a clear entrance.
	_add_box(center + Vector3(0, wall_y, depth * 0.5), Vector3(width, wall_height, 0.5), DARK_METAL, true)
	_add_box(center + Vector3(-width * 0.5, wall_y, 0), Vector3(0.5, wall_height, depth), DARK_METAL, true)
	_add_box(center + Vector3(width * 0.5, wall_y, 0), Vector3(0.5, wall_height, depth), DARK_METAL, true)

	# Roof keeps the building visually complete; its underside is lit.
	_add_box(center + Vector3(0, wall_height + 0.25, 0), Vector3(width + 0.4, 0.5, depth + 0.4), DARK_METAL, true)

	# Reinforced doorway frame and a shallow approach step.
	_add_box(center + Vector3(-1.95, 2.15, -depth * 0.5 - 0.12), Vector3(0.34, 4.3, 0.55), METAL, true)
	_add_box(center + Vector3(1.95, 2.15, -depth * 0.5 - 0.12), Vector3(0.34, 4.3, 0.55), METAL, true)
	_add_box(center + Vector3(0, 4.35, -depth * 0.5 - 0.12), Vector3(4.2, 0.34, 0.55), METAL, true)
	_add_box(center + Vector3(0, 0.28, -depth * 0.5 - 1.1), Vector3(4.2, 0.36, 2.2), METAL, true)

	# Glowing front windows and side-facing light strips.
	for window_x in WINDOW_X_OFFSETS:
		_add_emissive_panel(center + Vector3(window_x, 4.9, -depth * 0.5 - 0.27), Vector3(1.8, 2.0, 0.08), Color(0.08, 0.48, 0.66), Color(0.02, 0.32, 0.58))
	for side in SIDE_OFFSETS:
		for window_z in WINDOW_Z_OFFSETS:
			_add_emissive_panel(center + Vector3(side * (width * 0.5 + 0.27), 4.8, window_z), Vector3(0.08, 1.9, 2.1), Color(0.08, 0.48, 0.66), Color(0.02, 0.32, 0.58))

	# Interior console, ceiling strips and low-cost baked-looking point lights.
	_add_box(center + Vector3(0, 1.15, 4.3), Vector3(5.4, 1.5, 1.0), METAL, true)
	_add_emissive_panel(center + Vector3(0, 2.05, 3.75), Vector3(3.8, 0.72, 0.08), CYAN, Color(0.02, 0.38, 0.58))
	for light_x in LIGHT_X_OFFSETS:
		var ceiling_light := OmniLight3D.new()
		ceiling_light.position = center + Vector3(light_x, 6.7, 0.0)
		ceiling_light.light_color = Color(0.18, 0.68, 1.0)
		ceiling_light.light_energy = 1.1
		ceiling_light.omni_range = 13.0
		ceiling_light.shadow_enabled = false
		add_child(ceiling_light)

	_add_emissive_panel(center + Vector3(0, 7.0, -depth * 0.5 - 0.31), Vector3(5.0, 0.18, 0.08), WARM_LIGHT, Color(0.55, 0.12, 0.025))

	# Exterior structural ribs, layered roof parapet and a proper entrance canopy.
	for side in SIDE_OFFSETS:
		_add_box(center + Vector3(side * 8.55, 4.05, -7.28), Vector3(0.42, 8.1, 0.72), METAL, true)
		_add_box(center + Vector3(side * 8.55, 4.05, 7.28), Vector3(0.42, 8.1, 0.72), METAL, true)
		_add_box(center + Vector3(side * 9.05, 4.1, 0.0), Vector3(0.72, 8.2, 0.72), METAL, true)
		_add_box(center + Vector3(side * 9.35, 8.25, 0.0), Vector3(0.92, 0.22, 14.8), CYAN, false)
	_add_box(center + Vector3(0, 8.48, 0), Vector3(19.2, 0.34, 15.2), METAL, true)
	_add_box(center + Vector3(0, 8.72, -7.35), Vector3(19.2, 0.18, 0.38), CYAN, false)
	_add_box(center + Vector3(0, 8.72, 7.35), Vector3(19.2, 0.18, 0.38), CYAN, false)

	# Deep entrance canopy with illuminated underside and a readable threshold.
	_add_box(center + Vector3(0, 5.35, -8.15), Vector3(7.4, 0.42, 2.4), DARK_METAL, true)
	_add_emissive_panel(center + Vector3(0, 5.11, -8.18), Vector3(5.8, 0.08, 1.55), CYAN, Color(0.02, 0.34, 0.62))
	_add_box(center + Vector3(0, 0.52, -7.9), Vector3(5.2, 0.18, 1.1), METAL, true)

	# Proper framed front glazing: mullions, lintels and sills add depth.
	for window_x in WINDOW_X_OFFSETS:
		_add_box(center + Vector3(window_x - 1.0, 4.9, -7.34), Vector3(0.12, 2.35, 0.18), METAL, false)
		_add_box(center + Vector3(window_x + 1.0, 4.9, -7.34), Vector3(0.12, 2.35, 0.18), METAL, false)
		_add_box(center + Vector3(window_x, 6.08, -7.34), Vector3(2.12, 0.14, 0.18), METAL, false)
		_add_box(center + Vector3(window_x, 3.72, -7.34), Vector3(2.12, 0.14, 0.18), METAL, false)
		_add_box(center + Vector3(window_x, 4.9, -7.37), Vector3(0.08, 2.0, 0.12), METAL, false)

	# Roof equipment, ventilation housings and a compact communications mast.
	for vent_x in [-5.8, 5.8]:
		_add_box(center + Vector3(vent_x, 8.98, 2.8), Vector3(2.6, 0.72, 2.0), DARK_METAL, true)
		for vent_slot in range(4):
			_add_box(center + Vector3(vent_x, 9.12 + float(vent_slot) * 0.13, 1.82), Vector3(2.15, 0.045, 0.08), METAL, false)
	var mast := MeshInstance3D.new()
	var mast_mesh := CylinderMesh.new()
	mast_mesh.top_radius = 0.035
	mast_mesh.bottom_radius = 0.07
	mast_mesh.height = 3.0
	mast.mesh = mast_mesh
	mast.position = center + Vector3(0, 10.2, 4.8)
	mast.material_override = _material(CYAN, 0.3, 0.5)
	add_child(mast)
	_add_emissive_panel(center + Vector3(0, 11.55, 4.8), Vector3(0.32, 0.16, 0.32), WARM_LIGHT, Color(0.6, 0.12, 0.02))



func _add_emissive_panel(pos: Vector3, dimensions: Vector3, color: Color, glow: Color) -> void:
	var holder := _add_box(pos, dimensions, color, false)
	var panel_mesh := holder.get_child(0) as MeshInstance3D
	var panel_material := _material(color, 0.3, 0.25)
	panel_material.emission_enabled = true
	panel_material.emission = glow
	panel_mesh.material_override = panel_material

func _create_outpost(origin: Vector3) -> void:
	var base_y := _terrain_height(origin.x, origin.z)
	_add_box(Vector3(origin.x, base_y + 0.25, origin.z), Vector3(34, 0.5, 26), DARK_METAL, true)
	for side in [-1.0, 1.0]:
		_add_box(Vector3(origin.x + side * 14.0, base_y + 4.0, origin.z - 7.0), Vector3(2.0, 8.0, 2.0), METAL, true)
		_add_box(Vector3(origin.x + side * 14.0, base_y + 8.2, origin.z - 7.0), Vector3(3.0, 0.25, 3.0), CYAN, false)
	_add_box(Vector3(origin.x, base_y + 3.0, origin.z - 9.0), Vector3(18, 6, 1.0), DARK_METAL, true)
	_add_box(Vector3(origin.x, base_y + 6.2, origin.z - 9.0), Vector3(12, 0.18, 0.2), WARM_LIGHT, false)
	_add_box(Vector3(origin.x, base_y + 1.5, origin.z + 8.0), Vector3(10, 3, 5), METAL, true)

func _create_pyramid(origin: Vector3, width: float, height: float) -> void:
	var base_y := _terrain_height(origin.x, origin.z)
	var pyramid_body := StaticBody3D.new()
	pyramid_body.name = "PyramidLandmark"
	pyramid_body.position = Vector3(origin.x, base_y + height * 0.5, origin.z)
	var pyramid := MeshInstance3D.new()
	var pyramid_mesh := CylinderMesh.new()
	pyramid_mesh.top_radius = 0.12
	pyramid_mesh.bottom_radius = width * 0.68
	pyramid_mesh.height = height
	pyramid_mesh.radial_segments = 4
	pyramid.mesh = pyramid_mesh
	pyramid.rotation.y = deg_to_rad(45.0)
	pyramid.material_override = _material(Color(0.38, 0.34, 0.25), 0.88, 0.16)
	pyramid_body.add_child(pyramid)
	# Use the same four-sided mesh for the collision hull. A cylinder collider
	# made the pyramid physically wider than its visible sloping faces.
	var pyramid_collision := CollisionShape3D.new()
	pyramid_collision.shape = pyramid_mesh.create_convex_shape(true, false)
	pyramid_collision.rotation.y = deg_to_rad(45.0)
	pyramid_body.add_child(pyramid_collision)
	add_child(pyramid_body)
	_add_box(Vector3(origin.x, base_y + 0.25, origin.z), Vector3(width + 5.0, 0.5, width + 5.0), DARK_METAL, true)
	_add_box(Vector3(origin.x, base_y + 2.0, origin.z - width * 0.5), Vector3(7.0, 4.0, 0.35), CYAN, true)

func _create_city_silhouette(origin: Vector3) -> void:
	# A compact, layered skyline district with a central megatower.
	# The whole district sits on the flattened city construction pad.
	var positions: Array[float] = [-30.0, -10.0, 10.0, 30.0]
	for z_offset in positions:
		for x_offset in positions:
			if absf(x_offset) == 10.0 and absf(z_offset) == 10.0:
				continue
			var tower_x: float = origin.x + x_offset
			var tower_z: float = origin.z + z_offset
			var height := rng.randf_range(22.0, 43.0)
			var width := rng.randf_range(8.0, 10.5)
			var depth := rng.randf_range(8.0, 10.5)
			var accent := CYAN if rng.randf() > 0.32 else WARM_LIGHT
			_create_city_tower(Vector3(tower_x, 0.0, tower_z), width, depth, height, accent, false)

	_create_city_tower(origin, 15.0, 15.0, 64.0, Color(0.08, 0.82, 1.0), true)

	# Raised transit links visually connect the inner blocks above street level.
	var bridge_y := _terrain_height(origin.x, origin.z) + 17.0
	for side in [-1.0, 1.0]:
		_add_box(
			Vector3(origin.x, bridge_y, origin.z + side * 30.0),
			Vector3(20.0, 1.0, 2.2),
			DARK_METAL,
			true
		)
		_add_emissive_panel(
			Vector3(origin.x, bridge_y + 0.56, origin.z + side * 30.0),
			Vector3(18.0, 0.08, 1.5),
			CYAN,
			Color(0.02, 0.38, 0.72)
		)


func _create_city_tower(center: Vector3, width: float, depth: float, height: float, accent: Color, landmark: bool) -> void:
	var ground_y := _terrain_height(center.x, center.z)
	var base_y := ground_y + 0.84
	var building_position := Vector3(center.x, base_y + height * 0.5, center.z)
	var body_color := Color(0.045, 0.085, 0.12) if landmark else Color(0.075, 0.12, 0.16)

	# Heavy foundation and solid tower core.
	_add_box(Vector3(center.x, ground_y + 0.42, center.z), Vector3(width + 2.4, 0.84, depth + 2.4), DARK_METAL, true)
	var body := _add_box(building_position, Vector3(width, height, depth), body_color, true)
	var body_mesh := body.get_child(0) as MeshInstance3D
	body_mesh.material_override = _material(body_color, 0.72, 0.48)

	# Reinforced lower podium and three architectural belt lines.
	_add_box(Vector3(center.x, base_y + 1.0, center.z), Vector3(width + 0.8, 0.35, depth + 0.8), METAL, false)
	for level in TOWER_BELT_LEVELS:
		var band_y: float = base_y + height * level
		_add_emissive_panel(Vector3(center.x, band_y, center.z - depth * 0.5 - 0.07), Vector3(width * 0.92, 0.16, 0.12), accent, accent * 0.52)
		_add_emissive_panel(Vector3(center.x, band_y, center.z + depth * 0.5 + 0.07), Vector3(width * 0.92, 0.16, 0.12), accent, accent * 0.52)
		_add_emissive_panel(Vector3(center.x - width * 0.5 - 0.07, band_y, center.z), Vector3(0.12, 0.16, depth * 0.92), accent, accent * 0.52)
		_add_emissive_panel(Vector3(center.x + width * 0.5 + 0.07, band_y, center.z), Vector3(0.12, 0.16, depth * 0.92), accent, accent * 0.52)

	# Continuous illuminated window bands on all four facades.
	var floors := clampi(int(height / 4.3), 4, 12)
	for floor_index in range(1, floors):
		var window_y := base_y + float(floor_index) * (height / float(floors))
		var window_color := Color(0.08, 0.56, 0.78) if floor_index % 3 != 0 else Color(0.92, 0.42, 0.18)
		var window_glow := Color(0.025, 0.30, 0.58) if floor_index % 3 != 0 else Color(0.52, 0.12, 0.025)
		_add_emissive_panel(Vector3(center.x, window_y, center.z - depth * 0.5 - 0.065), Vector3(width * 0.70, 0.78, 0.10), window_color, window_glow)
		_add_emissive_panel(Vector3(center.x, window_y, center.z + depth * 0.5 + 0.065), Vector3(width * 0.70, 0.78, 0.10), window_color, window_glow)
		_add_emissive_panel(Vector3(center.x - width * 0.5 - 0.065, window_y, center.z), Vector3(0.10, 0.78, depth * 0.70), window_color, window_glow)
		_add_emissive_panel(Vector3(center.x + width * 0.5 + 0.065, window_y, center.z), Vector3(0.10, 0.78, depth * 0.70), window_color, window_glow)

	# Tall corner light rails create a recognizable silhouette at distance.
	for x_side in SIDE_OFFSETS:
		for z_side in SIDE_OFFSETS:
			_add_emissive_panel(
				Vector3(center.x + x_side * (width * 0.5 + 0.045), base_y + height * 0.5, center.z + z_side * (depth * 0.5 + 0.045)),
				Vector3(0.13, height * 0.82, 0.13),
				accent,
				accent * 0.48
			)

	# Distinct rooftop crown and antenna.
	var crown_height := 2.4 if landmark else 1.5
	_add_box(Vector3(center.x, base_y + height + crown_height * 0.5, center.z), Vector3(width * 0.64, crown_height, depth * 0.64), METAL, true)
	var antenna := MeshInstance3D.new()
	var antenna_mesh := CylinderMesh.new()
	antenna_mesh.top_radius = 0.045
	antenna_mesh.bottom_radius = 0.11
	antenna_mesh.height = 4.0 if landmark else 2.2
	antenna.mesh = antenna_mesh
	antenna.position = Vector3(center.x, base_y + height + crown_height + antenna_mesh.height * 0.5, center.z)
	antenna.material_override = _material(accent, 0.3, 0.55)
	add_child(antenna)
	_add_emissive_panel(
		Vector3(center.x, antenna.position.y + antenna_mesh.height * 0.42, center.z),
		Vector3(0.48, 0.18, 0.48),
		accent,
		accent * 0.65
	)

func _add_building_windows(center: Vector3, width: float, height: float) -> void:
	var floors := int(height / 4.2)
	var columns := 2
	for floor_index in range(1, floors + 1):
		for column in range(columns):
			var x_offset := (float(column) - 0.5) * width * 0.42
			var y_offset := -height * 0.5 + float(floor_index) * 3.6
			var pane := _add_box(center + Vector3(x_offset, y_offset, -width * 0.405), Vector3(width * 0.25, 1.45, 0.10), Color(0.10, 0.72, 0.86), false)
			# Emissive window panels remain visible on low-end mobile hardware.
			var pane_mesh := pane.get_child(0) as MeshInstance3D
			var pane_material := _material(Color(0.12, 0.66, 0.82), 0.28, 0.35)
			pane_material.emission_enabled = true
			pane_material.emission = Color(0.04, 0.35, 0.55)
			pane_mesh.material_override = pane_material
	for side in [-1.0, 1.0]:
		var lamp := OmniLight3D.new()
		lamp.position = center + Vector3(side * width * 0.36, height * 0.42, -width * 0.5)
		lamp.light_color = Color(0.10, 0.62, 1.0)
		lamp.light_energy = 0.7
		lamp.omni_range = 12.0
		lamp.shadow_enabled = false
		add_child(lamp)

func _scatter_world_details() -> void:
	# Rocks are generated as irregular low-poly meshes. Their convex physics
	# hull is derived from the exact same mesh, and the lowest mesh vertex is
	# used to place each rock against the sampled terrain surface.
	for i in range(115):
		var x := rng.randf_range(-185.0, 185.0)
		var z := rng.randf_range(-185.0, 185.0)
		if Vector2(x, z).length() < 27.0:
			continue
		if absf(x) < 10.0 and absf(z + 65.0) < 18.0:
			continue
		var rock_height := rng.randf_range(1.0, 4.2)
		var dimensions := Vector3(rock_height * 1.55, rock_height * 0.82, rock_height * 1.25)
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = 12
		sphere.rings = 8
		var arrays: Array = sphere.get_mesh_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors := PackedColorArray()
		for vertex_index in range(vertices.size()):
			var vertex: Vector3 = vertices[vertex_index]
			# A deterministic directional distortion creates broken rock planes
			# without cracks between duplicate seam vertices.
			var facet_noise := 1.0 + 0.095 * sin(vertex.x * 19.7 + vertex.y * 31.1 + vertex.z * 13.3)
			vertex = Vector3(
				vertex.x * dimensions.x * facet_noise,
				vertex.y * dimensions.y * facet_noise,
				vertex.z * dimensions.z * facet_noise
			)
			vertices[vertex_index] = vertex
			var shade := 0.88 + 0.12 * sin(float(vertex_index) * 2.17)
			colors.append(Color(shade, shade * 0.99, shade * 0.94, 1.0))
		arrays[Mesh.ARRAY_VERTEX] = vertices

		# Rebuild the distorted surface and recalculate its normals so the rock
		# facets catch light correctly instead of retaining sphere normals.
		var rock_surface := SurfaceTool.new()
		rock_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rock_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if rock_indices.is_empty():
			for vertex_index in range(vertices.size()):
				rock_surface.set_color(colors[vertex_index])
				rock_surface.add_vertex(vertices[vertex_index])
		else:
			for vertex_index in rock_indices:
				rock_surface.set_color(colors[vertex_index])
				rock_surface.add_vertex(vertices[vertex_index])
		rock_surface.generate_normals()
		var rock_mesh := rock_surface.commit()

		var rock_yaw := rng.randf_range(0.0, TAU)
		var contact_y := -INF
		for vertex in vertices:
			var rotated_x := vertex.x * cos(rock_yaw) + vertex.z * sin(rock_yaw)
			var rotated_z := -vertex.x * sin(rock_yaw) + vertex.z * cos(rock_yaw)
			contact_y = maxf(contact_y, _terrain_height(x + rotated_x, z + rotated_z) - vertex.y)

		# A terrain-conforming soil/stone transition hides the hard seam at the
		# base. The rock itself is embedded slightly into the sampled ground.
		_create_rock_ground_blend(x, z, dimensions)
		var rock_body := StaticBody3D.new()
		rock_body.name = "GroundedRock"
		rock_body.collision_layer = 1
		rock_body.collision_mask = 1
		rock_body.position = Vector3(x, contact_y - 0.18, z)
		rock_body.rotation.y = rock_yaw

		var rock := MeshInstance3D.new()
		rock.mesh = rock_mesh
		# Natural dark basalt/stone palette; the previous near-white albedo
		# washed out the vertex shading and made every rock look chalk-white.
		var rock_material := _material(Color(0.30, 0.32, 0.30), 0.98, 0.0)
		rock_material.vertex_color_use_as_albedo = true
		rock.material_override = rock_material
		rock_body.add_child(rock)

		var rock_collision := CollisionShape3D.new()
		rock_collision.shape = rock_mesh.create_convex_shape(true, false)
		rock_body.add_child(rock_collision)
		add_child(rock_body)

	for i in range(34):
		var x := rng.randf_range(-175.0, 175.0)
		var z := rng.randf_range(-175.0, 175.0)
		if Vector2(x, z).length() < 35.0:
			continue
		_create_sci_fi_beacon(Vector3(x, _terrain_height(x, z), z))


func _create_rock_ground_blend(x: float, z: float, dimensions: Vector3) -> void:
	# Three terrain-following rings create a soft geological transition around
	# each rock instead of a floating mesh with a sharp contact edge.
	var rings := [0.70, 0.92, 1.16]
	var ring_colors := [
		Color(0.19, 0.18, 0.15, 1.0),
		Color(0.25, 0.24, 0.19, 1.0),
		Color(0.34, 0.38, 0.29, 1.0)
	]
	var segments := 20
	var patch := MeshInstance3D.new()
	patch.name = "RockGroundBlend"
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring_index in range(rings.size() - 1):
		for segment in range(segments):
			var a0 := TAU * float(segment) / float(segments)
			var a1 := TAU * float(segment + 1) / float(segments)
			var inner_r: float = float(rings[ring_index])
			var outer_r: float = float(rings[ring_index + 1])
			var points := [
				Vector2(cos(a0) * dimensions.x * inner_r, sin(a0) * dimensions.z * inner_r),
				Vector2(cos(a1) * dimensions.x * inner_r, sin(a1) * dimensions.z * inner_r),
				Vector2(cos(a0) * dimensions.x * outer_r, sin(a0) * dimensions.z * outer_r),
				Vector2(cos(a1) * dimensions.x * outer_r, sin(a1) * dimensions.z * outer_r)
			]
			var local_points: Array[Vector3] = []
			for point in points:
				local_points.append(Vector3(point.x, _terrain_height(x + point.x, z + point.y) + 0.025, point.y))
			var inner_color: Color = ring_colors[ring_index]
			var outer_color: Color = ring_colors[ring_index + 1]
			surface.set_color(inner_color)
			surface.add_vertex(local_points[0])
			surface.set_color(inner_color)
			surface.add_vertex(local_points[1])
			surface.set_color(outer_color)
			surface.add_vertex(local_points[2])
			surface.set_color(outer_color)
			surface.add_vertex(local_points[2])
			surface.set_color(inner_color)
			surface.add_vertex(local_points[1])
			surface.set_color(outer_color)
			surface.add_vertex(local_points[3])
	surface.generate_normals()
	patch.mesh = surface.commit()
	var blend_material := StandardMaterial3D.new()
	blend_material.albedo_color = Color.WHITE
	blend_material.vertex_color_use_as_albedo = true
	blend_material.roughness = 1.0
	blend_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	patch.material_override = blend_material
	patch.position = Vector3(x, 0.0, z)
	add_child(patch)

func _create_sci_fi_beacon(origin: Vector3) -> void:
	var beacon := StaticBody3D.new()
	beacon.name = "GroundedBeacon"
	beacon.position = origin + Vector3(0, 1.3, 0)
	var stem := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.12
	cylinder.bottom_radius = 0.2
	cylinder.height = 2.6
	stem.mesh = cylinder
	stem.material_override = _material(DARK_METAL, 0.55, 0.5)
	beacon.add_child(stem)
	var beacon_collision := CollisionShape3D.new()
	var beacon_shape := CylinderShape3D.new()
	beacon_shape.height = 2.6
	beacon_shape.radius = 0.2
	beacon_collision.shape = beacon_shape
	beacon.add_child(beacon_collision)
	add_child(beacon)
	_add_box(origin + Vector3(0, 2.5, 0), Vector3(0.55, 0.16, 0.55), CYAN, true)



func _create_patrol_drones() -> void:
	_create_patrol_drone(Vector3(-48.0, 18.0, -72.0), 0.3)
	_create_patrol_drone(Vector3(58.0, 23.0, 54.0), 2.4)


func _create_patrol_drone(center: Vector3, phase: float) -> void:
	var drone := AnimatableBody3D.new()
	drone.name = "PatrolDrone"
	drone.collision_layer = 1
	drone.collision_mask = 1
	var drone_collision := CollisionShape3D.new()
	var drone_shape := SphereShape3D.new()
	drone_shape.radius = 0.82
	drone_collision.shape = drone_shape
	drone.add_child(drone_collision)
	add_child(drone)
	var body := MeshInstance3D.new()
	var body_mesh := SphereMesh.new()
	body_mesh.radius = 0.62
	body_mesh.height = 0.52
	body.mesh = body_mesh
	body.material_override = _material(DARK_METAL, 0.34, 0.72)
	drone.add_child(body)

	var sensor := MeshInstance3D.new()
	var sensor_mesh := SphereMesh.new()
	sensor_mesh.radius = 0.22
	sensor_mesh.height = 0.22
	sensor.mesh = sensor_mesh
	sensor.position = Vector3(0, -0.08, -0.48)
	var sensor_material := _material(CYAN, 0.22, 0.35)
	sensor_material.emission_enabled = true
	sensor_material.emission = Color(0.02, 0.45, 0.8)
	sensor.material_override = sensor_material
	drone.add_child(sensor)

	var rotors: Array = []
	for x_side in SIDE_OFFSETS:
		for z_side in SIDE_OFFSETS:
			var arm := MeshInstance3D.new()
			var arm_mesh := BoxMesh.new()
			arm_mesh.size = Vector3(1.25, 0.12, 0.16)
			arm.mesh = arm_mesh
			arm.position = Vector3(x_side * 0.62, 0.0, z_side * 0.62)
			arm.rotation.y = atan2(z_side, x_side)
			arm.material_override = _material(METAL, 0.42, 0.6)
			drone.add_child(arm)

			var rotor := Node3D.new()
			rotor.position = Vector3(x_side * 1.08, 0.08, z_side * 1.08)
			drone.add_child(rotor)
			var hub := MeshInstance3D.new()
			var hub_mesh := CylinderMesh.new()
			hub_mesh.top_radius = 0.12
			hub_mesh.bottom_radius = 0.12
			hub_mesh.height = 0.16
			hub.mesh = hub_mesh
			hub.material_override = _material(CYAN, 0.28, 0.55)
			rotor.add_child(hub)
			for blade_angle in [0.0, PI * 0.5]:
				var blade := MeshInstance3D.new()
				var blade_mesh := BoxMesh.new()
				blade_mesh.size = Vector3(0.9, 0.035, 0.12)
				blade.mesh = blade_mesh
				blade.rotation.y = blade_angle
				blade.position.y = 0.1
				blade.material_override = _material(METAL, 0.35, 0.65)
				rotor.add_child(blade)
			rotors.append(rotor)

	patrol_drones.append(drone)
	patrol_centers.append(center)
	patrol_phases.append(phase)
	patrol_rotors.append(rotors)

func _spawn_player() -> void:
	var player := CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PLAYER_SCRIPT)
	add_child(player)
	player.position = Vector3(0, _terrain_height(0.0, 12.0) + 0.12, 12)

func _spawn_hud() -> void:
	# The touch overlay belongs only on Android. On desktop it would cover the
	# viewport and intercept mouse input used for camera capture/testing.
	if OS.get_name() != "Android":
		return
	var hud := Control.new()
	hud.name = "MobileHUD"
	hud.set_script(HUD_SCRIPT)
	get_tree().root.add_child.call_deferred(hud)

func _add_box(pos: Vector3, dimensions: Vector3, color: Color, with_collision: bool = false) -> Node3D:
	var holder: Node3D
	if with_collision:
		holder = StaticBody3D.new()
	else:
		holder = Node3D.new()
	holder.position = pos
	# Keep the visual mesh at child index 0 for every box, regardless of
	# whether the object also has a physics collider. Several callers style
	# this mesh after creation using get_child(0).
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	mesh.mesh = box
	mesh.material_override = _material(color, 0.68, 0.18)
	holder.add_child(mesh)
	if with_collision:
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = dimensions
		collision.shape = shape
		holder.add_child(collision)
	add_child(holder)
	imported_environment_model_count += 1
	return holder

func _material(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _is_dry_zone(x: float, z: float) -> bool:
	return Vector2(x - 112.0, z - 88.0).length() < 48.0 or Vector2(x + 112.0, z - 92.0).length() < 34.0 or Vector2(x - 160.0, z + 65.0).length() < 30.0


func _is_grass_zone(x: float, z: float) -> bool:
	return Vector2(x + 96.0, z - 34.0).length() < 43.0 or Vector2(x - 84.0, z - 118.0).length() < 36.0 or Vector2(x - 158.0, z - 12.0).length() < 28.0


func _create_road_surface_details(center: Vector3, dimensions: Vector3, is_vertical: bool, length: float, width: float) -> void:
	# Continuous pale shoulders and reflective edge lines make the road read as
	# a built coal-asphalt route rather than a floating dark rectangle.
	for side in [-1.0, 1.0]:
		_add_road_strip(center, is_vertical, length, width, side * width * 0.46, 0.52, Color(0.25, 0.26, 0.25))
		_add_road_strip(center, is_vertical, length, width, side * width * 0.405, 0.16, Color(0.62, 0.58, 0.43))
	var dash_count := int(length / 13.0)
	for dash_index in range(dash_count):
		var along := -length * 0.5 + float(dash_index) * 13.0 + 3.2
		var x := center.x if is_vertical else center.x + along
		var z := center.z + along if is_vertical else center.z
		var y := _terrain_surface_height(x, z) + 0.035
		var dash_size := Vector3(0.18, 0.035, 4.2) if is_vertical else Vector3(4.2, 0.035, 0.18)
		_add_box(Vector3(x, y, z), dash_size, Color(0.78, 0.69, 0.39), false)


func _add_road_strip(center: Vector3, is_vertical: bool, length: float, road_width: float, offset: float, strip_width: float, color: Color) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := maxi(2, int(ceil(length / 3.0)))
	for i in range(segments):
		var t0 := float(i) / float(segments)
		var t1 := float(i + 1) / float(segments)
		var a: Vector3
		var b: Vector3
		var c: Vector3
		var d: Vector3
		if is_vertical:
			var z0 := center.z - length * 0.5 + t0 * length
			var z1 := center.z - length * 0.5 + t1 * length
			var x0 := center.x + offset - strip_width * 0.5
			var x1 := center.x + offset + strip_width * 0.5
			a = Vector3(x0, _terrain_surface_height(x0, z0) + 0.035, z0)
			b = Vector3(x0, _terrain_surface_height(x0, z1) + 0.035, z1)
			c = Vector3(x1, _terrain_surface_height(x1, z0) + 0.035, z0)
			d = Vector3(x1, _terrain_surface_height(x1, z1) + 0.035, z1)
		else:
			var x0 := center.x - length * 0.5 + t0 * length
			var x1 := center.x - length * 0.5 + t1 * length
			var z0 := center.z + offset - strip_width * 0.5
			var z1 := center.z + offset + strip_width * 0.5
			a = Vector3(x0, _terrain_surface_height(x0, z0) + 0.035, z0)
			b = Vector3(x0, _terrain_surface_height(x0, z1) + 0.035, z1)
			c = Vector3(x1, _terrain_surface_height(x1, z0) + 0.035, z0)
			d = Vector3(x1, _terrain_surface_height(x1, z1) + 0.035, z1)
		surface.add_vertex(a)
		surface.add_vertex(b)
		surface.add_vertex(c)
		surface.add_vertex(c)
		surface.add_vertex(b)
		surface.add_vertex(d)
	surface.generate_normals()
	var edge := MeshInstance3D.new()
	edge.mesh = surface.commit()
	edge.material_override = _material(color, 1.0, 0.0)
	add_child(edge)


func _create_small_settlements() -> void:
	var sites := [
		Vector3(18.0, 0.0, 96.0), Vector3(-92.0, 0.0, 24.0),
		Vector3(150.0, 0.0, 112.0), Vector3(-168.0, 0.0, 72.0),
		Vector3(164.0, 0.0, -24.0), Vector3(-94.0, 0.0, -14.0),
		Vector3(76.0, 0.0, -184.0), Vector3(-18.0, 0.0, 154.0)
	]
	for i in range(sites.size()):
		_create_lowrise_facility(sites[i], 12.0 + float(i % 3) * 2.0, 10.0 + float(i % 2) * 3.0, 5.5 + float(i % 4) * 1.0, i)


func _create_lowrise_facility(origin: Vector3, width: float, depth: float, height: float, style: int) -> void:
	var ground_y := _terrain_height(origin.x, origin.z)
	var center := Vector3(origin.x, ground_y, origin.z)
	var shell := Color(0.075, 0.105, 0.125) if style % 2 == 0 else Color(0.16, 0.18, 0.17)
	var accent := CYAN if style % 3 != 0 else WARM_LIGHT
	_add_box(center + Vector3(0.0, 0.22, 0.0), Vector3(width + 1.4, 0.44, depth + 1.4), DARK_METAL, true)
	_add_box(center + Vector3(0.0, height * 0.5 + 0.44, 0.0), Vector3(width, height, depth), shell, true)
	_add_box(center + Vector3(0.0, height + 0.62, 0.0), Vector3(width + 1.2, 0.34, depth + 1.2), METAL, true)
	# Deep recessed entrance, broad window bands and side service panels.
	_add_box(center + Vector3(0.0, 1.45, -depth * 0.5 - 0.035), Vector3(2.4, 2.9, 0.10), Color(0.012, 0.025, 0.034), false)
	_add_emissive_panel(center + Vector3(0.0, 1.6, -depth * 0.5 - 0.10), Vector3(0.16, 2.5, 0.08), accent, accent * 0.65)
	for side in [-1.0, 1.0]:
		_add_emissive_panel(center + Vector3(side * width * 0.29, height * 0.62, -depth * 0.5 - 0.08), Vector3(width * 0.22, 0.85, 0.10), Color(0.07, 0.38, 0.53), Color(0.02, 0.22, 0.42))
		_add_box(center + Vector3(side * (width * 0.5 + 0.22), height * 0.52, 0.0), Vector3(0.42, height * 0.9, depth * 0.78), METAL, false)
	# Roof machinery, exhaust stacks and a raised service walkway.
	for vent_index in range(2):
		var vent_x := -width * 0.26 + float(vent_index) * width * 0.52
		_add_box(center + Vector3(vent_x, height + 1.0, 1.6), Vector3(2.0, 0.7, 2.1), DARK_METAL, false)
		for fin in range(4):
			_add_box(center + Vector3(vent_x, height + 1.25 + float(fin) * 0.12, 0.75), Vector3(1.65, 0.045, 0.08), METAL, false)
	_add_box(center + Vector3(0.0, height + 0.9, depth * 0.5 + 1.3), Vector3(width * 0.72, 0.16, 2.2), DARK_METAL, false)
	var mast := MeshInstance3D.new()
	var mast_mesh := CylinderMesh.new()
	mast_mesh.top_radius = 0.035
	mast_mesh.bottom_radius = 0.08
	mast_mesh.height = 2.2
	mast.mesh = mast_mesh
	mast.position = center + Vector3(width * 0.34, height + 1.9, depth * 0.3)
	mast.material_override = _material(accent, 0.35, 0.5)
	add_child(mast)


func _create_ruined_machinery() -> void:
	var sites := [Vector3(132.0, 0.0, 28.0), Vector3(-132.0, 0.0, 18.0), Vector3(28.0, 0.0, 174.0), Vector3(-174.0, 0.0, -4.0)]
	for i in range(sites.size()):
		var origin: Vector3 = sites[i]
		var ground_y: float = _terrain_height(origin.x, origin.z)
		_add_box(Vector3(origin.x, ground_y + 0.16, origin.z), Vector3(12.0, 0.32, 9.0), Color(0.12, 0.13, 0.12), true)
		_add_box(Vector3(origin.x - 1.8, ground_y + 1.2, origin.z), Vector3(3.8, 2.4, 3.2), DARK_METAL, true)
		_add_box(Vector3(origin.x + 2.4, ground_y + 0.72, origin.z + 1.1), Vector3(3.2, 1.4, 2.4), METAL, true)
		_add_box(Vector3(origin.x + 0.8, ground_y + 2.1, origin.z - 2.0), Vector3(0.22, 4.2, 0.24), METAL, false)
		_add_box(Vector3(origin.x + 2.5, ground_y + 0.7, origin.z - 3.5), Vector3(4.2, 0.16, 0.18), WARM_LIGHT, false)
		# Exposed cable runs and broken, tilted support struts sell the abandoned site.
		_add_box(Vector3(origin.x - 4.2, ground_y + 0.34, origin.z + 2.5), Vector3(3.2, 0.18, 0.18), Color(0.035, 0.045, 0.05), false)
		var broken := _add_box(Vector3(origin.x + 4.0, ground_y + 0.75, origin.z - 1.0), Vector3(0.35, 1.5, 0.35), METAL, false)
		broken.rotation.z = deg_to_rad(48.0)
		_add_box(Vector3(origin.x - 3.6, ground_y + 0.3, origin.z - 2.4), Vector3(1.3, 0.6, 1.0), Color(0.20, 0.16, 0.11), false)
		_create_ruined_fan(Vector3(origin.x - 2.2, ground_y + 1.2, origin.z + 2.0), i)


func _create_ruined_fan(position: Vector3, index: int) -> void:
	var rotor := Node3D.new()
	rotor.name = "DamagedCoolingFan"
	rotor.position = position
	add_child(rotor)
	var hub := MeshInstance3D.new()
	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = 0.24
	hub_mesh.bottom_radius = 0.24
	hub_mesh.height = 0.34
	hub.mesh = hub_mesh
	hub.material_override = _material(METAL, 0.55, 0.6)
	rotor.add_child(hub)
	for blade_index in range(4):
		var blade := _create_local_box(rotor, Vector3(0.16, 0.08, 1.35), Vector3(sin(float(blade_index) * PI * 0.5) * 0.55, 0.0, cos(float(blade_index) * PI * 0.5) * 0.55), Color(0.19, 0.21, 0.20))
		blade.rotation.y = float(blade_index) * PI * 0.5
	animated_fans.append(rotor)


func _create_shield_fields() -> void:
	_create_shield_field(Vector3(-48.0, _terrain_height(-48.0, -72.0), -72.0), 18.0)
	_create_shield_field(Vector3(58.0, _terrain_height(58.0, 54.0), 54.0), 17.0)
	_create_shield_field(Vector3(30.0, _terrain_height(30.0, -30.0), -30.0), 13.0)


func _create_shield_field(center: Vector3, radius: float) -> void:
	var shield := MeshInstance3D.new()
	shield.name = "EnergyShieldDome"
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 1.55
	sphere.radial_segments = 28
	sphere.rings = 14
	shield.mesh = sphere
	shield.position = center + Vector3(0.0, radius * 0.46, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.02, 0.45, 0.72, 0.11)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.emission_enabled = true
	material.emission = Color(0.02, 0.42, 0.82)
	material.emission_energy_multiplier = 0.8
	shield.material_override = material
	add_child(shield)
	shield_meshes.append(shield)
	shield_materials.append(material)
	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = radius * 0.92
	ring_mesh.outer_radius = radius * 0.97
	ring.mesh = ring_mesh
	ring.position = center + Vector3(0.0, 0.16, 0.0)
	ring.material_override = _material(CYAN, 0.3, 0.55)
	add_child(ring)
	for side in range(4):
		var angle := float(side) * PI * 0.5
		var px := center.x + cos(angle) * radius * 0.92
		var pz := center.z + sin(angle) * radius * 0.92
		var py := _terrain_height(px, pz)
		_add_box(Vector3(px, py + 2.0, pz), Vector3(0.55, 4.0, 0.55), DARK_METAL, true)
		_add_emissive_panel(Vector3(px, py + 3.4, pz), Vector3(0.68, 0.16, 0.68), CYAN, Color(0.02, 0.48, 0.9))


func _create_grass_fields() -> void:
	# One batched MultiMesh keeps thousands of blades to a single draw call.
	var blade_surface := SurfaceTool.new()
	blade_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade_colors := [Color(0.20, 0.34, 0.15), Color(0.34, 0.43, 0.19), Color(0.15, 0.28, 0.13)]
	for blade_index in range(3):
		var angle := float(blade_index) * PI / 3.0
		var side := Vector3(cos(angle), 0.0, sin(angle)) * 0.10
		var tip := Vector3(cos(angle + 0.5) * 0.10, 0.72, sin(angle + 0.5) * 0.10)
		blade_surface.set_color(blade_colors[blade_index])
		blade_surface.add_vertex(-side)
		blade_surface.set_color(blade_colors[blade_index])
		blade_surface.add_vertex(side)
		blade_surface.set_color(blade_colors[blade_index] * 1.2)
		blade_surface.add_vertex(tip)
	blade_surface.generate_normals()
	var blade_mesh := blade_surface.commit()
	var grass_material := StandardMaterial3D.new()
	grass_material.albedo_color = Color.WHITE
	grass_material.vertex_color_use_as_albedo = true
	grass_material.roughness = 1.0
	grass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var grass := MultiMeshInstance3D.new()
	grass.name = "BatchedGrassFields"
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = blade_mesh
	var transforms: Array[Transform3D] = []
	var attempts := 0
	while transforms.size() < 950 and attempts < 5000:
		attempts += 1
		var x := rng.randf_range(-185.0, 185.0)
		var z := rng.randf_range(-185.0, 185.0)
		if not _is_grass_zone(x, z):
			continue
		if absf(x) < 10.0 and absf(z + 65.0) < 20.0:
			continue
		var yaw := rng.randf_range(0.0, TAU)
		var scale := rng.randf_range(0.55, 1.35)
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(scale, scale, scale))
		transforms.append(Transform3D(basis, Vector3(x, _terrain_height(x, z) + 0.02, z)))
	multi.instance_count = transforms.size()
	for i in range(transforms.size()):
		multi.set_instance_transform(i, transforms[i])
	grass.multimesh = multi
	grass.material_override = grass_material
	add_child(grass)


func _create_cloud_layers() -> void:
	var cloud_material := StandardMaterial3D.new()
	cloud_material.albedo_color = Color(0.72, 0.80, 0.86, 0.86)
	cloud_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_material.roughness = 1.0
	cloud_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	for i in range(9):
		var cloud := Node3D.new()
		cloud.name = "DriftingCloudBank"
		cloud.position = Vector3(rng.randf_range(-220.0, 220.0), rng.randf_range(54.0, 72.0), rng.randf_range(-210.0, 210.0))
		var lump_count := rng.randi_range(4, 7)
		for lump in range(lump_count):
			var puff := MeshInstance3D.new()
			var puff_mesh := SphereMesh.new()
			puff_mesh.radius = 1.0
			puff_mesh.height = 1.0
			puff.mesh = puff_mesh
			puff.scale = Vector3(rng.randf_range(5.0, 10.0), rng.randf_range(1.8, 3.2), rng.randf_range(3.8, 7.0))
			puff.position = Vector3(float(lump) * 4.4 - float(lump_count) * 1.9, rng.randf_range(-0.8, 1.1), rng.randf_range(-2.2, 2.2))
			puff.material_override = cloud_material
			cloud.add_child(puff)
		add_child(cloud)
		cloud_nodes.append(cloud)
		cloud_speeds.append(rng.randf_range(0.45, 1.15))


func _create_bird_flocks() -> void:
	for flock_index in range(5):
		var flock := Node3D.new()
		flock.name = "DistantBirdFlock"
		flock.position = Vector3(rng.randf_range(-160.0, 160.0), rng.randf_range(28.0, 42.0), rng.randf_range(-160.0, 160.0))
		var wing_pairs: Array = []
		for bird_index in range(4):
			var bird := Node3D.new()
			bird.position = Vector3(float(bird_index) * 1.2, sin(float(bird_index)) * 0.3, float(bird_index % 2) * 0.9)
			flock.add_child(bird)
			var body := MeshInstance3D.new()
			var body_mesh := SphereMesh.new()
			body_mesh.radius = 0.16
			body_mesh.height = 0.12
			body.mesh = body_mesh
			body.scale = Vector3(1.0, 0.65, 1.8)
			body.material_override = _material(Color(0.055, 0.075, 0.09), 0.9, 0.0)
			bird.add_child(body)
			var left_wing := _create_local_box(bird, Vector3(0.62, 0.045, 0.20), Vector3(-0.28, 0.0, 0.0), Color(0.06, 0.08, 0.09))
			var right_wing := _create_local_box(bird, Vector3(0.62, 0.045, 0.20), Vector3(0.28, 0.0, 0.0), Color(0.06, 0.08, 0.09))
			wing_pairs.append([left_wing, right_wing])
		add_child(flock)
		bird_groups.append(flock)
		bird_wings.append(wing_pairs)


func _create_local_box(parent: Node3D, dimensions: Vector3, local_position: Vector3, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	mesh_instance.mesh = box
	mesh_instance.position = local_position
	mesh_instance.material_override = _material(color, 0.62, 0.15)
	parent.add_child(mesh_instance)
	return mesh_instance


func _load_environment_model(path: String) -> Node3D:
	# Load the imported Godot scene, not the raw source GLB. The imported
	# PackedScene is what Godot packages into the Android PCK at export time.
	if not ResourceLoader.exists(path):
		push_error("ENVIRONMENT_MODEL_LOAD_FAILURE: imported resource is missing: " + path)
		return null
	var packed_scene := ResourceLoader.load(path) as PackedScene
	if packed_scene == null:
		push_error("ENVIRONMENT_MODEL_LOAD_FAILURE: resource is not an imported PackedScene: " + path)
		return null
	var instance := packed_scene.instantiate()
	if not instance is Node3D:
		push_error("ENVIRONMENT_MODEL_LOAD_FAILURE: imported scene root is not Node3D: " + path)
		instance.queue_free()
		return null
	var model := instance as Node3D
	if _count_environment_meshes(model) == 0:
		push_error("ENVIRONMENT_MODEL_LOAD_FAILURE: imported scene contains no mesh instances: " + path)
		model.queue_free()
		return null
	return model


func _count_environment_meshes(node: Node) -> int:
	var count := 1 if node is MeshInstance3D and (node as MeshInstance3D).mesh != null else 0
	for child in node.get_children():
		count += _count_environment_meshes(child)
	return count


func _collect_model_bounds(node: Node3D, parent_transform: Transform3D) -> AABB:
	var combined := AABB()
	var has_bounds := false
	for child in node.get_children():
		if child is MeshInstance3D:
			var mesh_node := child as MeshInstance3D
			if mesh_node.mesh == null:
				continue
			var local_bounds := mesh_node.get_aabb()
			var mesh_transform := parent_transform * mesh_node.transform
			for corner_index in range(8):
				var corner := Vector3(
					local_bounds.position.x + (local_bounds.size.x if (corner_index & 1) != 0 else 0.0),
					local_bounds.position.y + (local_bounds.size.y if (corner_index & 2) != 0 else 0.0),
					local_bounds.position.z + (local_bounds.size.z if (corner_index & 4) != 0 else 0.0)
				)
				var point := mesh_transform * corner
				if not has_bounds:
					combined = AABB(point, Vector3.ZERO)
					has_bounds = true
				else:
					combined = combined.expand(point)
		elif child is Node3D:
			var child_bounds := _collect_model_bounds(child as Node3D, parent_transform * (child as Node3D).transform)
			if child_bounds.size != Vector3.ZERO:
				if not has_bounds:
					combined = child_bounds
					has_bounds = true
				else:
					combined = combined.merge(child_bounds)
	return combined


func _place_imported_environment_model(path: String, position: Vector3, target_width: float, yaw: float, collider: bool = false) -> Node3D:
	var model := _load_environment_model(path)
	if model == null:
		push_error("Required imported asset failed to load: " + path)
		return null
	var bounds := _collect_model_bounds(model, Transform3D.IDENTITY)
	var footprint := maxf(bounds.size.x, bounds.size.z)
	var model_scale := target_width / maxf(footprint, 0.001)
	model.scale = Vector3.ONE * model_scale
	model.position = Vector3(-(bounds.position.x + bounds.size.x * 0.5) * model_scale, -bounds.position.y * model_scale, -(bounds.position.z + bounds.size.z * 0.5) * model_scale)
	var holder: Node3D = StaticBody3D.new() if collider else Node3D.new()
	holder.name = path.get_file().get_basename().replace("-", "_").capitalize()
	holder.position = position
	holder.rotation.y = yaw
	holder.add_child(model)
	if collider:
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(maxf(bounds.size.x * model_scale * 0.82, 1.0), maxf(bounds.size.y * model_scale * 0.82, 1.0), maxf(bounds.size.z * model_scale * 0.82, 1.0))
		collision.shape = shape
		collision.position = Vector3(0.0, shape.size.y * 0.5, 0.0)
		holder.add_child(collision)
	add_child(holder)
	return holder

func _open_hangar_blast_door(root: Node3D) -> void:
	for child in root.get_children():
		if child is Node3D:
			var door_node := child as Node3D
			if door_node.name.to_lower().contains("blast_door"):
				var open_height: float = door_node.position.y + 8.0
				var tween := get_tree().create_tween()
				tween.tween_property(door_node, "position:y", open_height, 2.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			else:
				_open_hangar_blast_door(door_node)


func _create_hangar_collision_shell(ground_y: float) -> void:
	# Invisible collision shell keeps the imported hangar interior walkable.
	# The front centre is left open for the animated blast-door entrance.
	var shell := StaticBody3D.new()
	shell.name = "MainHangarWalkableCollision"
	shell.collision_layer = 1
	shell.collision_mask = 1
	shell.position = Vector3(30.0, ground_y, -30.0)
	var piece_sizes: Array[Vector3] = [
		Vector3(49.0, 0.35, 74.0),
		Vector3(0.8, 20.0, 74.0),
		Vector3(0.8, 20.0, 74.0),
		Vector3(49.0, 20.0, 0.8),
		Vector3(16.0, 18.0, 0.8),
		Vector3(16.0, 18.0, 0.8)
	]
	var piece_positions: Array[Vector3] = [
		Vector3(0.0, 0.18, 0.0),
		Vector3(-25.0, 10.0, 0.0),
		Vector3(25.0, 10.0, 0.0),
		Vector3(0.0, 10.0, 37.0),
		Vector3(-16.5, 9.0, -37.0),
		Vector3(16.5, 9.0, -37.0)
	]
	for i in range(piece_sizes.size()):
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = piece_sizes[i]
		collision.shape = shape
		collision.position = piece_positions[i]
		shell.add_child(collision)
	add_child(shell)


func _create_major_sci_fi_complex() -> void:
	var hangar_y := _terrain_height(30.0, -30.0)
	# Main imported sci-fi hangar. Its separate double-door and gate assets
	# create a clear, recognisable entrance without relying on primitive boxes.
	var main_hangar := _place_imported_environment_model("res://assets/environment/tevy/sci-fi-hangar-bay.glb", Vector3(30.0, hangar_y, -30.0), 52.0, deg_to_rad(180.0), false)
	if main_hangar != null:
		_open_hangar_blast_door(main_hangar)
		_create_hangar_collision_shell(hangar_y)
	var outer_gate_y := _terrain_height(30.0, -86.0)
	_place_imported_environment_model("res://assets/environment/space/Models/sci-fi-gate-complex.glb", Vector3(30.0, outer_gate_y, -86.0), 18.0, deg_to_rad(180.0), false)
	var main_door := _place_imported_environment_model("res://assets/environment/space-station/Models/sci-fi-door-double.glb", Vector3(30.0, hangar_y + 1.0, -63.0), 9.0, deg_to_rad(180.0), false)
	if main_door != null:
		var door_tween := get_tree().create_tween()
		door_tween.tween_property(main_door, "position:y", main_door.position.y + 5.5, 2.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	# Multiple imported hangars form a believable airfield and smaller facilities.
	_place_imported_environment_model("res://assets/environment/space/Models/sci-fi-hangar-large-b.glb", Vector3(100.0, _terrain_height(100.0, 40.0), 40.0), 40.0, deg_to_rad(90.0), false)
	_place_imported_environment_model("res://assets/environment/space/Models/sci-fi-hangar-round-a.glb", Vector3(-70.0, _terrain_height(-70.0, 112.0), 112.0), 34.0, deg_to_rad(90.0), false)
	_place_imported_environment_model("res://assets/environment/space/Models/sci-fi-hangar-round-b.glb", Vector3(145.0, _terrain_height(145.0, -110.0), -110.0), 34.0, deg_to_rad(-90.0), false)
	_place_imported_environment_model("res://assets/environment/space/Models/sci-fi-hangar-small-a.glb", Vector3(-190.0, _terrain_height(-190.0, 0.0), 0.0), 22.0, deg_to_rad(20.0), false)
	_place_imported_environment_model("res://assets/environment/space/Models/sci-fi-hangar-round-glass.glb", Vector3(165.0, _terrain_height(165.0, 75.0), 75.0), 34.0, deg_to_rad(18.0), false)
	_place_imported_environment_model("res://assets/environment/tevy/sci-fi-launch-tower.glb", Vector3(-160.0, _terrain_height(-160.0, 145.0), 145.0), 58.0, deg_to_rad(24.0), true)
	_place_imported_environment_model("res://assets/environment/tevy/sci-fi-reactor-room.glb", Vector3(80.0, _terrain_height(80.0, 155.0), 155.0), 24.0, deg_to_rad(-12.0), true)
	# Imported city towers replace the old box-built skyline.
	_place_imported_environment_model("res://assets/environment/city-commercial/Models/city-skyscraper-a.glb", Vector3(-165.0, _terrain_height(-165.0, -170.0), -170.0), 31.0, deg_to_rad(12.0), true)
	_place_imported_environment_model("res://assets/environment/city-commercial/Models/city-skyscraper-b.glb", Vector3(-118.0, _terrain_height(-118.0, -170.0), -170.0), 34.0, deg_to_rad(-8.0), true)
	_place_imported_environment_model("res://assets/environment/city-commercial/Models/city-skyscraper-c.glb", Vector3(-145.0, _terrain_height(-145.0, -108.0), -108.0), 30.0, deg_to_rad(180.0), true)


func _create_imported_environment_assets() -> void:
	_place_imported_environment_model("res://assets/environment/city-industrial/Models/industrial-building-a.glb", Vector3(-132.0, _terrain_height(-132.0, 88.0), 88.0), 22.0, deg_to_rad(18.0), true)
	_place_imported_environment_model("res://assets/environment/city-industrial/Models/industrial-building-b.glb", Vector3(138.0, _terrain_height(138.0, 132.0), 132.0), 24.0, deg_to_rad(-24.0), true)
	_place_imported_environment_model("res://assets/environment/city-industrial/Models/industrial-building-c.glb", Vector3(166.0, _terrain_height(166.0, -96.0), -96.0), 21.0, deg_to_rad(90.0), true)
	_place_imported_environment_model("res://assets/environment/space/Models/sci-fi-generator.glb", Vector3(136.0, _terrain_height(136.0, 30.0), 30.0), 6.5, deg_to_rad(32.0), true)
	_place_imported_environment_model("res://assets/environment/space/Models/sci-fi-generator-large.glb", Vector3(-138.0, _terrain_height(-138.0, 20.0), 20.0), 8.0, deg_to_rad(-18.0), true)
	_place_imported_environment_model("res://assets/environment/space/Models/sci-fi-rover.glb", Vector3(92.0, _terrain_height(92.0, 112.0), 112.0), 5.5, deg_to_rad(135.0), true)
	_place_imported_environment_model("res://assets/environment/space/Models/sci-fi-turret-double.glb", Vector3(-48.0, _terrain_height(-48.0, -72.0), -72.0), 4.5, deg_to_rad(30.0), true)
	_place_imported_environment_model("res://assets/environment/space/Models/sci-fi-turret-single.glb", Vector3(58.0, _terrain_height(58.0, 54.0), 54.0), 4.0, deg_to_rad(-30.0), true)
	var ship := _place_imported_environment_model("res://assets/environment/quaternius/sci-fi-scout-ship.glb", Vector3(74.0, 34.0, 112.0), 13.0, deg_to_rad(210.0), false)
	if ship != null:
		flying_asset_nodes.append(ship)
		flying_asset_origins.append(ship.position)
	var cargo := _place_imported_environment_model("res://assets/environment/space/Models/sci-fi-cargo-craft.glb", Vector3(-76.0, 28.0, 122.0), 11.0, deg_to_rad(28.0), false)
	if cargo != null:
		flying_asset_nodes.append(cargo)
		flying_asset_origins.append(cargo.position)
	var fighter := _place_imported_environment_model("res://assets/environment/tevy/sci-fi-interceptor.glb", Vector3(145.0, 42.0, -52.0), 12.0, deg_to_rad(155.0), false)
	if fighter != null:
		flying_asset_nodes.append(fighter)
		flying_asset_origins.append(fighter.position)
	var drone := _place_imported_environment_model("res://assets/environment/quaternius/sci-fi-eye-drone.glb", Vector3(-24.0, 27.0, 92.0), 3.0, deg_to_rad(40.0), false)
	if drone != null:
		flying_asset_nodes.append(drone)
		flying_asset_origins.append(drone.position)


# Imported scene assets are aligned by mesh bounds and placed on pre-flattened terrain pads.
func _collect_helicopter_rotors(node: Node3D) -> void:
	for child in node.get_children():
		if child is Node3D:
			var rotor_node := child as Node3D
			var node_name := rotor_node.name.to_lower()
			if node_name.contains("main_rotor"):
				helicopter_main_rotors.append(rotor_node)
			elif node_name.contains("tail_rotor"):
				helicopter_tail_rotors.append(rotor_node)
			_collect_helicopter_rotors(rotor_node)


func _create_helicopter_landing_pads() -> void:
	var pad_a_y := _terrain_height(105.0, 50.0)
	var pad_b_y := _terrain_height(-90.0, 145.0)
	_place_imported_environment_model("res://assets/environment/tevy/sci-fi-landing-pad.glb", Vector3(105.0, pad_a_y, 50.0), 34.0, 0.0, false)
	_place_imported_environment_model("res://assets/environment/tevy/sci-fi-landing-pad.glb", Vector3(-90.0, pad_b_y, 145.0), 34.0, deg_to_rad(35.0), false)
	var helicopter_a := _place_imported_environment_model("res://assets/environment/tevy/light-helicopter.glb", Vector3(105.0, pad_a_y + 1.5, 50.0), 11.0, deg_to_rad(90.0), false)
	var helicopter_b := _place_imported_environment_model("res://assets/environment/tevy/light-helicopter.glb", Vector3(-90.0, pad_b_y + 1.5, 145.0), 11.0, deg_to_rad(215.0), false)
	if helicopter_a != null:
		_collect_helicopter_rotors(helicopter_a)
	if helicopter_b != null:
		_collect_helicopter_rotors(helicopter_b)
	var pad_centers: Array[Vector3] = [
		Vector3(105.0, pad_a_y, 50.0),
		Vector3(-90.0, pad_b_y, 145.0)
	]
	for i in range(pad_centers.size()):
		var center: Vector3 = pad_centers[i]
		for light_index in range(8):
			var angle := float(light_index) * TAU / 8.0
			var light_position: Vector3 = center + Vector3(cos(angle) * 14.0, 0.45, sin(angle) * 14.0)
			_add_emissive_panel(light_position, Vector3(0.55, 0.22, 0.55), CYAN, Color(0.02, 0.45, 0.9))
