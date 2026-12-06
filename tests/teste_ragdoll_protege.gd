extends SceneTree
## Melhoria NOSSA ragdoll_protege (carro/fisica/ragdoll_musculos.gd; o
## Matheus pediu "estilo Euphoria": rigidez de gente, fetal, braços na cabeça):
##  - Hawk no plano, 4 quedas (rolar é caótico: cobra a média): 20, 15, 18
##    girando e 12 m/s. Os músculos entram depois da reação (força 1 em
##    < 0.35 s), seguram a pose rolando (mãos perto da cabeça, joelho e
##    quadril dobrados, queixo no peito), mas a pancada ainda dobra (erro
##    máximo > 20 graus: "firme mas solto");
##  - parou: estica de leve e solta (força 0 em < 2 s) ou já entrou o
##    Post_Crash; vale a regra do Post_Crash do jogo (0x19a528: de costas ou
##    de bruços entra) e entra em pelo menos metade das quedas;
##  - não estraga o ragdoll: energia nunca passa da entrada, vai-e-volta,
##    esfera no chão; a junta passa de 0.15 m (o limite do teste_ragdoll) só
##    no pico da pancada, até 3 passos, e nunca de 0.25 (o jogo sozinho nas
##    mesmas quedas: 0.08 a 0.12; o corpo firme leva mais pancada pra junta);
##  - ombro e cotovelo abertos (como gente) só com a melhoria; desligada
##    (MODO_FIEL) volta a faixa e as molas do jogo, sem músculo.
## O ATV sai 6 m pro lado e para na hora da queda: o teste é do músculo
## (o piloto sai a 1.2 x a velocidade e tropeçava no guidão; piloto x ATV é o
## teste_ragdoll_carro).
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_ragdoll_protege.gd

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Ragdoll := preload("res://carro/fisica/ragdoll.gd")
const Melhorias := preload("res://melhorias.gd")

## [m/s pra frente, giro em pé (rad/s)]; a última com a melhoria desligada
const QUEDAS := [[20.0, 0.0], [15.0, 0.0], [18.0, 3.0], [12.0, 0.0], [15.0, 0.0]]
var car
var falhas := 0
var rodada := 0
var t := 0.0
var t_queda := -1.0
var x_queda := Vector3.ZERO
var en0 := 0.0
var en_max := 0.0
var erro_max := 0.0
var n_folga := 0              # passos com a junta aberta > 0.15 m (o limite do teste_ragdoll)
var t_forte := -1.0
var t_parou := -1.0
var t_solta := -1.0
var n_pose := 0
var n_maos := 0
var joelho := 0.0
var quadril := 0.0
var pescoco := 0.0
var pose_err := 0.0
var pose_err_max := 0.0
var vai_volta := 0
var afunda := 0.0
var _rel_ant: Array = []
var _inc_ant: Array = []
var soma := {"maos": 0.0, "joelho": 0.0, "quadril": 0.0, "pescoco": 0.0, "erro": 0.0, "n": 0, "post": 0}


func _initialize() -> void:
	var chao := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	chao.add_child(cs)
	root.add_child(chao)
	for x in Main.frota_jogo():
		if x.id == "ATV_04":
			car = Car.new()
			Main.configurar(car, x)
	if car == null:
		return
	root.add_child(car)
	car.reset_to(Vector3(0.0, 0.8, 0.0), 0.0)


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _physics_process(dt: float) -> bool:
	if car == null:
		print("teste_ragdoll_protege: FALHA (sem o ATV_04: rode o tools/montar_assets.py)")
		return true
	t += dt
	if t_queda < 0.0:
		if t >= 1.0 and t - dt < 1.0:
			car.linear_velocity = Vector3(0.0, 0.0, QUEDAS[rodada][0])
			car.angular_velocity = Vector3(0.0, QUEDAS[rodada][1], 0.0)
			car.test_input = {"thr": 1.0, "brk": 0.0, "steer": 0.0}
		if t >= 1.5:
			car.cair(2)
			t_queda = t
			# o ATV sai do caminho e para: o piloto (1.2 x a velocidade) tropeçava
			# no guidão e o ATV seguindo atropelava (piloto x ATV: teste_ragdoll_carro)
			car.global_position += Vector3(6.0, 0.0, 0.0)
			car.linear_velocity = Vector3.ZERO
			car.angular_velocity = Vector3.ZERO
			var rg = car.ragdoll
			if rg == null:
				_falha("sem ragdoll")
				return _fim()
			x_queda = rg.membros[0].global_position
			en0 = _energia(rg)
			if rodada == QUEDAS.size() - 1:
				return _desligada(rg)
			if rg.musculos == null:
				_falha("melhoria ligada e sem músculos")
				return _fim()
		return false
	var rg = car.ragdoll
	if rg == null:
		_falha("ragdoll sumiu")
		return _fim()
	var dq := t - t_queda
	var mu = rg.musculos
	if rg.ligado:
		if dq > 0.2:
			erro_max = maxf(erro_max, rg.erro)
			if rg.erro > 0.15:
				n_folga += 1
		en_max = maxf(en_max, _energia(rg))
		_tremida(rg)
	if t_forte < 0.0 and mu.forca >= 1.0:
		t_forte = dq
	if rg.ligado and mu.forca >= 0.9 and mu.protegendo:
		_pose(rg, mu)
	if mu.protegendo and rg.ligado:
		t_parou = -1.0
		t_solta = -1.0
	elif t_parou < 0.0 and dq > 0.5:
		t_parou = dq
	if t_parou >= 0.0 and t_solta < 0.0 and (mu.forca <= 0.0 or not rg.ligado):
		t_solta = dq
	if dq < 6.0:
		return false
	var tr: Vector3 = rg.membros[0].global_position
	var m0: RigidBody3D = rg.membros[0]
	var f: float = m0.global_transform.basis.orthonormalized().z.y
	var nn := maxi(n_pose, 1)
	print("queda a %.0f m/s, girando %.0f rad/s:" % QUEDAS[rodada])
	print("  força 1 em %.2f s; parou em %.2f s, soltou %.2f s depois" % [t_forte, t_parou, t_solta - t_parou])
	print("  protegendo %d passos: mãos na cabeça %.0f%%, joelho %.0f (alvo 95), quadril %.0f (-65), pescoço %.0f (40), erro da pose %.0f graus (máx %.0f)" % [n_pose,
		100.0 * n_maos / nn, joelho / nn, quadril / nn, pescoco / nn, pose_err / nn, pose_err_max])
	print("  juntas %.3f m (> 0.15 em %d passos); energia máxima %.0f J (entrou com %.0f); %d vai-e-volta; esfera no chão até %.3f m" % [erro_max, n_folga, en_max, en0, vai_volta, afunda])
	print("  fim: Post_Crash %s, frente . n %.2f, tronco a %.2f m, %.1f m do ponto da queda" % [rg.post if rg.post != "" else "nenhum", f, tr.y,
		Vector2(tr.x, tr.z).distance_to(Vector2(x_queda.x, x_queda.z))])
	soma.maos += 100.0 * n_maos / nn
	soma.joelho += joelho / nn
	soma.quadril += quadril / nn
	soma.pescoco += pescoco / nn
	soma.erro = maxf(soma.erro, pose_err_max)
	soma.n += 1
	if rg.post != "":
		soma.post += 1
	if t_forte < 0.0 or t_forte > 0.35:
		_falha("força não chegou em 1 a tempo (%.2f s)" % t_forte)
	if n_pose < 10:
		_falha("quase não protegeu (%d passos)" % n_pose)
	if t_parou < 0.0 or t_solta < 0.0 or t_solta - t_parou > 2.0:
		_falha("não soltou depois de parar")
	if erro_max > 0.25 or n_folga > 3:
		_falha("junta abrindo %.3f m (> 0.15 em %d passos)" % [erro_max, n_folga])
	if en_max > en0 * 1.02:
		_falha("o músculo pôs energia: %.0f J (entrou com %.0f)" % [en_max, en0])
	if vai_volta > 25:
		_falha("membros tremendo (%d vai-e-volta)" % vai_volta)
	if afunda > 0.15:
		_falha("membro afundando %.3f m" % afunda)
	if rg.post == "":
		var parado: bool = m0.linear_velocity.length_squared() < Ragdoll.POST_V2 and m0.angular_velocity.length_squared() < Ragdoll.POST_W2
		if not parado or (absf(f) > Ragdoll.POST_COS and tr.y < Ragdoll.POST_ALTURA):
			_falha("não entrou o Post_Crash")
	elif car.piloto.queda_t <= 0.0:
		_falha("clipe do Post_Crash parado")
	return _proxima()


## última: melhoria desligada = o ragdoll do jogo
func _desligada(rg) -> bool:
	var n: int = soma.n
	print("média das %d quedas: mãos na cabeça %.0f%% (> 50), joelho %.0f (> 65), quadril %.0f (< -40), pescoço %.0f (> 25); pancada dobrou até %.0f graus (> 20)" % [n,
		soma.maos / n, soma.joelho / n, soma.quadril / n, soma.pescoco / n, soma.erro])
	if soma.maos / n < 50.0:
		_falha("mãos longe da cabeça")
	if soma.joelho / n < 65.0 or soma.quadril / n > -40.0 or soma.pescoco / n < 25.0:
		_falha("não encolheu")
	if soma.erro < 20.0:
		_falha("duro demais: a pancada não dobra nada")
	print("  Post_Crash em %d de %d (o jogo sem a melhoria nas mesmas quedas: 4 de 4)" % [soma.post, n])
	if soma.post * 2 < n:
		_falha("Post_Crash em menos da metade")
	var ombro: Dictionary = rg._jr[1]
	var cot: Dictionary = rg._jr[2]
	var jo: Dictionary = Ragdoll.dados().juntas[1]
	var jc: Dictionary = Ragdoll.dados().juntas[2]
	print("melhoria desligada: músculos %s, ombro [%.0f, %.0f], cotovelo [%.0f, %.0f] (jogo: [%.0f, %.0f], [%.0f, %.0f])" % [rg.musculos,
		rad_to_deg(ombro.lo), rad_to_deg(ombro.hi), rad_to_deg(cot.lo), rad_to_deg(cot.hi),
		-float(jo.frente), float(jo.tras), -float(jc.frente), float(jc.tras)])
	if rg.musculos != null or absf(rad_to_deg(ombro.lo) + float(jo.frente)) > 0.01 or absf(rad_to_deg(cot.lo) + float(jc.frente)) > 0.01:
		_falha("desligada e ainda com músculo ou junta aberta")
	return _fim()


func _proxima() -> bool:
	car.reset_to(Vector3(0.0, 0.8, 0.0), 0.0)
	rodada += 1
	t = 0.0
	t_queda = -1.0
	en_max = 0.0
	erro_max = 0.0
	n_folga = 0
	t_forte = -1.0
	t_parou = -1.0
	t_solta = -1.0
	n_pose = 0
	n_maos = 0
	joelho = 0.0
	quadril = 0.0
	pescoco = 0.0
	pose_err = 0.0
	pose_err_max = 0.0
	vai_volta = 0
	afunda = 0.0
	_rel_ant = []
	_inc_ant = []
	if rodada == QUEDAS.size() - 1:
		var off := Melhorias.desligadas
		off.append("ragdoll_protege")
		Melhorias.desligadas = off
	return false


func _pose(rg, mu) -> void:
	n_pose += 1
	var cab: Vector3 = rg.membros[1].global_position
	var perto := 0
	for par in [[3, 1.0], [5, -1.0]]:
		var rb: RigidBody3D = rg.membros[par[0]]
		var mao: Vector3 = rb.global_transform * (rg.M * Vector3(0.15 * par[1], 0, 0))
		if mao.distance_to(cab) < 0.3:
			perto += 1
	if perto == 2:
		n_maos += 1
	joelho += (rad_to_deg(rg.angulo(6)) + rad_to_deg(rg.angulo(8))) * 0.5
	quadril += (rad_to_deg(rg.angulo(5)) + rad_to_deg(rg.angulo(7))) * 0.5
	pescoco += rad_to_deg(rg.angulo(0))
	var s := 0.0
	for i in rg._jr.size():
		var a := rad_to_deg((mu.erro(i) as Quaternion).get_angle())
		s += a
		pose_err_max = maxf(pose_err_max, a)
	pose_err += s / rg._jr.size()


## vai-e-volta das juntas (> 10 graus num passo e no seguinte pro outro lado)
## e esfera mais funda no chão: a mesma conta do teste_ragdoll
func _tremida(rg) -> void:
	var d: Dictionary = rg.dados()
	var rel: Array = []
	var inc: Array = []
	for j in d.juntas:
		var a: RigidBody3D = rg.membros[j.a]
		var b: RigidBody3D = rg.membros[j.b]
		rel.append(a.global_transform.basis.orthonormalized().inverse() * b.global_transform.basis.orthonormalized())
	if not _rel_ant.is_empty():
		for k in rel.size():
			var q: Quaternion = ((_rel_ant[k] as Basis).inverse() * (rel[k] as Basis)).get_rotation_quaternion()
			var ang := rad_to_deg(q.get_angle())
			var iv: Vector3 = (_rel_ant[k] as Basis) * (q.get_axis() * ang) if ang > 1e-3 else Vector3.ZERO
			inc.append(iv)
			if not _inc_ant.is_empty() and ang > 10.0 and (_inc_ant[k] as Vector3).length() > 10.0 and iv.dot(_inc_ant[k]) < 0.0:
				vai_volta += 1
	_rel_ant = rel
	_inc_ant = inc
	for m in rg.membros:
		var rb: RigidBody3D = m
		for c in rb.get_children():
			if c is CollisionShape3D:
				afunda = maxf(afunda, c.shape.radius - (rb.global_transform * c.position).y)


func _energia(rg) -> float:
	var en := 0.0
	for m in rg.membros:
		var rb: RigidBody3D = m
		en += 0.5 * rb.mass * rb.linear_velocity.length_squared() + 0.5 * rb.inertia.x * rb.angular_velocity.length_squared() \
			+ rb.mass * 9.8 * rb.global_position.y
	return en


func _fim() -> bool:
	print("teste_ragdoll_protege: " + ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	quit(0 if falhas == 0 else 1)
	return true
