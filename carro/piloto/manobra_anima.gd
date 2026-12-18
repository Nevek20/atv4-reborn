extends RefCounted
## Animação da manobra no piloto (ATV e moto: o 0x18b9a8 e o 0x18c5a0
## atualizam o mesmo nó), porta do nó de manobra do jogo
## (0x191de8; docs/engenharia_reversa.md, "Manobras do ATV", animação):
##  - 0x192050 a cada quadro: com manobra nova no controlador (piloto+0x2dc)
##    e o nó parado, começa (0x1921c0); controlador voltando, solta
##    (0x192238); o controlador acabou antes de soltar, solta também;
##  - fases (+0x1c), avançadas quando o clipe chega no fim (0x1922a0):
##    1 entra (principal de 0 até TrickFrame x 0.04 na TrickSpeedFactor,
##      pilotagem -> principal em 0.1 s);
##    3 / 2 segurando: principal vai do TrickFrame (depois LoopFrame) até o
##      fim do clipe e volta até o LoopFrame, vai e volta, com a velocidade
##      sorteada (0x191230: TSF x (0.2 + 0.5 u); 0x191590 / 0x1913e8: TSF x
##      (0.1 + 0.5 u), u em 0..1; RAM 0xd0d900 +0x78 = 0.1, +0x7c = 0.6);
##    4 soltou: saída parada no ReturnFrame, principal -> saída em 0.1 s;
##    5 saída: ReverseOut 1 = o clipe de trás pra frente do ReturnFrame até
##      o BlendFrame; senão pra frente até o fim - BlendFrame (ReturnSpeedFactor);
##    6 últimos BlendFrame quadros e saída -> pilotagem em BlendFrame x 0.04
##      + 0.1 s; acabou: 0 (só pilotagem).
##  - IK das mãos: máscara de 4 bits (0x1a13a8: 0xf; 1 mão esquerda, 2 mão
##    direita, 4 e 8 os pés), refeita no começo e mudada pelos eventos
##    IK_Control dos clipes (0x192430 -> 0x1a13e8; tocando de trás pra
##    frente o evento inverte). Sem manobra no nó vale 0xf (0x1920f8). Cada
##    mão leva 0.05 s pra entrar ou sair (0x19f5e0 -> 0x194bb0).
## Saída pro piloto (pose_atv): [a, b, w] da mistura (0 pilotagem, 1
## principal, 2 saída), clipe e tempo das 2 trilhas, peso do IK por mão.

const Manobras := preload("res://carro/fisica/manobras.gd")
const QUADRO := 0.04
const MISTURA := 0.1            # RAM 0xd0d900 +0x4c (0x191100, 0x191738)
const VEL_MIN := 0.1            # +0x78
const VEL_MAX := 0.6            # +0x7c
const IK_TEMPO := 0.05          # 0x19f5e0: 0x3d4ccccd
const MASCARA := 0xf
const PILOTAGEM := 0
const PRINCIPAL := 1
const SAIDA := 2

static var _grupos := {}        # grupo -> {nome -> {"dur", "eventos"}}

var est := 0                    # +0x1c
var pedido := 0                 # +0x20: 0 nada, 1 tocando, 2 soltou
var tr = null                   # +0x18 (a manobra da tabela; zera quando o controlador acaba)
var dados = null                # tocador +0x10 (0x191018): a AnimData que as fases usam até o fim
var mascara := MASCARA          # +0x24 [1]
var ik := PackedFloat32Array([1.0, 1.0])   # peso do IK: [mão direita, mão esquerda]
var trilhas := [{}, {}]         # principal, saída: clipe, t, alvo, vel, tras, avisa, eventos
var mix := {"a": PILOTAGEM, "b": PILOTAGEM, "w": 0.0, "dur": 0.0, "t": 0.0, "fim": 0}
var rng := RandomNumberGenerator.new()
var _clipes := {}               # os clipes do grupo (ATV_Stunts / Bike_Stunts)


func _init(semente := 4321, grupo := "ATV") -> void:
	rng.seed = semente            # cosmético (velocidade do vai e volta)
	_clipes = clipes_de(grupo)


## data/manobras_<atv|moto>.json: duração e eventos de cada clipe
static func clipes_de(grupo: String) -> Dictionary:
	if not _grupos.has(grupo):
		_grupos[grupo] = {}
		var f := FileAccess.open(String(Manobras.ARQ_CLIPES.get(grupo, "")), FileAccess.READ) \
			if Manobras.ARQ_CLIPES.has(grupo) else null
		if f:
			var js = JSON.parse_string(f.get_as_text())
			if js is Dictionary:
				_grupos[grupo] = js.get("clipes", {})
	return _grupos[grupo]


static func dur(nome: String, grupo := "ATV") -> float:
	return float(clipes_de(grupo).get(nome, {}).get("dur", 0.0))


func _dur(nome: String) -> float:
	return float(_clipes.get(nome, {}).get("dur", 0.0))


func tocando() -> bool:
	return est != 0


## 0x192050 + o relógio das trilhas e da mistura: m = carro/fisica/manobras.gd
func passo(dt: float, m) -> void:
	if m != null:
		if m.tr == null:
			if pedido != 1:
				tr = null
			else:
				soltar()
		elif pedido == 0:
			if not is_same(m.tr, tr):
				comecar(m.tr)
		elif m.voltando:
			soltar()
	_andar(dt)
	# IK: máscara do nó (sem manobra, tudo) -> peso de cada mão em 0.05 s
	var mk := MASCARA if tr == null else mascara
	var alvo := [1.0 if mk & 2 else 0.0, 1.0 if mk & 1 else 0.0]
	for k in 2:
		ik[k] = move_toward(ik[k], alvo[k], dt / IK_TEMPO)


## queda / reposição (0x192160): volta pra pilotagem na hora
func abortar() -> void:
	est = 0
	pedido = 0
	tr = null
	dados = null
	mascara = MASCARA
	trilhas = [{}, {}]
	mix = {"a": PILOTAGEM, "b": PILOTAGEM, "w": 0.0, "dur": 0.0, "t": 0.0, "fim": 0}
	ik = PackedFloat32Array([1.0, 1.0])


## 0x1921c0
func comecar(t: Dictionary) -> void:
	est = 1
	pedido = 1
	tr = t
	dados = t
	mascara = MASCARA             # 0x1a13d8
	_tocar(PRINCIPAL, String(t.clipe), 0.0, int(t.q_ida) * QUADRO, float(t.vel_ida), false, true)
	_misturar(PILOTAGEM, PRINCIPAL, MISTURA, 2)


## 0x192238
func soltar() -> void:
	pedido = 2
	if est == 2 or est == 3:
		est = 4
		_para_saida()


## 0x191738: saída parada no ReturnFrame e principal -> saída em 0.1 s
func _para_saida() -> void:
	_parar(SAIDA, String(dados.saida), int(dados.q_volta) * QUADRO)
	_misturar(PRINCIPAL, SAIDA, MISTURA, 1)


## 0x1922a0: o clipe (ou a mistura) chegou no fim
func _avancar() -> void:
	match est:
		1:
			if pedido == 2:
				est = 4
				_para_saida()
			else:
				est = 3
				_fixar(PRINCIPAL)
				_tocar(PRINCIPAL, String(dados.clipe), int(dados.q_ida) * QUADRO, _dur(dados.clipe),
					float(dados.vel_ida) * (VEL_MIN + 0.1 + (VEL_MAX - VEL_MIN) * rng.randf()), false, true)
		2:
			est = 3
			_tocar(PRINCIPAL, String(dados.clipe), int(dados.q_loop) * QUADRO, _dur(dados.clipe),
				float(dados.vel_ida) * (VEL_MIN + (VEL_MAX - VEL_MIN) * rng.randf()), false, true)
		3:
			est = 2
			_tocar(PRINCIPAL, String(dados.clipe), int(dados.q_loop) * QUADRO, _dur(dados.clipe),
				float(dados.vel_ida) * (VEL_MIN + (VEL_MAX - VEL_MIN) * rng.randf()), true, true)
		4:
			est = 5
			_fixar(SAIDA)
			var s := String(dados.saida)
			if int(dados.reverso) == 1:      # 0x1918d8
				_tocar(SAIDA, s, int(dados.q_mistura) * QUADRO, int(dados.q_volta) * QUADRO, float(dados.vel_volta), true, true)
			else:
				_tocar(SAIDA, s, int(dados.q_volta) * QUADRO, _dur(s) - int(dados.q_mistura) * QUADRO,
					float(dados.vel_volta), false, true)
		5:
			est = 6
			var s := String(dados.saida)
			var bf := int(dados.q_mistura) * QUADRO
			if int(dados.q_mistura) < 1:     # 0x191a48
				_parar(SAIDA, s, 0.0 if int(dados.reverso) == 1 else _dur(s))
			elif int(dados.reverso) == 1:
				_tocar(SAIDA, s, 0.0, bf, float(dados.vel_volta), true, false)
			else:
				_tocar(SAIDA, s, _dur(s) - bf, _dur(s), float(dados.vel_volta), false, false)
			_misturar(SAIDA, PILOTAGEM, bf + MISTURA, 1)   # 0x191c30
		6:
			est = 0                       # 0x192118
			pedido = 0
			_fixar(PILOTAGEM)


## 0x22f3e8: toca de t0 a t1 (tras = do t1 pro t0), avisa no fim. k =
## PRINCIPAL ou SAIDA (a trilha k - 1)
func _tocar(k: int, clipe: String, t0: float, t1: float, vel: float, tras: bool, avisa: bool) -> void:
	trilhas[k - 1] = {"clipe": clipe, "t": t1 if tras else t0, "alvo": t0 if tras else t1,
		"vel": vel, "tras": tras, "avisa": avisa, "eventos": true, "fim": false}


## 0x22f200 (modo 8): parada num tempo, sem eventos
func _parar(k: int, clipe: String, t: float) -> void:
	trilhas[k - 1] = {"clipe": clipe, "t": t, "alvo": t, "vel": 0.0, "tras": false, "avisa": false,
		"eventos": false, "fim": true}


## 0x230780: mistura de a pra b em dur s (fim: 1 avança, 2 fica no b)
func _misturar(a: int, b: int, d: float, fim: int) -> void:
	mix = {"a": a, "b": b, "w": 0.0, "dur": d, "t": 0.0, "fim": fim}


## 0x1911c0 / 0x191868 / 0x191d78: só uma entrada
func _fixar(k: int) -> void:
	mix = {"a": k, "b": k, "w": 1.0, "dur": 0.0, "t": 0.0, "fim": 0}


## 0x19bb00 avalia a árvore PUXANDO da raiz: só anda (tempo, eventos e
## aviso do fim, 0x22f570) a trilha que é entrada da mistura de agora.
## Depois do 0x191868 (fase 5) e na 6 a principal fica fora e para: o vai e
## volta não avisa mais (avisando, pulava a saída ou cortava a volta pra
## pilotagem e o piloto voltava num quadro)
func _andar(dt: float) -> void:
	var avancar := false
	for k in 2:
		var tk: Dictionary = trilhas[k]
		if tk.is_empty() or bool(tk.fim):
			continue
		if k + 1 != int(mix.a) and k + 1 != int(mix.b):
			continue
		var t0 := float(tk.t)
		var t1: float
		if bool(tk.tras):
			t1 = maxf(t0 - float(tk.vel) * dt, float(tk.alvo))
		else:
			t1 = minf(t0 + float(tk.vel) * dt, float(tk.alvo))
		if bool(tk.eventos):
			_eventos(String(tk.clipe), t0, t1, bool(tk.tras))
		tk.t = t1
		if t1 == float(tk.alvo):
			tk.fim = true
			if bool(tk.avisa):
				avancar = true
	if float(mix.dur) > 0.0 and float(mix.w) < 1.0:
		mix.t = float(mix.t) + dt
		mix.w = minf(float(mix.t) / float(mix.dur), 1.0)
		if float(mix.w) >= 1.0:
			match int(mix.fim):
				1:
					avancar = true
				2:
					_fixar(int(mix.b))      # 0x1923f0
	if avancar:
		_avancar()


## eventos IK_Control cruzados de t0 pra t1 (0x192430 -> 0x1a13e8)
func _eventos(clipe: String, t0: float, t1: float, tras: bool) -> void:
	for e in _clipes.get(clipe, {}).get("eventos", []):
		if String(e[1]) != "IK_Control":
			continue
		var te := float(e[0])
		var cruzou := (te > t0 and te <= t1) if not tras else (te < t0 and te >= t1)
		if cruzou:
			mascara = codigo_ik(mascara, int(e[2]), 1 if tras else 0)


## 0x1a13e8: código do evento (par liga, ímpar desliga; flags bit 0 =
## tocando ao contrário inverte, bit 1 = espelhado troca os lados)
static func codigo_ik(m: int, v: int, flags := 0) -> int:
	if flags & 1:
		v = v - 1 if v & 1 else v + 1
	var bits := {0: 2, 1: 2, 2: 1, 3: 1, 4: 3, 5: 3, 6: 8, 7: 8, 8: 4, 9: 4, 10: 0xc, 11: 0xc, 12: 0xf, 13: 0xf}
	if flags & 2:
		bits = {0: 1, 1: 1, 2: 2, 3: 2, 4: 3, 5: 3, 6: 4, 7: 4, 8: 8, 9: 8, 10: 0xc, 11: 0xc, 12: 0xf, 13: 0xf}
	if not bits.has(v):
		return m
	return (m & ~int(bits[v])) if v & 1 else (m | int(bits[v]))


## descrição pro piloto (pose_atv): [a, b, w, clipe principal, t,
## clipe da saída, t, IK direita, IK esquerda]; vazio = só pilotagem
func pose() -> Array:
	if est == 0 and float(ik[0]) >= 1.0 and float(ik[1]) >= 1.0:
		return []
	var p: Dictionary = trilhas[0]
	var s: Dictionary = trilhas[1]
	return [int(mix.a), int(mix.b), float(mix.w), String(p.get("clipe", "")), float(p.get("t", 0.0)),
		String(s.get("clipe", "")), float(s.get("t", 0.0)), float(ik[0]), float(ik[1])]
