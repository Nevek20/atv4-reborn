extends SceneTree
## Queda do piloto do ATV (ciclo 1, dez/2026): a regra do jogo (0x201f30,
## carro/fisica/queda.gd) e o que vem depois (0x159978, 0x195760, 0x1833d8).
## No plano (y = 0) com uma parede, o Hawk (ATV_04):
##  - parado e caindo reto de 2.5 m: o piloto fica;
##  - solto de lado e de cabeça pra baixo: cai (motivo 1);
##  - pousando com o bico 75° pra baixo: cai (motivo 2; a 55° de 4 m o
##    controle no ar endireita até 35° e ele não cai, como no jogo);
##  - batendo de frente na parede a 28 m/s: cai (motivo 2). Com o CCD do
##    Godot a velocidade cai num passo sem contato (ele aparece no seguinte):
##    quem derruba é a perda de |v| (> 10 m/s), no mesmo passo;
##  - a conta da força (0x201e38) e o carro por cima, com contatos montados:
##    de frente 20 m/s = 20 (cai), de trás 0.75 x 20 = 15 (não), de baixo e
##    de cima 0 (frente . n = 0), carro em cima do banco (cai, a regra da
##    cabeça), em cima do bico (não), pousando em pé num carro (não);
##  - caído: acelerador e direção zerados (0x158a18), o corpo do piloto com a
##    velocidade do ponto dele x (1.2, 0.8333, 1.2) + 3 pra cima e girando 4
##    rad/s, o clipe Crash andando, a reposição pedida 2 s depois e o piloto
##    de volta no banco no reset;
##  - buggy (Renegade) de lado: buggy não tem queda.
## O Hawk aqui é um rival com 2 ragdolls já no chão (0x196200): cai no nó do
## crash (o corpo de 5 esferas). O ragdoll tem o teste_ragdoll.
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_queda.gd

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Queda := preload("res://carro/fisica/queda.gd")
const Ragdoll := preload("res://carro/fisica/ragdoll.gd")

var car
var buggy
var parede: StaticBody3D
var falhas := 0
var cena := -1
var t := 0.0
var caiu_em := -1.0
var motivo := 0
var porque := ""
var pedido_em := -1.0
var v_esperada := Vector3.ZERO
var giro_esperado := Vector3.ZERO
var cabeca0 := Vector3.ZERO
var thr_caido := -1.0

# nome, duração, queda esperada (0 = não cai)
var CENAS := [
	["parado", 2.0, 0],
	["pouso_reto", 3.0, 0],
	["de_lado", 3.0, 1],
	["capotado", 3.0, 1],
	["pouso_torto", 3.0, 2],
	["parede", 4.0, 2],
	["buggy_de_lado", 2.0, 0],
]


func _initialize() -> void:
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
	parede.position = Vector3(500.0, 2.0, 0.0)          # longe até a cena da parede
	for x in Main.frota_jogo():
		if x.id == "ATV_04":
			car = Car.new()
			Main.configurar(car, x)
			car.rival_ia = true
		elif x.id == "BUGGY_10":
			buggy = Car.new()
			Main.configurar(buggy, x)
	Ragdoll.ativos = Ragdoll.MAX_RIVAIS
	root.add_child(car)
	root.add_child(buggy)
	car.caiu.connect(_caiu)
	car.repor_queda.connect(_pedido)
	buggy.reset_to(Vector3(-300.0, 0.8, 0.0), 0.0)


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _caiu(m: int) -> void:
	caiu_em = t
	motivo = m
	porque = car.queda.ultimo if m != 3 else "manobra"
	if OS.has_environment("QUEDA_LOG"):
		var k: Dictionary = car.contato_forte
		var b: Basis = car.global_transform.basis
		print("    contato %s frente.n %.2f cima.n %.2f forca %.2f v_antes %s" % [k, b.z.dot(k.get("n", Vector3.ZERO)),
			b.y.dot(k.get("n", Vector3.ZERO)), car.queda.forca, car._v_antes])
	var pc: RigidBody3D = car.piloto_corpo
	if pc == null:
		return
	var com: Vector3 = car.global_transform * car.center_of_mass
	var vp: Vector3 = car.linear_velocity + car.angular_velocity.cross(pc.global_position - com)
	v_esperada = Vector3(vp.x * 1.2, vp.y * 0.8333333 + 3.0, vp.z * 1.2)
	var tras: bool = car.global_transform.basis.z.dot(vp) < 0.0
	giro_esperado = car.global_transform.basis.x * (-4.0 if tras else 4.0)
	if absf(pc.linear_velocity.distance_to(v_esperada)) > 1e-3:
		_falha("velocidade do piloto %s, esperada %s" % [pc.linear_velocity, v_esperada])
	if pc.angular_velocity.distance_to(giro_esperado) > 1e-3:
		_falha("giro do piloto %s, esperado %s" % [pc.angular_velocity, giro_esperado])
	cabeca0 = _cabeca()


func _pedido() -> void:
	if pedido_em < 0.0:
		pedido_em = t


func _cabeca() -> Vector3:
	var sk: Skeleton3D = car.piloto.skel
	var b := sk.find_bone("head")
	return sk.get_bone_global_pose(b).origin if b >= 0 else Vector3.ZERO


func _comecar(i: int) -> void:
	cena = i
	t = 0.0
	caiu_em = -1.0
	motivo = 0
	porque = ""
	pedido_em = -1.0
	thr_caido = -1.0
	var nome: String = CENAS[i][0]
	var x := 40.0 * i
	parede.position = Vector3(500.0, 2.0, 0.0)
	car.test_input = {"thr": 0.0, "brk": 0.0, "steer": 0.0}
	match nome:
		"parado":
			car.reset_to(Vector3(x, 0.8, 0.0), 0.0)
		"pouso_reto":
			car.reset_to(Vector3(x, 2.5, 0.0), 0.0)
		"de_lado":
			car.reset_to(Vector3(x, 1.0, 0.0), 0.0)
			car.global_transform.basis = car.global_transform.basis * Basis(Vector3.BACK, deg_to_rad(90.0))
		"capotado":
			car.reset_to(Vector3(x, 1.5, 0.0), 0.0)
			car.global_transform.basis = car.global_transform.basis * Basis(Vector3.BACK, deg_to_rad(180.0))
		"pouso_torto":
			car.reset_to(Vector3(x, 2.2, 0.0), 0.0)
			car.global_transform.basis = car.global_transform.basis * Basis(Vector3.RIGHT, deg_to_rad(-75.0))
		"parede":
			car.reset_to(Vector3(x, 0.8, 0.0), 0.0)     # assenta 1 s e é lançado (_physics_process)
		"buggy_de_lado":
			car.reset_to(Vector3(x, 0.8, 0.0), 0.0)
			buggy.reset_to(Vector3(x + 20.0, 1.0, 0.0), 0.0)
			buggy.global_transform.basis = buggy.global_transform.basis * Basis(Vector3.BACK, deg_to_rad(90.0))
			buggy.test_input = {"thr": 0.0, "brk": 0.0, "steer": 0.0}


func _fim(i: int) -> void:
	var nome: String = CENAS[i][0]
	var esp: int = CENAS[i][2]
	if nome == "buggy_de_lado":
		var up: Vector3 = buggy.global_transform.basis.y
		print("  %-13s buggy deitado %.0f°, piloto em cima %s (buggy sem queda: %s)" % [nome,
			rad_to_deg(acos(clampf(up.y, -1.0, 1.0))), buggy.piloto_no_carro, buggy.queda == null])
		if not buggy.piloto_no_carro or buggy.queda != null:
			_falha("buggy não cai")
		return
	print("  %-13s %s" % [nome, ("caiu em %.2f s, motivo %d (%s)" % [caiu_em, motivo, porque]) if caiu_em >= 0.0 else "não caiu"])
	if esp == 0 and caiu_em >= 0.0:
		_falha("%s: não devia cair" % nome)
	elif esp > 0 and motivo != esp:
		_falha("%s: devia cair com motivo %d" % [nome, esp])
	if caiu_em < 0.0:
		return
	# piloto no chão: pedido 2 s depois, entradas zeradas, clipe andando
	var desde := t - caiu_em
	if desde > 2.1:
		var atraso := pedido_em - caiu_em if pedido_em >= 0.0 else -1.0
		print("    reposição pedida %.2f s depois da queda; acelerador %.2f; clipe %.2f s, cabeça andou %.2f m" % [
			atraso, thr_caido, car.piloto.queda_t, _cabeca().distance_to(cabeca0)])
		if atraso < 2.0 or atraso > 2.05:
			_falha("%s: reposição pedida %.2f s depois (2.0 do jogo)" % [nome, atraso])
	if thr_caido > 0.01:
		_falha("%s: acelerador %.2f com o piloto no chão" % [nome, thr_caido])
	if car.piloto_corpo == null or car.piloto.get_parent() == car.model_root:
		_falha("%s: piloto não foi jogado" % nome)
	if car.piloto.queda_t <= 0.0 or _cabeca().distance_to(cabeca0) < 0.05:
		_falha("%s: clipe da queda parado" % nome)
	# volta (reposição)
	car.reset_to(car.global_position + Vector3(0.0, 1.0, 0.0), 0.0)
	if not car.piloto_no_carro or car.piloto_corpo != null or car.piloto.get_parent() != car.model_root \
			or car.piloto.queda_t >= 0.0:
		_falha("%s: piloto não voltou pro banco" % nome)


## a regra sozinha, com um carro de mentira parado de pé no chão plano
func _regra(k: Dictionary, pouso := false) -> Array:
	var q = Queda.new()
	var c := {"linear_velocity": Vector3.ZERO, "angular_velocity": Vector3.ZERO, "grounded": 4,
		"contatos": 1, "contato_forte": k, "global_transform": Transform3D.IDENTITY, "piloto_no_carro": true,
		"largada_presa": false, "air_time": 0.0, "throttle": 0.0, "terrain": null, "n_chao": Vector3.UP,
		"wheels": [], "sideslip": 0.0, "center_of_mass": Vector3.ZERO, "pneu": ""}
	if pouso:
		q.ar_ant = 0.5
	var m: int = q.passo(0.02, c)
	return [m, q.forca, q.ultimo]


func _conta() -> void:
	var casos := [
		["de frente 20 m/s", {"vn": 20.0, "n": Vector3.BACK * -1.0, "r": Vector3(0, 0, 1), "carro": false}, false, 2, 20.0],
		["de trás 20 m/s", {"vn": 20.0, "n": Vector3.BACK, "r": Vector3(0, 0, -1), "carro": false}, false, 0, 15.0],
		["de baixo 25 m/s", {"vn": 25.0, "n": Vector3.UP, "r": Vector3(0, -0.5, 0), "carro": false}, false, 0, 0.0],
		["carro no banco", {"vn": 3.0, "n": Vector3.DOWN, "r": Vector3(0, 0.6, 0.1), "carro": true}, false, 2, 0.0],
		["carro na frente, de cima", {"vn": 3.0, "n": Vector3.DOWN, "r": Vector3(0, 0.6, 1.0), "carro": true}, false, 0, 0.0],
		["pousou em pé num carro", {"vn": 3.0, "n": Vector3.UP, "r": Vector3(0, -0.5, 0), "carro": true}, true, 0, 0.0],
	]
	for cs in casos:
		var r := _regra(cs[1], cs[2])
		print("  %-25s motivo %d  força %.2f  %s" % [cs[0], r[0], r[1], r[2]])
		if int(r[0]) != int(cs[3]) or absf(float(r[1]) - float(cs[4])) > 1e-4:
			_falha("%s: motivo %d força %.2f (esperado %d, %.2f)" % [cs[0], r[0], r[1], cs[3], cs[4]])


func _physics_process(dt: float) -> bool:
	if car == null or buggy == null:
		print("teste_queda: FALHA (sem o ATV_04 / BUGGY_10: rode o tools/montar_assets.py)")
		return true
	if cena < 0:
		print("a conta da força e o carro por cima (0x201e38, 0x201f30):")
		_conta()
		print("queda do piloto (0x201f30), Hawk no plano:")
		_comecar(0)
		return false
	t += dt
	if String(CENAS[cena][0]) == "parede" and t - dt < 1.0 and t >= 1.0:
		# no chão, a 28 m/s, parede 6 m na frente
		var p: Vector3 = car.global_position
		parede.position = Vector3(p.x, 2.0, p.z + 6.0)
		car.linear_velocity = Vector3(0.0, 0.0, 28.0)
		car.test_input = {"thr": 1.0, "brk": 0.0, "steer": 0.0}
	if OS.has_environment("QUEDA_LOG") and String(CENAS[cena][0]) == OS.get_environment("QUEDA_LOG") and t < 2.0:
		var q = car.queda
		var b: Basis = car.global_transform.basis
		print("    t %.2f ar %.2f rodas %d casco %d up.n %.2f up.y %.2f forca %.1f v %.1f w %.1f k %s" % [t, car.air_time,
			car.grounded, car.contatos, b.y.dot(car.n_chao), b.y.y, q.forca, car.linear_velocity.length(),
			car.angular_velocity.length(), str(car.contato_forte.get("vn", -1.0)).left(5)])
	if caiu_em >= 0.0 and t - caiu_em > 0.5:
		thr_caido = car.throttle
	if t >= float(CENAS[cena][1]):
		_fim(cena)
		if cena + 1 >= CENAS.size():
			print("teste_queda: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
			return true
		_comecar(cena + 1)
	return false
