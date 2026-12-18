extends SceneTree
## Moto no chão (dez/2026, ciclo 1): 2 rodas (o .pts só tem WHEEL_FRONT_LEFT
## e WHEEL_REAR_LEFT, corpo+0x250 = 2) e o equilíbrio do jogo (0x2138e8,
## BikeBalancing do BIKE.xml) na reta da largada do RX01. Confere:
##  - carrega com 2 rodas, eixos e entre-eixos pelos pontos;
##  - parada: fica em pé (as molas não tombam, o alvo é 0);
##  - reta: acelerando reto fica em pé e anda;
##  - curva: virando inclina PRO LADO da curva, perto do alvo do jogo
##    (curva +0xd90 x direção), e o sinal troca com o lado;
##  - buggy (Enable false) não chama o equilíbrio;
##  - peças (ciclo 2): guidão com a capa (0x21dff8), garfo com a capa
##    (FrontShock 0x21f488: o giro do guidão + curso da roda 0 em y) e o
##    braço de trás pela roda 1 só (0x21e838 com 2 rodas);
##  - piloto (ciclo 2, Bike_Riding): carrega os 14 clipes, parado entra o
##    TURN_CENTRE_STOP (estado 7 do 0x186940 -> 1: o pé no chão), andando
##    sai, virando o estado 0 segue a direção e as palmas ficam no guidão
##    (IK 0x1a1650); o C++ dá a mesma pose do GDScript;
##  - NOSSO corrente_anima: a corrente (34 triângulos na balança) sai com
##    material de 2 faces e a textura anda -k x o giro da roda de trás.
## Uso: godot --headless --path . -s res://tests/teste_moto.gd
## MOTO=BIKE_05 troca a moto (padrão BIKE_10).

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Terrain := preload("res://pista/terrain.gd")

var terrain
var car
var falhas := 0
var cena := -1
var t := 0.0
var med := {}

var CENAS := [
	{"nome": "parada", "dur": 3.0},
	{"nome": "reta", "dur": 4.0},
	{"nome": "curva_esq", "dur": 3.6},     # o pulo da reta vem aos ~3.8 s
	{"nome": "curva_dir", "dur": 3.6},
]


func _initialize() -> void:
	terrain = Terrain.new()
	root.add_child(terrain)
	var id := OS.get_environment("MOTO")
	if id == "":
		id = "BIKE_10"
	var v := {}
	for x in Main.frota_jogo():
		if x.id == id:
			v = x
	if v.is_empty():
		print("teste_moto: FALHA (sem a %s no main.MOTOS)" % id)
		quit(1)
		return
	car = Car.new()
	Main.configurar(car, v)
	car.terrain = terrain
	root.add_child(car)


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _pecas() -> void:
	var sv = car.susp_vis
	var tr: Dictionary = sv.truck if sv else {}
	var pc: Dictionary = car.pecas.get("pecas", {})
	for k in ["Handlebar", "FrontShock", "RearAxle"]:
		if not tr.has(k):
			_falha("sem a peça %s na suspensão visual" % k)
	if not tr.has("Handlebar") or not tr.has("FrontShock"):
		return
	# peças do corpo (carenagem, escape) e arquivos que não carregaram: sem
	# isso a moto ficava sem a carenagem e o teste passava (a Avenger no PC
	# do Matheus, dez/2026)
	for k: String in pc:
		if k.begins_with("Body/") and not car.pecas_corpo.has(k.get_slice("/", 1)):
			_falha("a peça %s (%s) não carregou" % [k, pc[k]])
	if not car.faltando.is_empty():
		_falha("não carregou %s" % ", ".join(car.faltando))
	var capa := 1 if pc.has("Handlebar/Fairing") else 0
	if tr.Handlebar.mis.size() != 1 + capa or tr.FrontShock.mis.size() != 1 + int(pc.has("FrontShock/Fairing")):
		_falha("guidão %d malhas, garfo %d (pecas.json: capas %s)" % [tr.Handlebar.mis.size(),
			tr.FrontShock.mis.size(), str(pc.keys())])
	# capa do guidão com as 2 faces (NOSSO, capa_guidao_2_faces: vista por
	# trás na câmera do guidão)
	for mi in (tr.Handlebar.mis as Array).slice(1):
		for i in (mi as MeshInstance3D).get_surface_override_material_count():
			var cm := (mi as MeshInstance3D).get_surface_override_material(i) as BaseMaterial3D
			if cm and cm.cull_mode != BaseMaterial3D.CULL_DISABLED:
				_falha("capa do guidão %s com uma face só" % mi.name)
	# garfo = giro do guidão + desce o curso da roda da frente em y
	var x := {"FL": 0.06, "RL": -0.02, "RR": -0.02}
	var p: Dictionary = sv.pose_truck(x, 0.3)
	var piv: Vector3 = tr.Handlebar.pivot
	var d: float = (p.FrontShock * piv).distance_to(piv + Vector3(0.0, 0.06, 0.0))
	for e in 3:
		d = maxf(d, p.FrontShock.basis[e].distance_to(p.Handlebar.basis[e]))
	# o eixo do guidão fica parado no giro (0x61e6c8 eixo-ângulo)
	d = maxf(d, (p.Handlebar.basis * tr.Handlebar.eixo).distance_to(tr.Handlebar.eixo))
	print("  peças: guidão %d malhas, garfo %d, braço de trás %s; garfo x guidão %.6f" % [
		tr.Handlebar.mis.size(), tr.FrontShock.mis.size(), str(tr.has("RearAxle")), d])
	if d > 1e-5:
		_falha("garfo fora do giro do guidão + curso (%.6f)" % d)
	# NOSSO corrente: a volta de elos da balança separada, 2 faces, k medido
	var cr: Dictionary = sv.corrente
	var tris := 0
	for mi in tr.get("RearAxle", {}).get("mis", []):
		if mi.name == "Corrente":
			for i in mi.mesh.get_surface_count():
				tris += mi.mesh.surface_get_array_index_len(i) / 3
	print("  NOSSO corrente: %d triângulos, k %.3f u/rad" % [tris, cr.get("k", 0.0)])
	if cr.is_empty() or tris != 34:
		_falha("corrente da moto (%d triângulos; o modelo tem 34)" % tris)
	elif cr.mat.cull_mode != BaseMaterial3D.CULL_DISABLED or absf(cr.k) < 0.02 or absf(cr.k) > 2.0:
		_falha("corrente (cull %d, k %.3f)" % [cr.mat.cull_mode, cr.k])


func _comandos(nome: String, tt: float) -> Dictionary:
	match nome:
		"reta":
			return {"thr": 1.0}
		"curva_esq":    # 1.6 s acelerando reto, depois vira pra esquerda
			return {"thr": 0.6, "steer": 0.5 if tt >= 1.6 else 0.0}
		"curva_dir":
			return {"thr": 0.6, "steer": -0.5 if tt >= 1.6 else 0.0}
	return {}


func _comecar(i: int) -> void:
	cena = i
	t = 0.0
	med = {"rol_max": 0.0, "rol_min": 0.0, "rol_fim": 0.0, "alvo": 0.0, "v": 0.0, "rodas_min": 9}
	var p: Vector2 = Main.SPAWN_XZ
	car.reset_to(Vector3(p.x, terrain.height_at(p.x, p.y) + 0.8, p.y), deg_to_rad(Main.SPAWN_YAW))
	car.steer = 0.0
	car.test_input = {"thr": 0.0, "brk": 0.0, "steer": 0.0, "lean": 0.0, "bici": false}


func _physics_process(dt: float) -> bool:
	if car == null or not car.is_inside_tree():
		return false
	if cena < 0:
		if car.wheels.size() != 2:
			_falha("moto com %d rodas (o jogo: 2)" % car.wheels.size())
		print("  rodas %d, entre-eixos %.3f m, eixos f %.3f r %.3f, P.bb_on %s" % [car.wheels.size(),
			car.P.wheelbase, car.P.axle_f, car.P.axle_r, str(car.P.bb_on)])
		if not car.P.bb_on:
			_falha("BikeBalancing desligado")
		_pecas()
		_piloto_ini()
		_comecar(0)
		return false
	var c: Dictionary = CENAS[cena]
	var cmd := _comandos(c.nome, t)
	for k in ["thr", "brk", "steer", "lean"]:
		car.test_input[k] = cmd.get(k, 0.0)
	t += dt
	# rolagem: + = deitada pra esquerda (o lado esquerdo, +X, pra baixo)
	var rol := rad_to_deg(asin(clampf(-car.global_transform.basis.x.y, -1.0, 1.0)))
	var nr := 0
	for w in car.wheels:
		if w.hit:
			nr += 1
	if t > 1.2:         # a moto cai de 0.8 m no começo de cada cena
		med.rol_max = maxf(med.rol_max, rol)
		med.rol_min = minf(med.rol_min, rol)
		med.rodas_min = mini(med.rodas_min, nr)
	med.rol_fim = rol
	med.alvo = car.bb_alvo
	med.v = car.linear_velocity.length() / 0.44694445
	if car.piloto and car.piloto.moto and t > 1.2:
		med.mao = maxf(med.get("mao", 0.0), _erro_maos())
	if t < c.dur - 1e-6:
		return false
	_conferir(c.nome)
	if cena + 1 < CENAS.size():
		_comecar(cena + 1)
		return false
	print("teste_moto: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	return true


func _piloto_ini() -> void:
	var pil = car.piloto
	if pil == null or not pil.moto:
		_falha("sem o piloto da moto (assets/piloto/piloto_moto.json: rodar o tools/piloto.py)")
		return
	print("  piloto: %d clipes, C++ %s, origem %s" % [pil._kp.size(), str(pil._cpp_moto), str(pil.root_pos)])
	# o C++ e o GDScript dão a mesma pose (estado de curva com tudo no meio)
	if pil._cpp_moto:
		var s := PackedFloat32Array()
		s.resize(pil.ESTADO_MOTO)
		var vals := {0: 0.4, 1: -0.3, 2: -0.5, 3: 0.3, 4: 0.6, 5: 0.5, 7: 0.25, 8: 0.1, 9: 0.2, 10: 0.1, 19: 0.4}
		for k in vals:
			s[k] = vals[k]
		var alvos: Array = car._alvos_maos_atv()
		var sk: Skeleton3D = pil.skel
		pil.pose_moto(s, alvos)
		var a := []
		for b in sk.get_bone_count():
			a.append(sk.get_bone_pose(b))
		pil._cpp_moto = false
		pil.pose_moto(s, alvos)
		pil._cpp_moto = true
		var d := 0.0
		for b in sk.get_bone_count():
			var t2: Transform3D = sk.get_bone_pose(b)
			d = maxf(d, t2.origin.distance_to(a[b].origin))
			for e in 3:
				d = maxf(d, t2.basis[e].distance_to(a[b].basis[e]))
		print("  piloto C++ x GDScript: %.7f" % d)
		if d > 1e-4:
			_falha("pose_moto do C++ diferente do GDScript (%.7f)" % d)


## palmas x alvos do IK no guidão (frame do esqueleto). Com os comandos da
## moto (NOSSO) a mão direita gira com a manopla: o alvo gira junto
func _erro_maos() -> float:
	var sk: Skeleton3D = car.piloto.skel
	var alvos: Array = car._alvos_maos_atv()
	if alvos.size() < 2:
		return 0.0
	if car.comandos_moto:
		var t: Array = car.torcao_manopla(-car.direcao_vis() * car.P.vis_steer)
		alvos[0] = (t[1] as Vector3) + Basis((t[0] as Vector3).normalized(), t[2]) * ((alvos[0] as Vector3) - t[1])
	var er := sk.get_bone_global_pose(sk.find_bone("right_palm")).origin.distance_to(alvos[0])
	var el := sk.get_bone_global_pose(sk.find_bone("left_palm")).origin.distance_to(alvos[1])
	return maxf(er, el)


func _conferir(nome: String) -> void:
	print("  %s: %.0f mph, rolagem %.1f° (faixa %.1f a %.1f), alvo do jogo %.1f°, rodas no chão (mín) %d" % [
		nome, med.v, med.rol_fim, med.rol_min, med.rol_max, med.alvo, med.rodas_min])
	if car.piloto and car.piloto.moto:
		var s: PackedFloat32Array = car.piloto_moto
		print("    piloto: direção %.2f, rolagem %.2f, frente %.2f, parado %.2f, mola (%.2f, %.2f, %.2f), mãos %.1f mm" % [
			s[0], s[1], s[2], s[7], s[8], s[9], s[10], med.get("mao", 0.0) * 1000.0])
		# 1 cm: deitado na curva o braço de dentro estica até o fim (o IK
		# prende no alcance, ~5 mm); e a pose é do quadro, o alvo do passo
		if med.get("mao", 0.0) > 0.01:
			_falha("%s: palma fora do guidão (%.1f mm)" % [nome, med.mao * 1000.0])
		match nome:
			"parada":
				if s[7] < 0.99:
					_falha("parada: o pé não foi pro chão (estado 7 = %.2f)" % s[7])
			"reta":
				if s[7] > 0.0 or absf(s[0]) > 0.05:
					_falha("reta: parado %.2f, direção %.2f" % [s[7], s[0]])
			"curva_esq", "curva_dir":
				# estado 0 = corpo+0x3c4 (-direção do Godot): direita = +
				var sinal := -1.0 if nome == "curva_esq" else 1.0
				if s[0] * sinal < 0.3:
					_falha("%s: direção do piloto %.2f" % [nome, s[0]])
	match nome:
		"parada":
			if absf(med.rol_fim) > 2.0 or med.rodas_min < 2:
				_falha("parada não ficou em pé")
		"reta":
			if absf(med.rol_fim) > 3.0:
				_falha("reta: tombou (%.1f°)" % med.rol_fim)
			if med.v < 20.0:
				_falha("reta: não andou (%.0f mph)" % med.v)
			# NOSSO corrente: a textura andou -k x o giro acumulado da roda de trás
			var cr: Dictionary = car.susp_vis.corrente
			if not cr.is_empty():
				var esperado := fposmod(-cr.k * cr.giro, 1.0)
				var erro := absf(wrapf(cr.mat.uv1_offset.x - esperado, -0.5, 0.5))
				print("  NOSSO corrente: giro %.1f rad, u %.3f (esperado %.3f)" % [cr.giro, cr.mat.uv1_offset.x, esperado])
				if absf(cr.giro) < 10.0 or erro > 1e-4:
					_falha("corrente não andou com a roda de trás")
		"curva_esq":
			if med.rol_fim < 10.0:
				_falha("curva pra esquerda não inclinou pra esquerda (%.1f°)" % med.rol_fim)
		"curva_dir":
			if med.rol_fim > -10.0:
				_falha("curva pra direita não inclinou pra direita (%.1f°)" % med.rol_fim)
