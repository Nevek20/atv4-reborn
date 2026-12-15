extends RefCounted
## Reposição automática fora das caixas (nov/2026): porta do objeto de
## progresso de cada corredor do exe (classe base 0x4d2cc0, vtable 0x5eb940;
## a da corrida 0x4d4b18, vtable 0x5eb8f8; update 0x4d3658). Um por carro
## (o jogador e os 7 rivais têm o mesmo, todos com reposição ligada na RAM).
## pista/ia.gd cria e chama passo() a cada passo da física.
##
## Logic do TrackSetup/RALLYCROSS.xml (lida em 0x1bf6d8; data/pistas/rx01/corrida.json
## "logic"): mWarningStray 4, mCheatingStray 8, mCheatingProgress 30,
## mBackwardLimit 100 (m), mRespotSpeed 40 (mph, o botão).
##
## Fora da pista (+0x7c do rastreio, 0x4d57e0): a distância lateral ao link
## do AIT (eixo de lado do link, medido a partir do PONTO DA LINHA, não do
## centro) que passa da borda: largura esquerda +0x68 / direita +0x6c do AIT,
## interpoladas ao longo do link (0x329620/0x329680). Dentro = 0.
##
## Cada passo (0x4d3658), nesta ordem:
##  - contramão (0x4d58e0): frente do link . direção da velocidade (plano) <
##    -0.5 -> pedido tipo 1 (0.2, 2.0, 3.0);
##  - senão, trapaça ou fora > WarningStray -> pedido tipo 2 (0.2, 0, 3.0).
##    Trapaça: fora > CheatingStray, progresso < aceito - BackwardLimit ou um
##    avanço > CheatingProgress (0x4e0b68); com trapaça o avanço não é aceito;
##  - senão o pedido é apagado (tem que valer em todo passo seguido).
## Pedido (corredor+0x148, 0x4d4ef0 / contagem 0x4d4f60): fase 1 espera a,
## fase 2 espera b (mostra a mensagem; o tipo 1 vira 2 aqui), fase 3 espera
## c com a contagem "- 3, 2, 1" e repõe (0x4d3538 -> 0x15bd28) no último
## progresso aceito. Fora da pista = 3.2 s; contramão = 5.2 s.
## HUD (0x47bb58): tipo 1 WRONG_WAY, 2 Off_Track_Go_Back, 3 MISSED_CHECKPOINT
## (textos do text/15205_en.txt), nas fases 2 e 3.
##
## Checkpoints (nov/2026; o RX01 tem 1, a linha de chegada: AILink 50, fração
## 0.0954 = a face de entrada da caixa, 1.44 m antes do centro). O registro
## aceito (+0x40) guarda o checkpoint pendente (+0x4c): o aceito entrar no link
## dele liga (0x4d50a8 / 0x4d3168). Cada passo, com pendente:
##  - caixa (0x4d3658): |local| <= meias medidas (15.83 x 5.94 x 1.44 m, RAM:
##    o tamanho do XML JÁ É a meia medida) e a frente do carro . frente do
##    link > 0 -> passou (0x4d43f0): apaga o pendente, estado 0 e conta a volta
##    (0x4d50d0: só se andou > 1/4 de volta desde a última, 0x4d2b30);
##  - com avanço > 0 o estado (+0x30) = 0x4d5188: 1 se o rastreio saiu do link
##    ou passou 5 m da face de entrada sem a caixa. Sem pendente, o caminho
##    do aceito até o rastreio (0x4d31f0 / 0x4d32c8) pulando o link do
##    checkpoint também dá 1. Com estado 1 o avanço não é aceito.
##  - estado 1 -> pedido tipo 3 (0.2, 1, 3; 0x4d4808), que passa na frente
##    de um pedido 1/2 andando (0x4d4ef0: vai direto pra fase 2 com 0, 1, 3).
## Repor com pendente além do centro da caixa volta pro começo do link
## (0x4d3fe0), antes da caixa: senão repunha depois dela pra sempre.
##
## Não portado: 2 flags do objeto do corredor (+0x120 +0x24/+0x28, zeradas na
## RAM, quem liga não foi achado), as caixas do 0x543b88 (a lista está vazia no
## RX01) e o ponto salvo de 0.5 em 0.5 s (0x4d44c0; o nosso repõe no aceito).

const PARAMS := {1: [0.2, 2.0, 3.0], 2: [0.2, 0.0, 3.0], 3: [0.2, 1.0, 3.0]}   # 0x4d4808
const PARAMS_3_POR_CIMA := [0.0, 1.0, 3.0]     # 0x4d4ef0: tipo 3 em cima de outro, fase 2
const TEXTO := {1: "Wrong Way", 2: "Off Track, Go Back!", 3: "Missed Checkpoint"}
const CP_PASSOU := 5.0           # 0x4d5188: m depois da face de entrada sem a caixa
const VOLTA_MIN := 0.25          # 0x4d50d0: fração da volta desde a última contada
const MPH := 0.44704

var ia
var logic := {}
var tipo := 0
var fase := 0
var tempo := 0.0
var a := 0.0
var b := 0.0
var c := 0.0
var aceito := 0.0               # último progresso aceito (m de corrida)
var pulo := true                # o 1º passo depois de repor não confere trapaça
var fora := 0.0                 # m além da borda (diagnóstico e testes)
var repostos := 0
var ultimo_tipo := 0            # o tipo do pedido da última reposição (diagnóstico: 1 contramão, 2 fora, 3 checkpoint)
var pend := -1                  # checkpoint pendente no registro aceito (+0x4c), índice em _cps; -1 = nenhum
var pendente: bool:
	get: return pend >= 0
var estado := 0                 # +0x30: 1 = checkpoint perdido
var voltas := 0                 # passagens contadas pela caixa (+0x50, 0x4d50d0)
# voltas da corrida (o corredor da corrida, 0x4d1598 / 0x4d1148): tipo 2
# (RX01) a 1ª passagem só marca a largada (+0x64) e as seguintes gravam; tipo
# 3 e 4 (CL01) toda passagem grava, a 1ª (a da largada, mFirstLapLength) sem
# valer como melhor volta. A chegada é quando as gravadas chegam ao Laps
var voltas_corrida := 0
var largou := true
var volta_vale_melhor := true
# começo de cada volta (0x4d2800), em m desde a largada: D(1) = +0x138
# (mFirstLapLength), D(2) = D(1) + +0x13c (mSecondLapLength), depois
# + mCircuitLength cada; o progresso do exe é o da corrida (na linha da
# volta = D(1) pra todo o grid; contar de onde cada um largou recusava a 1ª
# passagem dos da frente: 8 m < 25% de 54.8 m)
var _d1 := 0.0
var _d2 := 0.0
var _dc := 0.0

# os checkpoints na linha da IA (data/pistas/<pista>/corrida.json "checkpoints"; o
# RX01 tem 1, a CL01 2: o 0 tipo 4 = o da volta, o 1 tipo 1). Cada um:
# trecho (o AILink), s da face de entrada (a fração do link), s do centro
# da caixa, tipo, caixa (posição, eixo de lado, frente = o sentido da
# corrida no trecho, meias medidas: o tamanho do XML, RAM)
var _cps: Array = []
var _cp_de_seg := {}            # trecho -> índice do checkpoint (0x4d3168)
var _i_volta := 0               # o da volta (mLapCheckpoint)
# os do checkpoint da volta (testes e o resto do código)
var _cp_seg: int:
	get: return int(_cps[_i_volta].seg) if _i_volta < _cps.size() else -1
var _cp_ent: float:
	get: return float(_cps[_i_volta].ent) if _i_volta < _cps.size() else 0.0


# CPU: os limites do <Logic> lidos uma vez (antes: 4 buscas por carro e passo)
var _cheat_stray := 8.0
var _backward := 100.0
var _cheat_prog := 30.0
var _warn_stray := 4.0


func _init(ia_, prog: float) -> void:
	ia = ia_
	logic = ia.corrida.dados.get("logic", {})
	_cheat_stray = logic.get("mCheatingStray", 8.0)
	_backward = logic.get("mBackwardLimit", 100.0)
	_cheat_prog = logic.get("mCheatingProgress", 30.0)
	_warn_stray = logic.get("mWarningStray", 4.0)
	var dados: Dictionary = ia.corrida.dados
	var lista: Array = dados.get("checkpoints", [])
	if lista.is_empty() and dados.has("checkpoint"):
		lista = [(dados.checkpoint as Dictionary).merged({"tipo": 2})]
	_i_volta = int(dados.get("checkpoint_volta", 0))
	for cp in lista:
		if not cp.has("link") or ia.linha.size() < 2:
			continue
		# o trecho do checkpoint: o "link k" do AILink ora é o trecho que sai
		# do nó k (RX01 link 50; CL01 link 30: a caixa em 0.13 / 0.63 dele),
		# ora o que chega nele (CL01 link 38, o portão: a caixa em 0.26 do
		# 37 -> 38; no 38 -> 1 ela ficaria 19 m antes). Vale o trecho em que a
		# fração cai em cima da caixa (NOSSO: a regra do exe não foi lida)
		var k_no: int = ia.no_do_link(int(cp.link))
		if k_no < 0:
			continue
		var pos: Vector3 = ia.corrida.mundo(cp.pos)
		var seg := k_no
		var melhor := INF
		for c in [k_no] + ia.anteriores(k_no):
			var q: Vector3 = ia.linha[c].lerp(ia.linha[ia.prox(c)], float(cp.get("fracao", 0.0)))
			if ia._plano(q - pos).length() < melhor:
				melhor = ia._plano(q - pos).length()
				seg = c
		var ab: Vector3 = ia._plano(ia.linha[ia.prox(seg)] - ia.linha[seg])
		var lado: Vector3 = ia.corrida.dir_mundo(cp.row0).normalized()
		var frente: Vector3 = lado.cross(Vector3.UP).normalized()
		if frente.dot(ab) < 0.0:
			frente = -frente
		_cp_de_seg[seg] = _cps.size()
		_cps.append({"seg": seg, "ent": float(ia.acc[seg]) + float(cp.get("fracao", 0.0)) * ab.length(),
			"centro": float(ia._projetar(pos)[0]), "tipo": int(cp.get("tipo", 2)), "pos": pos,
			"lado": lado, "frente": frente, "meia": Vector3(cp.tamanho[0], cp.tamanho[1], cp.tamanho[2])})
	# 0x4d2800 / 0x4d1598
	_dc = float(dados.get("comprimento", ia.comp))
	# com reta da largada (CL01) o grid já está no trecho do 1º checkpoint (o
	# do portão, mFirstCheckpoint): ele começa pendente, senão nunca seria
	# conferido (NOSSO: como o exe inicia o +0x4c não foi lido)
	if ia.n_anel < ia.linha.size():
		var i_pri := int(dados.get("primeiro_checkpoint", -1))
		if i_pri >= 0 and i_pri < _cps.size():
			pend = i_pri
	_d1 = float(dados.get("primeira_volta", _dc))
	_d2 = float(dados.get("segunda_volta", _dc))
	largou = _cps.is_empty() or int(_cps[_i_volta].tipo) != 2
	recomecar(prog)


## depois de repor (0x4d3538: estado 0, pulo; o pendente fica no registro)
func recomecar(prog: float) -> void:
	aceito = prog
	pulo = true
	tipo = 0
	fase = 0
	tempo = 0.0
	estado = 0


## onde repor: o último progresso aceito; com checkpoint pendente e o ponto
## além do centro da caixa, o começo do link dele (0x4d3fe0)
func ponto_repor() -> float:
	if pend >= 0:
		var cp: Dictionary = _cps[pend]
		var s: float = ia.s_loc(aceito + ia.s_linha)
		if ia._seg(s) == cp.seg and s >= float(cp.centro):
			return aceito - (s - float(ia.acc[cp.seg]))
	return aceito


## trecho da linha com a volta (pra comparar links de voltas diferentes); na
## reta da largada (s < 0 com ela): negativo, -1 no último trecho dela
func _seg_g(prog: float) -> int:
	var s: float = prog + ia.s_linha
	if s < 0.0 and ia.n_anel < ia.linha.size():
		return ia._seg(s) - ia.linha.size()
	var v := floorf(s / ia.comp)
	return int(v) * ia.n_anel + ia._seg(s - v * ia.comp)


## o nó da linha de um trecho do _seg_g
func _no(g: int) -> int:
	return ia.linha.size() + g if g < 0 else posmod(g, ia.n_anel)


## um passo; devolve true quando é pra repor (em aceito)
func passo(r: Dictionary, car: RigidBody3D, dt: float) -> bool:
	var d: Vector3
	var cpp = ia.get("_cpp")
	if cpp:
		# a mesma geometria em C++ (fisica_cpp/src/linha_ia.cpp fora)
		var g: PackedFloat64Array = cpp.fora(r.prog, ia.s_linha, car.global_position)
		fora = g[0]
		d = Vector3(g[1], 0.0, g[2])
	else:
		var g: Array = _fora_gd(r.prog, car.global_position)
		fora = g[0]
		d = g[1]
	# caixa do checkpoint pendente (antes do aceite, 0x4d3658)
	if pend >= 0 and _na_caixa(car, d):
		_passou_caixa()
	# trapaça e progresso aceito
	var trapaca: bool = fora > _cheat_stray
	var delta: float = r.prog - aceito
	if not pulo:
		if delta < -_backward:
			trapaca = true
		if delta > _cheat_prog:
			trapaca = true
	if delta > 0.0:
		estado = _estado_cp(r.prog)
		if (pulo or not trapaca) and estado == 0:
			_aceitar(r.prog)
	pulo = false
	# pedido
	var lv: Vector3 = car.linear_velocity
	var v := Vector3(lv.x, 0.0, lv.z)
	if estado != 0:
		_pedir(3)
	elif v.length() > 1e-3 and d.dot(v.normalized()) < -0.5:
		_pedir(1)
	elif trapaca or fora > _warn_stray:
		_pedir(2)
	else:
		tipo = 0
		fase = 0
		tempo = 0.0
	return _contar(dt)


## quanto o ponto p passou da borda do AIT e a direção do trecho: [fora, d]
## (o fora do linha_ia.cpp é o mesmo)
func _fora_gd(prog: float, p: Vector3) -> Array:
	var s: float = ia.s_loc(prog + ia.s_linha)
	var i: int = ia._seg(s)
	var j: int = ia.prox(i)
	var pa: Vector3 = ia.linha[i]
	var pb: Vector3 = ia.linha[j]
	var d := Vector3(pb.x - pa.x, 0.0, pb.z - pa.z)
	var l := d.length()
	d = d / maxf(l, 1e-6)
	var t := clampf(Vector3(p.x - pa.x, 0.0, p.z - pa.z).dot(d) / maxf(l, 1e-6), 0.0, 1.0)
	# lado do jogo (x, z) = (d.z, -d.x) do link; no mundo (z - 1024, y, x):
	# lat = dz_mundo * d.x - dx_mundo * d.z
	var lat: float = (p.z - pa.z) * d.x - (p.x - pa.x) * d.z
	var esq: float = lerpf(ia.esq[i], ia.esq[j], t)
	var dir_: float = lerpf(ia.dir[i], ia.dir[j], t)
	return [esq - lat if lat < esq else (lat - dir_ if lat > dir_ else 0.0), d]


## 0x4d5188: checkpoint pendente e o rastreio já fora do link dele ou mais de
## 5 m depois da face de entrada -> 1 (perdido)
func _estado_cp(prog: float) -> int:
	if pend < 0:
		return 0
	if _seg_g(prog) != _seg_g(aceito):
		return 1
	var s: float = ia.s_loc(prog + ia.s_linha)
	return 1 if s - float(_cps[pend].ent) > CP_PASSOU else 0


## 0x4d31f0 / 0x4d32c8 e o aceite (0x4d50a8): o caminho do link aceito até o
## do rastreio não pode pular o link de um checkpoint (o aceito só se ele
## estiver pendente; o do rastreio não conta). Entrar num link liga o
## pendente = o checkpoint daquele link (0x4d3168), ou nenhum
func _aceitar(prog: float) -> void:
	var a := _seg_g(aceito)
	var t := _seg_g(prog)
	if t != a and not _cps.is_empty():
		var i0 := a if pend >= 0 else a + 1
		for g in range(i0, t):
			if _cp_de_seg.has(_no(g)):
				estado = 1
				return
		pend = int(_cp_de_seg.get(_no(t), -1))
	aceito = prog


## dentro da caixa do checkpoint (eixos e meias medidas da RAM; a posição do
## corpo) e de frente pro sentido do link aceito (a frente do carro)
func _na_caixa(car: RigidBody3D, d: Vector3) -> bool:
	var cp: Dictionary = _cps[pend]
	var r: Vector3 = car.global_position - cp.pos
	var m: Vector3 = cp.meia
	if absf(r.dot(cp.lado)) > m.x or absf(r.y) > m.y or absf(r.dot(cp.frente)) > m.z:
		return false
	return car.global_transform.basis.z.dot(d) > 0.0


## 0x4d43f0 + 0x4d50d0: apaga o pendente e o estado; a volta conta se o
## checkpoint é de tipo 2..4 (o 1 é intermediário: CL01 no portão) e andou
## mais de 1/4 dela desde a última (0x4d2b30)
func _passou_caixa() -> void:
	var tipo_cp := int(_cps[pend].tipo)
	pend = -1
	estado = 0
	if tipo_cp < 2 or tipo_cp > 4:
		return
	var p: float = aceito + _d1        # o progresso do exe: na linha vale D(1) pra todos
	var a0 := d_volta(voltas)
	if (p - a0) / maxf(d_volta(voltas + 1) - a0, 1e-3) <= VOLTA_MIN:
		return
	voltas += 1
	# 0x4d1598: o corredor da corrida grava (ou não) a volta pelo tipo
	if tipo_cp == 2 and not largou:
		largou = true
		return
	volta_vale_melhor = tipo_cp != 4 or voltas_corrida > 0
	voltas_corrida += 1


## 0x4d2800: onde a volta n começa (m desde a largada)
func d_volta(n: int) -> float:
	if n < 1:
		return 0.0
	if n == 1:
		return _d1
	return _d1 + _d2 + float(n - 2) * _dc


## voltas fechadas pro resto do código (-1 antes de largar, no tipo 2)
func passagens() -> int:
	return voltas_corrida if largou else -1


func _pedir(k: int) -> void:
	if tipo != 0:
		if k == 3 and tipo != 3:
			tipo = 3
			fase = 2
			tempo = 0.0
			a = PARAMS_3_POR_CIMA[0]
			b = PARAMS_3_POR_CIMA[1]
			c = PARAMS_3_POR_CIMA[2]
		return
	tipo = k
	fase = 1
	tempo = 0.0
	a = PARAMS[k][0]
	b = PARAMS[k][1]
	c = PARAMS[k][2]


func _contar(dt: float) -> bool:
	if fase == 0:
		return false
	tempo += dt
	if fase == 1 and tempo >= a:
		fase = 2
		tempo = 0.0
	elif fase == 2 and tempo >= b:
		fase = 3
		tempo = 0.0
		if tipo == 1:
			tipo = 2
	elif fase == 3 and tempo >= c:
		ultimo_tipo = tipo
		tipo = 0
		fase = 0
		tempo = 0.0
		repostos += 1
		return true
	return false


## mensagem do HUD (fases 2 e 3; na 3 com a contagem)
func texto() -> String:
	if fase < 2 or not TEXTO.has(tipo):
		return ""
	if fase == 3:
		return "%s - %d" % [TEXTO[tipo], clampi(int(c - tempo) + 1, 1, int(c))]
	return TEXTO[tipo]


## o botão de reposição (0x158f.. no update do corredor): só abaixo de
## mRespotSpeed (17.88 m/s = 40 mph, |v| do corpo); acima, "Too Fast For Respot"
func pode_botao(car: RigidBody3D) -> bool:
	return car.linear_velocity.length() < logic.get("mRespotSpeed", 40.0) * MPH
