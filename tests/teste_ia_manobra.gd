extends SceneTree
## Rival de ATV fazendo manobra (pista/ia_manobra.gd = 0x350858):
##  - tabela: menor e maior ida + volta = 0.916 e 1.8 s (RAM da largada da
##    CL01, tabela +0x10 e +0xc);
##  - previsão do tempo no ar (0x350ee8) x a mesma conta feita aqui à parte;
##  - máquina com um carro de mentira em voo balístico sobre chão plano: nada
##    abaixo de 2 m ou subindo devagar, pede 1 manobra que cabe (nunca a
##    última das que cabem), solta (-2) e volta a 0 no pouso; sem piloto
##    nada; reposição zera;
##  - ATV_04 de verdade jogado pra cima no relevo do RX01: o controlador do
##    piloto faz a manobra que a IA pediu e termina sem cair.
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_ia_manobra.gd

const IaManobra := preload("res://pista/ia_manobra.gd")
const Manobras := preload("res://carro/fisica/manobras.gd")
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Terrain := preload("res://pista/terrain.gd")
const DT := 1.0 / 50.0
const PONTO := Vector3(-60.0, 0.0, 300.0)   # um plano do RX01 (o carro sobe e cai no relevo)


class Chao:
	func height_at(_x: float, _z: float) -> float:
		return 0.0


class Falso:
	var global_position := Vector3.ZERO
	var linear_velocity := Vector3.ZERO
	var gravity_scale := 1.0
	var grounded := 0
	var piloto_no_carro := true
	var n_reset := 0
	var terrain = Chao.new()
	func get_gravity() -> Vector3:
		return Vector3(0, -9.81 * gravity_scale, 0)    # o do Godot já vem com a escala
	## voo balístico de um passo; no chão para
	func andar(dt: float) -> void:
		if grounded > 0:
			return
		linear_velocity += get_gravity() * dt
		global_position += linear_velocity * dt
		if global_position.y <= 0.0:
			global_position.y = 0.0
			linear_velocity = Vector3.ZERO
			grounded = 4


var falhas := 0
var car
var terrain
var mn
var rng := RandomNumberGenerator.new()
var t := 0.0
var pedidos: Array = []
var viu_manobra := -1
var terminou := false
var caiu := false


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


## a previsão refeita à parte (passos de 2 x 1.8 / 8, até 7, - 0.5)
func _prever_aqui(y: float, vy: float, g: float) -> float:
	var h := 0.45
	var tt := 0.0
	for _k in 7:
		vy += g * h
		y += vy * h
		tt += h
		if y < 0.0:
			return tt - h - 0.5
	return tt - 0.5


## voa o carro de mentira e devolve [pedidos != -1 com o passo, estado final]
func _voar(f: Falso, m, passos: int) -> Array:
	var out := []
	for k in passos:
		var p: int = m.passo(DT, f, rng)
		if p != Manobras.NADA:
			out.append([k, p])
		f.andar(DT)
	return out


func _unidade() -> void:
	var m = IaManobra.new()
	print("tabela: %d manobras, menor ida+volta %.4f (RAM 0.9164), maior %.4f (RAM 1.8)" % [m.tabela.size(), m.t_min, m.t_max])
	if m.tabela.size() != 24 or absf(m.t_min - 0.9163636) > 1e-3 or absf(m.t_max - 1.8) > 1e-3:
		_falha("tabela das AirTricks do ATV")
	# previsão
	for c in [[4.0, 12.0], [3.0, 8.0], [10.0, 0.0], [2.5, 20.0]]:
		var f := Falso.new()
		f.global_position = Vector3(0, c[0], 0)
		f.linear_velocity = Vector3(5, c[1], 0)
		var a: float = m.prever(f)
		var b := _prever_aqui(c[0], c[1], -9.81)
		print("prever y %.1f vy %4.1f: %.3f s (aqui %.3f)" % [c[0], c[1], a, b])
		if absf(a - b) > 1e-4:
			_falha("previsão do tempo no ar")
	# abaixo de 2 m ou subindo devagar (o carro preso nesse ponto): nada
	for c in [[1.9, 12.0], [3.0, 4.4]]:
		var f := Falso.new()
		f.global_position = Vector3(0, c[0], 0)
		f.linear_velocity = Vector3(0, c[1], 0)
		m.zerar()
		var r := []
		for k in 50:
			if m.passo(DT, f, rng) != Manobras.NADA:
				r.append(k)
		if not r.is_empty() or m.est != 0:
			_falha("pediu com y %.1f vy %.1f (estado %d)" % [c[0], c[1], m.est])
	# pulo bom: 1 manobra que cabe, depois -2, e volta a 0 no pouso
	var f := Falso.new()
	f.global_position = Vector3(0, 4.0, 0)
	f.linear_velocity = Vector3(8, 12.0, 0)
	m.zerar()
	rng.seed = 7
	var r := _voar(f, m, 200)
	print("pulo y 4 vy 12: pedidos %s, estado final %d" % [str(r), m.est])
	if r.size() != 2 or r[0][1] < 0 or r[1][1] != Manobras.SOLTA or m.est != 0:
		_falha("pulo bom: um índice, um -2 e estado 0 no chão")
	else:
		var tr: Dictionary = m.tabela[r[0][1]]
		var dura: float = tr.t_ida + 2.0 * tr.t_volta - tr.q_seguro * Manobras.QUADRO
		print("  pediu %s (ida %.2f, volta %.2f, precisa %.2f s); soltou %.2f s depois" % [tr.nome, tr.t_ida,
			tr.t_volta, dura, (r[1][0] - r[0][0]) * DT])
		if (r[1][0] - r[0][0]) * DT < tr.t_ida - DT:
			_falha("soltou antes da ida")
	# a última das que cabem nunca sai (floor(u x (n - 1)))
	var m2 = IaManobra.new()
	var ult := -1
	for i in m2.tabela.size():
		if m2.tabela[i].ativa and IaManobra._dura(m2.tabela[i]) < 2.0:
			ult = i
	var nunca := true
	rng.seed = 11
	for k in 300:
		m2.t_ar = 2.0
		m2.escolher(rng)
		if m2.idx == ult:
			nunca = false
	print("sorteio com 2.0 s no ar: a última que cabe (%d) %s" % [ult, "nunca saiu" if nunca else "SAIU"])
	if not nunca:
		_falha("a última das que cabem saiu (o jogo: floor(u x (n - 1)))")
	# sem piloto em cima: nada
	f = Falso.new()
	f.global_position = Vector3(0, 4.0, 0)
	f.linear_velocity = Vector3(8, 12.0, 0)
	f.piloto_no_carro = false
	m.zerar()
	if not _voar(f, m, 200).is_empty():
		_falha("pediu sem piloto em cima")
	# reposição (n_reset muda) zera no meio
	f = Falso.new()
	f.global_position = Vector3(0, 4.0, 0)
	f.linear_velocity = Vector3(8, 12.0, 0)
	m.zerar()
	_voar(f, m, 10)
	var antes: int = m.est
	f.n_reset += 1
	f.global_position = Vector3(0, 0, 0)
	f.grounded = 4
	m.passo(DT, f, rng)
	print("reposição no estado %d: foi pra %d" % [antes, m.est])
	if antes == 0 or m.est != 0:
		_falha("reposição não zerou")


func _initialize() -> void:
	_unidade()
	terrain = Terrain.new()
	root.add_child(terrain)
	for x in Main.frota_jogo():
		if x.id == "ATV_04":
			car = Car.new()
			Main.configurar(car, x)
	if car == null:
		return
	car.name = "ATV"
	root.add_child(car)
	car.terrain = terrain
	mn = IaManobra.new()
	rng.seed = 3


func _physics_process(dt: float) -> bool:
	if car == null:
		print("teste_ia_manobra: FALHA (sem o ATV_04: rode o tools/montar_assets.py)")
		quit(1)
		return true
	t += dt
	if t < 0.5:
		return false
	if t - dt < 0.5:
		car.reset_to(Vector3(PONTO.x, terrain.height_at(PONTO.x, PONTO.z) + 4.0, PONTO.z), 0.0)
		car.linear_velocity = Vector3(0, 12.0, 9.0)
	var inp := {"thr": 0.0, "brk": 0.0, "steer": 0.0}
	var p: int = mn.passo(dt, car, rng)
	if p != Manobras.NADA:
		inp["manobra"] = p
		pedidos.append("%.2f s: %d" % [t - 0.5, p])
	car.test_input = inp
	if car.manobras.tr != null and viu_manobra < 0:
		viu_manobra = car.manobras.idx
	if car.manobras.terminou:
		terminou = true
	if not car.piloto_no_carro:
		caiu = true
	if t > 4.5:
		print("ATV_04 jogado a 12 m/s pra cima de 4 m: pedidos %s; o controlador fez %d%s; caiu %s" % [
			str(pedidos), viu_manobra, " e terminou" if terminou else "", caiu])
		if pedidos.is_empty():
			_falha("a IA não pediu no ATV de verdade")
		elif viu_manobra != int(pedidos[0].split(": ")[1]):
			_falha("o controlador não fez a manobra pedida")
		elif caiu:
			_falha("caiu da manobra da IA")
		print("teste_ia_manobra: " + ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
		quit(0 if falhas == 0 else 1)
		return true
	return false
