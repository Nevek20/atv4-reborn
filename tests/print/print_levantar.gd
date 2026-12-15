extends SceneTree
## Prints do levantar (Post_Crash) no jogo de verdade (main.tscn, câmera da
## queda e tela preta da reposição): o ATV_04 tomba devagar de lado no RX01
## (um caso do teste_levantar) e sai um print em cada tempo depois da queda.
## Uso (precisa de tela): godot --path . --fixed-fps 50 -s res://tests/print/print_levantar.gd -- saida
##   sai <saida>_<t>.png; FOTOS=1.6,2.4,3.0 (s depois da queda), LINK=5 VEL=5
##   LADO=1 GIRO=30 (o caso), DESLIGAR=levantar_espera (o jogo), VEICULO=BIKE_10 (outro)

const Corrida := preload("res://pista/corrida.gd")

var main
var saida := "/tmp/levantar"
var fotos: Array = [1.6, 2.4, 3.0]
var frames := 0
var t := 0.0
var t_queda := -1.0
var t_post := -1.0
var t_repor := -1.0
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
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/pistas/rx01/corrida.json"))
		var l := int(_env("LINK", 5))
		var p: Vector3 = Corrida.mundo(d.links[l].p)
		var dv: Vector3 = Corrida.dir_mundo(d.links[l].dir).rotated(Vector3.UP, deg_to_rad(_env("GIRO", 30.0)))
		main.car.queue_free()
		main.spawn_vehicle(ids.find(OS.get_environment("VEICULO") if OS.has_environment("VEICULO") else "ATV_04"), Vector3(p.x, main.terrain.height_at(p.x, p.z) + 1.0, p.z), atan2(dv.x, dv.z))
		var c = main.car
		c.name = "ATV"                # o ragdoll sorteia pela hash do nome (o mesmo do teste_levantar)
		if OS.has_environment("DESLIGAR"):
			c.desligadas = c.desligadas + Array(OS.get_environment("DESLIGAR").split(","))
		c.global_transform.basis = c.global_transform.basis * Basis(Vector3.BACK, deg_to_rad(80.0 * _env("LADO", 1.0)))
		c.linear_velocity = dv.normalized() * _env("VEL", 5.0)
		c.repor_queda.connect(func(): if t_repor < 0.0: t_repor = t)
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
	if t_queda < 0.0 and not c.piloto_no_carro:
		t_queda = t
	var rg = c.ragdoll
	if t_queda >= 0.0 and t_post < 0.0 and rg and is_instance_valid(rg) and rg.post != "":
		t_post = t
	if t_queda >= 0.0 and foto_i < fotos.size() and t - t_queda >= float(fotos[foto_i]):
		var arq := "%s_%.1f.png" % [saida, float(fotos[foto_i])]
		root.get_viewport().get_texture().get_image().save_png(arq)
		print("print: %s" % arq)
		foto_i += 1
	if foto_i >= fotos.size() or t > 12.0:
		print("queda %.2f s, levantar %+.2f s, reposição pedida %+.2f s (depois da queda)" % [
			t_queda, t_post - t_queda if t_post >= 0.0 else -1.0, t_repor - t_queda if t_repor >= 0.0 else -1.0])
		quit()
		return true
	return false
