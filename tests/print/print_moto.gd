extends SceneTree
## Prints da moto no jogo (main.tscn, câmera do jogo): a moto sai da
## largada do RX01 acelerando, vira e inclina na curva (equilíbrio 0x2138e8).
## Uso (precisa de tela): godot --path . --fixed-fps 50 -s res://tests/print/print_moto.gd -- saida
##   sai <saida>_<t>.png; MOTO=BIKE_10, FOTOS=1.2,3.0 (s), ACEL=0.6,
##   VIRA=0.5 (+ = esquerda) a partir de VIRA_T=1.6 s, CAM_MODO=0 (perto)

var main
var saida := "/tmp/moto"
var fotos: Array = [1.2, 3.0]
var frames := 0
var t := 0.0
var foto_i := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		saida = args[0]
	if OS.has_environment("FOTOS"):
		fotos = Array(OS.get_environment("FOTOS").split(",", false)).map(func(x): return float(x))
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _env(k: String, d: float) -> float:
	return float(OS.get_environment(k)) if OS.has_environment(k) else d


func _process(_dt: float) -> bool:
	frames += 1
	if frames == 2:
		var ids: Array = main.frota_jogo().map(func(x): return x.id)
		var id := OS.get_environment("MOTO") if OS.has_environment("MOTO") else "BIKE_10"
		main.car.queue_free()
		main.spawn_vehicle(ids.find(id), main.spawn_point(), deg_to_rad(main.spawn_yaw()))
		main.cam_mode = int(_env("CAM_MODO", 0))
	if frames == 3:
		main.hud.visible = false
		if main.fps_label:
			main.fps_label.visible = false
	return false


func _physics_process(dt: float) -> bool:
	if frames < 2:
		return false
	t += dt
	var c = main.car
	c.test_input = {"thr": _env("ACEL", 0.6), "brk": 0.0,
		"steer": _env("VIRA", 0.5) if t >= _env("VIRA_T", 1.6) else 0.0, "lean": 0.0, "bici": false}
	if foto_i < fotos.size() and t >= float(fotos[foto_i]):
		var arq := "%s_%.1f.png" % [saida, float(fotos[foto_i])]
		root.get_viewport().get_texture().get_image().save_png(arq)
		var rol := rad_to_deg(asin(clampf(-c.global_transform.basis.x.y, -1.0, 1.0)))
		print("print: %s  %.0f mph, rolagem %.1f°, alvo do jogo %.1f°" % [arq,
			c.linear_velocity.length() / 0.44694445, rol, c.bb_alvo])
		foto_i += 1
	if foto_i >= fotos.size() or t > 12.0:
		quit()
		return true
	return false
