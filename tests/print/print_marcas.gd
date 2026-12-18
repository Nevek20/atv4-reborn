extends SceneTree
## Print das marcas de pneu: o carro (MARCAS_CARRO=id, padrão o Renegade)
## acelera com o volante no batente MARCAS_T s (4) no RX01 (PISTA= troca) e a
## câmera olha de cima e de lado. MARCAS_CHAO=terra começa no trecho de terra
## (SkidmarkIndex 1) mais perto da largada; SEM_POEIRA=1 esconde a poeira no print.
## Uso:
##   godot --path . -s res://tests/print/print_marcas.gd -- saida.png
var main
var q := 0
var saida := "marcas.png"
var t_derrapa := float(OS.get_environment("MARCAS_T")) if OS.has_environment("MARCAS_T") else 4.0
var cam: Camera3D


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		saida = a[0]
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _physics_process(_dt: float) -> bool:
	q += 1
	if main.car == null:
		return false
	var car = main.car
	if q < 20:
		return false
	if q == 20 and OS.get_environment("MARCAS_CHAO") == "terra":
		_ir_pra_terra(car)
	if q < 20 + int(t_derrapa * 50.0):
		car.test_input = {"thr": 1.0, "brk": 0.0, "steer": 1.0 if (q / 120) % 2 == 0 else -1.0}
		return false
	car.test_input = {"thr": 0.0, "brk": 1.0, "steer": 0.0}
	if cam == null:
		cam = Camera3D.new()
		root.add_child(cam)
		cam.far = 2000.0
		# centro das marcas (média dos pontos), olhando de cima e de lado
		var p: Vector3 = car.global_position
		var soma := Vector3.ZERO
		var n := 0
		if main.marcas:
			for f in main.marcas.fitas:
				for pt in f.pts:
					soma += pt.p
					n += 1
		if n > 0:
			p = soma / n
		cam.global_position = p + (Vector3(float(OS.get_environment("MARCAS_CAM").split(",")[0]), float(OS.get_environment("MARCAS_CAM").split(",")[1]), float(OS.get_environment("MARCAS_CAM").split(",")[2])) if OS.has_environment("MARCAS_CAM") else Vector3(6.0, 12.0, 6.0))
		cam.look_at(p, Vector3.UP)
		cam.make_current()
		main.hud.visible = false if main.get("hud") else false
	if q == 20 + int(t_derrapa * 50.0) + 29 and OS.get_environment("SEM_POEIRA") == "1" and car.get("poeira"):
		car.poeira.visible = false          # medir a marca sem a nuvem em cima do rastro
	if q == 20 + int(t_derrapa * 50.0) + 30:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(saida)
		print("print_marcas: %s (%d pontos)" % [saida, main.marcas.pontos() if main.marcas else -1])
		return true
	return false


## o ponto mais perto da largada com terra (SkidmarkIndex 1, Medium) num
## quadrado de 12 m todo de terra
func _ir_pra_terra(car) -> void:
	var t = main.terrain
	var p0: Vector3 = car.global_position
	var terra := func(m: int) -> bool:
		return m >= 0 and m < t.materials.size() and String(t.materials[m].get("SkidmarkType", "None")) == "Medium" \
			and int(t.materials[m].get("SkidmarkIndex", 1)) == 1
	for r in range(6, 200, 3):
		for k in 24:
			var a := TAU * k / 24.0
			var p := p0 + Vector3(cos(a), 0, sin(a)) * r
			var ok := true
			for dx in [-6, 0, 6]:
				for dz in [-6, 0, 6]:
					if not terra.call(t.material_at(p.x + dx, p.z + dz)):
						ok = false
			if ok:
				car.reset_to(Vector3(p.x, t.height_at(p.x, p.z) + 1.0, p.z), car.global_rotation.y)
				print("print_marcas: terra em %s (%.0f m da largada)" % [p, r])
				return
