extends RefCounted
## Score: pontos de truque dos buggies e trucks, porta do gerenciador de
## truques do jogo (um por corredor, corredor+0x15c; passo 0x522c18 a cada
## quadro de 50 Hz). Números do Setup/TRICKS.xml (data/tricks.xml).
##
## Estado do carro (0x524980, vtable dos 4 rodas 0x5fa2d8/0x5fa298):
##   nenhuma roda no chão (corpo+0x8a8): 6 AirTime se o tempo no ar
##   (corpo+0x3d0, zera com batida do casco) >= 0.4 s, senão 9;
##   no chão: |derrapagem| (corpo+0x6c0, graus; > 89 vale 0) >= 17 e |v|
##   (corpo+0xe0) >= 10 m/s: Slide, 4 com derrapagem < 0 e 5 com > 0 (dois
##   truques diferentes pro multiplicador: "Slide left then right for a
##   combo", TRAINING_TEXT_HEAVY_5); senão 8 (nada).
## Truque (0x5220d8, casos da tabela 0x5f9630):
##   começa (8 -> 4/5/6) sem batida no quadro (corpo+0x5a4) e com velocidade
##   no plano do chão (corpo+0x440) >= 2.2347 m/s: tempo = dt, taxa = Score;
##   segue (mesmo estado, < 51 quadros com batida, v >= 2.2347): tempo += dt,
##   taxa += taxa x Accel x dt, pontos += taxa x dt (Score 500, Accel 0.25:
##   ~500/s crescendo); passou 0.2 s: pontos = min(pontos, Max) e mostra
##   (0x5234f8, combo ativo); troca direta de truque (4 <-> 5 <-> 6) fecha o
##   anterior e começa o novo com tempo 0.1 SEM zerar os pontos (0x522550:
##   o jogo é assim, portado igual); volta pra 8 fecha (0x522648). Fechar
##   (0x5230b0) só com tempo > 0.2: combo += int(pontos) (trunca), +1 truque
##   e +1 no multiplicador se o estado é novo no combo. No ar curto (9) nada
##   muda (o giro 0x521828 só anda nos ATVs).
## Combo (0x523e18): depois de fechar um truque espera pousar (fase 1 -> 2);
##   no chão, passada a folga de 0.5 s do fim do truque, com 3+ rodas no chão
##   por 0.75 s (ou 5 s com menos) e sem truque andando: banca (0x523718)
##   total += combo x multiplicador. Na chegada o combo aberto se perde
##   (0x1596d8 -> 0x523ff0 -> 0x523570: mensagem vermelha).
## Fora do RX01 / não portado: Holeshot (+1000, cHoleshotBox: o evento do
## RX01 não tem a caixa), multiplicador por posição (RaceStuntMultipliers, só
## no tipo de evento 0xc; o RX01 é 0 na RAM) e recordes (+0x19c..).
## Conferido com a RAM (seta.p2s: total 6512 = 3256 x 2; estado 5 com
## derrapagem 17.2° a 25.5 m/s, tempo 0.02 e taxa 500 no 1º quadro).
##
## ATV (gerente 0x5242a0, vtable 0x5fa398; nov/2026):
##   estado 0x524318: 0 Wheelie (só as de trás no chão, bico a > 0.2 rad do
##   chão), 3 Endo (só as da frente, > 0.25 rad e freio 0x390 > 0.5), 1 / 2
##   Bicycle (só as da esquerda / direita com o Bicycling ligado, 0x730, ou
##   que acabou de soltar com 1-2 rodas ou < 0.2 s no ar), 9 no ar, 10 uma
##   roda (no ATV, 4 rodas, o 0x5220d8 troca pelo anterior), senão 8. Os do
##   chão: Score 150, Accel 0, Max 1000 (Endo começa parado).
##   Manobra do piloto (0x522738, carro/fisica/manobras.gd): pontos = ScorePoints
##   + int(HoldPoints x tempo segurando), os 2 com desgaste 0.8^n (n = já
##   feita no combo + em combos bancados na corrida, 0x1a3018 / 0x1a3090);
##   fecha quando o piloto termina ou troca (tipo 1 pro HUD).
##   Giro (0x521470 / 0x521828, só o flip, +0x228 = 2): soma o ângulo do
##   bico (frente e cima do corpo contra o quadro anterior) desde a
##   decolagem; > 198° pra trás = Backward_Flip (1750), < -324° pra frente =
##   Forward_Flip (2500) (0x523230, tipo 6; trava até 342° pra trás).
##   Piloto caiu (veículo +0x1c da vtable): o combo se perde (0x523570) e o
##   gerente para 5 s.

const ARQ := "res://data/tricks.xml"
const V_MIN := 2.2347221          # corpo+0x440 (m/s): começa e soma acima disso
const V_SLIDE := 10.0             # corpo+0xe0 (m/s)
const ANG_SLIDE := 17.0           # graus
const AR_MIN := 0.4               # s no ar pro AirTime
const MOSTRA := 0.2               # s de truque pra valer
const BATIDAS_MAX := 51           # quadros com batida dentro do truque
const FOLGA := 0.5                # s depois do fim do truque (+0x288)
const CHAO_BANCA := 0.75          # s com 3+ rodas no chão (+0x278)
const FIM_BANCA := 5.0            # s com menos rodas (+0x27c)
const AR_ZERA := 0.75             # s no ar que zeram os relógios (+0x284)
# enum 0x7f64a8 (tabela 0x54d728): os GroundTricks pelo estado
const NOMES := {0: "Wheelie", 1: "Bicycle_Left", 2: "Bicycle_Right", 3: "Endo",
	4: "Slide", 5: "Slide", 6: "AirTime"}
# SpinTricks (tabela 0x54d760): índice = tipo x 2 + (ângulo < 0); só o flip
# (tipo 2) anda no jogo
const GIROS := {4: "Backward_Flip", 5: "Forward_Flip"}
const PARADO := 5.0               # 0x522c18: s parado depois de perder o combo (+0x290)
const GIRO_MSG := 1.0             # +0x270 (0x523230): o giro fica na tela antes do ao vivo
const ANG_EMPINA := 0.2           # 0x524318: rad do bico em relação ao chão
const ANG_ENDO := 0.25
const FREIO_ENDO := 0.5           # corpo+0x390
const BICI_AR := 0.2              # corpo+0x4e4: Bicycle segue logo depois de soltar
const ANG_EMPINA_MOTO := 0.1404990  # 0x524748: 0x3e0fdefa (cos no 0x6891f8)
const LEAN_EMPINA_MOTO := 0.2       # corpo+0x378 < isso pro Wheelie da moto
const LEAN_ENDO_MOTO := 0.25        # corpo+0x378 > isso pro Endo da moto
const GIRO_TRAS := 3.4557521      # 0x521828: 198° pra trás
const GIRO_FRENTE := -5.6548667   # -324° pra frente
const GIRO_ZERA := 5.969026       # 0x521470: 342° destrava o próximo giro pra trás
const Manobras := preload("res://carro/fisica/manobras.gd")

# tipos do evento pro HUD (+0x3d8): 0 mostrando, 1 manobra do piloto, 2
# fechou, 3 perdeu, 4 bancou, 5 holeshot, 6 giro
enum { AO_VIVO = 0, TRUQUE = 1, FECHOU = 2, PERDEU = 3, BANCOU = 4, HOLESHOT = 5, GIRO = 6 }

var tabela := {}                  # estado -> [Score, Max, Accel]
var ligado := false               # +0x294 (a corrida começou) e não chegou (+8)
var total := 0                    # +4: o Score do HUD
var combo := 0                    # +0x1f8
var mult := 0                     # +0x1f4: truques diferentes no combo
var n_truques := 0                # +0x200
var combo_ativo := false          # +0x1fc
var usados := {}                  # +0x84 + 4 x estado
var estado := 8                   # +0xbc
var t_truque := 0.0               # +0x16c
var taxa := 0.0                   # +0x170
var pts := 0.0                    # +0x174
var batidas := 0                  # +0x274
var fase := 0                     # +0x3e0
var t_fase1 := 0.0                # +0x280
var t_chao := 0.0                 # +0x278
var t_fim := 0.0                  # +0x27c
var t_no_ar := 0.0                # +0x284
var folga := 0.0                  # +0x288
var ar := 0.0                     # corpo+0x3d0 (zera com batida)
var evento := {}                  # +0x338..+0x3d8 (o HUD lê e apaga)
var vivo := []                    # +0x210/+0x20c/+0x214: truque mostrado e ainda não fechado [pontos, novo]
var ultimo := 0                   # testes: pontos do último banco
var holeshot_pts := 0             # <Prestige><Holeshot Score> do grupo (ATV / moto; o buggy e o truck também têm no XML)
# aviso pro HUD (+0x33c texto, +0x384 novo; 0x47bb58 mostra 2 s no
# UNLATCHED_TRICK_MESSAGE): {"chave": texto do jogo, "nome": quem}
var aviso := {}
# ATV (0x5242a0): estado 0x524318, manobras do piloto e o giro (+0x14 = 1).
# A moto (0x5246d0, vtable 0x5fa358) é o mesmo gerente com o piloto (giro
# ligado 0x527fa0 = 1, caiu 0x5248f8, manobra 0x5248b8, segurando
# 0x5248d0); só o estado muda (0x524748): atv vale pros dois
var atv := false
var moto := false
var aereos: Array = []            # AirTricks do grupo (carro/fisica/manobras.gd)
var giros := {}                   # SpinTricks: 4 Backward_Flip, 5 Forward_Flip
var stale := 0.8                  # mStalePercentage
var usos_corrida := {}            # +0x298 + 4 x i: em combos já bancados (desgaste)
var tr_ant := -1                  # +0x178: manobra do piloto no quadro anterior
var tr_cur := -1                  # +0x17c
var tr_ativo := false             # +0x180
var tr_tempo := 0.0               # +0x184
var tr_hold := 0.0                # +0x188: segurando (HoldPoints)
var bici_seg := false             # objeto de estado +0x24
var no_ar_giro := false           # +0x1c4 (0x521f60)
var decolou := false              # +0x1c8 (só no quadro da decolagem)
var giro_a := 0.0                 # +0x220: pela frente do corpo
var giro_b := 0.0                 # +0x224: por cima do corpo
var giro_trava := false           # +0x260
var giro_y := Vector3.UP          # +0x230..: cima e frente do quadro anterior
var giro_z := Vector3.BACK
var t_giro_msg := 0.0             # +0x270
var t_parado := 0.0               # +0x290


func _init(grupo := "Buggy") -> void:
	tabela = ler_tabela(grupo)
	holeshot_pts = ler_holeshot(grupo)
	moto = grupo == "Bike"
	atv = grupo == "ATV" or moto
	if atv:
		aereos = Manobras.tabela_de(grupo)
		giros = ler_giros(grupo)
		var f := FileAccess.open(ARQ, FileAccess.READ)
		if f:
			stale = float(Manobras.raiz(f.get_as_text()).stale)


## <SpinTricks> do grupo: 4 Backward_Flip, 5 Forward_Flip (enum 0x54d760)
static func ler_giros(grupo: String) -> Dictionary:
	var out := {}
	var f := FileAccess.open(ARQ, FileAccess.READ)
	if f == null:
		return out
	var x := f.get_as_text()
	var i := x.find('<Group Name="%s">' % grupo)
	if i < 0:
		return out
	var j := x.find("</Group>", i)
	for k in GIROS:
		var m := RegEx.create_from_string('<%s Score="(\\d+)"' % GIROS[k]).search(x.substr(i, j - i))
		if m:
			out[k] = int(m.get_string(1))
	return out


## <Prestige><Holeshot Score="..."/> do grupo (0x1a43a8 acha pelo nome)
static func ler_holeshot(grupo: String) -> int:
	var f := FileAccess.open(ARQ, FileAccess.READ)
	if f == null:
		return 0
	var x := f.get_as_text()
	var i := x.find('<Group Name="%s">' % grupo)
	if i < 0:
		return 0
	var j := x.find("</Group>", i)
	var m := RegEx.create_from_string('<Holeshot Score="(\\d+)"').search(x.substr(i, j - i))
	return int(m.get_string(1)) if m else 0


## 0x523338 (o 1º a entrar na cHoleshotBox, 0x546d08), pra todo corredor:
## quem pegou soma o Score do Holeshot da classe no combo (abre o combo, +1
## truque e +1 diferente, 0x523e00 fase 1) e o HUD mostra "Holeshot" com o
## combo e o aviso "You Got The Holeshot" (texto 0x38e); os outros só o
## aviso "%s Got Holeshot" (0x38d) com o nome de quem pegou
func holeshot(meu: bool, nome: String) -> void:
	if not meu:
		aviso = {"chave": "HOLESHOT_FAR", "nome": nome}
		return
	aviso = {"chave": "HOLESHOT_GOT", "nome": nome}
	combo += holeshot_pts
	combo_ativo = true
	n_truques += 1
	mult += 1
	evento = {"nome": "Holeshot", "pontos": combo, "mult": mult, "tipo": HOLESHOT}
	_fase(1)


## GroundTricks do grupo na ordem do enum: Wheelie 0, Bicycle 1 e 2, Endo 3
## (ATV), Slide nos estados 4 e 5, AirTime no 6 (0x1a34e8 lê os 7 nomes do
## 0x7f64a8)
static func ler_tabela(grupo: String) -> Dictionary:
	var out := {}
	var f := FileAccess.open(ARQ, FileAccess.READ)
	if f == null:
		return out
	var x := f.get_as_text()
	var i := x.find('<Group Name="%s">' % grupo)
	if i < 0:
		return out
	var j := x.find("</GroundTricks>", i)
	if j < 0 or j > x.find("</Group>", i):
		return out
	var bloco := x.substr(x.find("<GroundTricks>", i), j - x.find("<GroundTricks>", i))
	var rx := RegEx.create_from_string('<(\\w+) Score="([-\\d.]+)" Accel="([-\\d.]+)" Max="([-\\d.]+)"')
	for m in rx.search_all(bloco):
		for e in NOMES:
			if NOMES[e] == m.get_string(1):
				out[e] = [int(m.get_string(2)), int(m.get_string(4)), float(m.get_string(3))]
	return out


static func grupo_do(car) -> String:
	var vid := String(car.vehicle_id)
	if vid.begins_with("BIKE"):
		return "Bike"
	return "Truck" if vid.begins_with("TRUCK") else ("ATV" if vid.begins_with("ATV") else "Buggy")


func zerar() -> void:
	total = 0
	_zerar_combo()
	estado = 8
	t_truque = 0.0
	taxa = 0.0
	pts = 0.0
	batidas = 0
	fase = 0
	folga = 0.0
	t_no_ar = 0.0
	ar = 0.0
	evento = {}
	ultimo = 0
	usos_corrida.clear()
	tr_ant = -1
	tr_cur = -1
	tr_ativo = false
	tr_tempo = 0.0
	tr_hold = 0.0
	no_ar_giro = false
	decolou = false
	giro_a = 0.0
	giro_b = 0.0
	giro_trava = false
	t_giro_msg = 0.0
	t_parado = 0.0


func _zerar_combo() -> void:
	combo = 0
	mult = 0
	n_truques = 0
	combo_ativo = false
	usados.clear()
	vivo = []


## 0x524980: estado dos 4 rodas
static func estado_carro(rodas: int, ar_: float, beta: float, v: float) -> int:
	if rodas == 0:
		return 6 if ar_ >= AR_MIN else 9
	var g := beta * 57.295776
	var a := absf(g)
	if a > 89.0:
		g = 0.0
		a = 0.0
	if a >= ANG_SLIDE and v >= V_SLIDE:
		return 4 if g < 0.0 else 5
	return 8


## 0x524748: estado da moto. frente / tras = roda no chão (0x524230 0 e 1);
## ang como no ATV; lean = inclinação suavizada (0x378, + = pra frente).
## Wheelie: só a de trás no chão, sem empurrar (< 0.2) e o bico a mais de
## 0.1405 rad (cos 0x3e0fdefa) do chão; Endo: só a da frente, empurrando
## (> 0.25) e freando (0x390 > 0.5), sem olhar o ângulo; sem Bicycle e sem
## o 10 (uma roda)
func estado_moto(frente: bool, tras: bool, rodas: int, ang: float, lean: float, freio: float) -> int:
	if not frente and tras and lean < LEAN_EMPINA_MOTO and ang > ANG_EMPINA_MOTO:
		return 0
	if frente and not tras and lean > LEAN_ENDO_MOTO and freio > FREIO_ENDO:
		return 3
	return 9 if rodas == 0 else 8


## 0x524318: estado do ATV. ch = rodas no chão na ordem do jogo (FL, RL, FR,
## RR: corpo+0x898); ang = rad entre a frente do corpo (0xd0) e a do chão
## (0x400); freio = 0x390; bici = 0x730 com a sobra do objeto (+0x24)
func estado_atv(ch: Array, rodas: int, ang: float, freio: float, bici: bool, t_sem_roda: float) -> int:
	var b := bici
	if not b and bici_seg:
		if rodas == 1 or rodas == 2:
			b = true
		elif t_sem_roda < BICI_AR:
			b = true
	bici_seg = b
	var fl: bool = ch[0]
	var rl: bool = ch[1]
	var fr: bool = ch[2]
	var rr: bool = ch[3]
	if not fl and not fr and rl and rr and ang > ANG_EMPINA:
		return 0
	if fl:
		if fr and not rl and not rr and ang > ANG_ENDO and freio > FREIO_ENDO:
			return 3
		if not fr and rl and not rr and b:
			return 1
	if not fl and fr and not rl and rr and b:
		return 2
	if rodas == 0:
		return 9
	if rodas == 1:
		return 10
	return 8


## um quadro (0x522c18) com o carro (jogador ou rival)
func passo(dt: float, car) -> void:
	var n: Vector3 = car.n_chao
	var v: Vector3 = car.linear_velocity
	var vp := (v - n * v.dot(n)).length()
	if not atv:
		# derrapagem do jogo (0x6c0) = -sideslip (o carro é espelhado)
		passo_dados(dt, int(car.grounded), int(car.contatos), -float(car.sideslip), v.length(), vp)
		return
	var ch := []
	for i in car.jit_order:            # ordem do jogo: FL, RL, FR, RR
		ch.append(bool(car.wheels[i].hit))
	var b: Basis = car.global_transform.basis
	var f := b.z
	var fc := (f - n * f.dot(n))
	var ang := 0.0
	if fc.length_squared() > 1e-8:
		ang = acos(clampf(f.dot(fc.normalized()), -1.0, 1.0))
	var rodas := int(car.grounded)
	var est: int
	if moto:
		est = estado_moto(ch[0], ch[1], rodas, ang, float(car.lean), float(car.brake_in))
	else:
		est = estado_atv(ch, rodas, ang, float(car.brake_in), bool(car.bici), float(car.air_time))
	passo_atv(dt, rodas, int(car.contatos), est, vp, car.get("manobras"), b,
		bool(car.get("piloto_no_carro")) if car.get("piloto_no_carro") != null else true)


func passo_dados(dt: float, rodas: int, contatos: int, beta: float, v3: float, vp: float) -> void:
	if not ligado:
		return
	# corpo+0x3d0: no ar soma, no chão zera; batida do casco zera (0x215248)
	ar = ar + dt if rodas == 0 else 0.0
	if contatos > 0:
		ar = 0.0
	_passo(dt, rodas, contatos, estado_carro(rodas, ar, beta, v3), vp, null, Basis(), true)


## o do ATV: est = estado_atv; m = carro/fisica/manobras.gd do piloto (ou null);
## b = base do corpo (o giro); no_carro = piloto em cima (piloto+0x2b8)
func passo_atv(dt: float, rodas: int, contatos: int, est: int, vp: float, m, b: Basis, no_carro: bool) -> void:
	if not ligado:
		return
	_passo(dt, rodas, contatos, est, vp, m, b, no_carro)


## 0x522c18
func _passo(dt: float, rodas: int, contatos: int, est: int, vp: float, m, b: Basis, no_carro: bool) -> void:
	t_giro_msg = maxf(t_giro_msg - dt, 0.0)
	if t_parado > 0.0:                  # perdeu o combo: 5 s parado
		t_parado -= dt
		if t_parado > 0.0:
			return
		t_parado = 0.0
	if no_carro:
		# 0x521f60: no ar desde a decolagem (+0x1c4; +0x1c8 só nesse quadro)
		if not no_ar_giro:
			if rodas == 0:
				decolou = true
				no_ar_giro = true
		elif rodas != 0:
			no_ar_giro = false
		if atv:
			_giro(b)
		if est == 10 and atv:
			est = estado                # 0x5220d8: 4 rodas e uma no chão segue como estava
		_chao(dt, est, vp, contatos > 0)
		_aereo(dt, m)
	if combo_ativo:
		if not no_carro:
			_perder()                   # veículo +0x1c da vtable: o piloto caiu
		else:
			_fim_combo(dt, rodas)
	if rodas == 0:
		t_no_ar += dt
		if t_no_ar >= AR_ZERA:
			t_chao = 0.0
			t_fim = 0.0
	else:
		t_no_ar = 0.0
	if folga > 0.0:
		folga = maxf(folga - dt, 0.0)
	decolou = false


## 0x521d98 (só no ar): giro completo -> pontos (0x523230); depois soma o
## giro do quadro (0x521470, zerando na decolagem: 0x521958)
func _giro(b: Basis) -> void:
	if not no_ar_giro:
		return
	if giro_completo():
		var k := 4 + (1 if giro_a < 0.0 else 0)
		_giro_pontos(k)
		giro_trava = true               # 0x521930 (tipo 2)
		combo_ativo = true
	if decolou:
		giro_y = b.y
		giro_z = b.z
		giro_trava = false
		giro_a = 0.0
		giro_b = 0.0
	girar(b)


## 0x521470 (tipo 2, o flip): ângulo da frente (z) e de cima (y) contra o
## quadro anterior, com o sinal de frente . cima_anterior (bico subindo = +)
func girar(b: Basis) -> void:
	var dz := clampf(b.z.dot(giro_z), -1.0, 1.0)
	var dy := clampf(b.y.dot(giro_y), -1.0, 1.0)
	var a := 0.0 if dz == 1.0 else acos(dz)
	var c := 0.0 if dy == 1.0 else acos(dy)
	if b.z.dot(giro_y) < 0.0:
		a = -a
		c = -c
	if a < PI and c < PI:
		giro_a += a
		giro_b += c
	if giro_trava and giro_a > GIRO_ZERA and giro_b > GIRO_ZERA:
		giro_trava = false
		giro_a = 0.0
		giro_b = 0.0
	giro_y = b.y
	giro_z = b.z


## 0x521828 (tipo 2)
func giro_completo() -> bool:
	if giro_trava:
		return false
	if giro_a >= 0.0:
		return absf(giro_a) > GIRO_TRAS and absf(giro_b) > GIRO_TRAS
	return giro_a < GIRO_FRENTE and giro_b < GIRO_FRENTE


## 0x523230: o giro soma direto no combo (sem desgaste), +1 diferente se é
## novo no combo; o HUD mostra 1 s antes de voltar pro ao vivo (+0x270)
func _giro_pontos(k: int) -> void:
	combo += int(giros.get(k, 0))
	n_truques += 1
	if int(usados.get(200 + k, 0)) == 0:
		mult += 1
		usados[200 + k] = 1
	combo_ativo = true
	vivo = []
	evento = {"nome": GIROS[k], "pontos": combo, "mult": mult, "tipo": GIRO}
	_fase(1)
	t_giro_msg = GIRO_MSG


## 0x522738: a manobra do piloto (m.idx; m.terminou = acabou a volta,
## +0x330). Começou ou seguindo: conta o tempo (e o segurando) e mostra;
## acabou (ou terminou e já veio outra): fecha a anterior com os pontos
func _aereo(dt: float, m) -> void:
	tr_ant = tr_cur
	var cur: int = int(m.idx) if m != null else -1
	var fim: bool = m != null and bool(m.terminou)
	if m != null:
		m.terminou = false
	tr_cur = cur
	if tr_ant < 0:
		if cur >= 0:
			_aereo_anda(dt, m)
		return
	if cur < 0:
		tr_ativo = false
		_fechar_aereo(tr_ant, _pts_aereo(tr_ant))
		return
	if fim:
		_fechar_aereo(tr_ant, _pts_aereo(tr_ant))
	_aereo_anda(dt, m)


func _aereo_anda(dt: float, m) -> void:
	tr_ativo = true
	tr_tempo += dt
	if m.segurando():
		tr_hold += dt
	var p := _pts_aereo(tr_cur)
	_mostrar_nome(String(aereos[tr_cur].nome), p, int(usados.get(100 + tr_cur, 0)) == 0)


## 0x1a3018 + int(0x1a3090 x segurando): n = no combo (0 ou 1) + bancadas
func _pts_aereo(k: int) -> int:
	var t: Dictionary = aereos[k]
	var n := int(usados.get(100 + k, 0)) + int(usos_corrida.get(k, 0))
	var h := 0
	if tr_hold > 0.0:
		h = int(Manobras.pontos_hold(t, n, stale) * tr_hold)
	return Manobras.pontos(t, n, stale) + h


## 0x522f08
func _fechar_aereo(k: int, p: int) -> void:
	combo += p
	n_truques += 1
	if int(usados.get(100 + k, 0)) == 0:
		mult += 1
		usados[100 + k] = 1
	vivo = []
	evento = {"nome": String(aereos[k].nome), "pontos": combo, "mult": mult, "tipo": TRUQUE}
	tr_hold = 0.0
	_fase(1)


## 0x5220d8
func _chao(dt: float, est: int, vp: float, bateu: bool) -> void:
	var ant := estado
	var novo := est
	var sem := est == 8 or est == 9
	if not sem or tr_ativo:             # 0x5230a0: com truque (ou manobra no ar), o combo não fecha
		t_chao = 0.0
		t_fim = 0.0
	if ant != 8 and ant != 9 and sem:   # truque acabou: folga
		t_chao = 0.0
		t_fim = 0.0
		folga = FOLGA
	var caso := 0
	if est == 8:
		caso = 0 if (ant == 8 or ant == 9) else 5
	elif est == 9:
		# no ar: segue como estava; com manobra do piloto ou giro completo
		# fecha o truque de chão que vinha (empinando e pulando)
		caso = 5 if (tr_ativo or giro_completo()) else 3
		novo = ant
	elif est < 0 or est > 6:
		caso = 0                        # 7 e 10 (moto): só guarda o estado
	else:
		if ant == 8:
			if not bateu and (vp >= V_MIN or est == 3):
				caso = 1
			else:
				novo = 8
		elif ant == est:
			caso = 5
			if batidas < BATIDAS_MAX:
				caso = 2 if (vp >= V_MIN or est == 3) else 3
			elif n_truques < 2:
				caso = 0
		else:
			caso = 3 if (ant == 8 or ant == 9) else 4
	match caso:
		1:                              # 0x522378
			t_truque = dt
			batidas = 0
			pts = 0.0
			taxa = float(_e(est)[0])
		2:                              # 0x5223d0
			var e := _e(est)
			t_truque += dt
			taxa += taxa * float(e[2]) * dt
			if bateu:
				batidas += 1
			pts += taxa * dt
			if t_truque > MOSTRA:
				pts = minf(pts, float(e[1]))
				_mostrar(est, int(pts))
		4:                              # 0x522550
			if t_truque > MOSTRA:
				pts = minf(pts, float(_e(ant)[1]))
				_fechar(ant, int(pts))
				t_truque = 0.1
				taxa = float(_e(est)[0])
			else:
				t_truque = 0.0
		5:                              # 0x522648
			if t_truque > MOSTRA:
				pts = minf(pts, float(_e(ant)[1]))
				_fechar(ant, int(pts))
			t_truque = 0.0
	estado = novo


func _e(est: int) -> Array:
	return tabela.get(est, [0, 0, 0.0])


## 0x5234f8: o truque andando aparece com o combo + ele (menos no 1 s
## depois de um giro, +0x270)
func _mostrar(est: int, p: int) -> void:
	_mostrar_nome(String(NOMES.get(est, "")), p, int(usados.get(est, 0)) == 0)


func _mostrar_nome(nome: String, p: int, novo: bool) -> void:
	combo_ativo = true
	vivo = [p, novo]
	if t_giro_msg <= 0.0:
		evento = {"nome": nome, "pontos": combo + p, "mult": mult + (1 if novo else 0), "tipo": AO_VIVO}


## 0x5230b0
func _fechar(est: int, p: int) -> void:
	vivo = []
	combo += p
	n_truques += 1
	if int(usados.get(est, 0)) == 0:
		mult += 1
	usados[est] = int(usados.get(est, 0)) + 1
	evento = {"nome": NOMES.get(est, ""), "pontos": combo, "mult": mult, "tipo": FECHOU}
	_fase(1)


## 0x523e00
func _fase(f: int) -> void:
	fase = f
	t_no_ar = 0.0
	t_chao = 0.0
	t_fim = 0.0
	t_fase1 = 0.0


## 0x523e18 (manobra do piloto andando: espera ela fechar)
func _fim_combo(dt: float, rodas: int) -> void:
	if fase == 1:
		t_fase1 += dt
		if rodas != 0:
			_fase(2)
		return
	if fase != 2:
		return
	var parado := folga <= 0.0
	if parado:
		t_fim += dt
		t_chao += dt
	if tr_cur >= 0 or (estado != 8 and estado != 9 and t_truque > MOSTRA):
		_fase(0)                        # outro truque andando: espera ele fechar
		return
	if not parado:
		return
	if rodas > 4 >> 1:
		if t_chao >= CHAO_BANCA:
			bancar()
	elif t_fim >= FIM_BANCA:
		bancar()


## 0x523718: total += combo x multiplicador; as manobras do piloto do combo
## passam pro desgaste da corrida (+0x298, as 30 primeiras)
func bancar() -> void:
	var p := combo * mult
	ultimo = p
	evento = {"nome": "", "pontos": combo, "mult": mult, "tipo": BANCOU}
	total += p
	for k in usados:
		if int(k) >= 100 and int(k) < 130:
			usos_corrida[int(k) - 100] = int(usos_corrida.get(int(k) - 100, 0)) + int(usados[k])
	_zerar_combo()
	giro_trava = true                   # 0x521930
	tr_tempo = 0.0
	tr_hold = 0.0
	estado = 8
	t_truque = 0.0
	_fase(0)


## 0x523ff0 (chegada): o combo aberto se perde (0x523570, com o truque que
## estava aparecendo) e para de contar
func parar() -> void:
	if ligado and combo_ativo:
		_perder()
		estado = 8
	ligado = false


## 0x523570: perde o combo (com o truque que estava aparecendo; mensagem
## vermelha), zera a manobra do piloto e o giro e para 5 s (+0x290)
func _perder() -> void:
	var p := combo
	var m := mult
	if not vivo.is_empty():
		p += int(vivo[0])
		m += 1 if vivo[1] else 0
	evento = {"nome": "", "pontos": p, "mult": m, "tipo": PERDEU}
	_zerar_combo()
	tr_ativo = false
	tr_ant = -1
	tr_cur = -1
	tr_tempo = 0.0
	tr_hold = 0.0
	giro_trava = true                   # 0x521930
	_fase(0)
	t_parado = PARADO


## 0x524038: o HUD pega o evento e apaga
func ler_evento() -> Dictionary:
	var e := evento
	evento = {}
	return e
