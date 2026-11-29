extends SceneTree
## ATV no chão (etapa 1b, parte 2, nov/2026): o peso do piloto (0x20e160),
## empinar / endo e as escalas (0x213c00, 0x213fc8) e o Bicycling
## (0x214af8) com os números do ATV.xml (Samurai 650, ATV_10) na reta da
## largada do RX01. Confere:
##  - peso: parado virando pra esquerda o lado esquerdo afunda mais que o
##    direito, e pra direita o contrário (DriverWeightTransfer 0.3 m);
##  - empinar: acelerando e puxando (inclinação -1) a frente sai do chão e o
##    0x790 cai (Steer_scale_wheelie 0.3 com o bico pra cima);
##  - endo: freando e empurrando (+1) a traseira sai do chão;
##  - Bicycling: botão virando forte pra esquerda levanta o lado esquerdo
##    (o de dentro) e as 2 rodas da esquerda saem do chão;
##  - sem nada disso (buggy: Enable false, Torque 0) as escalas ficam em 1.
## Uso: godot --headless --path . -s res://tests/teste_atv_chao.gd

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Terrain := preload("res://pista/terrain.gd")

var terrain
var car
var buggy
var falhas := 0
var cena := -1
var t := 0.0
var med := {}

var CENAS := [
	{"nome": "peso_esq", "dur": 2.5},
	{"nome": "peso_dir", "dur": 2.5},
	{"nome": "empina", "dur": 3.5},
	{"nome": "endo", "dur": 4.5},
	{"nome": "bici", "dur": 3.0},
]


func _initialize() -> void:
	terrain = Terrain.new()
	root.add_child(terrain)
	var v := {}
	var vb := {}
	for x in Main.frota_jogo():
		if x.id == "ATV_10":
			v = x
		elif x.id == "BUGGY_10":
			vb = x
	car = Car.new()
	Main.configurar(car, v)
	car.terrain = terrain
	root.add_child(car)
	buggy = Car.new()
	Main.configurar(buggy, vb)
	buggy.terrain = terrain
	root.add_child(buggy)


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _comandos(nome: String, tt: float) -> Dictionary:
	match nome:
		"peso_esq":
			return {"steer": 1.0}
		"peso_dir":
			return {"steer": -1.0}
		"empina":       # 1.5 s acelerando reto, depois puxa
			return {"thr": 1.0, "lean": -1.0 if tt >= 1.5 else 0.0}
		"endo":         # 3 s acelerando, depois freia empurrando
			if tt < 3.0:
				return {"thr": 1.0}
			return {"brk": 1.0, "lean": 1.0}
		"bici":         # 1.5 s acelerando, depois o botão virando tudo pra esquerda
			if tt < 1.5:
				return {"thr": 1.0}
			return {"thr": 1.0, "steer": 1.0, "bici": true}
	return {}


func _comecar(i: int) -> void:
	cena = i
	t = 0.0
	med = {"min_frente": 9, "min_tras": 9, "min_esq": 9, "esc_dir": 1.0, "bxy": 0.0, "bici": false}
	var p: Vector2 = Main.SPAWN_XZ
	car.reset_to(Vector3(p.x, terrain.height_at(p.x, p.y) + 0.8, p.y), deg_to_rad(Main.SPAWN_YAW))
	car.steer = 0.0
	car.test_input = {"thr": 0.0, "brk": 0.0, "steer": 0.0, "lean": 0.0, "bici": false}
	if i == 0:      # o buggy longe, parado, só pras escalas
		buggy.reset_to(Vector3(p.x + 30.0, terrain.height_at(p.x + 30.0, p.y) + 0.8, p.y), deg_to_rad(Main.SPAWN_YAW))
		buggy.test_input = {"thr": 0.0, "brk": 0.0, "steer": 0.0, "lean": -1.0}


func _physics_process(dt: float) -> bool:
	if car == null or not car.is_inside_tree():
		return false
	if cena < 0:
		_comecar(0)
		return false
	var c: Dictionary = CENAS[cena]
	var cmd := _comandos(c.nome, t)
	for k in ["thr", "brk", "steer", "lean"]:
		car.test_input[k] = cmd.get(k, 0.0)
	car.test_input.bici = cmd.get("bici", false)
	t += dt
	var nf := 0
	var nr := 0
	var ne := 0
	var ce := 0.0
	var cd := 0.0
	for w in car.wheels:
		if w.hit:
			if w.front:
				nf += 1
			else:
				nr += 1
			if w.left:
				ne += 1
		if w.left:
			ce += w.x
		else:
			cd += w.x
	if t > 0.5:
		med.min_frente = mini(med.min_frente, nf)
		med.min_tras = mini(med.min_tras, nr)
		med.min_esq = mini(med.min_esq, ne)
		med.esc_dir = minf(med.esc_dir, car.esc_dir)
		med.bxy = maxf(med.bxy, car.global_transform.basis.x.y)
		med.bici = med.bici or car.bici
	med.curso = (ce - cd) * 0.5          # + = esquerda mais comprimida
	med.v = car.linear_velocity.length() / 0.44694445
	med.buggy_esc = buggy.esc_dir * buggy.esc_rolagem
	if t < c.dur - 1e-6:
		return false
	_conferir(c.nome)
	if cena + 1 < CENAS.size():
		_comecar(cena + 1)
		return false
	print("teste_atv_chao: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	return true


func _conferir(nome: String) -> void:
	match nome:
		"peso_esq", "peso_dir":
			print("  %s: curso esquerda - direita %.1f mm (RAM do atv_parado_vira: 99.5 pra esquerda)" % [nome, med.curso * 1000.0])
			# RAM do atv_parado_vira.p2s (parado, guidão todo pra esquerda, chão
			# plano): esquerda (0.1599 + 0.1652) / 2 - direita (0.0614 + 0.0649) / 2
			if nome == "peso_esq" and absf(med.curso - 0.0995) > 0.003:
				_falha("virando pra esquerda: %.1f mm (RAM 99.5)" % (med.curso * 1000.0))
			if nome == "peso_dir" and med.curso > -0.002:
				_falha("virando pra direita o peso não foi pra direita")
			if nome == "peso_esq":
				print("  buggy (sem WheeliesAndEndos): escalas %.3f" % med.buggy_esc)
				if med.buggy_esc != 1.0:
					_falha("buggy com escala de empinar")
		"empina":
			print("  empina: %.0f mph, rodas da frente no chão (mín) %d, 0x790 mín %.2f" % [med.v, med.min_frente, med.esc_dir])
			if med.min_frente > 0:
				_falha("puxando acelerado a frente não saiu do chão")
			if med.esc_dir > 0.99:
				_falha("empinado o 0x790 não caiu")
		"endo":
			print("  endo: rodas de trás no chão (mín) %d" % med.min_tras)
			if med.min_tras > 1:
				_falha("freando e empurrando a traseira não saiu do chão")
		"bici":
			print("  bici: ligou %s, rodas da esquerda no chão (mín) %d, sen da esquerda pra cima máx %.2f" % [str(med.bici), med.min_esq, med.bxy])
			if not med.bici:
				_falha("Bicycling não ligou")
			if med.min_esq > 0 or med.bxy < 0.2:
				_falha("Bicycling não levantou o lado esquerdo")
