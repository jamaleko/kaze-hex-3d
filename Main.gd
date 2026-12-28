extends Spatial

const TILE_SIZE = 1.2
const LANE_HALF_WIDTH = 5

var camera: Camera
var player: Spatial
var player_grid = Vector2(0, 0)
var is_hopping = false
var is_dead = false
var current_log = null

var lanes = {}
var max_generated_z = 0
var score = 0
var best_score = 0
var coins = 0

var touch_start = Vector2.ZERO
var lbl_score: Label
var lbl_coin: Label
var game_over_panel: ColorRect
var lbl_final: Label

func _ready():
	randomize()
	load_data()
	setup_env_and_light()
	setup_camera()
	setup_ui()
	create_player()
	reset_game()

func setup_env_and_light():
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color8(135, 206, 235)
	env.ambient_light_color = Color8(215, 230, 255)
	env.ambient_light_energy = 0.75
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun = DirectionalLight.new()
	sun.light_color = Color8(255, 250, 235)
	sun.light_energy = 1.05
	sun.rotation_degrees = Vector3(-55, 30, 0)
	add_child(sun)

func setup_camera():
	camera = Camera.new()
	camera.fov = 42.0
	add_child(camera)

func setup_ui():
	var canvas = CanvasLayer.new()
	add_child(canvas)

	lbl_score = Label.new()
	lbl_score.rect_position = Vector2(24, 28)
	lbl_score.rect_scale = Vector2(2.2, 2.2)
	canvas.add_child(lbl_score)

	lbl_coin = Label.new()
	lbl_coin.rect_position = Vector2(360, 28)
	lbl_coin.rect_scale = Vector2(1.8, 1.8)
	canvas.add_child(lbl_coin)

	game_over_panel = ColorRect.new()
	game_over_panel.color = Color8(20, 30, 48, 220)
	game_over_panel.rect_position = Vector2(70, 320)
	game_over_panel.rect_size = Vector2(400, 280)
	game_over_panel.visible = false
	canvas.add_child(game_over_panel)

	lbl_final = Label.new()
	lbl_final.rect_position = Vector2(40, 40)
	lbl_final.rect_scale = Vector2(1.6, 1.6)
	game_over_panel.add_child(lbl_final)

	var btn = Button.new()
	btn.text = "MAIN LAGI"
	btn.rect_position = Vector2(100, 180)
	btn.rect_size = Vector2(200, 60)
	btn.connect("pressed", self, "reset_game")
	game_over_panel.add_child(btn)

func create_player():
	player = Spatial.new()
	add_child(player)

	var body = make_box(Vector3(0.5, 0.55, 0.4), Color8(180, 190, 205), Vector3(0, 0.45, 0))
	player.add_child(body)
	var head = make_box(Vector3(0.45, 0.45, 0.45), Color8(210, 215, 225), Vector3(0, 0.95, 0))
	player.add_child(head)
	var crest = make_box(Vector3(0.12, 0.25, 0.35), Color8(220, 55, 55), Vector3(0, 1.25, 0))
	player.add_child(crest)
	var shield = make_box(Vector3(0.1, 0.45, 0.45), Color8(165, 110, 55), Vector3(-0.32, 0.5, 0))
	player.add_child(shield)
	var sword = make_box(Vector3(0.1, 0.55, 0.12), Color8(240, 245, 255), Vector3(0.32, 0.65, -0.15))
	player.add_child(sword)

func reset_game():
	for z in lanes.keys():
		lanes[z]["node"].queue_free()
	lanes.clear()

	player_grid = Vector2(0, 0)
	player.translation = Vector3(0, 0.2, 0)
	player.rotation_degrees = Vector3.ZERO
	player.scale = Vector3.ONE
	is_hopping = false
	is_dead = false
	current_log = null
	score = 0
	max_generated_z = -4
	game_over_panel.visible = false

	for z in range(-4, 18):
		spawn_lane(z)
	update_ui()

func spawn_lane(z: int):
	var lane_node = Spatial.new()
	lane_node.translation = Vector3(0, 0, -z * TILE_SIZE)
	add_child(lane_node)

	var type = "grass"
	if z > 1:
		var r = randi() % 100
		if r < 40:
			type = "road"
		elif r < 70:
			type = "river"

	var lane_data = {"node": lane_node, "type": type, "trees": [], "movers": [], "coins": [], "dir": 1, "speed": 2.5}

	if type == "grass":
		var ground = make_box(Vector3(22, 0.4, TILE_SIZE * 0.98), Color8(115, 195, 70), Vector3(0, 0, 0))
		lane_node.add_child(ground)
		for x in range(-LANE_HALF_WIDTH - 2, LANE_HALF_WIDTH + 3):
			var is_border = abs(x) > LANE_HALF_WIDTH
			if z <= 0 and x == 0:
				continue
			if is_border or (z > 0 and randf() < 0.22):
				var tree = make_tree(Vector3(x * TILE_SIZE, 0.2, 0))
				lane_node.add_child(tree)
				lane_data["trees"].append(x)
			elif z > 0 and randf() < 0.12:
				var coin = make_box(Vector3(0.35, 0.35, 0.15), Color8(255, 210, 40), Vector3(x * TILE_SIZE, 0.55, 0))
				lane_node.add_child(coin)
				lane_data["coins"].append({"node": coin, "x": x})

	elif type == "road":
		var road = make_box(Vector3(22, 0.35, TILE_SIZE * 0.98), Color8(65, 72, 82), Vector3(0, -0.02, 0))
		lane_node.add_child(road)
		lane_data["dir"] = 1 if randf() < 0.5 else -1
		lane_data["speed"] = rand_range(2.2, 4.8)
		var car_colors = [Color8(225, 65, 65), Color8(245, 200, 50), Color8(65, 145, 235), Color8(240, 240, 245)]
		var count = 2 + (randi() % 2)
		for i in range(count):
			var col = car_colors[randi() % car_colors.size()]
			var car = make_car(col, lane_data["dir"])
			car.translation = Vector3(-9.0 + i * 6.5 + rand_range(-1.0, 1.0), 0.2, 0)
			lane_node.add_child(car)
			lane_data["movers"].append({"node": car, "half_w": 0.85})

	elif type == "river":
		var water = make_box(Vector3(22, 0.25, TILE_SIZE * 0.98), Color8(65, 185, 235), Vector3(0, -0.08, 0))
		lane_node.add_child(water)
		lane_data["dir"] = 1 if (z % 2 == 0) else -1
		lane_data["speed"] = rand_range(1.6, 3.2)
		for i in range(3):
			var log_mesh = make_box(Vector3(2.2, 0.25, 0.75), Color8(140, 85, 45), Vector3(-9.0 + i * 6.2, 0.08, 0))
			lane_node.add_child(log_mesh)
			lane_data["movers"].append({"node": log_mesh, "half_w": 1.15})

	lanes[z] = lane_data
	if z > max_generated_z:
		max_generated_z = z

func _process(delta):
	var cam_goal = Vector3(player.translation.x * 0.45, 7.2, player.translation.z + 6.2)
	camera.translation = camera.translation.linear_interpolate(cam_goal, delta * 6.0)
	camera.look_at(Vector3(player.translation.x * 0.35, 0.2, player.translation.z - 2.2), Vector3.UP)

	if is_dead:
		return

	for z in lanes.keys():
		var ld = lanes[z]
		for c in ld["coins"]:
			c["node"].rotation_degrees.y += 140.0 * delta
		if ld["type"] in ["road", "river"]:
			for m in ld["movers"]:
				m["node"].translation.x += ld["dir"] * ld["speed"] * delta
				if ld["dir"] > 0 and m["node"].translation.x > 10.5:
					m["node"].translation.x = -10.5
				elif ld["dir"] < 0 and m["node"].translation.x < -10.5:
					m["node"].translation.x = 10.5

	var cz = int(player_grid.y)
	if lanes.has(cz):
		var cur_lane = lanes[cz]
		if cur_lane["type"] == "road":
			for m in cur_lane["movers"]:
				if abs(player.translation.x - m["node"].translation.x) < (m["half_w"] + 0.25):
					trigger_game_over("Tertabrak Kendaraan!")
					return
		elif cur_lane["type"] == "river" and not is_hopping:
			var on_log = null
			for m in cur_lane["movers"]:
				if abs(player.translation.x - m["node"].translation.x) < m["half_w"]:
					on_log = m["node"]
					break
			if on_log != null:
				player.translation.x += cur_lane["dir"] * cur_lane["speed"] * delta
				player_grid.x = round(player.translation.x / TILE_SIZE)
				if abs(player.translation.x) > (LANE_HALF_WIDTH + 0.6) * TILE_SIZE:
					trigger_game_over("Terbawa Arus Sungai!")
			else:
				trigger_game_over("Jatuh ke Sungai!")

func _input(event):
	if is_dead:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			touch_start = event.position
		else:
			var diff = event.position - touch_start
			if diff.length() < 28.0:
				try_hop(Vector2(0, 1))
			else:
				if abs(diff.x) > abs(diff.y):
					try_hop(Vector2(1 if diff.x > 0 else -1, 0))
				else:
					try_hop(Vector2(0, -1 if diff.y > 0 else 1))

func try_hop(dir: Vector2):
	if is_hopping or is_dead:
		return
	var target = player_grid + dir
	if abs(target.x) > LANE_HALF_WIDTH or target.y < score - 3:
		return

	var tz = int(target.y)
	if lanes.has(tz) and lanes[tz]["type"] == "grass":
		if int(target.x) in lanes[tz]["trees"]:
			return

	is_hopping = true
	player_grid = target
	if dir.y > 0:
		player.rotation_degrees.y = 0
	elif dir.y < 0:
		player.rotation_degrees.y = 180
	elif dir.x > 0:
		player.rotation_degrees.y = -90
	elif dir.x < 0:
		player.rotation_degrees.y = 90

	var target_pos = Vector3(player_grid.x * TILE_SIZE, 0.2, -player_grid.y * TILE_SIZE)
	if lanes.has(tz) and lanes[tz]["type"] == "river":
		for m in lanes[tz]["movers"]:
			if abs(target_pos.x - m["node"].translation.x) < m["half_w"]:
				target_pos.x = m["node"].translation.x
				break

	var tween = Tween.new()
	add_child(tween)
	tween.interpolate_property(player, "translation:x", player.translation.x, target_pos.x, 0.12, Tween.TRANS_SINE, Tween.EASE_OUT)
	tween.interpolate_property(player, "translation:z", player.translation.z, target_pos.z, 0.12, Tween.TRANS_SINE, Tween.EASE_OUT)
	tween.interpolate_property(player, "translation:y", 0.2, 0.75, 0.06, Tween.TRANS_QUAD, Tween.EASE_OUT)
	tween.interpolate_property(player, "translation:y", 0.75, 0.2, 0.06, Tween.TRANS_QUAD, Tween.EASE_IN, 0.06)
	tween.start()
	yield(tween, "tween_all_completed")
	tween.queue_free()
	is_hopping = false

	check_coin_pickup(tz)
	if int(player_grid.y) > score:
		score = int(player_grid.y)
		if score > best_score:
			best_score = score
		save_data()
		update_ui()

	while max_generated_z < int(player_grid.y) + 18:
		spawn_lane(max_generated_z + 1)
	for old_z in lanes.keys():
		if old_z < int(player_grid.y) - 6:
			lanes[old_z]["node"].queue_free()
			lanes.erase(old_z)

func check_coin_pickup(z: int):
	if not lanes.has(z):
		return
	var rem = []
	for c in lanes[z]["coins"]:
		if c["x"] == int(player_grid.x):
			c["node"].queue_free()
			coins += 1
			save_data()
			update_ui()
		else:
			rem.append(c)
	lanes[z]["coins"] = rem

func trigger_game_over(reason: String):
	is_dead = true
	player.scale = Vector3(1.3, 0.2, 1.3)
	lbl_final.text = reason + "\n\nSkor: " + str(score) + "\nTerbaik: " + str(best_score)
	game_over_panel.visible = true

func update_ui():
	lbl_score.text = "SKOR: " + str(score) + "  (BEST: " + str(best_score) + ")"
	lbl_coin.text = "KOIN: " + str(coins)

func make_box(size: Vector3, color: Color, pos: Vector3) -> MeshInstance:
	var mi = MeshInstance.new()
	var cm = CubeMesh.new()
	cm.size = size
	var mat = SpatialMaterial.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	cm.material = mat
	mi.mesh = cm
	mi.translation = pos
	return mi

func make_tree(pos: Vector3) -> Spatial:
	var t = Spatial.new()
	t.translation = pos
	t.add_child(make_box(Vector3(0.28, 0.5, 0.28), Color8(120, 75, 40), Vector3(0, 0.25, 0)))
	t.add_child(make_box(Vector3(0.85, 0.75, 0.85), Color8(65, 155, 55), Vector3(0, 0.8, 0)))
	t.add_child(make_box(Vector3(0.55, 0.5, 0.55), Color8(85, 175, 65), Vector3(0, 1.35, 0)))
	return t

func make_car(color: Color, dir: int) -> Spatial:
	var c = Spatial.new()
	c.add_child(make_box(Vector3(1.5, 0.45, 0.85), color, Vector3(0, 0.3, 0)))
	c.add_child(make_box(Vector3(0.85, 0.38, 0.75), Color8(245, 250, 255), Vector3(-0.1 * dir, 0.68, 0)))
	return c

func save_data():
	var f = File.new()
	if f.open("user://kaze_hop_save.json", File.WRITE) == OK:
		f.store_string(to_json({"best": best_score, "coins": coins}))
		f.close()

func load_data():
	var f = File.new()
	if f.file_exists("user://kaze_hop_save.json"):
		if f.open("user://kaze_hop_save.json", File.READ) == OK:
			var d = parse_json(f.get_as_text())
			if typeof(d) == TYPE_DICTIONARY:
				best_score = int(d.get("best", 0))
				coins = int(d.get("coins", 0))
			f.close()
