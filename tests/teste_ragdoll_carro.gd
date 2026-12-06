extends SceneTree
## Ragdoll x veículos (carro/fisica/ragdoll.gd: _achar_carros, _carros_passo,
## _empurra_casco; o Matheus: "não existe colisão entre o veiculo e o
## ragdoll"). No jogo o ragdoll bate em todo corpo dinâmico do mundo
## (0x154cf0, 2º laço, sem pular o próprio veículo; o veículo registra o corpo
## pelo 0x1fe280 -> 0x13e0b0; RAM do caindo.p2s: membro tipo 9, veículo tipo
## 1, o par (9, 1) tem tratador na tabela do 0x253d98). Contato 0x10e1: só o
## membro leva o impulso; normal pro membro com y < -0.9 ignorada (0x24ea18).
##  1. queda a 15 m/s: o piloto sentado começa dentro do casco do próprio ATV
##     (tronco, coxas, canelas); sai pelo empurrão do jogo ((fundo - 0.005) /
##     (5 dt)) em menos de 1 s, sem o pulo do Godot (deslocamento a mais que
##     v x dt nos 3 primeiros passos < 0.05 m);
##  2. queda a 9 m/s com um rival parado de lado 4 m à frente: o piloto bate
##     nele e não atravessa (membro no casco até 0.15 m, o tronco não passa
##     do outro lado) e o rival não sente (camada 0 do membro fora da máscara
##     do carro; velocidade dele muda < 0.1 m/s);
##  3. o ATV solto em cima do piloto no chão: o contato com o casco por cima
##     (normal y < -0.9) fica de fora e o membro não é enfiado no chão
##     (esfera no chão até 0.12 m).
## Com as melhorias ragdoll_protege e ragdoll_batida desligadas (é o jogo).
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_ragdoll_carro.gd

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Melhorias := preload("res://melhorias.gd")

const VELS := [15.0, 9.0]

var car
var rival
var falhas := 0
var fase := 1
var t := 0.0
var t_queda := -1.0
# 1
var dentro0 := 0
var t_saiu := -1.0
var pulo := 0.0
var _x_ant := Vector3.ZERO
var _v_ant := Vector3.ZERO
var passo := 0
# 2
var no_rival := -INF
var tocou := false
var passou := false
var v_rival := 0.0
# 3
var t_solta := -1.0
var por_cima := 0
var afunda := 0.0
var fundo_atv := -INF


func _initialize() -> void:
	Melhorias.desligadas.append("ragdoll_protege")
	Melhorias.desligadas.append("ragdoll_batida")
	var chao := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	chao.add_child(cs)
	root.add_child(chao)
	for x in Main.frota_jogo():
		if x.id == "ATV_04":
			car = Car.new()
			Main.configurar(car, x)
			rival = Car.new()
			Main.configurar(rival, x)
	if car == null:
		return
	root.add_child(car)
	root.add_child(rival)
	car.reset_to(Vector3(0.0, 0.8, 0.0), 0.0)
	rival.reset_to(Vector3(30.0, 0.8, -30.0), 0.0)


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _physics_process(dt: float) -> bool:
	if car == null:
		print("teste_ragdoll_carro: FALHA (sem o ATV_04: rode o tools/montar_assets.py)")
		return true
	t += dt
	if t_queda < 0.0:
		var vel: float = VELS[mini(fase, 2) - 1]
		if t >= 1.0 and t - dt < 1.0:
			car.linear_velocity = Vector3(0.0, 0.0, vel)
			if fase == 2:
				# o rival parado de lado, 4 m depois de onde o piloto cai
				rival.reset_to(car.global_position + Vector3(0.0, 0.0, vel * 0.5 + 4.0), PI * 0.5)
		if t >= 1.5:
			car.cair(2)
			t_queda = t
			var rg = car.ragdoll
			if rg == null:
				_falha("sem ragdoll")
				return _fim()
			if rg._carros.size() != 2:
				_falha("achou %d carros (esperado 2: o ATV e o rival)" % rg._carros.size())
			dentro0 = _dentro(rg, car)
			_x_ant = rg.membros[0].global_position
			_v_ant = rg.membros[0].linear_velocity
			passo = 0
			v_rival = rival.linear_velocity.length()
		return false
	var rg = car.ragdoll
	if rg == null:
		_falha("ragdoll sumiu")
		return _fim()
	var dq := t - t_queda
	if fase == 1:
		return _fase1(rg, dq, dt)
	if fase == 2:
		return _fase2(rg, dq)
	return _fase3(rg, dq)


func _fase1(rg, dq: float, dt: float) -> bool:
	var tr: RigidBody3D = rg.membros[0]
	passo += 1
	if passo <= 3:
		pulo = maxf(pulo, (tr.global_position - _x_ant - _v_ant * dt).length())
	_x_ant = tr.global_position
	_v_ant = tr.linear_velocity
	if t_saiu < 0.0 and _dentro(rg, car) == 0:
		t_saiu = dq
	if dq < 1.0 and t_saiu < 0.0:
		return false
	print("1. queda a 15 m/s: %d membros começam dentro do casco do ATV, todos fora em %.2f s; pulo a mais nos 3 primeiros passos %.3f m" % [dentro0, t_saiu, pulo])
	if dentro0 < 4:
		_falha("só %d membros dentro do casco no começo (sentado: tronco, coxas e canelas)" % dentro0)
	if t_saiu < 0.0:
		_falha("membro ainda dentro do casco depois de 1 s")
	if pulo > 0.05:
		_falha("o tronco pulou %.3f m (correção de posição do Godot)" % pulo)
	# 2: repõe e cai de novo, com o rival na frente
	car.reset_to(Vector3(0.0, 0.8, 0.0), 0.0)
	fase = 2
	t = 0.0
	t_queda = -1.0
	return false


func _fase2(rg, dq: float) -> bool:
	var tr: RigidBody3D = rg.membros[0]
	if dq < 0.2:
		# o ATV sem piloto para (senão bate no rival junto)
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
	var f := -INF
	for m in rg.membros:
		f = maxf(f, _fundo_membro(m, rival))
	no_rival = maxf(no_rival, f)
	tocou = tocou or f > -0.02
	if tr.global_position.z > rival.global_position.z + 0.6:
		passou = true
	if dq < 1.5:
		return false
	var dv: float = absf(rival.linear_velocity.length() - v_rival)
	print("2. queda a 9 m/s com o rival parado de lado à frente: tocou %s, membro no casco dele até %.3f m, tronco passou pro outro lado %s, velocidade do rival mudou %.3f m/s" % [tocou, no_rival, passou, dv])
	if not tocou:
		_falha("o piloto não chegou no rival")
	if no_rival > 0.15:
		_falha("membro %.3f m dentro do casco do rival (atravessando)" % no_rival)
	if passou:
		_falha("o tronco atravessou o rival")
	if dv > 0.1:
		_falha("o rival sentiu o piloto (%.3f m/s): só o membro leva o impulso" % dv)
	for m in rg.membros:
		if (rival.collision_mask & (m as RigidBody3D).collision_layer) != 0:
			_falha("o carro enxerga o membro (camada na máscara)")
			break
	fase = 3
	return false


## o ATV do piloto solto com o casco 0.15 m acima do tronco
func _fase3(rg, dq: float) -> bool:
	var tr: RigidBody3D = rg.membros[0]
	if t_solta < 0.0:
		if not rg.ligado:
			_falha("Post_Crash antes de soltar o ATV em cima")
			return _fim()
		var tf := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(tr.global_position.x, 0.0, tr.global_position.z))
		var baixo := INF
		for k in car.get_children():
			if k is CollisionShape3D and str(k.name).begins_with("Casco"):
				baixo = minf(baixo, (tf * k.position).y - (k.shape as SphereShape3D).radius)
		tf.origin.y = tr.global_position.y + 0.16 + 0.15 - baixo
		car.global_transform = tf
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		t_solta = dq
		return false
	for cd in rg._carros:
		if cd.no == car:
			for e in cd.ex:
				por_cima += int(e)
	for m in rg.membros:
		var rb: RigidBody3D = m
		fundo_atv = maxf(fundo_atv, _fundo_membro(rb, car))
		for c in rb.get_children():
			if c is CollisionShape3D:
				afunda = maxf(afunda, (c.shape as SphereShape3D).radius - (rb.global_transform * c.position).y)
	if dq - t_solta < 0.6 and rg.ligado:
		return false
	print("3. ATV solto em cima do piloto: membro sem contato com o casco por cima %d passos, no casco até %.3f m, esfera no chão até %.3f m" % [por_cima, fundo_atv, afunda])
	if por_cima == 0:
		_falha("nenhum contato por cima ficou de fora (normal y < -0.9, 0x24ea18)")
	if afunda > 0.12:
		_falha("membro enfiado %.3f m no chão pelo ATV" % afunda)
	return _fim()


## membros com alguma esfera dentro do casco do carro
func _dentro(rg, b) -> int:
	var n := 0
	for rb in rg.membros:
		if _fundo_membro(rb, b) > 0.0:
			n += 1
	return n


func _fundo_membro(rb: RigidBody3D, b: Node3D) -> float:
	var f := -INF
	for c in rb.get_children():
		if not c is CollisionShape3D:
			continue
		var cp: Vector3 = rb.global_transform * c.position
		for k in b.get_children():
			if k is CollisionShape3D and str(k.name).begins_with("Casco"):
				f = maxf(f, (c.shape as SphereShape3D).radius + (k.shape as SphereShape3D).radius - cp.distance_to(b.global_transform * k.position))
	return f


func _fim() -> bool:
	print("teste_ragdoll_carro: " + ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	return true
