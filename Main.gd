extends Spatial

const HEX_RADIUS = 1.0
const MAP_RADIUS = 4

var camera: Camera
var cam_target = Vector3(0, 0, 0)
var cam_distance = 13.0
var touches = {}
var last_pinch_dist = 0.0

func _ready():
	setup_environment_and_light()
	setup_camera()
	generate_hex_map()
	setup_ui()

func setup_environment_and_light():
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color8(135, 206, 235)
	env.ambient_light_color = Color8(210, 225, 255)
	env.ambient_light_energy = 0.65
	
	var world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun = DirectionalLight.new()
	sun.light_color = Color8(255, 250, 235)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-55, 35, 0)
	add_child(sun)

func setup_camera():
	camera = Camera.new()
	camera.fov = 42.0
	add_child(camera)
	update_camera_transform()

func update_camera_transform():
	var offset = Vector3(0, 1.15, 0.85).normalized() * cam_distance
	camera.translation = cam_target + offset
	camera.look_at(cam_target, Vector3.UP)

func axial_to_world(q: int, r: int) -> Vector3:
	var x = HEX_RADIUS * (sqrt(3.0) * q + sqrt(3.0) / 2.0 * r)
	var z = HEX_RADIUS * (1.5 * r)
	return Vector3(x, 0, z)

func generate_hex_map():
	for q in range(-MAP_RADIUS, MAP_RADIUS + 1):
		var r1 = max(-MAP_RADIUS, -q - MAP_RADIUS)
		var r2 = min(MAP_RADIUS, -q + MAP_RADIUS)
		for r in range(r1, r2 + 1):
			var pos = axial_to_world(q, r)
			var dist = (abs(q) + abs(q + r) + abs(r)) / 2
			
			if dist == MAP_RADIUS:
				create_hex_tile(pos, Color8(70, 175, 225), 0.35)
				create_cloud_cluster(pos)
			elif dist == MAP_RADIUS - 1:
				create_hex_tile(pos, Color8(75, 185, 235), 0.35)
			else:
				var is_farm = ((q + r) % 2 == 0 and dist > 0)
				var color = Color8(235, 195, 65) if is_farm else Color8(110, 185, 65)
				create_hex_tile(pos, color, 0.6)
				
				if q == 0 and r == 0:
					create_placeholder_castle(pos + Vector3(0, 0.3, 0))
				elif q == 1 and r == 0:
					create_placeholder_unit(pos + Vector3(0, 0.3, 0))

func create_hex_tile(pos: Vector3, color: Color, height: float):
	var mesh_inst = MeshInstance.new()
	var cyl = CylinderMesh.new()
	cyl.top_radius = HEX_RADIUS * 0.96
	cyl.bottom_radius = HEX_RADIUS * 0.96
	cyl.height = height
	cyl.radial_segments = 6
	
	var mat = SpatialMaterial.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	cyl.material = mat
	
	mesh_inst.mesh = cyl
	mesh_inst.translation = pos + Vector3(0, height * 0.5, 0)
	add_child(mesh_inst)

func create_cloud_cluster(pos: Vector3):
	var mat = SpatialMaterial.new()
	mat.albedo_color = Color8(248, 250, 255)
	mat.roughness = 0.9
	
	var offsets = [Vector3(0, 0.7, 0), Vector3(0.35, 0.55, 0.2), Vector3(-0.3, 0.55, -0.25)]
	for off in offsets:
		var cloud = MeshInstance.new()
		var sph = SphereMesh.new()
		sph.radius = 0.55
		sph.height = 0.9
		sph.radial_segments = 8
		sph.rings = 4
		sph.material = mat
		cloud.mesh = sph
		cloud.translation = pos + off
		add_child(cloud)

func create_placeholder_castle(pos: Vector3):
	var base = MeshInstance.new()
	var box = CubeMesh.new()
	box.size = Vector3(0.8, 0.7, 0.8)
	var wall_mat = SpatialMaterial.new()
	wall_mat.albedo_color = Color8(230, 225, 215)
	box.material = wall_mat
	base.mesh = box
	base.translation = pos + Vector3(0, 0.35, 0)
	add_child(base)

	var roof = MeshInstance.new()
	var cone = CylinderMesh.new()
	cone.top_radius = 0.05
	cone.bottom_radius = 0.55
	cone.height = 0.5
	cone.radial_segments = 6
	var roof_mat = SpatialMaterial.new()
	roof_mat.albedo_color = Color8(215, 55, 55)
	cone.material = roof_mat
	roof.mesh = cone
	roof.translation = pos + Vector3(0, 0.95, 0)
	add_child(roof)

func create_placeholder_unit(pos: Vector3):
	var body = MeshInstance.new()
	var cap = CapsuleMesh.new()
	cap.radius = 0.22
	cap.mid_height = 0.3
	var mat = SpatialMaterial.new()
	mat.albedo_color = Color8(65, 115, 220)
	cap.material = mat
	body.mesh = cap
	body.rotation_degrees = Vector3(90, 0, 0)
	body.translation = pos + Vector3(0, 0.35, 0)
	add_child(body)

func setup_ui():
	var canvas = CanvasLayer.new()
	add_child(canvas)
	
	var top_bar = ColorRect.new()
	top_bar.color = Color8(30, 45, 70, 210)
	top_bar.rect_min_size = Vector2(540, 64)
	canvas.add_child(top_bar)
	
	var lbl = Label.new()
	lbl.text = "  Koin: 150   |   Giliran: 1/30"
	lbl.rect_position = Vector2(20, 22)
	top_bar.add_child(lbl)

func _input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			touches[event.index] = event.position
		else:
			touches.erase(event.index)
			last_pinch_dist = 0.0
	elif event is InputEventScreenDrag:
		touches[event.index] = event.position
		if touches.size() == 1:
			cam_target.x -= event.relative.x * 0.015
			cam_target.z -= event.relative.y * 0.015
			cam_target.x = clamp(cam_target.x, -5.0, 5.0)
			cam_target.z = clamp(cam_target.z, -5.0, 5.0)
			update_camera_transform()
		elif touches.size() == 2:
			var keys = touches.keys()
			var d = touches[keys[0]].distance_to(touches[keys[1]])
			if last_pinch_dist > 0.0:
				cam_distance = clamp(cam_distance - (d - last_pinch_dist) * 0.02, 7.0, 20.0)
				update_camera_transform()
			last_pinch_dist = d
