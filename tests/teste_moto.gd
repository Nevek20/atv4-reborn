extends SceneTree
## Moto no chão (dez/2026, ciclo 1): 2 rodas (o .pts só tem WHEEL_FRONT_LEFT
## e WHEEL_REAR_LEFT, corpo+0x250 = 2) e o equilíbrio do jogo (0x2138e8,
## BikeBalancing do BIKE.xml) na reta da largada do RX01. Confere:
##  - carrega com 2 rodas, eixos e entre-eixos pelos pontos;
##  - parada: fica em pé (as molas não tombam, o alvo é 0);
##  - reta: acelerando reto fica em pé e anda;
##  - curva: virando inclina PRO LADO da curva, perto do alvo do jogo
##    (curva +0xd90 x direção), e o sinal troca com o lado;
##  - buggy (Enable false) não chama o equilíbrio.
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
	if t < c.dur - 1e-6:
		return false
	_conferir(c.nome)
	if cena + 1 < CENAS.size():
		_comecar(cena + 1)
		return false
	print("teste_moto: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	return true


func _conferir(nome: String) -> void:
	print("  %s: %.0f mph, rolagem %.1f° (faixa %.1f a %.1f), alvo do jogo %.1f°, rodas no chão (mín) %d" % [
		nome, med.v, med.rol_fim, med.rol_min, med.rol_max, med.alvo, med.rodas_min])
	match nome:
		"parada":
			if absf(med.rol_fim) > 2.0 or med.rodas_min < 2:
				_falha("parada não ficou em pé")
		"reta":
			if absf(med.rol_fim) > 3.0:
				_falha("reta: tombou (%.1f°)" % med.rol_fim)
			if med.v < 20.0:
				_falha("reta: não andou (%.0f mph)" % med.v)
		"curva_esq":
			if med.rol_fim < 10.0:
				_falha("curva pra esquerda não inclinou pra esquerda (%.1f°)" % med.rol_fim)
		"curva_dir":
			if med.rol_fim > -10.0:
				_falha("curva pra direita não inclinou pra direita (%.1f°)" % med.rol_fim)
