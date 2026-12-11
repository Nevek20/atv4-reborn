extends SceneTree
## Queda do piloto da moto (dez/2026). O jogo usa na moto a MESMA queda do
## ATV: o 0x2017a8 escolhe a regra pelo (veículo+0xa6c)+0x8c -> +0x18, que é
## 1 nos saves de moto e de ATV (0x201f30; buggy e truck 0 = 0x205270), o
## 0x201f30 anda pelas 0x250 rodas (2 na moto) e o Crash (ragdoll,
## Crash_Forward / Backward, Post_Crash) é do grupo Light_High, o mesmo dos
## dois. Sem piloto o equilíbrio desliga (0x20cdd8: 0x4e8 = piloto em cima).
## No plano (y = 0) com uma parede, a moto BIKE_10 (MOTO=BIKE_05 troca):
##  - parada, andando reto e na curva: o piloto fica;
##  - deitada no chão: cai (motivo 1, de lado);
##  - batendo de frente na parede a 20 m/s: cai (motivo 2), jogador no
##    ragdoll (os ossos andam com os membros), a moto sem o equilíbrio,
##    acelerador zerado, reposição pedida 2 s depois e, reposto, o piloto de
##    volta no banco e na pose de pilotar (cabeça no lugar de antes);
##  - rival com 2 ragdolls no chão (0x196200): nó do crash (corpo de 5
##    esferas) e o clipe Crash andando.
## Melhorias da queda desligadas (é o jogo; elas têm os testes delas).
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_moto_queda.gd

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Ragdoll := preload("res://carro/fisica/ragdoll.gd")
const Melhorias := preload("res://melhorias.gd")

var car
var rival
var parede: StaticBody3D
var falhas := 0
var cena := -1
var t := 0.0
var caiu_em := -1.0
var motivo := 0
var porque := ""
var pedido_em := -1.0
var thr_caido := -1.0
var rol_max := 0.0
var cabeca_banco := Vector3.ZERO     # cabeça no frame da moto antes de cair
var cabeca_queda := Vector3.ZERO     # cabeça no mundo quando caiu
var ossos_andaram := 0.0
var id := "BIKE_10"

# nome, duração, queda esperada (0 = não cai), quem (car / rival)
var CENAS := [
	["parado", 3.0, 0, "car"],
	["reta", 4.0, 0, "car"],
	["curva", 4.0, 0, "car"],
	["de_lado", 3.0, 1, "car"],
	["parede", 4.5, 2, "car"],
	["parede_rival", 3.5, 2, "rival"],
]


func _initialize() -> void:
	var off := Melhorias.desligadas
	for m in ["ragdoll_protege", "ragdoll_batida", "levantar_espera"]:
		off.append(m)
	Melhorias.desligadas = off
	if OS.has_environment("MOTO"):
		id = OS.get_environment("MOTO")
	var chao := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	chao.add_child(cs)
	root.add_child(chao)
	parede = StaticBody3D.new()
	var cp := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(12.0, 4.0, 1.0)
	cp.shape = bx
	parede.add_child(cp)
	root.add_child(parede)
	parede.position = Vector3(500.0, 2.0, 0.0)
	for x in Main.frota_jogo():
		if x.id == id:
			car = Car.new()
			Main.configurar(car, x)
			rival = Car.new()
			Main.configurar(rival, x)
			rival.rival_ia = true
			rival.name = "Rival"
	if car == null:
		return
	root.add_child(car)
	root.add_child(rival)
	for c in [car, rival]:
		c.caiu.connect(_caiu.bind(c))
		c.repor_queda.connect(_pedido.bind(c))
	rival.reset_to(Vector3(-300.0, 0.8, 0.0), 0.0)


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _quem():
	return car if String(CENAS[cena][3]) == "car" else rival


func _cabeca_mundo(c) -> Vector3:
	var sk: Skeleton3D = c.piloto.skel
	var b := sk.find_bone("head")
	return sk.global_transform * sk.get_bone_global_pose(b).origin


func _caiu(m: int, c) -> void:
	if c != _quem() or caiu_em >= 0.0:
		return
	caiu_em = t
	motivo = m
	porque = c.queda.ultimo
	cabeca_queda = _cabeca_mundo(c)


func _pedido(c) -> void:
	if c == _quem() and pedido_em < 0.0:
		pedido_em = t


func _rolagem(c) -> float:
	var b: Basis = c.global_transform.basis
	return rad_to_deg(asin(clampf(b.x.y, -1.0, 1.0)))


func _comecar(i: int) -> void:
	cena = i
	t = 0.0
	caiu_em = -1.0
	motivo = 0
	porque = ""
	pedido_em = -1.0
	thr_caido = -1.0
	rol_max = 0.0
	ossos_andaram = 0.0
	var nome: String = CENAS[i][0]
	var c = _quem()
	var x := 60.0 * i
	parede.position = Vector3(500.0, 2.0, 0.0)
	c.test_input = {"thr": 0.0, "brk": 0.0, "steer": 0.0}
	if c == car:
		rival.reset_to(Vector3(-300.0, 0.8, 0.0), 0.0)
		Ragdoll.ativos = 0
	else:
		car.reset_to(Vector3(-400.0, 0.8, 0.0), 0.0)
		Ragdoll.ativos = Ragdoll.MAX_RIVAIS
	match nome:
		"de_lado":
			c.reset_to(Vector3(x, 0.6, 0.0), 0.0)
			c.global_transform.basis = c.global_transform.basis * Basis(Vector3.BACK, deg_to_rad(90.0))
		_:
			c.reset_to(Vector3(x, 0.8, 0.0), 0.0)


func _fim(i: int) -> void:
	var nome: String = CENAS[i][0]
	var esp: int = CENAS[i][2]
	var c = _quem()
	print("  %-13s %s; rolagem máx %.1f°, no fim %.1f°" % [nome, ("caiu em %.2f s, motivo %d (%s)" % [caiu_em, motivo, porque])
		if caiu_em >= 0.0 else "não caiu", rol_max, _rolagem(c)])
	if esp == 0:
		if caiu_em >= 0.0:
			_falha("%s: não devia cair" % nome)
		if nome == "parado" and rol_max > 3.0:
			_falha("parado: a moto não ficou em pé (%.1f°)" % rol_max)
		return
	if motivo != esp:
		_falha("%s: devia cair com motivo %d" % [nome, esp])
	if caiu_em < 0.0:
		return
	var atraso := pedido_em - caiu_em if pedido_em >= 0.0 else -1.0
	var ragdoll_ok: bool = c.ragdoll != null
	var corpo_ok: bool = c.piloto_corpo != null
	print("    %s; reposição pedida %.2f s depois; acelerador %.2f; cabeça andou %.2f m, ossos %.2f m; clipe %.2f s" % [
		"ragdoll" if ragdoll_ok else ("nó do crash" if corpo_ok else "piloto em cima"), atraso, thr_caido,
		_cabeca_mundo(c).distance_to(cabeca_queda), ossos_andaram, c.piloto.queda_t])
	if t - caiu_em > 2.1 and (atraso < 2.0 or atraso > 2.05):
		_falha("%s: reposição pedida %.2f s depois (2.0 do jogo)" % [nome, atraso])
	if thr_caido > 0.01:
		_falha("%s: acelerador %.2f com o piloto no chão" % [nome, thr_caido])
	if c == car and not ragdoll_ok:
		_falha("%s: jogador devia cair no ragdoll" % nome)
	if c == rival and not corpo_ok:
		_falha("%s: rival com 2 ragdolls no chão devia ir pro nó do crash" % nome)
	if c.piloto.get_parent() == c.model_root:
		_falha("%s: piloto não saiu da moto" % nome)
	if _cabeca_mundo(c).distance_to(cabeca_queda) < 0.3 or ossos_andaram < 0.05:
		_falha("%s: piloto parado no chão (o corpo não andou)" % nome)
	if c == rival and c.piloto.queda_t <= 0.0:
		_falha("%s: clipe da queda parado" % nome)
	# reposição: de volta no banco e na pose de pilotar
	c.reset_to(c.global_position + Vector3(0.0, 1.0, 0.0), 0.0)
	if not c.piloto_no_carro or c.piloto_fora() or c.piloto.get_parent() != c.model_root or c.piloto.queda_t >= 0.0:
		_falha("%s: piloto não voltou pro banco" % nome)


func _physics_process(dt: float) -> bool:
	if car == null:
		print("teste_moto_queda: FALHA (sem a %s: rode o tools/montar_assets.py)" % id)
		return true
	if cena < 0:
		print("queda do piloto da moto (%s, %s):" % [id, "C++" if car.piloto._cpp_moto else "GDScript"])
		if car.queda == null:
			_falha("moto sem a regra da queda (0x201f30)")
			print("teste_moto_queda: FALHA (%d)" % falhas)
			return true
		_comecar(0)
		return false
	t += dt
	var c = _quem()
	var nome := String(CENAS[cena][0])
	match nome:
		"reta":
			if t >= 0.5:
				c.test_input = {"thr": 1.0, "brk": 0.0, "steer": 0.0}
		"curva":
			if t >= 0.5:
				c.test_input = {"thr": 0.6, "brk": 0.0, "steer": 1.0 if t >= 1.5 else 0.0}
		"parede", "parede_rival":
			if t - dt < 1.0 and t >= 1.0:
				var p: Vector3 = c.global_position
				var f: Vector3 = c.global_transform.basis.z
				parede.global_transform = Transform3D(Basis.looking_at(f), p + f * 6.0 + Vector3(0.0, 2.0, 0.0))
				c.linear_velocity = f * 20.0
				c.test_input = {"thr": 1.0, "brk": 0.0, "steer": 0.0}
	if caiu_em < 0.0 and c.piloto_no_carro:
		cabeca_banco = c.global_transform.affine_inverse() * _cabeca_mundo(c)
	rol_max = maxf(rol_max, absf(_rolagem(c)))
	if caiu_em >= 0.0:
		if t - caiu_em > 0.5:
			thr_caido = c.throttle
		if c.ragdoll != null and not c.ragdoll.membros.is_empty():
			# os ossos desenhados seguem o tronco do ragdoll
			var tr: Vector3 = c.ragdoll.membros[0].global_position
			ossos_andaram = maxf(ossos_andaram, tr.distance_to(cabeca_queda))
		elif c.piloto_corpo != null:
			ossos_andaram = maxf(ossos_andaram, c.piloto_corpo.global_position.distance_to(cabeca_queda))
	if t >= float(CENAS[cena][1]):
		_fim(cena)
		if nome == "parede":
			_volta_pose()
		if cena + 1 >= CENAS.size():
			print("teste_moto_queda: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
			return true
		_comecar(cena + 1)
	return false


## reposto: a cabeça volta pro lugar de antes da queda no frame da moto
## (pose de pilotar de novo, não a de caído)
func _volta_pose() -> void:
	# o reset_to põe o piloto no banco com a pose de antes da queda
	# (piloto.terminar_queda) até o próximo quadro de pose
	var d: Vector3 = car.global_transform.affine_inverse() * _cabeca_mundo(car)
	var e := d.distance_to(cabeca_banco)
	print("    reposto: cabeça a %.3f m do lugar de antes da queda (frame da moto)" % e)
	if e > 0.15:
		_falha("parede: reposto, o piloto não voltou pra pose de pilotar (%.2f m)" % e)
