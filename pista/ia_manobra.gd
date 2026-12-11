extends RefCounted
## Rival de ATV fazendo manobra (dez/2026, item 2 da lista do Matheus: "a IA
## faz manobras?"). Porta do objeto de manobra do piloto da IA (piloto+0x16c,
## construtor 0x3507b8, zera no 0x3511a0, máquina 0x350858; mapa no
## engenharia_reversa, "Manobra da IA"). O pedido sai como o do jogador:
## índice da AirTrick pra começar, -2 pra soltar (0x34ed10 copia o +0x2c do
## piloto pro +0x30 do controle e o 0x158a18 põe na fila do controlador).
##
## Estados (+4):
##   0 esperando: piloto em cima, ALTO (> 2 m do chão, veículo+0xae4 copiado
##     pro +0xf0 do objeto da rota pelo 0x3667e0) e subindo > 10 mph -> 1;
##   1 decolou: prevê o tempo no ar (0x350ee8) -> 2;
##   2 escolhendo: o tempo no ar desconta; acha uma que caiba (0x350bc8) ->
##     pede o índice, 3; nenhuma cabe -> 6 (uma tentativa por pulo);
##   3 indo: depois da ida (manobra +0x54) -> 4; ficou baixo (< 2 m) -> solta
##     (-2), 5;
##   4 segurando: soltar (-2) depois do sorteado ou pousando -> 5;
##   5 voltando: pousou -> 0; passou a volta (+0x58) -> 6;
##   6 espera pousar -> 0.
## Sem piloto em cima: 1..5 vão pro 6. Ficar baixo no 1 ou 2 também.
##
## Não portado: o encadeamento (+0x28, ligado pelo slot +0x64 da vtable
## 0x5ae0d0; ninguém achado que chame, 0 na RAM) e o "segurar até pousar"
## (+0x20 e +0x1c; o 0x3511a0 zera o +0x20 e ninguém liga).

const Manobras := preload("res://carro/fisica/manobras.gd")

const ALTURA := 2.0             # m: veículo+0xae4 > 2.0 (0x350858)
const SUBINDO := 4.4694443      # m/s (10 mph): velocidade pra cima no estado 0
const ALCANCE := 10.0           # m: o 0x203fd0 procura o chão 10 m pra baixo
const PASSOS := 7               # 0x350ee8: até 7 passos de trajetória
const MARGEM := 0.5             # s tirados do tempo no ar previsto
const SEGURA_MAX := 3.0         # s: teto do tempo segurando sorteado (0x350bc8)

var tabela: Array               # +0x24: as AirTricks do grupo (piloto do veículo +0xa6c +0x98 +8)
var t_min := 0.0                # tabela +0x10: menor ida + volta (0.916 s no ATV, RAM)
var t_max := 0.0                # tabela +0xc: maior ida + volta (1.8 s); o passo da previsão = 2 x / 8
var est := 0                    # +4
var idx := -1                   # +8: a escolhida
var segura := 0.0               # +0xc: quanto segurar (sorteado)
var tr = null                   # +0x10: a manobra (Dictionary do manobras.gd)
var t := 0.0                    # +0x14: relógio do estado
var t_ar := 0.0                 # +0x18: tempo no ar que sobra (previsto - o que passou)
var _n_reset := -1


func _init(grupo := "ATV") -> void:
	tabela = Manobras.tabela_de(grupo)
	t_min = INF
	t_max = 0.0
	for m in tabela:
		var d: float = m.t_ida + m.t_volta
		t_min = minf(t_min, d)
		t_max = maxf(t_max, d)


## 0x3511a0 (o piloto da IA zerando: largada e reposição)
func zerar() -> void:
	est = 0
	idx = -1
	segura = 0.0
	tr = null
	t = 0.0
	t_ar = 0.0


## altura do corpo acima do chão (veículo+0xae4, 0x203fd0): só sem roda no
## chão; sem chão nos 10 m de baixo = -9e30 (aqui -INF). O chão é o relevo
## (o jogo consulta o mundo estático; as rampas das pistas são relevo)
static func altura(car) -> float:
	if int(car.grounded) > 0:
		return 0.0
	var tr_ = car.terrain
	if tr_ == null:
		return -INF
	var p: Vector3 = car.global_position
	var a: float = p.y - tr_.height_at(p.x, p.z)
	return a if a <= ALCANCE else -INF


## 0x350ee8: tempo no ar previsto. Anda a trajetória com a gravidade do corpo
## (corpo+0x710 = a da cena x a escala do XML: -9.81, -10.2 caindo, RAM; o
## get_gravity() do Godot já vem com o gravity_scale) em passos de
## 2 x t_max / 8 (0.45 s) até cair abaixo do chão; - 0.5 s de folga
func prever(car) -> float:
	var p: Vector3 = car.global_position
	var v: Vector3 = car.linear_velocity
	var g: Vector3 = car.get_gravity()
	var tr_ = car.terrain
	if tr_ == null:
		return 0.0
	if tr_.height_at(p.x, p.z) > p.y:
		return 0.0
	var h := (t_max + t_max) * 0.125
	var tt := 0.0
	for _k in PASSOS:
		v += g * h
		p += v * h
		tt += h
		if p.y < tr_.height_at(p.x, p.z):
			return tt - h - MARGEM
	return tt - MARGEM


## 0x350bc8: com tempo no ar >= t_min, as ligadas que cabem (ida + volta +
## (volta - SafeFrame x 0.04) < tempo); sorteia o índice floor(u x (n - 1))
## (o jogo: a última das que cabem só sai quando é a única) e o tempo
## segurando min(sobra, 3) x u. Sorteio no rng da IA
func escolher(rng: RandomNumberGenerator) -> bool:
	if t_ar < t_min:
		return false
	var cabem: Array[int] = []
	for i in tabela.size():
		var m: Dictionary = tabela[i]
		if m.ativa and _dura(m) < t_ar:
			cabem.append(i)
	if cabem.is_empty():
		return false
	idx = cabem[int(rng.randf() * float(cabem.size() - 1))]
	tr = tabela[idx]
	var sobra := t_ar - _dura(tr)
	segura = minf(sobra, SEGURA_MAX) * rng.randf()
	return true


static func _dura(m: Dictionary) -> float:
	return m.t_ida + m.t_volta + (m.t_volta - m.q_seguro * Manobras.QUADRO)


## um passo de física do rival (0x34faf8 -> 0x350858): devolve o pedido
## (índice da manobra, -1 nada, -2 soltar)
func passo(dt: float, car, rng: RandomNumberGenerator) -> int:
	if tabela.is_empty():
		return Manobras.NADA
	if int(car.n_reset) != _n_reset:
		_n_reset = int(car.n_reset)
		zerar()
	var alto := altura(car) > ALTURA
	var em_cima: bool = car.piloto_no_carro
	var no_ar := int(car.grounded) == 0
	match est:
		0:
			if em_cima and alto and car.linear_velocity.y > SUBINDO:
				est = 1
			return Manobras.NADA
		1:
			if em_cima and alto:
				t_ar = prever(car)
				est = 2
				return Manobras.NADA
		2:
			t_ar -= dt
			if em_cima and alto and escolher(rng):
				est = 3
				t = 0.0
				return idx
		3:
			t += dt
			if em_cima:
				if alto:
					if t < tr.t_ida:
						return Manobras.NADA
					est = 4
					t_ar -= t
					t -= tr.t_ida
					return Manobras.NADA
				t = 0.0
				est = 5
				return Manobras.SOLTA
		4:
			t += dt
			if em_cima:
				if no_ar and t < segura:
					return Manobras.NADA
				t = 0.0
				est = 5
				return Manobras.SOLTA
		5:
			t += dt
			if em_cima:
				if not no_ar:
					zerar()
					return Manobras.NADA
				if t < tr.t_volta:
					return Manobras.NADA
		6:
			if no_ar:
				return Manobras.NADA
			zerar()
			return Manobras.NADA
	est = 6
	return Manobras.NADA
