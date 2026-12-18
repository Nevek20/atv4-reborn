extends SceneTree
## Animação da manobra no piloto do ATV (carro/piloto/manobra_anima.gd, piloto.gd e
## PilotoCpp.pose_atv) contra o nó do jogo (0x191de8, docs "Manobras do
## ATV"):
##  1. fases e tempos do Nac-Nac: entra até TrickFrame (0.8 s a 1.5 x =
##     0.533 s), segura indo e voltando, soltou: 0.1 s cruzando pra saída,
##     NacNac_Out até o fim - BlendFrame a 1.25 x, os últimos 4 quadros
##     mesclando 0.26 s pra pilotagem;
##  2. máscara do IK pelos eventos IK_Control: No Hander solta as 2 mãos em
##     0.08 s do clipe e pega de volta tocando ao contrário; Point Back solta
##     só a esquerda; cada mão leva 0.05 s;
##  3. o piloto de verdade (ATV_10): segurando o No Hander as palmas saem
##     das manoplas; acabou, voltam (IK);
##  4. C++ = GDScript com a manobra na pose.
## Uso: godot --headless --path . -s res://tests/teste_manobra_anima.gd

const Anima := preload("res://carro/piloto/manobra_anima.gd")
const Manobras := preload("res://carro/fisica/manobras.gd")
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Terrain := preload("res://pista/terrain.gd")
const DT := 0.02

var falhas := 0
var terrain
var car
var passo := 0


func _falha(m: String) -> void:
	falhas += 1
	print("  FALHA: " + m)


func _idx(nome: String) -> int:
	var t: Array = Manobras.tabela_de("ATV")
	for k in t.size():
		if t[k].nome == nome:
			return k
	return -1


func _initialize() -> void:
	_fases()
	_mascara()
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


## roda o nó até sair da fase (ou até t_max); devolve o tempo
func _ate(a, m, cond: Callable, t_max := 5.0) -> float:
	var t := 0.0
	while not cond.call() and t < t_max:
		a.passo(DT, m)
		t += DT
	return t


# ------------------------------------------------------------------ 1. fases
func _fases() -> void:
	var m = Manobras.new("ATV")
	var a = Anima.new()
	var k := _idx("Nac_Nac")
	m.comecar(k)
	a.passo(DT, m)
	if a.est != 1 or a.mix.a != Anima.PILOTAGEM or a.mix.b != Anima.PRINCIPAL:
		_falha("começo: fase 1, pilotagem -> principal")
	var t_in := DT + _ate(a, m, func(): return a.est != 1)
	var t_mix: float = 0.0
	print("  Nac-Nac: entra em %.2f s (0.8 / 1.5 = 0.53), fase %d" % [t_in, a.est])
	if absf(t_in - 0.8 / 1.5) > DT + 1e-6 or a.est != 3:
		_falha("entra até o TrickFrame e segura (fase 3)")
	# segurando 1 s: vai e volta entre o LoopFrame e o fim (0.8..1.0 s)
	var fases := {}
	var t_min := 9.0
	var t_max := 0.0
	for i in 50:
		a.passo(DT, m)
		fases[a.est] = true
		t_min = minf(t_min, float(a.trilhas[0].t))
		t_max = maxf(t_max, float(a.trilhas[0].t))
	print("  segurando 1 s: fases %s, principal entre %.2f e %.2f s" % [fases.keys(), t_min, t_max])
	if not fases.has(2) or not fases.has(3) or t_min < 0.8 - 1e-4 or t_max > 1.0 + 1e-4:
		_falha("segurando: vai e volta entre o LoopFrame e o fim do clipe")
	# soltou
	m.voltando = true
	a.passo(DT, m)
	if a.est != 4 or a.mix.a != Anima.PRINCIPAL or a.mix.b != Anima.SAIDA:
		_falha("soltou: fase 4, principal -> saída")
	var t4 := DT + _ate(a, m, func(): return a.est != 4)
	var t5 := _ate(a, m, func(): return a.est != 5)
	var t6 := _ate(a, m, func(): return a.est != 6)
	var e5 := (0.666667 - 4 * 0.04) / 1.25
	print("  soltou: cruza %.2f s (0.1), saída %.2f s (%.2f), mescla %.2f s (0.26), fase %d" % [t4, t5, e5, t6, a.est])
	# a mescla de 0.1 s pode acabar antes: o vai e volta do principal segue
	# tocando com o aviso dele (trilha com buffer duplo, 0x22f3e8) e, se
	# chega no fim no meio da mescla, avança a fase (o jogo é assim)
	if t4 > 0.1 + DT + 1e-6 or absf(t5 - e5) > DT + 1e-6 or absf(t6 - 0.26) > DT + 1e-6 or a.est != 0:
		_falha("tempos da volta (0x191738, 0x1918d8, 0x191a48 / 0x191c30)")
	if not a.pose().is_empty():
		_falha("acabou: pose só da pilotagem")
	_solta_qualquer_hora()


## soltando em qualquer quadro do vai e volta, de todas as manobras: a saída
## (fase 5) e a mescla pra pilotagem (fase 6) rodam inteiras e a principal
## para (0x19bb00 só avalia o que a mistura usa). Antes o aviso atrasado do
## vai e volta pulava a fase e o piloto voltava num quadro
func _solta_qualquer_hora() -> void:
	var tab: Array = Manobras.tabela_de("ATV")
	var casos := 0
	var ruins := []
	for k in tab.size():
		var tr: Dictionary = tab[k]
		if int(tr.segura) == 0:
			continue
		var bf := int(tr.q_mistura) * Anima.QUADRO
		var s := String(tr.saida)
		var e5: float
		if int(tr.reverso) == 1:
			e5 = (int(tr.q_volta) - int(tr.q_mistura)) * Anima.QUADRO / float(tr.vel_volta)
		else:
			e5 = (Anima.dur(s) - bf - int(tr.q_volta) * Anima.QUADRO) / float(tr.vel_volta)
		e5 = maxf(e5, 0.0)
		for i in 40:
			var m = Manobras.new("ATV")
			var a = Anima.new()
			m.comecar(k)
			a.passo(DT, m)
			_ate(a, m, func(): return a.est == 3 or a.est == 2, 3.0)
			if a.est != 3 and a.est != 2:
				break
			for j in i:
				a.passo(DT, m)
			m.voltando = true
			_ate(a, m, func(): return a.est != 2 and a.est != 3 and a.est != 4, 1.0)
			var tp := float(a.trilhas[0].t)
			var t5 := _ate(a, m, func(): return a.est != 5)
			var t6 := _ate(a, m, func(): return a.est != 6)
			casos += 1
			if absf(t5 - e5) > DT + 1e-6 or absf(t6 - (bf + Anima.MISTURA)) > DT + 1e-6 \
					or a.est != 0 or float(a.trilhas[0].t) != tp:
				ruins.append("%s +%d: saída %.2f (%.2f), mescla %.2f (%.2f)" % [tr.nome, i, t5, e5, t6, bf + Anima.MISTURA])
	print("  soltando em qualquer quadro: %d casos, %d cortados" % [casos, ruins.size()])
	for r in ruins.slice(0, 5):
		print("    " + r)
	if casos == 0 or not ruins.is_empty():
		_falha("soltou: saída e mescla inteiras, principal parada (0x19bb00)")


# ------------------------------------------------------------------ 2. máscara
func _mascara() -> void:
	# códigos do 0x1a13e8
	var c := [Anima.codigo_ik(0xf, 5), Anima.codigo_ik(0xc, 5, 1), Anima.codigo_ik(0xf, 3),
		Anima.codigo_ik(0xf, 1), Anima.codigo_ik(0xf, 11), Anima.codigo_ik(0, 12)]
	if c != [0xc, 0xf, 0xe, 0xd, 0x3, 0xf]:
		_falha("códigos do IK_Control: %s" % [c])
	# No Hander: solta as 2 mãos e pega de volta
	var m = Manobras.new("ATV")
	var a = Anima.new()
	m.comecar(_idx("No_Hander"))
	var ik_min := [1.0, 1.0]
	var t_solta := -1.0
	var t := 0.0
	for i in 60:
		a.passo(DT, m)
		t += DT
		ik_min = [minf(ik_min[0], a.ik[0]), minf(ik_min[1], a.ik[1])]
		if t_solta < 0.0 and a.ik[0] <= 0.0 and a.ik[1] <= 0.0:
			t_solta = t
	m.voltando = true
	var volta := -1.0
	t = 0.0
	for i in 100:
		a.passo(DT, m)
		t += DT
		if volta < 0.0 and a.ik[0] >= 1.0 and a.ik[1] >= 1.0:
			volta = t
	print("  No Hander: mãos soltas em %.2f s (0.08 / 1.25 + 0.05 = 0.11), de volta %.2f s depois de soltar" % [t_solta, volta])
	if ik_min != [0.0, 0.0] or absf(t_solta - (0.08 / 1.25 + 0.05)) > 2 * DT or volta < 0.0:
		_falha("No Hander solta as 2 mãos e pega de volta")
	# Point Back: só a esquerda
	m = Manobras.new("ATV")
	a = Anima.new()
	m.comecar(_idx("Point_Back"))
	for i in 30:
		a.passo(DT, m)
	print("  Point Back: IK direita %.2f, esquerda %.2f" % [a.ik[0], a.ik[1]])
	if a.ik[0] < 1.0 or a.ik[1] > 0.0:
		_falha("Point Back solta só a mão esquerda")


# ------------------------------------------------------------------ 3 e 4. piloto
func _palmas(pil) -> Array:
	var sk: Skeleton3D = pil.skel
	var alvos: Array = car._alvos_maos_atv()
	var r := []
	for k in 2:
		var b: int = pil._braco_atv[k][2]
		r.append(sk.get_bone_global_pose(b).origin.distance_to(alvos[k]))
	return r


func _physics_process(_dt: float) -> bool:
	if car == null or not car.is_inside_tree():
		return false
	passo += 1
	if passo < 3:
		return false
	var pil = car.piloto
	if pil == null or not pil.atv or pil._mid.is_empty():
		print("  (sem o piloto ou as manobras: tools/piloto.py --so-manobras)")
		print("teste_manobra_anima: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
		quit(1 if falhas else 0)
		return true
	var m = car.manobras
	var a = car.manobra_anim
	var alvos: Array = car._alvos_maos_atv()
	m.comecar(_idx("No_Hander"))
	for i in 50:
		a.passo(DT, m)
	pil.pose_atv(0.0, 0.0, 0.0, 0.0, 0.0, alvos, a.pose())
	var no_ar: Array = _palmas(pil)
	m.voltando = true
	for i in 100:
		a.passo(DT, m)
	m.terminar()
	a.passo(DT, m)
	pil.pose_atv(0.0, 0.0, 0.0, 0.0, 0.0, alvos, a.pose())
	var fim: Array = _palmas(pil)
	print("  No Hander no piloto: palmas a %.2f / %.2f m das manoplas segurando, %.4f / %.4f no fim" % [
		no_ar[0], no_ar[1], fim[0], fim[1]])
	if no_ar[0] < 0.2 or no_ar[1] < 0.2 or fim[0] > 0.002 or fim[1] > 0.002:
		_falha("No Hander: mãos fora do guidão segurando e de volta no fim")
	# C++ = GDScript
	if pil._cpp_atv:
		var sk: Skeleton3D = pil.skel
		var maxd := 0.0
		for st in [[0, 1, 0.5, "No_Hander_Into", 0.3, "", 0.0, 0.4, 0.7],
				[1, 2, 0.3, "NacNac_Into", 0.9, "NacNac_Out", 0.2, 0.0, 1.0],
				[2, 0, 0.6, "", 0.0, "Superman_Out", 0.41, 1.0, 0.2],
				[1, 1, 1.0, "Carothers_Varial", 1.37, "", 0.0, 0.0, 0.0]]:
			pil.pose_atv(0.3, 0.1, -0.4, 0.5, 0.6, alvos, st)
			var cc: Array = []
			for b in sk.get_bone_count():
				cc.append([sk.get_bone_pose_position(b), sk.get_bone_pose_rotation(b)])
			pil._cpp_atv = false
			pil.pose_atv(0.3, 0.1, -0.4, 0.5, 0.6, alvos, st)
			pil._cpp_atv = true
			for b in sk.get_bone_count():
				maxd = maxf(maxd, (cc[b][0] - sk.get_bone_pose_position(b)).length())
				var qc: Quaternion = cc[b][1]
				var qg := sk.get_bone_pose_rotation(b)
				maxd = maxf(maxd, minf(Vector4(qc.x - qg.x, qc.y - qg.y, qc.z - qg.z, qc.w - qg.w).length(),
					Vector4(qc.x + qg.x, qc.y + qg.y, qc.z + qg.z, qc.w + qg.w).length()))
		print("  C++ x GDScript com a manobra: maior diferença %.7f" % maxd)
		if maxd > 1e-5:
			_falha("pose da manobra em C++ diferente do GDScript")
	else:
		print("  (sem o C++: só o GDScript)")
	print("teste_manobra_anima: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	quit(1 if falhas else 0)
	return true
