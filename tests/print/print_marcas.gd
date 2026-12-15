extends SceneTree
## Print das marcas de pneu: o carro (MARCAS_CARRO=id, padrão o Renegade)
## acelera com o volante no batente MARCAS_T s (4) no RX01 (PISTA= troca) e a
## câmera olha de cima e de lado. Uso:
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
	if q == 20 + int(t_derrapa * 50.0) + 30:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(saida)
		print("print_marcas: %s (%d pontos)" % [saida, main.marcas.pontos() if main.marcas else -1])
		return true
	return false
