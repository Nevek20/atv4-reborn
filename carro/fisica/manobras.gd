extends RefCounted
## Manobras do piloto no ar (ATV; a moto usa o mesmo), porta do exe
## (docs/engenharia_reversa.md, "Manobras do ATV"):
##  - tabela: AirTricks do grupo no Setup/TRICKS.xml (data/tricks.xml),
##    0x1a2b20 / 0x1a2790 / 0x1a2d70 (tempos de ida e de volta);
##  - leitor de botões do jogador (0x396f00): 0 parado, 1 armado (no ar e
##    sem botão), 2 juntando (apertou: soma o analógico e os botões até achar
##    a combinação, no máximo 0.4 s), 3 manobra (segurando os botões; soltou,
##    ou a manobra não é de segurar: pede a volta, -2);
##  - controlador do piloto (piloto+0x2dc, 0x1ab4b0 / 0x1ab580): fila de
##    pedidos, a manobra da vez, tempo de ida (+0x30) e de volta (+0x34);
##    acabou a volta: a manobra termina e avisa o gerente de truques (+0x330);
##  - 0x158a18 (cada quadro do corredor): só no ar (ou soltando) entra pedido;
##    batida do casco, piloto fora ou pausa limpam a fila; com manobra
##    andando (e não voltando) não entra outra; tocou o chão sem estar no fim
##    da manobra (SafeFrame, 0x1ab8c8): queda (0x159978, motivo 3).
## Botões do jogo (config. 0 do 0x397610): Triangle (+0x44) e Circle
## (+0x4c); direção = analógico esquerdo ou direcional (+0x54..+0x60).

const ARQ := "res://data/tricks.xml"
# duração e eventos dos clipes por grupo (tools/piloto.py --so-manobras)
const ARQ_CLIPES := {"ATV": "res://data/manobras_atv.json", "Bike": "res://data/manobras_moto.json"}
const QUADRO := 0.04            # s por quadro do XML (0x1a2d70, 0x1ab8c8)
const JANELA := 0.4             # s pra achar a combinação (0x396f00, estado 2)
const PICO := 0.92              # DAT_007d19b8: analógico no fundo (0x3971e0)
const DIAGONAL := 0.5           # 2ª maior média acima disso: as duas direções
const RETA := 0.6               # maior média acima disso: só ela
# bits do ControlCombo (tabela 0x54d6a0): botões | direção << 4
const TRI := 2
const CIR := 4
const COMBO := {"ControlsReleased": 0, "KeysPressed": 1, "TriangleHeld": 2, "CircleHeld": 4,
	"L1Held": 8, "TriangleCircleHeld": 6, "L1TriangleHeld": 0xa, "L1CircleHeld": 0xc,
	"L1TriangleCircleHeld": 0xe, "StickUp": 0x10, "StickDown": 0x20, "StickLeft": 0x40,
	"StickRight": 0x80, "StickUpRight": 0x90, "StickUpLeft": 0x50, "StickDownRight": 0xa0,
	"StickDownLeft": 0x60}
const NADA := -1
const SOLTA := -2
const QUEDA_MANOBRA := 3        # motivo da queda no 0x158a18

static var _tabelas := {}

var tabela: Array = []          # manobras do grupo, na ordem do XML (o índice do jogo)
# leitor de botões (0x396dd0)
var est := 0
var t_est := 0.0                # tempo no estado (+0xc da máquina 0x2ed180)
var soma := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])   # +0x10: cima, baixo, esq, dir
var pico := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])   # +0x20
var n_amostras := 0             # +0x30
var botoes := 0                 # +0x34
var pedida := NADA              # +0x38
# controlador do piloto (piloto+0x2dc)
var fila: Array[int] = []       # +0xc
var idx := NADA                 # +4
var tr = null                   # +0x2c (a manobra, Dictionary)
var t_ida := 0.0                # +0x30
var t_volta := 0.0              # +0x34
var voltando := false           # +0x38
var terminou := false           # o gerente de truques lê e apaga (+0x330)
var queda := false              # testes: o último passo derrubou


func _init(grupo := "ATV") -> void:
	tabela = tabela_de(grupo)


## AirTricks do grupo (0x1a3130 / 0x1a2b20): combinação, pontos (com o
## mínimo do desgaste, mTerminalStalePercentage) e a animação (0x1a2790,
## padrões do 0x1a2748); tempos do 0x1a2d70 com a duração do clipe de saída
## (data/manobras_<atv|moto>.json). Sem os 2 clipes a manobra fica desligada (+0x50).
static func tabela_de(grupo: String) -> Array:
	if _tabelas.has(grupo):
		return _tabelas[grupo]
	var out := []
	_tabelas[grupo] = out
	var f := FileAccess.open(ARQ, FileAccess.READ)
	if f == null:
		return out
	var x := f.get_as_text()
	var ger := raiz(x)
	var i := x.find('<Group Name="%s">' % grupo)
	if i < 0:
		return out
	var j := x.find("</AirTricks>", i)
	if j < 0 or j > x.find("</Group>", i):
		return out
	var durs := {}
	var fc := FileAccess.open(String(ARQ_CLIPES.get(grupo, "")), FileAccess.READ) if ARQ_CLIPES.has(grupo) else null
	if fc:
		var js = JSON.parse_string(fc.get_as_text())
		if js is Dictionary:
			for k in js.get("clipes", {}):
				durs[k] = float(js.clipes[k].dur)
	var rx := RegEx.create_from_string('<Trick ([^>]*)>\\s*<AnimData ([^>]*)/>')
	for m in rx.search_all(x.substr(i, j - i)):
		var a := _atributos(m.get_string(1))
		var an := _atributos(m.get_string(2))
		var t := {
			"nome": a.get("Name", ""),
			"combo": combo_de(a.get("ControlCombo", "")),
			"score": int(a.get("ScorePoints", "0")),
			"hold": int(a.get("HoldPoints", "100")),
			"clipe": an.get("MainClip", ""),
			"saida": an.get("ExitClip", ""),
			"vel_ida": float(an.get("TrickSpeedFactor", "1")),
			"vel_volta": float(an.get("ReturnSpeedFactor", "1")),
			"q_ida": int(an.get("TrickFrame", "0")),
			"q_loop": int(an.get("LoopFrame", "0")),
			"q_volta": int(an.get("ReturnFrame", "0")),
			"q_mistura": int(an.get("BlendFrame", "4")),
			"q_seguro": int(an.get("SafeFrame", "0")),
			"reverso": int(an.get("ReverseOut", "0")),
			"segura": int(an.get("HoldTrick", "1")),
		}
		# 0x1a2b20: mínimos = mTerminalStalePercentage x pontos (de 10 em 10,
		# pelo menos 10; o do segurar de 5 em 5, pelo menos 5)
		t.min_score = maxi(arred(ger.terminal * t.score, 10), 10)
		t.min_hold = maxi(arred(ger.terminal * t.hold, 5), 5)
		# 0x1a2d70: ida = TrickFrame x 0.04 / TrickSpeedFactor; volta =
		# ReturnFrame x 0.04 / ReturnSpeedFactor com ReverseOut 1 (o clipe
		# de ida de trás pra frente), senão o resto do clipe de saída
		t.ativa = durs.has(t.clipe) and durs.has(t.saida)
		t.t_ida = t.q_ida * QUADRO / t.vel_ida
		var tv: float
		if t.reverso == 1:
			tv = t.q_volta * QUADRO / t.vel_volta
		else:
			tv = (float(durs.get(t.saida, 0.0)) - t.q_volta * QUADRO) / t.vel_volta
		t.t_volta = tv if tv != 0.0 else 0.0001
		out.append(t)
	return out


## atributos do Root do TRICKS.xml (0x1a3e88): desgaste por repetição
static func raiz(x: String) -> Dictionary:
	var r := _atributos(x.substr(0, x.find(">")))
	return {"stale": float(r.get("mStalePercentage", "0.8")),
		"terminal": float(r.get("mTerminalStalePercentage", "0.1"))}


static func _atributos(s: String) -> Dictionary:
	var d := {}
	for m in RegEx.create_from_string('(\\w+)="([^"]*)"').search_all(s):
		d[m.get_string(1)] = m.get_string(2)
	return d


## ControlCombo "TriangleHeld,StickLeft" -> 0x42 (os valores somam)
static func combo_de(s: String) -> int:
	var v := 0
	for p in s.split(","):
		v |= int(COMBO.get(p.strip_edges(), 0))
	return v


## 0x1a2710: arredonda pro múltiplo de k mais perto (int(x / k + 0.5) x k)
static func arred(x: float, k: int) -> int:
	return int(x / k + 0.5) * k


## 0x1a3018: pontos da manobra repetida n vezes (n = vezes no combo + em
## combos já bancados na corrida): 0.8^n x ScorePoints de 10 em 10, nunca
## abaixo do mínimo
static func pontos(t: Dictionary, n: int, stale := 0.8) -> int:
	if n == 0:
		return int(t.score)
	return maxi(arred(pow(stale, n) * float(t.score), 10), int(t.min_score))


## 0x1a3090: o mesmo pros pontos por segundo segurando (de 5 em 5)
static func pontos_hold(t: Dictionary, n: int, stale := 0.8) -> int:
	if n == 0:
		return int(t.hold)
	return maxi(arred(pow(stale, n) * float(t.hold), 5), int(t.min_hold))


# ------------------------------------------------------------ leitor de botões
func _ir(e: int) -> void:
	est = e
	t_est = 0.0


## 0x396f00 (um quadro): no_ar = nenhuma roda no chão; b = botões (TRI, CIR);
## dirs = [cima, baixo, esquerda, direita] de 0 a 1. Devolve o pedido: o
## índice da manobra, NADA ou SOLTA
func ler(dt: float, no_ar: bool, b: int, dirs: PackedFloat32Array) -> int:
	t_est += dt
	if not no_ar:
		if est != 0:
			var era := est
			_ir(0)
			return SOLTA if era == 3 else NADA
		pedida = NADA
		return NADA
	match est:
		0:
			pedida = NADA
			if b == 0:
				_ir(1)              # soltou tudo no ar: armado
		1:
			if b != 0:
				soma.fill(0.0)
				pico.fill(0.0)
				n_amostras = 0
				botoes = 0
				_ir(2)
		2:
			for k in 4:             # 0x397128
				var v := dirs[k]
				pico[k] = maxf(pico[k], v)
				soma[k] += v
			n_amostras += 1
			botoes |= b
			var d := direcao()
			if d != 0 and botoes != 0:
				pedida = achar(d << 4 | botoes)
				if pedida != NADA:
					_ir(3)
					return pedida
			if t_est >= JANELA:
				_ir(0)
		3:
			if (b & botoes) == botoes and int(tabela[pedida].segura) != 0:
				return NADA         # segurando a manobra
			_ir(0)
			return SOLTA
	return NADA


## 0x3971e0: direção pelas médias desde o aperto (as 2 maiores: acima de
## 0.5 a 2ª vale a diagonal; a maior acima de 0.6 vale ela sozinha; senão as
## que chegaram no fundo, >= 0.92). Bits: 1 cima, 2 baixo, 4 esq, 8 dir
func direcao() -> int:
	var m_pico := 0
	var i1 := 0
	var i2 := 0
	var a1 := 0.0
	var a2 := 0.0
	for k in 4:
		if pico[k] >= PICO:
			m_pico |= 1 << k
		var a := soma[k] / float(maxi(n_amostras, 1))
		if a > a1:
			a2 = a1
			i2 = i1
			a1 = a
			i1 = k
		elif a > a2:
			a2 = a
			i2 = k
	if a2 > DIAGONAL:
		return (1 << i1) | (1 << i2)
	if a1 > RETA:
		return 1 << i1
	return m_pico


## 0x3973f8: a 1ª manobra ligada com essa combinação
func achar(chave: int) -> int:
	for k in tabela.size():
		if tabela[k].ativa and int(tabela[k].combo) == chave:
			return k
	return NADA


# ------------------------------------------------------- controlador (piloto+0x2dc)
## 0x1ab580 (um quadro): a fila anda (pedido de manobra só entra sem manobra;
## SOLTA põe a da vez voltando), depois os relógios
func atualizar(dt: float) -> void:
	while not fila.is_empty() and _aceita(fila[0]):
		fila.pop_front()
	if tr == null:
		return
	t_ida += dt
	if voltando and float(tr.t_ida) < t_ida:
		t_volta += dt
		if float(tr.t_volta) < t_volta:
			terminar()
			terminou = true         # +0x330 do gerente de truques


## 0x1ab688
func _aceita(r: int) -> bool:
	if r == SOLTA:
		if tr != null:
			voltando = true         # 0x1ab750
		return true
	if tr != null:
		return false
	comecar(r)
	return true


## 0x1ab6d8
func comecar(r: int) -> void:
	idx = r
	voltando = false
	t_ida = 0.0
	t_volta = 0.0
	tr = tabela[r]


## 0x1ab760 (fim da volta, queda)
func terminar() -> void:
	idx = NADA
	tr = null


## 0x1ab530 (piloto reposto): sem fila e sem manobra
func zerar() -> void:
	fila.clear()
	terminar()
	voltando = false
	_ir(0)
	pedida = NADA
	terminou = false


## 0x1ab840: dá pra pedir outra (sem manobra ou já voltando)
func livre() -> bool:
	return tr == null or voltando


## 0x1ab868: segurando (passou da ida e não soltou): conta os HoldPoints
func segurando() -> bool:
	return tr != null and not voltando and t_ida > float(tr.t_ida)


## 0x1ab8c8: dá pra pousar (sem manobra, ou a menos de SafeFrame quadros do
## fim: de segurar, no fim da volta; senão no fim de ida + volta)
func seguro() -> bool:
	if tr == null:
		return true
	var folga := int(tr.q_seguro) * QUADRO
	if int(tr.segura) != 0:
		return t_volta >= float(tr.t_volta) - folga
	return t_ida >= float(tr.t_ida) + float(tr.t_volta) - folga


## 0x1ab7c0: quanto da pose de manobra entra (0..1; a animação)
func fracao() -> float:
	if tr == null:
		return 0.0
	var f: float
	if not voltando:
		f = t_ida / float(tr.t_ida) if float(tr.t_ida) > 0.0 else 1.0
	else:
		f = 1.0 - t_volta / float(tr.t_volta)
	return clampf(f, 0.0, 1.0)


## 0x158a18 (a parte das manobras), um quadro do corredor:
##  no_ar = nenhuma roda no chão (0x204120); pode = piloto no carro e
##  montado (piloto+0x2b8, veículo+0xa78); limpa = pausa ou batida do casco
##  no quadro (corpo+0x5a4). Devolve true se o piloto cai (pousou no meio)
func passo(dt: float, pedido: int, no_ar: bool, pode: bool, limpa: bool) -> bool:
	queda = false
	if no_ar or pedido == SOLTA:
		if limpa or not pode:
			fila.clear()
		else:
			var r := pedido
			if r != SOLTA and not livre():
				r = NADA            # com manobra indo não entra outra
			if r != NADA:
				fila.append(r)
	else:
		fila.clear()
	atualizar(dt)
	if not seguro() and not no_ar and pode:
		queda = true
	return queda
