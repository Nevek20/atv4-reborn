extends SceneTree
## Melhoria NOSSA ragdoll_batida (carro_atv._entrada_piloto; o Matheus pediu
## "uma batidinha e ele voa pra frente", escolheu "pela força da batida"):
##  - a conta: f = |v antes - v agora| / BATIDA_FORTE (20 m/s); o piloto entra
##    no ragdoll com lerp(v agora / mRagdollImpactFactor, v antes, f), então
##    sai com lerp(v agora, v antes x 1.2, f): parou de vez (perdeu 20) = o
##    jogo, sem perder nada = junto com o ATV; desligada = o jogo (0x196298);
##  - batida de verdade num fardo solto de 100 kg (o do RX01) a 17 e 24 m/s:
##    cai, f no meio e o piloto sai mais devagar que no jogo, a conta acima.
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_ragdoll_batida.gd

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Ragdoll := preload("res://carro/fisica/ragdoll.gd")
const Melhorias := preload("res://melhorias.gd")

const VELS := [17.0, 24.0]
var car
var falhas := 0
var rodada := 0
var t := 0.0
var fardo: RigidBody3D


func _initialize() -> void:
	# só a força da batida (a proteção tem o teste dela)
	var off := Melhorias.desligadas
	off.append("ragdoll_protege")
	Melhorias.desligadas = off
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
	car.reset_to(Vector3(0, 0.8, 0), 0.0)
	_conta()
	_fardo()


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


## a conta sem física: v antes, v agora -> f e o que entra no ragdoll
func _conta() -> void:
	var casos := [[Vector3(0, 0, 20), Vector3(0, 0, 0), 1.0], [Vector3(0, 0, 20), Vector3(0, 0, 10), 0.5],
		[Vector3(0, 0, 15), Vector3(0, 0, 15), 0.0], [Vector3(0, -6, 12), Vector3(0, 0, 12), 0.3]]
	for c in casos:
		car._v_prev = c[0]
		car._w_prev = Vector3(1, 0, 0)
		car.linear_velocity = c[1]
		car.angular_velocity = Vector3.ZERO
		var e: Array = car._entrada_piloto()
		var sai: Vector3 = (e[0] as Vector3) * Ragdoll.IMPACTO
		var quer: Vector3 = (c[1] as Vector3).lerp((c[0] as Vector3) * Ragdoll.IMPACTO, c[2])
		print("conta: antes %s agora %s -> f %.2f (%.2f), piloto sai %s (%s), giro %s" % [c[0], c[1], car.forca_batida, c[2], sai, quer, e[1]])
		if absf(car.forca_batida - c[2]) > 1e-4 or sai.distance_to(quer) > 1e-3 or (e[1] as Vector3).distance_to(Vector3(c[2], 0, 0)) > 1e-4:
			_falha("conta da força da batida")
	car.desligadas.append("ragdoll_batida")
	var e2: Array = car._entrada_piloto()
	print("desligada: entra %s (jogo: o v antes %s)" % [e2[0], car._v_prev])
	if (e2[0] as Vector3).distance_to(car._v_prev) > 1e-5 or (e2[1] as Vector3).distance_to(car._w_prev) > 1e-5:
		_falha("desligada não é o jogo")
	car.desligadas.erase("ragdoll_batida")
	car.reset_to(Vector3(0, 0.8, 0), 0.0)


func _fardo() -> void:
	if fardo:
		fardo.queue_free()
	fardo = RigidBody3D.new()
	var cp := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(2.0, 1.0, 1.2)
	cp.shape = bx
	fardo.add_child(cp)
	fardo.mass = 100.0
	fardo.position = Vector3(0, 0.5, 6)
	root.add_child(fardo)


func _physics_process(dt: float) -> bool:
	if car == null:
		print("teste_ragdoll_batida: FALHA (sem o ATV_04: rode o tools/montar_assets.py)")
		return true
	t += dt
	if t >= 1.0 and t - dt < 1.0:
		car.linear_velocity = Vector3(0, 0, VELS[rodada])
	if t >= 1.0:
		car.test_input = {"thr": 1.0, "brk": 0.0, "steer": 0.0}
	if not car.piloto_no_carro:
		var rg = car.ragdoll
		var vp: Vector3 = car.batida_antes
		var va: Vector3 = car.batida_agora
		var f: float = car.forca_batida
		var jogo: float = (vp * Ragdoll.IMPACTO).length()
		var sai: float = (rg.v_corpo as Vector3).length() if rg else 0.0
		var quer: float = va.lerp(vp * Ragdoll.IMPACTO, f).length()
		print("fardo a %.0f m/s: ATV %.1f -> %.1f m/s (%s), f %.2f, piloto sai a %.1f m/s (a conta %.1f; o jogo %.1f)" % [VELS[rodada],
			vp.length(), va.length(), car.queda.ultimo, f, sai, quer, jogo])
		if rg == null:
			_falha("sem ragdoll")
		elif f <= 0.2 or f >= 1.0:
			_falha("f fora do meio numa batida de fardo (%.2f)" % f)
		elif absf(sai - quer) > 0.05 or sai > jogo - 2.0:
			_falha("piloto não saiu pela força da batida")
		return _prox()
	if t > 6.0:
		_falha("não caiu no fardo a %.0f m/s" % VELS[rodada])
		return _prox()
	return false


func _prox() -> bool:
	rodada += 1
	if rodada >= VELS.size():
		print("teste_ragdoll_batida: " + ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
		quit(0 if falhas == 0 else 1)
		return true
	car.reset_to(Vector3(0, 0.8, 0), 0.0)
	car.test_input = {"thr": 0.0, "brk": 0.0, "steer": 0.0}
	t = 0.0
	_fardo()
	return false
