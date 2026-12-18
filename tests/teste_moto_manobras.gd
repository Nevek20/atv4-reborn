extends SceneTree
## Manobras da moto (dez/2026): as mesmas peças do ATV com o grupo Bike
## (docs/engenharia_reversa.md, "Manobras do ATV" e "Moto"):
##  1. tabela: 24 AirTricks do grupo Bike, todas ligadas (os 2 clipes do
##     Bike_Stunts; o Heel_Clicker acha o HEELCLICKER pelo AnimationSet);
##  2. estado da moto no gerente de truques (0x524748): Wheelie só com a de
##     trás, bico > 0.1405 rad e sem empurrar; Endo só com a da frente,
##     empurrando > 0.25 e freando > 0.5; no ar 9, senão 8;
##  3. gerente da moto = o do ATV (0x5246d0): manobra do piloto soma e o
##     giro está ligado (Backflip / Frontflip do grupo Bike);
##  4. o piloto de verdade (BIKE_10): No Hander tira as mãos do guidão e
##     devolve; C++ = GDScript com a manobra na pose;
##  5. a moto caindo de 8 m no RX01: Nac-Nac solto soma e pousa; segurando
##     até o chão o piloto cai (motivo 3).
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_moto_manobras.gd

const Manobras := preload("res://carro/fisica/manobras.gd")
const Anima := preload("res://carro/piloto/manobra_anima.gd")
const Truques := preload("res://pista/truques.gd")
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Terrain := preload("res://pista/terrain.gd")
const DT := 0.02
const MOTO := "BIKE_10"
const ALTURA := 8.0
const CIMA := [1.0, 0.0, 0.0, 0.0]

var falhas := 0
var terrain
var car
var n := 0
var fase := ""
var tr
var eventos: Array = []
var quedas := 0
var motivos: Array = []


func _falha(m: String) -> void:
	falhas += 1
	print("  FALHA: " + m)


func _idx(nome: String) -> int:
	var t: Array = Manobras.tabela_de("Bike")
	for k in t.size():
		if t[k].nome == nome:
			return k
	return -1


func _initialize() -> void:
	_tabela()
	_estados()
	_gerente()
	terrain = Terrain.new()
	root.add_child(terrain)
	var v := {}
	for x in Main.frota_jogo():
		if x.id == MOTO:
			v = x
	car = Car.new()
	Main.configurar(car, v)
	car.terrain = terrain
	root.add_child(car)
	car.caiu.connect(func(mt): quedas += 1; motivos.append(mt))
	car.test_input = {"thr": 0.0, "brk": 0.0, "steer": 0.0, "lean": 0.0}


# ------------------------------------------------------------------ 1. tabela
func _tabela() -> void:
	var t: Array = Manobras.tabela_de("Bike")
	var ligadas := t.filter(func(x): return bool(x.ativa))
	var heel: Dictionary = t[_idx("Heel_Clicker")] if _idx("Heel_Clicker") >= 0 else {}
	print("  Bike: %d manobras, %d ligadas; Heel Clicker %s (%.2f s de clipe)" % [t.size(), ligadas.size(),
		heel.get("clipe", "-"), Anima.dur(String(heel.get("clipe", "")), "Bike")])
	if t.size() != 24 or ligadas.size() != 24:
		_falha("24 AirTricks do grupo Bike, todas com os 2 clipes (tools/piloto.py --so-manobras)")
	if Anima.dur("Heel_Clicker", "Bike") <= 0.0:
		_falha("Heel_Clicker = HEELCLICKER pelo AnimationSet Bike_Stunts")


# ------------------------------------------------------------------ 2. estados
func _estados() -> void:
	var t = Truques.new("Bike")
	# [frente, trás, rodas, ângulo, inclinação, freio] -> estado
	var casos := [
		[[false, true, 1, 0.2, 0.0, 0.0], 0],      # Wheelie
		[[false, true, 1, 0.13, 0.0, 0.0], 8],     # bico baixo
		[[false, true, 1, 0.3, 0.3, 0.0], 8],      # empurrando: sem Wheelie
		[[true, false, 1, 0.0, 0.3, 0.6], 3],      # Endo (sem olhar o ângulo)
		[[true, false, 1, 0.5, 0.2, 0.6], 8],      # sem empurrar
		[[true, false, 1, 0.5, 0.3, 0.4], 8],      # sem frear
		[[false, false, 0, 0.0, 0.0, 0.0], 9],     # no ar
		[[true, true, 2, 0.0, 0.0, 0.0], 8]]
	var ruins := []
	for c in casos:
		var a: Array = c[0]
		var e: int = t.estado_moto(a[0], a[1], a[2], a[3], a[4], a[5])
		if e != int(c[1]):
			ruins.append("%s -> %d (%d)" % [a, e, c[1]])
	print("  estados da moto (0x524748): %d casos, %d errados %s" % [casos.size(), ruins.size(), ruins])
	if not ruins.is_empty():
		_falha("estados 0x524748")
	if Truques.grupo_do({"vehicle_id": MOTO}) != "Bike":
		_falha("a moto usa o grupo Bike do tricks.xml")


# ------------------------------------------------------------------ 3. gerente
func _gerente() -> void:
	var t = Truques.new("Bike")
	t.ligado = true
	var m = Manobras.new("Bike")
	var k := _idx("Nac_Nac")
	m.passo(DT, k, true, true, false)
	t.passo_atv(DT, 0, 0, 9, 20.0, m, Basis(), true)
	var tt := 0.0
	var fech := []
	while m.idx == k and tt < 10.0:
		tt += DT
		m.passo(DT, -1 if tt < float(m.tabela[k].t_ida) else -2, true, true, false)
		t.passo_atv(DT, 0, 0, 9, 20.0, m, Basis(), true)
		var e: Dictionary = t.ler_evento()
		if not e.is_empty() and e.tipo == Truques.TRUQUE:
			fech.append(e)
	print("  gerente da moto: atv %s, giros %s, Nac-Nac %s" % [t.atv, t.giros.keys(), fech])
	if not t.atv or not t.moto or t.giros.size() != 2:
		_falha("gerente da moto = o do ATV com o giro ligado (0x527fa0)")
	if fech.size() != 1 or fech[0].nome != "Nac_Nac" or int(fech[0].pontos) < 500:
		_falha("Nac-Nac da moto soma os pontos do grupo Bike")


# ------------------------------------------------------------------ 4. piloto
func _palmas(pil) -> Array:
	var sk: Skeleton3D = pil.skel
	var alvos: Array = car._alvos_maos_atv()
	var r := []
	for k in 2:
		var b: int = pil._braco_atv[k][2]
		r.append(sk.get_bone_global_pose(b).origin.distance_to(alvos[k]))
	return r


func _piloto() -> bool:
	var pil = car.piloto
	if pil == null or not pil.moto or pil._mid.is_empty() or car.manobra_anim == null:
		print("  (sem o piloto da moto ou as manobras: tools/piloto.py --so-manobras)")
		return false
	var m = car.manobras
	var a = car.manobra_anim
	var alvos: Array = car._alvos_maos_atv()
	var s: PackedFloat32Array = car.piloto_moto
	# sem manobra: onde as palmas ficam (o IK da moto não alcança tudo parado)
	pil.pose_moto(s, alvos)
	var base: Array = _palmas(pil)
	m.comecar(_idx("No_Hander"))
	for i in 50:
		a.passo(DT, m)
	pil.pose_moto(s, alvos, a.pose())
	var no_ar: Array = _palmas(pil)
	m.voltando = true
	for i in 100:
		a.passo(DT, m)
	m.terminar()
	for i in 5:                     # a mão volta em 0.05 s (0x19f5e0)
		a.passo(DT, m)
	pil.pose_moto(s, alvos, a.pose())
	var fim: Array = _palmas(pil)
	print("  No Hander na moto: palmas a %.2f / %.2f m das manoplas segurando, %.4f / %.4f no fim (sem manobra %.4f / %.4f)" % [
		no_ar[0], no_ar[1], fim[0], fim[1], base[0], base[1]])
	if no_ar[0] < 0.2 or no_ar[1] < 0.2 or absf(fim[0] - base[0]) > 0.001 or absf(fim[1] - base[1]) > 0.001:
		_falha("No Hander na moto: mãos fora do guidão segurando e de volta no fim")
	if pil._cpp_moto:
		var sk: Skeleton3D = pil.skel
		var maxd := 0.0
		var st := PackedFloat32Array(s)
		st[0] = 0.3
		st[1] = 0.2
		st[2] = -0.4
		st[3] = 0.6
		for mb in [[0, 1, 0.5, "No_Hander_Into", 0.3, "", 0.0, 0.4, 0.7],
				[1, 2, 0.3, "NacNac_Into", 0.9, "NacNac_Out", 0.2, 0.0, 1.0],
				[2, 0, 0.6, "", 0.0, "Superman_Out", 0.41, 1.0, 0.2],
				[1, 1, 1.0, "Heel_Clicker", 0.7, "", 0.0, 0.0, 0.0]]:
			pil.pose_moto(st, alvos, mb)
			var cc: Array = []
			for b in sk.get_bone_count():
				cc.append([sk.get_bone_pose_position(b), sk.get_bone_pose_rotation(b)])
			pil._cpp_moto = false
			pil.pose_moto(st, alvos, mb)
			pil._cpp_moto = true
			for b in sk.get_bone_count():
				maxd = maxf(maxd, (cc[b][0] - sk.get_bone_pose_position(b)).length())
				var qc: Quaternion = cc[b][1]
				var qg := sk.get_bone_pose_rotation(b)
				maxd = maxf(maxd, minf(Vector4(qc.x - qg.x, qc.y - qg.y, qc.z - qg.z, qc.w - qg.w).length(),
					Vector4(qc.x + qg.x, qc.y + qg.y, qc.z + qg.z, qc.w + qg.w).length()))
		print("  C++ x GDScript com a manobra na moto: maior diferença %.7f" % maxd)
		if maxd > 1e-5:
			_falha("pose da manobra da moto em C++ diferente do GDScript")
	else:
		print("  (sem o C++: só o GDScript)")
	m.zerar()
	a.abortar()
	return true


# ------------------------------------------------------------------ 5. caindo
func _soltar() -> void:
	var p: Vector2 = Main.SPAWN_XZ
	var h: float = terrain.height_at(p.x, p.y) + ALTURA
	car.reset_to(Vector3(p.x, h, p.y), deg_to_rad(Main.SPAWN_YAW))
	car.steer = 0.0
	tr = Truques.new(Truques.grupo_do(car))
	tr.ligado = true
	eventos = []
	quedas = 0
	motivos = []
	n = 0


func _fim() -> void:
	print("teste_moto_manobras: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	quit(1 if falhas else 0)


func _physics_process(_dt: float) -> bool:
	if car == null or not car.is_inside_tree():
		return false
	n += 1
	if fase == "":
		if n < 5:
			return false
		if not _piloto():
			_fim()
			return true
		_soltar()
		fase = "solta"
		return false
	tr.passo(DT, car)
	var e: Dictionary = tr.ler_evento()
	if not e.is_empty():
		eventos.append(e)
	var nac := {"thr": 0.0, "brk": 0.0, "steer": 0.0, "tri": true, "dirs": CIMA}
	var nada := {"thr": 0.0, "brk": 0.0, "steer": 0.0}
	if fase == "solta":
		car.test_input = nac if n >= 10 and n < 15 else nada
		if n == 150:
			var f := eventos.filter(func(x): return x.tipo == Truques.TRUQUE and x.nome == "Nac_Nac")
			print("  moto caindo de %.0f m, Nac-Nac solto: %s, quedas %d, piloto %s" % [ALTURA, f, quedas, car.piloto_no_carro])
			if f.is_empty() or quedas != 0 or not car.piloto_no_carro:
				_falha("Nac-Nac no ar soma e a moto pousa sem cair")
			_soltar()
			fase = "segura"
	elif fase == "segura":
		car.test_input = nac if n >= 10 else nada
		if n == 150:
			var perdeu := eventos.filter(func(x): return x.tipo == Truques.PERDEU)
			print("  segurando até o chão: quedas %d (motivos %s), piloto %s, perdeu %s" % [quedas, motivos,
				car.piloto_no_carro, perdeu])
			if quedas != 1 or motivos != [3] or car.piloto_no_carro or perdeu.is_empty():
				_falha("segurando até o chão o piloto da moto cai (motivo 3) e o combo se perde")
			_fim()
			return true
	return false
