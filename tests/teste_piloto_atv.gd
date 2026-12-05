extends SceneTree
## Piloto do ATV (etapa 1c, dez/2026): Samurai 650 (ATV_10) com o piloto do
## ATV_Riding. Confere:
##  - origem do piloto = a da RAM do atv_cl01_largada (rider+0x300 = ARSE -
##    ROOT do TURN_CENTRE_SLOW no quadro 0 = (0, 0.0049, 0.0072));
##  - parado: palmas no HAND_RIGHT / HAND_LEFT (a pose do jogo já bate);
##  - IK (0x1a1650): com a direção toda as palmas vão no ponto girado com o
##    guidão (erro < 1 mm);
##  - espelho: direção +1 e -1 dão poses espelhadas (cabeça com x oposto);
##  - inclinação pra frente leva a cabeça pra frente, pra trás leva pra trás;
##    no ar (TURN_CENTRE_AIR) o quadril sobe (o piloto fica em pé);
##  - estado do piloto (0x186670): direção sobe 10 x dt, inclinação 14 x dt,
##    velocidade 15 x dt até |v|/30, "no ar" 5 x dt subindo.
## Uso: godot --headless --path . -s res://tests/teste_piloto_atv.gd

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Terrain := preload("res://pista/terrain.gd")

var terrain
var car
var falhas := 0
var passo := 0


func _initialize() -> void:
	terrain = Terrain.new()
	root.add_child(terrain)
	var v := {}
	for x in Main.frota_jogo():
		if x.id == "ATV_10":
			v = x
	car = Car.new()
	Main.configurar(car, v)
	car.terrain = terrain
	root.add_child(car)
	car.test_input = {"thr": 0.0, "brk": 0.0, "steer": 0.0, "lean": 0.0}


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _osso(nome: String) -> Vector3:
	var sk: Skeleton3D = car.piloto.skel
	return sk.get_bone_global_pose(sk.find_bone(nome)).origin


func _physics_process(_dt: float) -> bool:
	if car == null or not car.is_inside_tree():
		return false
	passo += 1
	if passo < 3:
		return false
	var pil = car.piloto
	if pil == null or not pil.atv:
		print("teste_piloto_atv: FALHA (sem o piloto do ATV: rode o tools/piloto.py)")
		return true
	# origem
	var origem: Vector3 = car.banco() - pil.root_pos
	print("  origem do piloto %s (RAM 0, 0.0049, 0.0072)" % str(origem))
	if origem.distance_to(Vector3(0.0, 0.0049, 0.0072)) > 0.001:
		_falha("origem do piloto fora da RAM")
	# parado: a pose do jogo já põe as palmas nas manoplas
	pil.pose_atv(0.0, 0.0, 0.0, 0.0, 0.0)
	var pr := _osso("right_palm") + origem
	var pl := _osso("left_palm") + origem
	var hr: Vector3 = car.points.HAND_RIGHT
	print("  parado sem IK: palma direita %s (HAND_RIGHT %s)" % [str(pr), str(hr)])
	if pr.distance_to(hr) > 0.002 or pl.distance_to(Vector3(-hr.x, hr.y, hr.z)) > 0.002:
		_falha("a pose parada do jogo não põe as palmas nas manoplas")
	# parado o alvo é onde a palma já está: o IK não pode mexer no braço (o
	# cotovelo espelhado também põe a palma no lugar)
	var cot0 := [_osso("right_lower_arm"), _osso("left_lower_arm")]
	car.piloto_atv.d = 0.0
	pil.pose_atv(0.0, 0.0, 0.0, 0.0, 0.0, car._alvos_maos_atv())
	var dc := maxf(_osso("right_lower_arm").distance_to(cot0[0]), _osso("left_lower_arm").distance_to(cot0[1]))
	print("  parado com IK: cotovelo saiu %.4f m da animação" % dc)
	if dc > 0.005:
		_falha("IK mexeu no cotovelo parado (dobrou pro outro lado?)")
	# IK com a direção toda pros 2 lados
	var cab := {}
	for d in [1.0, -1.0]:
		car.piloto_atv.d = d
		car.steer = -d                # o guidão (maos_guidao) no mesmo lugar
		var alvos: Array = car._alvos_maos_atv()
		pil.pose_atv(d, 0.0, 0.0, 0.0, 0.0, alvos)
		var er := _osso("right_palm").distance_to(alvos[0])
		var el := _osso("left_palm").distance_to(alvos[1])
		print("  direção %+.0f: erro do IK direita %.5f esquerda %.5f m" % [d, er, el])
		if er > 0.001 or el > 0.001:
			_falha("IK não pôs a palma no alvo (direção %+.0f)" % d)
		cab[d] = _osso("head")
		# cotovelo do mesmo lado da animação (pra fora e pra baixo), sem virar
		for lado in [["right", 1.0], ["left", -1.0]]:
			var cot := _osso(lado[0] + "_lower_arm")
			var omb := _osso(lado[0] + "_upper_arm")
			var pal := _osso(lado[0] + "_palm")
			var cot_a: Vector3 = cot0[0] if lado[0] == "right" else cot0[1]
			var meio := (omb + pal) * 0.5
			if (cot - meio).dot(cot_a - meio) < 0.0:
				_falha("cotovelo %s virou pro outro lado (direção %+.0f)" % [lado[0], d])
	print("  cabeça direção +1 %s, -1 %s" % [str(cab[1.0]), str(cab[-1.0])])
	if absf(cab[1.0].x + cab[-1.0].x) > 0.002 or absf(cab[1.0].z - cab[-1.0].z) > 0.002:
		_falha("direção +1 e -1 não são espelhadas")
	car.piloto_atv.d = 0.0
	car.steer = 0.0
	# mãos x guidão desenhado logo depois de virar tudo (d do piloto em 0.2):
	# no jogo a mão fica pra trás; com maos_guidao (NOSSO) vai junto
	car.steer = -1.0
	var al_g: Array = car._alvos_maos_atv()
	var gd = car.susp_vis.truck.get("Handlebar") if car.susp_vis and car.susp_vis.get("truck") else null
	if gd:
		var pg: Dictionary = car.susp_vis.pose_truck({"FL": 0.0, "FR": 0.0, "RL": 0.0, "RR": 0.0}, -car.direcao_vis() * car.P.vis_steer)
		var xg: Transform3D = pg.Handlebar
		var manopla: Vector3 = xg * car.points.HAND_RIGHT - (car.banco() - pil.root_pos)
		var atraso: float = al_g[0].distance_to(manopla)
		print("  virou tudo agora: palma direita a %.4f m da manopla do guidão desenhado" % atraso)
		if car._tem("maos_guidao") and atraso > 1e-4:
			_falha("maos_guidao: a mão não está na manopla do guidão desenhado")
	car.steer = 0.0
	# inclinação e ar
	pil.pose_atv(0.0, 0.0, 0.0, 0.0, 0.0)
	var c0 := _osso("head")
	var q0 := _osso("ROOT")
	pil.pose_atv(0.0, 0.0, 1.0, 0.0, 0.0)
	var cf := _osso("head")
	pil.pose_atv(0.0, 0.0, -1.0, 0.0, 0.0)
	var ct := _osso("head")
	pil.pose_atv(0.0, 0.0, 0.0, 1.0, 0.0)
	var qa := _osso("ROOT")
	print("  cabeça z: parado %.3f, pra frente %.3f, pra trás %.3f; quadril y parado %.3f, no ar %.3f" % [
		c0.z, cf.z, ct.z, q0.y, qa.y])
	if cf.z < c0.z + 0.05 or ct.z > c0.z - 0.05:
		_falha("inclinação não leva a cabeça pra frente / pra trás")
	if qa.y < q0.y + 0.1:
		_falha("no ar o piloto não levanta")
	# C++ (PilotoCpp.pose_atv) = GDScript em vários estados
	if pil._cpp_atv:
		var alvos2: Array = car._alvos_maos_atv()
		var maxd := 0.0
		var sk: Skeleton3D = pil.skel
		for st in [[0.3, 0.2, 0.5, 0.0, 0.4], [-0.7, -0.3, -0.6, 0.6, 1.0], [1.0, 0.45, 0.1, 1.0, 0.0],
				[-0.2, 0.0, 0.0, 0.3, 0.7]]:
			pil.pose_atv(st[0], st[1], st[2], st[3], st[4], alvos2)
			var a: Array = []
			for b in sk.get_bone_count():
				a.append([sk.get_bone_pose_position(b), sk.get_bone_pose_rotation(b)])
			pil._cpp_atv = false
			pil.pose_atv(st[0], st[1], st[2], st[3], st[4], alvos2)
			pil._cpp_atv = true
			for b in sk.get_bone_count():
				maxd = maxf(maxd, (a[b][0] - sk.get_bone_pose_position(b)).length())
				# componentes (o angle_to amplifica o arredondamento perto de 0)
				var qc: Quaternion = a[b][1]
				var qg := sk.get_bone_pose_rotation(b)
				maxd = maxf(maxd, minf(Vector4(qc.x - qg.x, qc.y - qg.y, qc.z - qg.z, qc.w - qg.w).length(),
					Vector4(qc.x + qg.x, qc.y + qg.y, qc.z + qg.z, qc.w + qg.w).length()))
		print("  C++ x GDScript: maior diferença %.7f" % maxd)
		if maxd > 1e-5:
			_falha("pose do ATV em C++ diferente do GDScript")
	else:
		print("  (sem o C++: só o GDScript)")
	# taxas do estado (0x186670) num passo de 1/50
	var e: Dictionary = car.piloto_atv
	for k in e:
		e[k] = 0.0
	car.steer = -1.0             # nosso -1 = direita = +1 no jogo
	car.lean = 1.0
	car.air_time = 1.0
	car.linear_velocity = Vector3(0, 0, 30.0)
	car._estado_piloto_atv(0.02)
	print("  1 passo: d %.3f (0.2), i %.3f (0.28), ar %.3f (0.1), vel %.3f (0.3)" % [e.d, e.i, e.ar, e.vel])
	if absf(e.d - 0.2) > 1e-4 or absf(e.i - 0.28) > 1e-4 or absf(e.ar - 0.1) > 1e-4 or absf(e.vel - 0.3) > 1e-3:
		_falha("taxas do estado do piloto")
	print("teste_piloto_atv: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	return true
