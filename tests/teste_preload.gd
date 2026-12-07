extends SceneTree
## PreLoad do ATV (dez/2026, 0x213438 / 0x213820 / HUD 0x477fc0): numa
## subida, puxar e empurrar o analógico solta uma força pra cima do chão e
## alivia a gravidade até começar a cair. Confere:
##  1. a máquina de estados com números feitos à mão (as contas do exe):
##     tapa rápido -1 -> +1 = 1.0 (preso), analógico devagar = 0.48, meio = 0.6, plano /
##     devagar não arma, espera de 0.3 s, no ar puxando = 0.1 x |inclinação|,
##     gravidade volta a 1 caindo, sem piloto não empurra;
##  2. os números do XML (ATV_10 ForceScale 45.6, Build_up 0.048...);
##  3. a barra do HUD (azul 2/s, vermelho segura 0.4 s e desce 1/s, cores);
##  4. dois ATVs numa rampa de 12°: o que dá o tapa no fim da rampa pula
##     mais alto que o outro.
## Uso: godot --headless --path . -s res://tests/teste_preload.gd

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Hud := preload("res://menu/hud_jogo.gd")

const DT := 0.02
const RAMPA_GRAUS := 12.0
const RAMPA_COMP := 20.0
const LARGADA_Z := -130.0

var falhas := 0
var a          # sem PreLoad
var b          # com o tapa no fim da rampa
var lip_z := 0.0
var t := 0.0
var seq := -1
var ok_b := 0
var solta_b := 0.0
var v_solta := 0.0
var y_max := [-INF, -INF]
var y0 := 0.0
var unit_car


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _atv10() -> Dictionary:
	for x in Main.frota_jogo():
		if x.id == "ATV_10":
			return x
	return {}


func _initialize() -> void:
	var chao := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 2, 600)
	cs.shape = box
	cs.position = Vector3(0, -1, 0)
	chao.add_child(cs)
	root.add_child(chao)
	# rampa: o topo começa em z = 0 no chão e sobe RAMPA_GRAUS pra +z
	var ang := deg_to_rad(RAMPA_GRAUS)
	var frente := Vector3(0, sin(ang), cos(ang))
	var cima := Vector3(0, cos(ang), -sin(ang))
	for x in [-6.0, 6.0]:
		var rb := StaticBody3D.new()
		var rs := CollisionShape3D.new()
		var rbox := BoxShape3D.new()
		rbox.size = Vector3(4, 1, RAMPA_COMP)
		rs.shape = rbox
		rb.add_child(rs)
		var c := Vector3(x, 0, 0) - cima * 0.5 + frente * (RAMPA_COMP * 0.5)
		rb.transform = Transform3D(Basis(Vector3.RIGHT, -ang), c)
		root.add_child(rb)
	lip_z = frente.z * RAMPA_COMP
	var v := _atv10()
	unit_car = Car.new()
	Main.configurar(unit_car, v)
	root.add_child(unit_car)
	unit_car.reset_to(Vector3(100, 1, 200), 0.0)
	unit_car.test_input = {"thr": 0.0, "brk": 1.0, "steer": 0.0, "lean": 0.0}
	a = Car.new()
	Main.configurar(a, v)
	root.add_child(a)
	b = Car.new()
	Main.configurar(b, v)
	root.add_child(b)
	a.reset_to(Vector3(-6, 0.8, LARGADA_Z), 0.0)
	b.reset_to(Vector3(6, 0.8, LARGADA_Z), 0.0)
	for c in [a, b]:
		c.test_input = {"thr": 1.0, "brk": 0.0, "steer": 0.0, "lean": 0.0}


func _parte_xml(c) -> void:
	var P: Dictionary = c.P
	print("  XML ATV_10: Enable %s, sen %.4f, %.0f mph, build %.3f, comp %.2f, espera %.2f, grav %.2f, graça %.3f, ForceScale %.1f" % [
		P.pl_on, P.pl_sin, P.pl_vmin, P.pl_tempo, P.pl_comp, P.pl_espera, P.pl_grav, P.pl_graca, c.pl_curva.scale])
	if not P.pl_on or absf(c.pl_curva.scale - 45.6) > 1e-4 or absf(P.pl_tempo - 0.048) > 1e-4 \
			or absf(P.pl_grav - 0.85) > 1e-4 or absf(P.pl_graca - 0.051) > 1e-4:
		_falha("PreLoad do XML lido errado")
	var vals: PackedFloat32Array = c.pl_curva.v
	if vals.size() != 11 or absf(vals[4] - 0.527) > 1e-3:
		_falha("Force_vs_speed do atv_base não veio (Value4 0.527)")


## roda a sequência de inclinações no chão, subindo rápido; devolve o 0x6dc
func _seq(c, incs: Array, sobe := 0.2, spd := 15.0, t_ar := 0.0) -> float:
	c._preload_zerar()
	var solta := 0.0
	for inc in incs:
		c._preload(DT, t_ar, inc, sobe, spd, 0.0, Vector3.UP)
		solta = maxf(solta, c.pl_solta)
	return solta


func _perto(x: float, y: float, nome: String) -> void:
	print("  %s: %.4f (esperado %.4f)" % [nome, x, y])
	if absf(x - y) > 1e-4:
		_falha(nome)


func _parte_maquina(c) -> void:
	c.grounded = 4
	c.piloto_no_carro = true
	_perto(_seq(c, [0.0, -1.0, -1.0, 1.0, 1.0, 0.0]), 1.0, "tapa rápido -1 -> +1 (1.2 preso em 1)")
	_perto(c.pl_grav, 0.85, "gravidade depois de soltar 1.0")
	_perto(c.pl_espera, 0.3, "espera (Wait_time)")
	# solta quando a inclinação PARA de subir (<= máximo): no teclado (vai
	# direto a +1) é sempre no 2º passo empurrando, cheio; no analógico vale a
	# rapidez do empurrão: subindo 0.4 por passo, para em +1 com 0.10 s
	_perto(_seq(c, [-1.0, -1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.0]), 1.0, "teclado segurando +1: solta no 2º passo, cheio")
	_perto(_seq(c, [-1.0, -0.6, -0.2, 0.2, 0.6, 1.0, 1.0]), 0.48, "analógico devagar: 0.10 s empurrando")
	_perto(_seq(c, [-0.5, 0.5, 0.5, 0.0]), 0.6, "meio curso -0.5 -> +0.5")
	_perto(_seq(c, [-1.0, 1.0, 1.0, 0.0], 0.0), 0.0, "plano não arma")
	_perto(_seq(c, [-1.0, 1.0, 1.0, 0.0], 0.2, 5.0), 0.0, "abaixo de 20 mph não arma")
	# volta sem passar do zero = arma de novo (2 -> 1)
	_seq(c, [-1.0, -0.5, -0.5, -0.8])
	if c.pl_estado != 1 or absf(c.pl_min + 0.8) > 1e-6:
		_falha("voltando sem passar do zero devia rearmar (estado %d, mín %.2f)" % [c.pl_estado, c.pl_min])
	# espera: puxando logo depois de soltar não arma
	_seq(c, [-1.0, 1.0, 1.0, 0.0])
	for i in 10:
		c._preload(DT, 0.0, -1.0, 0.2, 15.0, 0.0, Vector3.UP)
	if c.pl_estado != 0:
		_falha("armou durante a espera")
	for i in 10:
		c._preload(DT, 0.0, -1.0, 0.2, 15.0, 0.0, Vector3.UP)
	if c.pl_estado != 1:
		_falha("não armou depois da espera")
	# no ar depois da graça, armado e puxando: Compressed_suspension_scale
	_seq(c, [-1.0])
	c.grounded = 0
	c._preload(DT, 0.1, -1.0, 0.2, 15.0, 1.0, Vector3.UP)
	_perto(c.pl_solta, 0.0, "no ar o 0x6dc zera depois de soltar")
	_perto(c.pl_grav, 1.0 - 0.1 * 0.15, "no ar puxando: gravidade 1 - 0.1 x 0.15")
	# gravidade volta a 1 quando começa a cair
	c.grounded = 4
	_seq(c, [-1.0, 1.0, 1.0, 0.0])
	c.grounded = 0
	c.pl_espera = 0.0
	c._preload(DT, 0.2, 0.0, 0.0, 15.0, 2.0, Vector3.UP)
	_perto(c.pl_grav, 0.85, "subindo no ar a gravidade fica 0.85")
	c._preload(DT, 0.22, 0.0, 0.0, 15.0, -0.1, Vector3.UP)
	_perto(c.pl_grav, 1.0, "caindo a gravidade volta a 1")
	# no chão sem subida desarma e volta a gravidade
	c.grounded = 4
	_seq(c, [-1.0, 1.0, 1.0, 0.0])
	c.pl_espera = 0.0
	c._preload(DT, 0.0, 0.0, 0.0, 15.0, 0.0, Vector3.UP)
	_perto(c.pl_grav, 1.0, "acabou a subida no chão: gravidade 1")
	# sem piloto: solta (estado zera) mas não empurra nem alivia
	c.piloto_no_carro = false
	_perto(_seq(c, [-1.0, 1.0, 1.0, 0.0]), 1.0, "sem piloto o 0x6dc ainda solta")
	_perto(c.pl_grav, 1.0, "sem piloto a gravidade não muda (0x4e8)")
	c.piloto_no_carro = true
	c._preload_zerar()


func _parte_hud() -> void:
	var h = Hud.new()
	h.passo_preload(0.25, true, 0.0)
	_perto(h.pl_azul, 0.5, "HUD: azul sobe 2/s")
	var cor: Color = h.cor_preload_apagada()
	print("  HUD: apagada no meio %d,%d,%d" % [cor.r8, cor.g8, cor.b8])
	h.passo_preload(0.5, true, 0.0)
	cor = h.cor_preload_apagada()
	if cor.r8 != 64 or cor.g8 != 64 or cor.b8 != 255:
		_falha("HUD: azul cheio devia ser 64,64,255 (XML 0.5,0.5,2.0 x 128), veio %d,%d,%d" % [cor.r8, cor.g8, cor.b8])
	h.passo_preload(1.0, false, 0.0)
	cor = h.cor_preload_apagada()
	if cor.r8 != 38 or cor.b8 != 38:
		_falha("HUD: sem subida devia voltar ao cinza 38 (0.3 x 128), veio %d,%d,%d" % [cor.r8, cor.g8, cor.b8])
	h.passo_preload(0.02, false, 0.73)
	_perto(h.pl_pico, 0.73, "HUD: vermelho pega o 0x6dc")
	h.passo_preload(0.3, false, 0.0)
	h.passo_preload(0.2, false, 0.0)
	_perto(h.pl_pico, 0.73, "HUD: segura (relógio 0.32 s ainda não passou de 0.4)")
	h.passo_preload(0.2, false, 0.0)
	_perto(h.pl_pico, 0.53, "HUD: passou de 0.4 s, desce 1/s")
	if int(h.pl_pico * 10.0) != 5:
		_falha("HUD: 0.53 devia acender 5 blocos")
	h.free()


func _physics_process(dt: float) -> bool:
	if a == null:
		return false
	if t == 0.0:          # o _ready dos carros já rodou (P carregado)
		_parte_xml(unit_car)
		_parte_maquina(unit_car)
		_parte_hud()
		unit_car.queue_free()
		y0 = a.global_position.y
	t += dt
	# b: quando a subida libera (azul) e falta pouco pra borda, o tapa
	if seq < 0 and b.pl_ok and b.global_position.z > lip_z - 3.0:
		seq = 0
	var lean := 0.0
	if seq >= 0 and seq < 5:
		lean = [-1.0, -1.0, 1.0, 1.0, 0.0][seq]
		seq += 1
	b.test_input.lean = lean
	if b.pl_solta > solta_b:
		solta_b = b.pl_solta
		v_solta = b.linear_velocity.length() / 0.44694445
	for i in 2:
		var c = [a, b][i]
		if c.global_position.z > lip_z * 0.5:
			y_max[i] = maxf(y_max[i], c.global_position.y)
	if t < 14.0:
		return false
	var sobe_a: float = y_max[0] - y0
	var sobe_b: float = y_max[1] - y0
	print("  rampa %.0f°: ATV sem PreLoad subiu %.2f m, com o tapa %.2f m (solta %.2f a %.0f mph, massa %.0f kg)" % [
		RAMPA_GRAUS, sobe_a, sobe_b, solta_b, v_solta, b.mass])
	if solta_b < 0.99:
		_falha("o tapa rápido no fim da rampa devia soltar 1.0 (veio %.2f)" % solta_b)
	if v_solta < 20.0:
		_falha("chegou na rampa devagar demais (%.0f mph)" % v_solta)
	if sobe_b < sobe_a + 0.3:
		_falha("com o PreLoad devia pular bem mais alto")
	print("teste_preload: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	return true
