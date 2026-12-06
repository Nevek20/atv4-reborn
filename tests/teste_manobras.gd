extends SceneTree
## Manobras do ATV (carro/fisica/manobras.gd + pista/truques.gd) contra as contas do
## exe (docs/engenharia_reversa.md, "Manobras do ATV"):
##  1. tabela (0x1a2b20 / 0x1a2d70): 24 AirTricks ligadas, ControlCombo,
##     mínimos do desgaste e os tempos de ida e de volta (ReverseOut 1 = o
##     clipe de ida ao contrário; senão o resto do clipe de saída);
##  2. desgaste (0x1a3018 / 0x1a3090): 0.8^n de 10 em 10 (segurar de 5 em
##     5), nunca abaixo de 0.1 x os pontos;
##  3. leitor de botões (0x396f00): arma no ar sem botão, junta botão +
##     direção (diagonal pelas médias), 0.4 s de janela, segura, solta,
##     pousando pede a volta;
##  4. controlador (0x1ab580): ida, segurando, volta, fim avisa o gerente;
##     outra só entra voltando (e espera na fila); pousar fora do SafeFrame
##     derruba (0x158a18);
##  5. pontos (0x522738): ScorePoints + int(HoldPoints x segurando), X2 com
##     2 diferentes, a mesma no combo e na corrida seguinte com desgaste;
##  6. giro (0x521470 / 0x521828): 198° pra trás = Backflip 1750, -324° pra
##     frente = Frontflip 2500, 1 só flip pra frente por pulo;
##  7. estados de chão do ATV (0x524318) e o Wheelie somando 150/s;
##  8. piloto caiu: o combo se perde e o gerente para 5 s;
##  9. o ATV de verdade (física) caindo de 8 m no RX01: Nac-Nac solto no ar
##     termina e soma; segurando até o chão o piloto cai.
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_manobras.gd

const Manobras := preload("res://carro/fisica/manobras.gd")
const Truques := preload("res://pista/truques.gd")
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Terrain := preload("res://pista/terrain.gd")
const DT := 0.02
const NADA := [0.0, 0.0, 0.0, 0.0]
const CIMA := [1.0, 0.0, 0.0, 0.0]
const ESQ := [0.0, 0.0, 1.0, 0.0]

var falhas := 0
var terrain
var car
var tr
var fase := ""
var n := 0
var eventos: Array = []
var quedas := 0


func _falha(m: String) -> void:
	falhas += 1
	print("FALHA: ", m)


func _perto(a: float, b: float, tol: float, o_que: String) -> void:
	if absf(a - b) > tol:
		_falha("%s: %.5f (esperado %.5f)" % [o_que, a, b])


func _initialize() -> void:
	_tabela()
	_desgaste()
	_leitor()
	_controlador()
	_pontos()
	_giro()
	_chao_atv()
	_queda()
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
	car.caiu.connect(func(_m): quedas += 1)


func _idx(nome: String) -> int:
	var t: Array = Manobras.tabela_de("ATV")
	for k in t.size():
		if t[k].nome == nome:
			return k
	return -1


# ------------------------------------------------------------------ 1. tabela
func _tabela() -> void:
	var t: Array = Manobras.tabela_de("ATV")
	var ativas := t.filter(func(x): return x.ativa).size()
	print("  tabela: %d manobras, %d ligadas" % [t.size(), ativas])
	if t.size() != 24 or ativas != 24:
		_falha("24 manobras ligadas no ATV")
		return
	var b: Dictionary = t[_idx("BarHop_Starfish")]
	if int(b.combo) != 0x42 or int(b.score) != 1000 or int(b.hold) != 300 \
			or int(b.min_score) != 100 or int(b.min_hold) != 30 or int(b.segura) != 1:
		_falha("BarHop: combo %x, %d/%d, mínimos %d/%d" % [b.combo, b.score, b.hold, b.min_score, b.min_hold])
	_perto(b.t_ida, 20 * 0.04 / 1.3, 1e-5, "BarHop ida")
	_perto(b.t_volta, 20 * 0.04 / 1.25, 1e-5, "BarHop volta (ReverseOut 1)")
	var nn: Dictionary = t[_idx("Nac_Nac")]
	if int(nn.combo) != 0x12:
		_falha("Nac-Nac = TriangleHeld + StickUp")
	_perto(nn.t_ida, 20 * 0.04 / 1.5, 1e-5, "Nac-Nac ida")
	_perto(nn.t_volta, 0.666667 / 1.25, 1e-4, "Nac-Nac volta (resto do NacNac_Out)")
	var hc: Dictionary = t[_idx("Heel_Clicker")]
	_perto(hc.t_volta, 1.0 - 23 * 0.04, 1e-4, "Heel Clicker volta")
	if int(hc.segura) != 0:
		_falha("Heel Clicker não é de segurar (HoldTrick 0)")
	var ia: Dictionary = t[_idx("Indian_Air")]
	_perto(ia.t_volta, 0.833333, 1e-4, "Indian Air volta (Indian_Air_Out inteiro)")
	if int(t[_idx("Three60_Body_Varial")].combo) != 0x16 or int(t[_idx("Point_Back")].combo) != 0x52:
		_falha("combinações de 2 botões / diagonal")


# ------------------------------------------------------------------ 2. desgaste
func _desgaste() -> void:
	var b: Dictionary = Manobras.tabela_de("ATV")[_idx("BarHop_Starfish")]
	var p := []
	for k in [0, 1, 2, 3, 10, 11]:
		p.append(Manobras.pontos(b, k))
	var h := [Manobras.pontos_hold(b, 1), Manobras.pontos_hold(b, 3), Manobras.pontos_hold(b, 30)]
	print("  desgaste BarHop: %s, segurar %s" % [p, h])
	if p != [1000, 800, 640, 510, 110, 100] or h != [240, 155, 30]:
		_falha("desgaste 0.8^n (10 em 10, mínimo 100; segurar 5 em 5, mínimo 30)")


# ------------------------------------------------------------------ 3. leitor
func _leitor() -> void:
	var m = Manobras.new("ATV")
	var r := []
	r.append(m.ler(DT, true, Manobras.TRI, PackedFloat32Array(ESQ)))   # apertado desde o chão: não arma
	r.append(m.ler(DT, true, 0, PackedFloat32Array(NADA)))             # soltou: armado
	r.append(m.ler(DT, true, Manobras.TRI, PackedFloat32Array(ESQ)))   # apertou: começa a juntar
	r.append(m.ler(DT, true, Manobras.TRI, PackedFloat32Array(ESQ)))   # achou
	r.append(m.ler(DT, true, Manobras.TRI, PackedFloat32Array(NADA)))  # segurando
	r.append(m.ler(DT, true, 0, PackedFloat32Array(NADA)))             # soltou
	var esp := [-1, -1, -1, _idx("BarHop_Starfish"), -1, -2]
	print("  leitor (Triangle + esquerda): %s" % [r])
	if r != esp:
		_falha("leitor: %s (esperado %s)" % [r, esp])
	# diagonal pelas médias: cima 1.0 e esquerda 0.7 = StickUpLeft (Point Back)
	m = Manobras.new("ATV")
	m.ler(DT, true, 0, PackedFloat32Array(NADA))
	m.ler(DT, true, Manobras.TRI, PackedFloat32Array(NADA))
	var d: int = m.ler(DT, true, Manobras.TRI, PackedFloat32Array([1.0, 0.0, 0.7, 0.0]))
	if d != _idx("Point_Back"):
		_falha("diagonal (médias 1.0 e 0.7) = Point Back: %d" % d)
	# os dois botões + cima = 360 Body Varial
	m = Manobras.new("ATV")
	m.ler(DT, true, 0, PackedFloat32Array(NADA))
	m.ler(DT, true, Manobras.TRI | Manobras.CIR, PackedFloat32Array(CIMA))
	d = m.ler(DT, true, Manobras.TRI | Manobras.CIR, PackedFloat32Array(CIMA))
	if d != _idx("Three60_Body_Varial"):
		_falha("Triangle + Circle + cima = 360 Body Varial: %d" % d)
	# janela: botão sem direção por mais de 0.4 s volta pro 0 e só rearma soltando
	m = Manobras.new("ATV")
	m.ler(DT, true, 0, PackedFloat32Array(NADA))
	for i in 25:
		m.ler(DT, true, Manobras.CIR, PackedFloat32Array(NADA))
	var depois: int = m.ler(DT, true, Manobras.CIR, PackedFloat32Array(ESQ))
	if m.est != 0 or depois != -1:
		_falha("janela de 0.4 s: estado %d, pedido %d" % [m.est, depois])
	# pousando no meio: pede a volta
	m = Manobras.new("ATV")
	m.ler(DT, true, 0, PackedFloat32Array(NADA))
	m.ler(DT, true, Manobras.TRI, PackedFloat32Array(CIMA))
	m.ler(DT, true, Manobras.TRI, PackedFloat32Array(CIMA))
	if m.ler(DT, false, Manobras.TRI, PackedFloat32Array(CIMA)) != -2:
		_falha("pousando com a manobra: SOLTA")


# ------------------------------------------------------------------ 4. controlador
func _controlador() -> void:
	var m = Manobras.new("ATV")
	var b := _idx("BarHop_Starfish")
	var tb: Dictionary = m.tabela[b]
	m.passo(DT, b, true, true, false)
	if m.idx != b:
		_falha("pedido no ar começa a manobra")
	var q := 1
	var seg := -1
	while q < 100:              # segura 2 s
		m.passo(DT, -1, true, true, false)
		q += 1
		if seg < 0 and m.segurando():
			seg = q
	# 0x1ab868: segura quando o tempo passa da ida (0.6154 s)
	_perto(seg * DT, ceil(tb.t_ida / DT + 1e-6) * DT, DT + 1e-6, "começa a segurar")
	# outra no meio: não entra
	m.passo(DT, _idx("Nac_Nac"), true, true, false)
	if m.idx != b or not m.fila.is_empty():
		_falha("com manobra indo não entra outra")
	m.passo(DT, -2, true, true, false)
	if not m.voltando:
		_falha("soltou: voltando")
	# voltando: a próxima entra na fila e começa quando a 1ª acaba
	m.passo(DT, _idx("Nac_Nac"), true, true, false)
	var fim := 0
	var seguro_em := -1.0
	for i in 60:
		var era: int = m.idx
		if seguro_em < 0.0 and m.seguro() and era == b:
			seguro_em = m.t_volta
		m.passo(DT, -1, true, true, false)
		if era == b and m.idx != b:
			fim = i + 1
			break
	print("  BarHop: segura em %.2f s, volta seguro em %.2f s (%.2f - 5 x 0.04), fim %d quadros depois de soltar, depois %d" % [
		seg * DT, seguro_em, tb.t_volta, fim, m.idx])
	# a fila anda antes do relógio (0x1ab580): a da fila começa no quadro seguinte
	var avisou: bool = m.terminou
	m.passo(DT, -1, true, true, false)
	if not avisou or m.idx != _idx("Nac_Nac"):
		_falha("fim avisa o gerente e a da fila começa no quadro seguinte (%s, %d)" % [avisou, m.idx])
	_perto(seguro_em, tb.t_volta - 5 * 0.04, DT + 1e-6, "SafeFrame do BarHop")
	# pousou no meio da ida: cai
	m = Manobras.new("ATV")
	m.passo(DT, b, true, true, false)
	for i in 10:
		m.passo(DT, -1, true, true, false)
	if not m.passo(DT, -2, false, true, false):
		_falha("pousou no meio: queda")
	# batida do casco no ar limpa a fila
	m = Manobras.new("ATV")
	m.passo(DT, b, true, true, true)
	if m.idx != -1:
		_falha("batida no quadro não deixa começar")


# ------------------------------------------------------------------ 5. pontos
## roda a manobra k (segura s_seg segundos) no ar e pousa até bancar
func _manobra(t, m, k: int, s_seg: float) -> Array:
	var evs := []
	m.passo(DT, k, true, true, false)
	t.passo_atv(DT, 0, 0, 9, 20.0, m, Basis(), true)
	var tt := 0.0
	while m.idx == k and tt < 10.0:
		tt += DT
		var ped := -1 if tt < float(m.tabela[k].t_ida) + s_seg else -2
		m.passo(DT, ped, true, true, false)
		t.passo_atv(DT, 0, 0, 9, 20.0, m, Basis(), true)
		var e: Dictionary = t.ler_evento()
		if not e.is_empty():
			evs.append(e)
	return evs


func _pousa(t, m, s := 1.5) -> Array:
	var evs := []
	for i in int(s / DT):
		m.passo(DT, -1, false, true, false)
		t.passo_atv(DT, 4, 0, 8, 20.0, m, Basis(), true)
		var e: Dictionary = t.ler_evento()
		if not e.is_empty():
			evs.append(e)
	return evs


func _pontos() -> void:
	var t = Truques.new("ATV")
	t.ligado = true
	var m = Manobras.new("ATV")
	var b := _idx("BarHop_Starfish")
	var evs := _manobra(t, m, b, 1.0)
	var fech := evs.filter(func(x): return x.tipo == Truques.TRUQUE)
	var seg: float = t.tr_hold if not fech.is_empty() else 0.0
	print("  BarHop segurando ~1 s: %s" % [fech])
	# segurou de quando passou da ida até soltar (o tempo do gerente)
	if fech.size() != 1 or fech[0].nome != "BarHop_Starfish" or int(fech[0].mult) != 1:
		_falha("BarHop fecha 1 vez (tipo 1)")
	elif int(fech[0].pontos) < 1000 + 280 or int(fech[0].pontos) > 1000 + 310:
		_falha("BarHop = 1000 + int(300 x ~1 s): %d" % fech[0].pontos)
	var p1: int = t.combo
	var bk := _pousa(t, m).filter(func(x): return x.tipo == Truques.BANCOU)
	if bk.is_empty() or t.total != p1:
		_falha("banca no chão: total %d (combo %d)" % [t.total, p1])
	# 2º combo: a mesma (bancada 1 vez na corrida) vale 800 + 240/s; mais uma
	# diferente no mesmo combo = X2
	var antes: int = t.total
	_manobra(t, m, b, 0.0)
	var c1: int = t.combo
	m.passo(DT, -1, true, true, false)
	_manobra(t, m, _idx("Nac_Nac"), 0.0)
	var c2: int = t.combo - c1
	var mult: int = t.mult
	_pousa(t, m)
	print("  2º combo: BarHop desgastado %d + Nac-Nac %d, X%d, total %d" % [c1, c2, mult, t.total - antes])
	if c1 < 800 or c1 > 800 + 240 * 2 * DT + 1 or c2 < 500 or c2 > 500 + 200 * 2 * DT + 1:
		_falha("desgaste na corrida (800) e Nac-Nac (500): %d, %d" % [c1, c2])
	if mult != 2 or t.total - antes != (c1 + c2) * 2:
		_falha("2 diferentes = X2")
	# a mesma 2 vezes no combo: a 2ª com o desgaste de 1 no combo + 1 na corrida
	t.zerar()
	t.ligado = true
	_manobra(t, m, b, 0.0)
	var a: int = t.combo
	_manobra(t, m, b, 0.0)
	print("  a mesma 2 vezes: %d e %d (X%d)" % [a, t.combo - a, t.mult])
	if a < 1000 or t.combo - a < 800 or t.combo - a > 800 + 240 * 2 * DT + 1 or t.mult != 1:
		_falha("a mesma no combo: 2ª desgastada e sem multiplicador")


# ------------------------------------------------------------------ 6. giro
func _girando(t, graus: float, passo: float) -> Array:
	var evs := []
	var y := Vector3.UP
	var z := Vector3.BACK
	var b := Basis(Vector3.RIGHT, y, z)
	t.passo_atv(DT, 0, 0, 9, 20.0, null, b, true)          # decolou
	var feito := 0.0
	var dd := deg_to_rad(passo)
	while absf(feito) < absf(graus):
		var s := signf(graus)
		var ny := y * cos(dd) - z * sin(dd) * s
		var nz := z * cos(dd) + y * sin(dd) * s
		y = ny.normalized()
		z = nz.normalized()
		feito += passo * s
		b = Basis(y.cross(z), y, z)
		t.passo_atv(DT, 0, 0, 9, 20.0, null, b, true)
		var e: Dictionary = t.ler_evento()
		if not e.is_empty():
			evs.append(e)
	t.passo_atv(DT, 0, 0, 9, 20.0, null, b, true)
	var e2: Dictionary = t.ler_evento()
	if not e2.is_empty():
		evs.append(e2)
	return evs


func _giro() -> void:
	var t = Truques.new("ATV")
	t.ligado = true
	# bico subindo (frente indo pra cima de antes) = pra trás
	var evs := _girando(t, 200.0, 4.0)
	var g := evs.filter(func(x): return x.tipo == Truques.GIRO)
	print("  giro 200° pra trás: %s (ângulos %.0f° / %.0f°)" % [g, rad_to_deg(t.giro_a), rad_to_deg(t.giro_b)])
	if g.size() != 1 or g[0].nome != "Backward_Flip" or int(g[0].pontos) != 1750:
		_falha("Backflip 1750 passando de 198°")
	t = Truques.new("ATV")
	t.ligado = true
	evs = _girando(t, -300.0, 4.0)
	if not evs.filter(func(x): return x.tipo == Truques.GIRO).is_empty():
		_falha("300° pra frente ainda não é Frontflip (324°)")
	t = Truques.new("ATV")
	t.ligado = true
	evs = _girando(t, -700.0, 4.0)
	g = evs.filter(func(x): return x.tipo == Truques.GIRO)
	print("  giro 700° pra frente: %s" % [g])
	if g.size() != 1 or g[0].nome != "Forward_Flip" or int(g[0].pontos) != 2500:
		_falha("Frontflip 2500 passando de 324°, um só por pulo (trava até 342° pra trás)")
	t = Truques.new("ATV")
	t.ligado = true
	evs = _girando(t, 560.0, 4.0)
	g = evs.filter(func(x): return x.tipo == Truques.GIRO)
	print("  giro 560° pra trás: %d Backflips, combo %d X%d" % [g.size(), t.combo, t.mult])
	if g.size() != 2 or t.combo != 3500 or t.mult != 1:
		_falha("2 Backflips (destrava em 342°, o 2º passa de 198° de novo)")


# ------------------------------------------------------------------ 7. chão
func _chao_atv() -> void:
	var t = Truques.new("ATV")
	var casos := [
		[[false, true, false, true], 4, 0.3, 0.0, false, 0],    # Wheelie
		[[false, true, false, true], 4, 0.1, 0.0, false, 8],    # bico baixo
		[[true, false, true, false], 2, 0.3, 0.6, false, 3],    # Endo
		[[true, false, true, false], 2, 0.3, 0.4, false, 8],    # sem freio
		[[true, true, false, false], 2, 0.0, 0.0, true, 1],     # Bicycle esquerda
		[[false, false, true, true], 2, 0.0, 0.0, true, 2],     # Bicycle direita
		[[true, true, false, false], 2, 0.0, 0.0, false, 8],    # sem o Bicycling
		[[false, false, false, false], 0, 0.0, 0.0, false, 9],
		[[true, false, false, false], 1, 0.0, 0.0, false, 10],
	]
	var r := []
	for c in casos:
		t.bici_seg = false
		r.append(t.estado_atv(c[0], c[1], c[2], c[3], c[4], 1.0))
	print("  estados do ATV: %s" % [r])
	if r != casos.map(func(c): return c[5]):
		_falha("estados 0x524318")
	# Wheelie: 150 por segundo, sem crescer
	t.ligado = true
	for i in 51:
		t.passo_atv(DT, 2, 0, 0, 10.0, null, Basis(), true)
	var ev: Dictionary = t.ler_evento()
	_perto(t.pts, 150.0 * 50 * DT, 0.01, "Wheelie 1 s")
	if ev.get("nome", "") != "Wheelie":
		_falha("Wheelie aparece no HUD")


# ------------------------------------------------------------------ 8. queda
func _queda() -> void:
	var t = Truques.new("ATV")
	t.ligado = true
	var m = Manobras.new("ATV")
	_manobra(t, m, _idx("Nac_Nac"), 0.0)
	var c: int = t.combo
	t.passo_atv(DT, 4, 0, 8, 20.0, m, Basis(), false)
	var e: Dictionary = t.ler_evento()
	if e.get("tipo", -1) != Truques.PERDEU or int(e.pontos) != c or t.combo_ativo:
		_falha("piloto caiu: perde o combo (%s)" % [e])
	# 5 s parado: uma manobra nesse tempo não conta
	_manobra(t, m, _idx("Nac_Nac"), 0.0)
	if t.combo != 0:
		_falha("parado 5 s depois de perder")
	for i in 260:
		t.passo_atv(DT, 4, 0, 8, 20.0, m, Basis(), true)
	_manobra(t, m, _idx("Nac_Nac"), 0.0)
	print("  queda: perdeu %d, parado 5 s, depois combo %d" % [c, t.combo])
	if t.combo != c:
		_falha("depois dos 5 s volta a contar")


# ------------------------------------------------------------------ 9. ATV de verdade
## 8 m: pousa reto a 12.5 m/s em 4 passos, sem queda. De 12 m o batente
## corta 16 m/s num passo e o 0x201f30 derruba (pouso perdendo > 15)
const ALTURA := 8.0


func _soltar(altura: float) -> void:
	var p: Vector2 = Main.SPAWN_XZ
	var h: float = terrain.height_at(p.x, p.y) + altura
	car.reset_to(Vector3(p.x, h, p.y), deg_to_rad(Main.SPAWN_YAW))
	car.steer = 0.0
	tr = Truques.new("ATV")
	tr.ligado = true
	eventos = []
	n = 0


func _physics_process(_dt: float) -> bool:
	if not car.is_inside_tree():
		return false
	n += 1
	if fase == "":
		if n < 5:
			return false
		_soltar(ALTURA)
		fase = "solta"
		return false
	tr.passo(DT, car)
	var e: Dictionary = tr.ler_evento()
	if not e.is_empty():
		eventos.append(e)
	var nac := {"thr": 0.0, "brk": 0.0, "steer": 0.0, "tri": true, "dirs": CIMA}
	var nada := {"thr": 0.0, "brk": 0.0, "steer": 0.0}
	if fase == "solta":
		# arma (sem botão no ar), aperta Triangle + cima 0.1 s e solta
		car.test_input = nac if n >= 10 and n < 15 else nada
		if n == 150:
			var f := eventos.filter(func(x): return x.tipo == Truques.TRUQUE and x.nome == "Nac_Nac")
			print("  ATV caindo de %.0f m, Nac-Nac solto: %s, quedas %d, piloto %s" % [ALTURA, f, quedas, car.piloto_no_carro])
			if f.is_empty() or quedas != 0 or not car.piloto_no_carro:
				_falha("Nac-Nac no ar soma e pousa sem cair")
			_soltar(ALTURA)
			fase = "segura"
	elif fase == "segura":
		car.test_input = nac if n >= 10 else nada
		if n == 150:
			var perdeu := eventos.filter(func(x): return x.tipo == Truques.PERDEU)
			print("  segurando até o chão: quedas %d, piloto %s, perdeu %s" % [quedas, car.piloto_no_carro, perdeu])
			if quedas != 1 or car.piloto_no_carro or perdeu.is_empty():
				_falha("segurando até o chão o piloto cai e o combo se perde")
			print("teste_manobras: ", "ok" if falhas == 0 else "%d falhas" % falhas)
			quit(1 if falhas else 0)
	return false
