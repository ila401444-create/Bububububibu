extends Node3D

# ============ ДАННЫЕ (меняй под себя) ============

# Редкости: имя, цвет, базовый вес выпадения
var RARITIES = [
	{"name": "Обычный", "color": Color(0.56, 0.64, 0.72), "weight": 55.0},
	{"name": "Редкий", "color": Color(0.30, 0.85, 0.40), "weight": 25.0},
	{"name": "Сверхредкий", "color": Color(0.23, 0.63, 1.0), "weight": 12.0},
	{"name": "Эпический", "color": Color(0.70, 0.29, 0.95), "weight": 5.5},
	{"name": "Мифический", "color": Color(1.0, 0.23, 0.36), "weight": 2.0},
	{"name": "Легендарный", "color": Color(1.0, 0.82, 0.25), "weight": 0.5},
]

# Боксы: имя, цена, множители шанса по редкостям
var BOXES = [
	{"name": "Бокс", "price": 100, "mult": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0]},
	{"name": "Большой", "price": 300, "mult": [0.6, 1.0, 1.5, 2.0, 2.5, 3.0]},
	{"name": "Мега", "price": 800, "mult": [0.2, 0.8, 1.8, 3.0, 4.0, 6.0]},
]
var BOX_COLORS = [Color(0.80, 0.55, 0.20), Color(0.25, 0.55, 0.90), Color(0.90, 0.30, 0.50)]

# Сколько монет возвращается за дубликат (по редкости)
var DUP_COINS = [10, 25, 60, 120, 250, 500]

# Бойцы: [имя, номер редкости 0..5]
var CHARACTERS = [
	["Бобик", 0], ["Пончик", 0], ["Ворчун", 0], ["Шустрик", 0], ["Тыква", 0], ["Гром", 0],
	["Рыжик", 1], ["Колючка", 1], ["Дымок", 1], ["Ласка", 1], ["Бублик", 1],
	["Фокус", 2], ["Вихрь", 2], ["Зефир", 2], ["Кактус", 2],
	["Тень", 3], ["Искра", 3], ["Мамонт", 3],
	["Призрак", 4], ["Комета", 4], ["Дракоша", 4],
	["Король", 5], ["Феникс", 5],
]

# ============ СОСТОЯНИЕ ============
var coins = 500
var trophies = 0
var milestone = 0
var pity = 0
var owned = []
var busy = false
var spin = false
var t_acc = 0.0
var current_char = null

# 3D
var box_root
var box_base
var box_lid
var flash_light
var particles
var particle_mat

# UI
var top_label
var toast_label
var toast_tween = null
var bottom_panel
var box_buttons = []
var overlay
var name_label
var rar_label
var info_label
var coll_panel
var coll_title
var grid


func _ready():
	randomize()
	load_game()
	build_stage()
	build_ui()
	refresh_ui()


func _process(delta):
	t_acc += delta
	if not busy:
		box_root.position.y = sin(t_acc * 2.0) * 0.06
	if spin and current_char != null:
		current_char.rotation.y += delta * 1.3


# ============ СОХРАНЕНИЕ ============
func save_game():
	var d = {"coins": coins, "trophies": trophies, "milestone": milestone, "pity": pity, "owned": owned}
	var f = FileAccess.open("user://save.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))


func load_game():
	if not FileAccess.file_exists("user://save.json"):
		return
	var f = FileAccess.open("user://save.json", FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return
	coins = int(d.get("coins", 500))
	trophies = int(d.get("trophies", 0))
	milestone = int(d.get("milestone", 0))
	pity = int(d.get("pity", 0))
	owned = []
	for v in d.get("owned", []):
		var i = int(v)
		if i >= 0 and i < CHARACTERS.size() and not owned.has(i):
			owned.append(i)


# ============ 3D-СЦЕНА ============
func _sph(r):
	var m = SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 24
	m.rings = 12
	return m


func _cyl(rt, rb, h):
	var m = CylinderMesh.new()
	m.top_radius = rt
	m.bottom_radius = rb
	m.height = h
	m.radial_segments = 24
	return m


func _cap(r, h):
	var m = CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 24
	return m


func _bx(x, y, z):
	var m = BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


func _mi(mesh, color):
	var m = MeshInstance3D.new()
	m.mesh = mesh
	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	m.material_override = mat
	return m


func _add(parent, node, pos, rot = Vector3.ZERO):
	node.position = pos
	node.rotation_degrees = rot
	parent.add_child(node)
	return node


func build_stage():
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.10, 0.12, 0.25)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.75, 0.9)
	env.ambient_light_energy = 0.8
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -25, 0)
	sun.light_energy = 1.0
	add_child(sun)

	var cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 45.0
	cam.position = Vector3(0, 1.6, 7.0)
	add_child(cam)
	cam.look_at(Vector3(0, 0.6, 0))

	# площадка
	_add(self, _mi(_cyl(2.2, 2.4, 0.2), Color(0.18, 0.20, 0.38)), Vector3(0, -0.1, 0))

	# бокс
	box_root = Node3D.new()
	add_child(box_root)
	box_base = _add(box_root, _mi(_bx(1.4, 0.9, 1.4), BOX_COLORS[0]), Vector3(0, 0.45, 0))
	box_lid = _add(box_root, _mi(_bx(1.55, 0.3, 1.55), BOX_COLORS[0].lightened(0.2)), Vector3(0, 1.05, 0))
	var q = Label3D.new()
	q.text = "?"
	q.font_size = 220
	q.pixel_size = 0.004
	q.modulate = Color(1, 1, 1)
	_add(box_root, q, Vector3(0, 0.45, 0.72))

	# вспышка и частицы
	flash_light = OmniLight3D.new()
	flash_light.light_energy = 0.0
	flash_light.omni_range = 9.0
	add_child(flash_light)
	flash_light.position = Vector3(0, 1.5, 1.5)

	particles = CPUParticles3D.new()
	particles.one_shot = true
	particles.emitting = false
	particles.amount = 80
	particles.lifetime = 1.2
	particles.explosiveness = 1.0
	particles.direction = Vector3(0, 1, 0)
	particles.spread = 180.0
	particles.initial_velocity_min = 3.0
	particles.initial_velocity_max = 7.0
	particles.gravity = Vector3(0, -6, 0)
	var pm = _sph(0.07)
	particle_mat = StandardMaterial3D.new()
	particle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	particle_mat.albedo_color = Color(1, 1, 1)
	pm.material = particle_mat
	particles.mesh = pm
	add_child(particles)
	particles.position = Vector3(0, 1.0, 0)


func set_box_style(bi):
	box_base.material_override.albedo_color = BOX_COLORS[bi]
	box_lid.material_override.albedo_color = BOX_COLORS[bi].lightened(0.2)


func reset_box():
	box_lid.position = Vector3(0, 1.05, 0)
	box_lid.rotation = Vector3.ZERO
	box_lid.scale = Vector3.ONE
	box_root.rotation = Vector3.ZERO
	box_root.visible = true


# Процедурный 3D-персонаж: внешность зависит от номера
func make_character(idx):
	var rar = CHARACTERS[idx][1]
	var rng = RandomNumberGenerator.new()
	rng.seed = 1000 + idx * 7919
	var hue = rng.randf()
	var c1 = Color.from_hsv(hue, 0.65, 0.95)
	var c2 = Color.from_hsv(fmod(hue + 0.5, 1.0), 0.6, 0.9)
	var skin = Color.from_hsv(rng.randf(), 0.25, 1.0)
	var root = Node3D.new()

	# ноги
	_add(root, _mi(_cyl(0.12, 0.12, 0.45), c2), Vector3(-0.2, 0.225, 0))
	_add(root, _mi(_cyl(0.12, 0.12, 0.45), c2), Vector3(0.2, 0.225, 0))

	# тело
	var body_type = rng.randi() % 3
	var body_mesh
	if body_type == 0:
		body_mesh = _cap(0.38, 1.0)
	elif body_type == 1:
		body_mesh = _bx(0.8, 0.9, 0.5)
	else:
		body_mesh = _cyl(0.3, 0.45, 0.9)
	_add(root, _mi(body_mesh, c1), Vector3(0, 0.88, 0))

	# руки
	_add(root, _mi(_cap(0.1, 0.6), c1), Vector3(-0.55, 0.9, 0), Vector3(0, 0, -20))
	_add(root, _mi(_cap(0.1, 0.6), c1), Vector3(0.55, 0.9, 0), Vector3(0, 0, 20))

	# голова
	var head_box = rng.randf() < 0.4
	var head_z = 0.4
	if head_box:
		_add(root, _mi(_bx(0.76, 0.7, 0.76), skin), Vector3(0, 1.55, 0))
		head_z = 0.38
	else:
		_add(root, _mi(_sph(0.4), skin), Vector3(0, 1.55, 0))

	# лицо
	_add(root, _mi(_sph(0.09), Color(1, 1, 1)), Vector3(-0.15, 1.62, head_z - 0.04))
	_add(root, _mi(_sph(0.09), Color(1, 1, 1)), Vector3(0.15, 1.62, head_z - 0.04))
	_add(root, _mi(_sph(0.045), Color(0, 0, 0)), Vector3(-0.15, 1.62, head_z + 0.04))
	_add(root, _mi(_sph(0.045), Color(0, 0, 0)), Vector3(0.15, 1.62, head_z + 0.04))
	_add(root, _mi(_bx(0.18, 0.035, 0.03), Color(0.2, 0.05, 0.05)), Vector3(0, 1.43, head_z))

	# аксессуар
	var acc = rng.randi() % 5
	if acc == 0:
		var horn = Color(1, 0.95, 0.8)
		_add(root, _mi(_cyl(0.0, 0.09, 0.35), horn), Vector3(-0.22, 2.0, 0), Vector3(0, 0, 25))
		_add(root, _mi(_cyl(0.0, 0.09, 0.35), horn), Vector3(0.22, 2.0, 0), Vector3(0, 0, -25))
	elif acc == 1:
		_add(root, _mi(_sph(0.15), skin), Vector3(-0.36, 1.88, 0))
		_add(root, _mi(_sph(0.15), skin), Vector3(0.36, 1.88, 0))
	elif acc == 2:
		_add(root, _mi(_cyl(0.02, 0.02, 0.4), c2), Vector3(0, 2.1, 0))
		_add(root, _mi(_sph(0.08), c2), Vector3(0, 2.34, 0))
	elif acc == 3:
		_add(root, _mi(_cyl(0.46, 0.46, 0.06), c2), Vector3(0, 1.9, 0))
		_add(root, _mi(_cyl(0.28, 0.28, 0.3), c2), Vector3(0, 2.05, 0))
	else:
		_add(root, _mi(_bx(0.1, 0.35, 0.5), c2), Vector3(0, 2.0, 0))

	# корона для легендарных
	if rar == 5:
		var gold = Color(1.0, 0.82, 0.25)
		_add(root, _mi(_cyl(0.3, 0.3, 0.08), gold), Vector3(0, 2.3, 0))
		for k in range(5):
			var a = TAU * float(k) / 5.0
			_add(root, _mi(_cyl(0.0, 0.07, 0.2), gold), Vector3(cos(a) * 0.27, 2.45, sin(a) * 0.27))

	return root


# ============ ЛОГИКА ============
func roll_rarity(bi):
	var mult = BOXES[bi]["mult"]
	var weights = []
	var total = 0.0
	for i in range(RARITIES.size()):
		var w = RARITIES[i]["weight"] * mult[i]
		if i >= 3:
			w *= 1.0 + float(pity) * 0.05  # защита от невезения
		weights.append(w)
		total += w
	var x = randf() * total
	for i in range(weights.size()):
		x -= weights[i]
		if x <= 0.0:
			return i
	return 0


func pick_char(rar):
	var pool = []
	var unowned = []
	for i in range(CHARACTERS.size()):
		if CHARACTERS[i][1] == rar:
			pool.append(i)
			if not owned.has(i):
				unowned.append(i)
	if unowned.size() > 0 and randf() < 0.7:
		return unowned[randi() % unowned.size()]
	return pool[randi() % pool.size()]


func open_box(bi):
	if busy:
		return
	var price = BOXES[bi]["price"]
	if coins < price:
		toast("Не хватает монет. Сыграй бой!")
		return
	busy = true
	coins -= price
	set_box_style(bi)
	reset_box()
	box_root.position.y = 0.0
	refresh_ui()

	var rar = roll_rarity(bi)
	var idx = pick_char(rar)
	var is_new = not owned.has(idx)
	var extra = ""
	if is_new:
		owned.append(idx)
	else:
		var back = DUP_COINS[rar]
		coins += back
		extra = "Дубликат! +" + str(back) + " монет"
	if rar >= 3:
		pity = 0
	else:
		pity += 1
	save_game()

	# тряска
	var t = create_tween()
	for i in range(8):
		var ang = 10.0 if i % 2 == 0 else -10.0
		t.tween_property(box_root, "rotation:z", deg_to_rad(ang), 0.07)
	t.tween_property(box_root, "rotation:z", 0.0, 0.06)
	await t.finished

	# вспышка, частицы, крышка улетает
	var col = RARITIES[rar]["color"]
	particle_mat.albedo_color = col
	flash_light.light_color = col
	particles.restart()
	var f = create_tween()
	f.tween_property(flash_light, "light_energy", 10.0, 0.1)
	f.tween_property(flash_light, "light_energy", 0.0, 0.6)
	var lt = create_tween().set_parallel(true)
	lt.tween_property(box_lid, "position:y", 4.0, 0.7)
	lt.tween_property(box_lid, "rotation:x", deg_to_rad(-200.0), 0.7)
	lt.tween_property(box_lid, "scale", Vector3.ZERO, 0.4).set_delay(0.3)

	# боец вылетает из бокса
	current_char = make_character(idx)
	current_char.position = Vector3(0, 0.9, 0)
	current_char.scale = Vector3.ONE * 0.1
	add_child(current_char)
	var ct = create_tween().set_parallel(true)
	ct.tween_property(current_char, "scale", Vector3.ONE * 1.2, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ct.tween_property(current_char, "position:y", 1.4, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ct.tween_property(current_char, "rotation:y", TAU, 0.8)
	await ct.finished
	spin = true
	show_result(idx, extra, is_new)


func do_battle():
	if busy:
		return
	var win = randf() < 0.6
	var dt = 0
	var dc = 0
	if win:
		dt = randi_range(6, 10)
		dc = randi_range(40, 80)
	else:
		dt = -randi_range(2, 6)
		dc = randi_range(10, 20)
	var before = trophies
	trophies = max(0, trophies + dt)
	coins += dc
	var diff = trophies - before
	var sign_s = "+" if diff >= 0 else ""
	var txt = ("Победа! " if win else "Поражение. ") + sign_s + str(diff) + " трофеев, +" + str(dc) + " монет"
	var m = int(trophies / 50)
	if m > milestone:
		var bonus = 300 * (m - milestone)
		coins += bonus
		milestone = m
		txt += "\nНаграда за трофеи: +" + str(bonus) + " монет!"
	save_game()
	refresh_ui()
	toast(txt)


# ============ UI ============
func _place(c, al, at, ar, ab, ol, ot, orr, ob):
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = orr
	c.offset_bottom = ob


func _label(size, color = Color(1, 1, 1)):
	var l = Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _btn(text, size, min_h):
	var b = Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(0, min_h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


func build_ui():
	var layer = CanvasLayer.new()
	add_child(layer)
	var root = Control.new()
	_place(root, 0, 0, 1, 1, 0, 0, 0, 0)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	# верхняя строка
	top_label = _label(32)
	_place(top_label, 0, 0, 1, 0, 10, 30, -10, 140)
	root.add_child(top_label)

	toast_label = _label(30, Color(1, 0.95, 0.6))
	_place(toast_label, 0, 0, 1, 0, 20, 150, -20, 260)
	toast_label.modulate.a = 0.0
	root.add_child(toast_label)

	# нижняя панель: боксы + бой + коллекция
	bottom_panel = VBoxContainer.new()
	bottom_panel.anchor_left = 0.0
	bottom_panel.anchor_right = 1.0
	bottom_panel.anchor_top = 1.0
	bottom_panel.anchor_bottom = 1.0
	bottom_panel.offset_left = 20
	bottom_panel.offset_right = -20
	bottom_panel.offset_top = -30
	bottom_panel.offset_bottom = -30
	bottom_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom_panel.add_theme_constant_override("separation", 14)
	root.add_child(bottom_panel)

	var row1 = HBoxContainer.new()
	row1.add_theme_constant_override("separation", 10)
	bottom_panel.add_child(row1)
	for i in range(BOXES.size()):
		var b = _btn(BOXES[i]["name"] + "\n" + str(BOXES[i]["price"]) + " монет", 30, 150)
		b.pressed.connect(open_box.bind(i))
		row1.add_child(b)
		box_buttons.append(b)

	var row2 = HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	bottom_panel.add_child(row2)
	var bb = _btn("Бой", 34, 120)
	bb.pressed.connect(do_battle)
	row2.add_child(bb)
	var cb = _btn("Коллекция", 34, 120)
	cb.pressed.connect(open_collection)
	row2.add_child(cb)

	# результат
	overlay = VBoxContainer.new()
	overlay.anchor_left = 0.0
	overlay.anchor_right = 1.0
	overlay.anchor_top = 1.0
	overlay.anchor_bottom = 1.0
	overlay.offset_left = 20
	overlay.offset_right = -20
	overlay.offset_top = -30
	overlay.offset_bottom = -30
	overlay.grow_vertical = Control.GROW_DIRECTION_BEGIN
	overlay.add_theme_constant_override("separation", 8)
	overlay.visible = false
	root.add_child(overlay)
	name_label = _label(72)
	rar_label = _label(38)
	info_label = _label(34, Color(1, 0.95, 0.6))
	overlay.add_child(name_label)
	overlay.add_child(rar_label)
	overlay.add_child(info_label)
	var ok = _btn("ОК", 40, 130)
	ok.pressed.connect(_on_ok)
	overlay.add_child(ok)

	# коллекция
	coll_panel = Panel.new()
	_place(coll_panel, 0, 0, 1, 1, 0, 0, 0, 0)
	coll_panel.visible = false
	root.add_child(coll_panel)
	var cv = VBoxContainer.new()
	_place(cv, 0, 0, 1, 1, 20, 30, -20, -30)
	cv.add_theme_constant_override("separation", 14)
	coll_panel.add_child(cv)
	coll_title = _label(40)
	cv.add_child(coll_title)
	var back = _btn("Назад", 36, 110)
	back.pressed.connect(close_collection)
	cv.add_child(back)
	var sc = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cv.add_child(sc)
	grid = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(grid)


func refresh_ui():
	top_label.text = "Монеты: " + str(coins) + "    Трофеи: " + str(trophies) + "\nБойцы: " + str(owned.size()) + "/" + str(CHARACTERS.size())
	for i in range(box_buttons.size()):
		box_buttons[i].modulate = Color(1, 1, 1) if coins >= BOXES[i]["price"] else Color(1, 1, 1, 0.5)


func toast(t):
	toast_label.text = t
	toast_label.modulate.a = 1.0
	if toast_tween != null:
		toast_tween.kill()
	toast_tween = create_tween()
	toast_tween.tween_interval(2.0)
	toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.5)


func show_result(idx, extra, is_new):
	var rar = CHARACTERS[idx][1]
	name_label.text = CHARACTERS[idx][0]
	name_label.add_theme_color_override("font_color", RARITIES[rar]["color"])
	rar_label.text = RARITIES[rar]["name"]
	rar_label.add_theme_color_override("font_color", RARITIES[rar]["color"])
	info_label.text = "НОВЫЙ БОЕЦ!" if is_new else extra
	bottom_panel.visible = false
	overlay.visible = true
	refresh_ui()


func _on_ok():
	overlay.visible = false
	if current_char != null:
		current_char.queue_free()
		current_char = null
	spin = false
	reset_box()
	busy = false
	bottom_panel.visible = true
	refresh_ui()


func open_collection():
	if busy:
		return
	fill_collection()
	coll_panel.visible = true
	bottom_panel.visible = false


func close_collection():
	coll_panel.visible = false
	bottom_panel.visible = true


func fill_collection():
	coll_title.text = "Коллекция " + str(owned.size()) + "/" + str(CHARACTERS.size())
	for c in grid.get_children():
		c.queue_free()
	for i in range(CHARACTERS.size()):
		var rar = CHARACTERS[i][1]
		var b = Button.new()
		b.custom_minimum_size = Vector2(0, 150)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 26)
		if owned.has(i):
			b.text = CHARACTERS[i][0] + "\n" + RARITIES[rar]["name"]
			b.add_theme_color_override("font_color", RARITIES[rar]["color"])
			b.pressed.connect(preview.bind(i))
		else:
			b.text = "???\n" + RARITIES[rar]["name"]
			b.disabled = true
		grid.add_child(b)


func preview(idx):
	coll_panel.visible = false
	busy = true
	box_root.visible = false
	current_char = make_character(idx)
	current_char.position = Vector3(0, 0.4, 0)
	current_char.scale = Vector3.ONE * 1.3
	add_child(current_char)
	spin = true
	show_result(idx, "", false)
