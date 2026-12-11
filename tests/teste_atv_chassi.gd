extends SceneTree
## Chassi do ATV na oficina (dez/2026, melhoria NOSSA chassi_escolha). Os 10
## ATVs só usam o CHASSIS_ATV_01 (2 tempos) e o 02 (4 tempos); o catálogo
## tem 01 a 08 e os 03 a 08 não têm dono (sem o modelo 5K da garagem, pontos
## do formato antigo sem A_FRAME_FRONT_*). Confere:
##  1) pecas.json dos 10 ATVs: os 8 chassis (peças do quadro + pontos);
##     buggy e truck sem; oficina: linha "Chassi" só no ATV, com os 8;
##  2) Hawk (fábrica 01) com o chassi 06: o Body, o guidão e as balanças são
##     os do 06; o EXHAUST o do 06; o ARSE o de fábrica (o banco é a carenagem
##     do ATV; o do 06 vira ARSE_CHASSI, o motor); as rodas (WHEEL_*, física) e a
##     balança da frente (A_FRAME_FRONT_*, o 06 não tem) as de fábrica: a
##     física das rodas é a mesma; a pintura (pasta do carro) continua;
##     piloto e escape montados;
##  3) com a melhoria desligada, o chassi de fábrica.
## Uso: godot --headless --path . -s res://tests/teste_atv_chassi.gd
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const PECAS := preload("res://carro/dados/pecas.gd")

const CH := "CHASSIS_ATV_06"

var falhas := 0
var etapa := 0
var fab = null
var com = null
var off = null
var main = null


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _veiculo(id: String) -> Dictionary:
	for x in Main.frota_jogo():
		if x.id == id:
			return x
	return {}


func _novo(id: String, esc: Dictionary, x: float, desligar := false):
	var c = Car.new()
	Main.configurar(c, _veiculo(id))
	c.pecas_escolhidas = esc
	if desligar:
		c.desligadas = ["chassi_escolha"]
	root.add_child(c)
	c.reset_to(Vector3(x, 50.0, 0.0), 0.0)
	return c


func _initialize() -> void:
	var sem := false
	for v in Main.ATVS:
		var pj = JSON.parse_string(FileAccess.get_file_as_string(String(v.dir).path_join("pecas.json")))
		var ch: Dictionary = pj.get("chassis_atv", {}) if typeof(pj) == TYPE_DICTIONARY else {}
		var ok := ch.size() == 8
		for k in ch:
			for pos in ch[k].pecas:
				ok = ok and ResourceLoader.exists(String(v.dir).path_join(ch[k].pecas[pos]).simplify_path())
			ok = ok and FileAccess.file_exists(String(v.dir).path_join(ch[k].pontos).simplify_path())
		if not ok:
			_falha("%s: chassis %s" % [v.name, ch.keys()])
			sem = true
	if sem:
		print("  sem os chassis: rode o tools/gerar_buggies.py --classe atv")
	for v in [Main.frota()[9], Main.frota()[12]]:
		var pj = JSON.parse_string(FileAccess.get_file_as_string(String(v.dir).path_join("pecas.json")))
		if typeof(pj) == TYPE_DICTIONARY and not pj.get("chassis_atv", {}).is_empty():
			_falha("%s com chassi trocável" % v.name)
	print("pecas.json: %d ATVs com os 8 chassis" % Main.ATVS.size())
	fab = _novo("ATV_04", {}, 0.0)
	com = _novo("ATV_04", {"Chassis": CH}, 30.0)
	off = _novo("ATV_04", {"Chassis": CH}, 60.0, true)


func _process(_dt: float) -> bool:
	etapa += 1
	match etapa:
		2:
			_montado()
			main = load("res://main.tscn").instantiate()
			root.add_child(main)
		8:
			var i := Main.frota_jogo().map(func(x): return x.id).find("ATV_04")
			main.car.queue_free()
			main.spawn_vehicle(i, main.spawn_point(), deg_to_rad(main.spawn_yaw()))
		12:
			var l := _opcoes()
			print("oficina Hawk: Chassi %s" % [l])
			if l.size() != 8:
				_falha("oficina do Hawk sem os 8 chassis")
			var j := Main.frota_jogo().map(func(x): return x.id).find("BUGGY_10")
			main.car.queue_free()
			main.spawn_vehicle(j, main.spawn_point(), deg_to_rad(main.spawn_yaw()))
		16:
			var l := _opcoes()
			print("oficina Renegade: Chassi %s" % [l])
			if not l.is_empty():
				_falha("Renegade com linha de chassi")
			print("teste_atv_chassi: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
			return true
	return false


func _opcoes() -> Array:
	var of = main.oficina
	of._abrir_upgrade()
	var tem := false
	for linha in of._lista_upg.get_children():
		if linha.has_meta("slot") and linha.get_meta("slot") == "Chassis" and not linha.is_queued_for_deletion():
			tem = true
	return (of._upg.slots.get("Chassis", []) as Array).map(func(p): return PECAS.rotulo(p)) if tem else []


func _montado() -> void:
	var ch: Dictionary = com.pecas.chassis_atv[CH]
	var dir: String = com.asset_dir
	var corpo := String(com.model_path).simplify_path()
	var esperado := dir.path_join(ch.pecas.Body).simplify_path()
	print("  Body: %s (esperado %s)" % [corpo.get_file(), esperado.get_file()])
	if corpo != esperado or com.body_mi == null:
		_falha("o Body não é o do chassi escolhido")
	var guidao: MeshInstance3D = com.susp_vis.truck.get("Handlebar", {}).get("mi") if com.susp_vis else null
	var g_path := String(guidao.mesh.resource_path).simplify_path() if guidao else ""
	print("  guidão: %s" % g_path.get_file())
	if g_path != dir.path_join(ch.pecas.Handlebar).simplify_path():
		_falha("o guidão não é o do chassi escolhido")
	var p06: Dictionary = com._load_points(dir.path_join(ch.pontos).simplify_path())
	com._load_points(com.points_file)              # devolve o points_rot (só leitura no teste)
	print("  ARSE: fábrica %s, chassi 06 %s, montado %s (motor %s)" % [fab.points.ARSE, p06.ARSE, com.points.ARSE,
		com.points.get("ARSE_CHASSI")])
	# o banco é a carenagem do ATV (não troca): o piloto fica no ARSE de fábrica
	if not com.points.ARSE.is_equal_approx(fab.points.ARSE):
		_falha("ARSE não é o de fábrica (o piloto sai do banco)")
	if not (com.points.get("ARSE_CHASSI", Vector3.INF) as Vector3).is_equal_approx(p06.ARSE):
		_falha("ARSE_CHASSI não é o do chassi 06 (motor tremendo)")
	for k in ["WHEEL_FRONT_LEFT", "WHEEL_REAR_RIGHT", "A_FRAME_FRONT_LEFT", "A_FRAME_END_FRONT_RIGHT"]:
		if not com.points.has(k) or not com.points[k].is_equal_approx(fab.points[k]):
			_falha("%s devia ser o de fábrica" % k)
	var rodas_iguais := true
	for i in 4:
		for c in ["px", "pz", "y0", "r", "k"]:
			if not is_equal_approx(float(com.wheels[i][c]), float(fab.wheels[i][c])):
				rodas_iguais = false
				print("    roda %d %s: %s x %s" % [i, c, fab.wheels[i][c], com.wheels[i][c]])
	print("  rodas (física) iguais às de fábrica: %s; massa %.0f x %.0f" % [rodas_iguais, com.mass, fab.mass])
	if not rodas_iguais or com.mass != fab.mass:
		_falha("o chassi mexeu na física")
	# roda de trás na ponta do eixo (nosso_eixo): na altura da física em todo
	# o curso. O eixo do 06 é modelado 10 cm acima do WHEEL_REAR_* e a roda
	# presa no WHEEL_REAR_* afundava (dez/2026, "pneu traseiro sem física")
	for c in [fab, com]:
		var sv = c.susp_vis
		if sv == null or not sv.nosso_eixo:
			_falha("sem o eixo de trás NOSSO")
			continue
		var ax: Dictionary = sv.truck.RearAxle
		var pior := 0.0
		for xs in [-0.15, -0.05, 0.0, 0.05, 0.15]:
			var p: Dictionary = sv.pose_truck({"FL": 0.0, "FR": 0.0, "RL": xs, "RR": xs}, 0.0, false, true)
			for h in [ax.hl, ax.hr]:
				pior = maxf(pior, absf((p.RearAxle * h).y - (ax.wl.y + xs)))
		print("  roda de trás x curso (%s): erro de altura %.4f m" % ["fábrica" if c == fab else CH, pior])
		if pior > 0.002:
			_falha("roda de trás fora da altura da física (%.3f m)" % pior)
	print("  pintura: %d materiais, piloto %s, escape %s" % [com._mats_pintura.size(),
		com.piloto != null, not com.boca_escape_peca().is_empty()])
	if com._mats_pintura.is_empty() or not com.tem_camadas() or com.piloto == null:
		_falha("pintura ou piloto sumiram com o chassi trocado")
	if String(off.model_path).simplify_path() != String(fab.model_path).simplify_path():
		_falha("melhoria desligada devia ficar com o chassi de fábrica")
	for c in [fab, com, off]:
		c.queue_free()
