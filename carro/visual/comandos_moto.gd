extends Node3D
## Comandos da moto se mexendo (melhoria NOSSA, "comandos_moto", o Matheus
## pediu dez/2026): a manopla direita gira com o acelerador e a mão vai
## junto, as manetes de freio (direita) e embreagem (esquerda) puxam com os
## dedos, e os pedais de freio (pé direito) e câmbio (pé esquerdo) mexem com
## o pé. No jogo o guidão é uma malha só, parada, a moto não tem pedal e o
## piloto não mexe mão nem pé.
##
## Os 3 guidões das motos (18990, 18999 e 18981) têm as peças soltas na
## malha (pedaços sem vértice em comum com o resto): as manoplas (48 e 52
## faces, cilindro de 6 cm) e as manetes (40 faces cada, na frente delas).
## Os das motos antigas (bônus, 18966 e 18972) também: manoplas de 51 e 44
## faces e manetes de 20; o da Cyclone tem o protetor de mão solto também
## (fica no guidão, parado).
## Aqui elas saem da malha do guidão e viram nós próprios, presos nela (giram
## com a direção), cada um no seu pivô:
##  - manopla direita: eixo = do centro da ponta de dentro pro da de fora;
##    acelerando, o topo vem pro piloto (o jogo é mão esquerda: frame do jogo);
##  - manete: pivô na ponta de dentro (o suporte), eixo de lado da manete e
##    da direção do piloto, a ponta vem pra manopla (pro piloto, z -).
## Comandos = os botões do piloto: freio = o que ele aperta (car.freio_mao,
## sem o freio que o jogo segura parado: parado as manetes ficavam puxadas
## e o botão não mudava nada), embreagem = o botão dela (car.emb_in, o
## Espaço) ou a troca de marcha (o câmbio trocando, car.shift_to != gear, e
## mais EMB_TROCA depois: a 1ª versão puxava pelo 1 - car.clutch, que fica
## aberta parado; o Matheus sentiu falta dela na troca). Só o indicador vai pra manete (motocross), o resto fica fechado
## na manopla. Tudo anda em mola crítica (sai devagar e assenta sem passar):
## o dedo chega na manete e ela vem junto com ele.
## Pedais (o modelo do jogo não tem: desenho nosso, metal escuro). Na pose
## de pilotar a bota fica apoiada na pedaleira (o arco em cima da barra) e
## é a mesma nas 10 motos (muda até 7 mm com a moto parada mais ou menos
## empinada no chão; com a moto inclinando ela anda até uns 8 cm, é a
## animação do jogo). Pedal do freio girando no eixo da pedaleira, o braço
## por dentro e por baixo da bota e a sapata por baixo da sola (deitada como
## ela); alavanca do câmbio com o eixo no motor na frente da pedaleira, por
## dentro da bota, e a pontinha por cima do dedão do pé esquerdo. Giram de
## lado (eixo x). Freio = o mesmo dos dois freios do jogo; câmbio = um toque
## a cada troca (subindo o dedão levanta, descendo abaixa). O pé rola na
## pedaleira junto e a perna acompanha (piloto.girar_pe), só com o pé nela
## (parado o piloto põe os pés no chão).
##
## Frame da malha do guidão = pontos do jogo. As malhas novas (o guidão sem as
## peças e as peças) ficam guardadas por malha do jogo: os rivais com a mesma
## moto usam as mesmas. COMANDOS_MOTO_FIXO=acel,freio,embreagem[,câmbio]
## fixa os comandos (prints; acel, freio e embreagem 0..1, câmbio 1 = a
## alavanca em cima, -1 = embaixo).

## molas críticas (o Matheus: "falta uma fluidez"; a 1ª versão ia atrás do
## botão numa exponencial de 0.05 s e o teclado, 0 ou 1, fazia a peça
## saltar): w em rad/s, 90% do caminho em 3.89 / w segundos
const W_ACEL := 24.0            # manopla: 0.16 s
const W_MANETE := 18.0          # manete puxando e voltando: 0.22 s
const W_DEDO := 26.0            # o dedo da manopla pra manete e de volta: 0.15 s
const W_PE := 16.0              # pedal do freio, o pé e o pé saindo da pedaleira: 0.24 s
## a manete só vem com o dedo nela: da metade do caminho do dedo em diante
const DEDO_PEGA := 0.5
## dedos que vão pra manete: só o indicador (motocross: 1 dedo no freio e na
## embreagem, o resto fechado na manopla). O indicador e o anelar (que leva os
## 3 de fora) juntos deixavam a mão aberta: o Matheus reprovou
const DEDOS := ["index"]
## giro da manopla acelerando tudo (as de verdade: 1/4 de volta, as de
## motocross de giro rápido uns 70°)
const CURSO_ACEL := deg_to_rad(70.0)
## a mão gira junto em volta da manopla só esse tanto (o resto a luva
## escorrega na manopla): o pulso desce e o braço acompanha. A mão inteira
## presa na manopla levava o pulso 7 cm pra baixo a 40°
const MAO_ACEL := deg_to_rad(25.0)
const CURSO_MANETE := deg_to_rad(12.0)   # manete puxada até encostar perto da manopla
## ponta do dedo: em cima da manete, logo atrás da quina da frente (m, frame
## dela) e a junta do meio pro alto e pra frente. O nó dos dedos fica 7 cm
## acima e atrás da manete e o dedo tem 10 cm: na frente ou embaixo dela ele
## não alcança (sai esticado). Com (0, 13 mm, 3 mm) a pele do indicador
## ficava a 3.3-5 mm da manete do freio e 5-8.6 mm da embreagem (o Matheus:
## "o dedo não alcança a manete da embreagem"); assim fica a 1.0-1.6 mm nas
## 10 motos, sem entrar nela (teste_comandos_moto, pela pele do dedo)
const DEDO_FRENTE := Vector3(0.0, 0.008, -0.003)
const DEDO_POLO := Vector3(0.0, 0.05, 0.03)

static var _cache := {}         # malha do guidão do jogo -> divisão (_dividir)
## pedais (frame do jogo, medidos na pele das botas na pose de pilotar com
## a moto parada no chão: sola direita sob a sapata em y 0.245 a 0.251,
## deitada 8.4° de lado e 9.7° pra frente; topo do dedão esquerdo em y 0.323
## a 0.333 em (-0.265, -0.05); pedaleira = barra em y 0.27 a 0.30 e z -0.21
## a -0.19, placa do quadro em x +-0.12). O piloto senta no ARSE (o mesmo
## nas 10): numa moto com outro ARSE as botas e os pedais andam junto
## (desloc; a Cyclone senta 10 cm mais pra trás)
const ARSE_10 := Vector3(0.0, 1.078, -0.278)
const PEDALEIRA := Vector2(0.283, -0.2)    # eixo da pedaleira (y, z): o pé rola nele
const FREIO_PIVO := Vector3(0.135, 0.283, -0.2)    # no eixo da pedaleira (o cubo fica dentro dela)
## o braço: joelhos (por dentro e por baixo da bota) e a ponta (dentro da sapata)
const FREIO_BRACO: Array[Vector3] = [Vector3(0.15, 0.245, -0.15), Vector3(0.195, 0.228, -0.085),
	Vector3(0.222, 0.232, -0.06)]
const FREIO_SAPATA_C := Vector3(0.245, 0.2387, -0.06)  # meio (topo 1 a 7 mm abaixo da sola)
const FREIO_SAPATA := Vector3(0.05, 0.01, 0.03)
const FREIO_SAPATA_N := Vector3(-0.148, 1.0, 0.171)    # normal da sola ali
const CAMBIO_PIVO := Vector3(-0.125, 0.295, -0.14)
const CAMBIO_PONTA := Vector3(-0.23, 0.345, -0.05)     # meio da pontinha (1 a 9 mm do dedão)
const CAMBIO_PINO := Vector2(0.008, 0.05)              # raio e comprimento da pontinha
const CURSO_FREIO_PE := deg_to_rad(10.0)    # sapata desce 2.5 cm (e vai 1 cm pra trás)
const CURSO_CAMBIO := deg_to_rad(12.0)      # pontinha sobe / desce 1.9 cm
const TROCA := 0.3                          # s: o toque do câmbio (sobe e volta)
const EMB_TROCA := 0.2                      # s: a embreagem fica puxada depois da troca (o toque do pé)
## quanto o pé rola na pedaleira por grau da alavanca do câmbio, pro dedão
## acompanhar a pontinha (a mesma descida: o dedão fica 15 cm na frente da
## pedaleira e a pontinha 9 cm na frente do eixo dela). O do freio gira no
## mesmo eixo do pé: o mesmo ângulo
const PE_CAMBIO := 0.5
const PASSO_PERFIL := 0.005     # m: perfil da frente da manete ao longo dela

var mi: MeshInstance3D          # o guidão (sv.truck.Handlebar.mi)
var desloc := Vector3.ZERO      # ARSE da moto - ARSE_10 (+ car.PEDAIS_DESLOC): os pedais andam com as botas
var manopla: Node3D             # pivôs (filhos do mi)
var manete_d: Node3D
var manete_e: Node3D
var div: Dictionary
var acel := 0.0                 # comandos suavizados (0..1)
var freio := 0.0
var embreagem := 0.0            # 1 = manete puxada (embreagem aberta)
var dedo_d := 0.0               # indicador direito: 0 na manopla, 1 na manete do freio
var dedo_e := 0.0               # indicador esquerdo (embreagem)
var _vel := {}                  # velocidade de cada mola (_mola)
var fixo := PackedFloat32Array()  # COMANDOS_MOTO_FIXO (prints)
var pedal_freio: Node3D
var pedal_cambio: Node3D
var freio_pe := 0.0             # freio no pedal (0..1, só com o pé na pedaleira)
var pes_peso := 1.0             # pé na pedaleira (suavizado): o toque do câmbio só gira o pé com ele
var troca_t := TROCA            # s desde a última troca de marcha
var troca_lado := 0.0           # 1 subiu, -1 desceu
var emb_troca := 0.0            # s que a embreagem ainda fica puxada pela troca
var _marcha := 1


func montar(car) -> bool:
	var sv = car.susp_vis
	if sv == null or not sv.truck.has("Handlebar"):
		return false
	mi = sv.truck.Handlebar.mi
	var m := mi.mesh as ArrayMesh
	if m == null:
		return false
	if not _cache.has(m):
		_cache[m] = _dividir(m)
	div = _cache[m]
	if div.is_empty():
		return false
	desloc = car.points.get("ARSE", ARSE_10) - ARSE_10 + car.PEDAIS_DESLOC.get(car.chave(), Vector3.ZERO)
	name = "ComandosMoto"
	if OS.has_environment("COMANDOS_MOTO_FIXO"):
		fixo = PackedFloat32Array(Array(OS.get_environment("COMANDOS_MOTO_FIXO").split(",")).map(func(t): return float(t)))
	mi.add_child(self)
	# o guidão sem as peças, com os mesmos materiais (um por superfície)
	var mats := []
	for s in m.get_surface_count():
		mats.append(mi.get_surface_override_material(s))
	mi.mesh = div.estatica
	for s in mats.size():
		mi.set_surface_override_material(s, mats[s])
	manopla = _peca("Manopla", div.manopla, mats)
	manete_d = _peca("ManeteFreio", div.manete_d, mats)
	manete_e = _peca("ManeteEmbreagem", div.manete_e, mats)
	_pedais(car)
	return true


## pedal do freio e alavanca do câmbio, num nó no frame do jogo (dentro do
## espelho, na origem do modelo)
func _pedais(car) -> void:
	var base := Node3D.new()
	base.name = "Pedais"
	base.position = car.model_offset + desloc
	car.espelho.add_child(base)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.21, 0.22)
	mat.roughness = 0.5
	mat.metallic = 0.4
	pedal_freio = Node3D.new()
	pedal_freio.name = "PedalFreio"
	pedal_freio.position = FREIO_PIVO
	base.add_child(pedal_freio)
	_caixa(pedal_freio, Vector3.ZERO, Vector3(0.02, 0.024, 0.024), mat)     # o cubo (dentro da pedaleira)
	var ant := Vector3.ZERO
	for p in FREIO_BRACO:
		_barra(pedal_freio, ant, p - FREIO_PIVO, Vector2(0.010, 0.014), mat)
		_caixa(pedal_freio, p - FREIO_PIVO, Vector3(0.012, 0.014, 0.014), mat)   # a dobra
		ant = p - FREIO_PIVO
	var y := FREIO_SAPATA_N.normalized()
	var x := (Vector3.RIGHT - y * y.x).normalized()
	_caixa(pedal_freio, FREIO_SAPATA_C - FREIO_PIVO, FREIO_SAPATA, mat, Basis(x, y, x.cross(y)))
	pedal_cambio = Node3D.new()
	pedal_cambio.name = "PedalCambio"
	pedal_cambio.position = CAMBIO_PIVO
	base.add_child(pedal_cambio)
	var pc := CAMBIO_PONTA - CAMBIO_PIVO
	var pino_dentro := pc + Vector3(CAMBIO_PINO.y * 0.5, 0.0, 0.0)
	_barra(pedal_cambio, Vector3.ZERO, pino_dentro, Vector2(0.008, 0.014), mat)
	var pino := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.top_radius = CAMBIO_PINO.x
	cil.bottom_radius = CAMBIO_PINO.x
	cil.height = CAMBIO_PINO.y
	cil.radial_segments = 10
	pino.mesh = cil
	pino.material_override = mat
	pino.rotation.z = PI * 0.5        # o cilindro deitado em x (de lado)
	pino.position = pc
	pedal_cambio.add_child(pino)
	# eixo do câmbio (o cubo no motor)
	_caixa(pedal_cambio, Vector3.ZERO, Vector3(0.02, 0.024, 0.024), mat)


## barra de a até b (seção: largura, altura)
static func _barra(pai: Node3D, a: Vector3, b: Vector3, secao: Vector2, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(secao.x, secao.y, (b - a).length())
	mi.mesh = bx
	mi.material_override = mat
	mi.basis = Basis.looking_at(b - a, Vector3.UP)
	mi.position = (a + b) * 0.5
	pai.add_child(mi)


static func _caixa(pai: Node3D, centro: Vector3, tam: Vector3, mat: Material, base := Basis()) -> void:
	var mi := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = tam
	mi.mesh = bx
	mi.material_override = mat
	mi.basis = base
	mi.position = centro
	pai.add_child(mi)


## nó no pivô com a malha da peça (vértices já em volta do pivô)
func _peca(nome: String, p: Dictionary, mats: Array) -> Node3D:
	var piv := Node3D.new()
	piv.name = nome
	piv.position = p.pivo
	add_child(piv)
	var pm := MeshInstance3D.new()
	pm.name = "Malha"
	pm.mesh = p.malha
	for j in (p.sups as Array).size():
		pm.set_surface_override_material(j, mats[p.sups[j]])
	piv.add_child(pm)
	return piv


## comandos (0..1): acelerador, freio (o botão, car.freio_mao) e embreagem
## (o botão, car.emb_in). "mao" = 0 com a mão fora do guidão (manobra):
## solta. marcha = a de agora (o toque do câmbio a cada troca); pes = 1 com
## os pés nas pedaleiras (0 parado ou em manobra: os pedais soltos, o pé
## não gira); trocando = o câmbio no meio de uma troca (a embreagem vem)
func passo(dt: float, acelerador: float, freio_in: float, emb: float, mao_d := 1.0, mao_e := 1.0,
		marcha := 1, pes := 1.0, trocando := false) -> void:
	if marcha != _marcha:
		if marcha >= 1 and _marcha >= 1 and pes > 0.5:
			troca_lado = signf(marcha - _marcha)
			troca_t = 0.0
		_marcha = marcha
	troca_t += maxf(dt, 0.0)
	emb_troca = EMB_TROCA if trocando else maxf(emb_troca - maxf(dt, 0.0), 0.0)
	if emb_troca > 0.0:
		emb = 1.0
	if fixo.size() >= 3:
		acelerador = fixo[0]
		freio_in = fixo[1]
		emb = fixo[2]
		dt = 1e9
	if dt > 0.0:
		var fa := clampf(freio_in, 0.0, 1.0) * mao_d
		var ea := clampf(emb, 0.0, 1.0) * mao_e
		# o dedo vai pra manete com o botão e ela vem quando ele chega; soltando,
		# ela volta com o dedo nela e ele só sai quando ela já voltou
		dedo_d = _mola("dedo_d", dedo_d, 1.0 if fa > 0.02 or freio > 0.05 else 0.0, W_DEDO, dt)
		dedo_e = _mola("dedo_e", dedo_e, 1.0 if ea > 0.02 or embreagem > 0.05 else 0.0, W_DEDO, dt)
		freio = _mola("freio", freio, fa * _pega(dedo_d), W_MANETE, dt)
		embreagem = _mola("emb", embreagem, ea * _pega(dedo_e), W_MANETE, dt)
		acel = _mola("acel", acel, clampf(acelerador, 0.0, 1.0) * mao_d, W_ACEL, dt)
		freio_pe = _mola("freio_pe", freio_pe, clampf(freio_in, 0.0, 1.0) * pes, W_PE, dt)
		pes_peso = _mola("pes", pes_peso, clampf(pes, 0.0, 1.0), W_PE, dt)
	manopla.basis = Basis(div.manopla.eixo, div.manopla.sinal * acel * CURSO_ACEL)
	manete_d.basis = Basis(div.manete_d.eixo, freio * CURSO_MANETE)
	manete_e.basis = Basis(div.manete_e.eixo, embreagem * CURSO_MANETE)
	# + em x = a ponta desce (ela fica na frente do pivô)
	pedal_freio.basis = Basis(Vector3.RIGHT, freio_pe * CURSO_FREIO_PE)
	pedal_cambio.basis = Basis(Vector3.RIGHT, angulo_cambio())


## mola crítica (x'' = -2w x' - w² (x - alvo), conta exata no passo: estável
## em qualquer dt), presa em 0..1. A velocidade fica no _vel[nome]
func _mola(nome: String, x: float, alvo: float, w: float, dt: float) -> float:
	var v: float = _vel.get(nome, 0.0)
	var y := x - alvo
	var e := exp(-w * dt)
	var c := v + w * y
	var x1 := alvo + (y + c * dt) * e
	_vel[nome] = (v - w * c * dt) * e
	if x1 < 0.0 or x1 > 1.0:
		_vel[nome] = 0.0
	return clampf(x1, 0.0, 1.0)


## quanto a manete acompanha o botão com o dedo no caminho d (0..1)
static func _pega(d: float) -> float:
	return clampf((d - DEDO_PEGA) / (1.0 - DEDO_PEGA), 0.0, 1.0)


## giro da alavanca do câmbio agora (rad, + = desce): seno² no toque
func angulo_cambio() -> float:
	if fixo.size() >= 4:            # prints: 1 = em cima, -1 = embaixo
		return -fixo[3] * CURSO_CAMBIO
	if troca_t >= TROCA:
		return 0.0
	var sn := sin(PI * troca_t / TROCA)
	return -troca_lado * CURSO_CAMBIO * sn * sn     # sai e volta sem tranco


## giro de cada pé rolando na pedaleira (rad, + = dedão pra baixo):
## [direito, esquerdo]
func giro_pes() -> Array:
	return [freio_pe * CURSO_FREIO_PE, angulo_cambio() * PE_CAMBIO * pes_peso]


## ponto do eixo da pedaleira do pé k (0 = direito; frame dos pedais = o do
## jogo menos o desloc): o pé rola nele
static func pivo_pe(k: int) -> Vector3:
	return Vector3(FREIO_PIVO.x * (1.0 if k == 0 else -1.0), PEDALEIRA.x, PEDALEIRA.y)


## dedos nas manetes (dedo_em): o nó do indicador projetado na linha da
## manete (pivô -> ponta) dá onde ele pega; a ponta vai na frente da manete
## ali (perfil: a frente da malha a cada 5 mm), com o peso do caminho dele
## (dedo_d / dedo_e). Depois do guidão girar (susp_vis.update) e da pose
## final da mão
func dedos(piloto) -> void:
	var sk: Transform3D = piloto.skel.global_transform
	var sk_inv := sk.affine_inverse()
	for lado in [["right", manete_d, div.manete_d, dedo_d], ["left", manete_e, div.manete_e, dedo_e]]:
		var w: float = lado[3]
		if w <= 0.0:
			continue
		var gx: Transform3D = (lado[1] as Node3D).global_transform
		var gx_inv := gx.affine_inverse()
		var dm: Dictionary = lado[2]
		for dedo in DEDOS:
			var nome: String = lado[0] + "_" + dedo
			var no: Vector3 = piloto.no_dedo(nome)
			if not no.is_finite():
				continue
			var c := _na_manete(dm, gx_inv * (sk * no))
			piloto.dedo_em(nome, sk_inv * (gx * (c + DEDO_FRENTE)), sk_inv * (gx * (c + DEDO_POLO)), w)


## ponto da frente da manete na altura do nó (frame do pivô dela)
static func _na_manete(dm: Dictionary, no: Vector3) -> Vector3:
	var perfil: PackedVector3Array = dm.perfil
	var dir: Vector3 = (dm.ponta as Vector3).normalized()
	var u := clampf(no.dot(dir) / PASSO_PERFIL, 0.0, perfil.size() - 1.001)
	var i := int(u)
	return perfil[i].lerp(perfil[i + 1], u - i)


## giro da mão direita agora (rad, com o sinal do giro da manopla) e o eixo e
## o centro da manopla no frame da malha do guidão
func giro_mao() -> float:
	return div.manopla.sinal * acel * MAO_ACEL


func eixo_manopla() -> Vector3:
	return div.manopla.eixo


func centro_manopla() -> Vector3:
	return div.manopla.pivo


# ---- divisão da malha ----

## pedaços soltos da malha (vértices na mesma posição contam como um) e, de
## cada lado, a manete (o mais fino em altura) e a manopla (o seguinte; o
## protetor de mão solto da Cyclone é mais alto que os dois) entre os que vão
## de |x| < 0.28 até |x| > 0.36 (a manopla esquerda da Stinger começa em
## 0.267). Vazio se não achar as 4
static func _dividir(m: ArrayMesh) -> Dictionary:
	var arrs: Array = []
	var gid: Array = []                  # por superfície: id do vértice soldado
	var ids := {}
	var pai := PackedInt32Array()
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		arrs.append(a)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var g := PackedInt32Array()
		g.resize(vs.size())
		for i in vs.size():
			var kk := Vector3i((vs[i] * 10000.0).round())
			if not ids.has(kk):
				ids[kk] = pai.size()
				pai.append(pai.size())
			g[i] = ids[kk]
		gid.append(g)
		var ix = a[Mesh.ARRAY_INDEX]
		if ix == null:
			return {}
		for t in range(0, (ix as PackedInt32Array).size(), 3):
			var r0 := _raiz(pai, g[ix[t]])
			for d in [1, 2]:
				var r1 := _raiz(pai, g[ix[t + d]])
				if r1 != r0:
					pai[r1] = r0
	# caixa e triângulos de cada pedaço
	var pedacos := {}
	for s in arrs.size():
		var vs: PackedVector3Array = arrs[s][Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arrs[s][Mesh.ARRAY_INDEX]
		for t in range(0, ix.size(), 3):
			var r := _raiz(pai, gid[s][ix[t]])
			if not pedacos.has(r):
				pedacos[r] = {"caixa": AABB(vs[ix[t]], Vector3.ZERO), "tris": []}
			var pc: Dictionary = pedacos[r]
			for d in 3:
				pc.caixa = (pc.caixa as AABB).expand(vs[ix[t + d]])
			pc.tris.append(Vector2i(s, t))
	var lados := {1.0: [], -1.0: []}
	for pc in pedacos.values():
		var c: AABB = pc.caixa
		for sx in [1.0, -1.0]:
			var x0: float = minf(c.position.x * sx, c.end.x * sx)
			var x1: float = maxf(c.position.x * sx, c.end.x * sx)
			if x0 > 0.0 and x0 < 0.28 and x1 > 0.36:
				lados[sx].append(pc)
	var achou := {}
	for sx in [1.0, -1.0]:
		var l: Array = lados[sx]
		if l.size() < 2:
			return {}
		l.sort_custom(func(a, b) -> bool: return (a.caixa as AABB).size.y < (b.caixa as AABB).size.y)
		l = [l[1], l[0]]            # [manopla, manete]
		if (l[1].caixa as AABB).get_center().z <= (l[0].caixa as AABB).get_center().z:
			return {}               # a manete fica na frente da manopla
		achou[sx] = l
	var fora := {}                  # triângulos que saem do guidão
	for pc in [achou[1.0][0], achou[1.0][1], achou[-1.0][1]]:
		for st in pc.tris:
			fora[st] = true
	var out := {"estatica": _malha(m, arrs, func(st: Vector2i) -> bool: return not fora.has(st), Vector3.ZERO).malha}
	# manopla direita: pivô no meio, eixo de dentro pra fora pelos centros das pontas
	var mp: Dictionary = achou[1.0][0]
	var pts := _pontos(arrs, mp.tris)
	var c0: AABB = mp.caixa
	var dentro := _media(pts, func(p: Vector3) -> bool: return p.x < c0.position.x + 0.01)
	var fora_ := _media(pts, func(p: Vector3) -> bool: return p.x > c0.end.x - 0.01)
	var eixo := (fora_ - dentro).normalized()
	var centro := (dentro + fora_) * 0.5
	var mm := _malha(m, arrs, func(st: Vector2i) -> bool: return mp.tris.has(st), centro)
	# o topo vem pro piloto (z -): velocidade do topo = giro x (eixo x cima)
	out.manopla = {"malha": mm.malha, "sups": mm.sups, "pivo": centro, "eixo": eixo,
		"sinal": -signf(eixo.cross(Vector3.UP).z)}
	for sx in [1.0, -1.0]:
		var mn: Dictionary = achou[sx][1]
		var pn := _pontos(arrs, mn.tris)
		var cn: AABB = mn.caixa
		var xi: float = minf(absf(cn.position.x), absf(cn.end.x))
		var xf: float = maxf(absf(cn.position.x), absf(cn.end.x))
		var piv := _media(pn, func(p: Vector3) -> bool: return absf(p.x) < xi + 0.015)
		var ponta := _media(pn, func(p: Vector3) -> bool: return absf(p.x) > xf - 0.015)
		# eixo de lado da manete e da direção do piloto: girando +, a ponta vem
		# pra trás (pro piloto, z -). Com o BACK (z +) ela ia pra frente, longe
		# da manopla (o Matheus achou)
		var e := (ponta - piv).normalized().cross(Vector3.FORWARD).normalized()
		var mn2 := _malha(m, arrs, func(st: Vector2i) -> bool: return mn.tris.has(st), piv)
		out["manete_d" if sx > 0.0 else "manete_e"] = {"malha": mn2.malha, "sups": mn2.sups,
			"pivo": piv, "eixo": e, "ponta": ponta - piv, "perfil": _perfil(pn, piv, ponta)}
	return out


## frente da manete a cada PASSO_PERFIL ao longo dela (frame do pivô): dos
## vértices a menos de 1 cm de cada posição, o z da frente e a altura do meio
static func _perfil(pts: PackedVector3Array, piv: Vector3, ponta: Vector3) -> PackedVector3Array:
	var dir := (ponta - piv).normalized()
	var l := (ponta - piv).length()
	var out := PackedVector3Array()
	var n := int(ceil(l / PASSO_PERFIL)) + 1
	for k in n:
		var u := k * PASSO_PERFIL
		var z := -INF
		var ys := 0.0
		var cnt := 0
		for q in pts:
			var r := q - piv
			if absf(r.dot(dir) - u) < 0.01:
				z = maxf(z, r.z)
				ys += r.y
				cnt += 1
		var c := dir * u
		out.append(Vector3(c.x, ys / cnt if cnt > 0 else c.y, z if cnt > 0 else c.z))
	return out


static func _raiz(pai: PackedInt32Array, i: int) -> int:
	while pai[i] != i:
		pai[i] = pai[pai[i]]
		i = pai[i]
	return i


static func _pontos(arrs: Array, tris: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for st in tris:
		var vs: PackedVector3Array = arrs[st.x][Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arrs[st.x][Mesh.ARRAY_INDEX]
		for d in 3:
			out.append(vs[ix[st.y + d]])
	return out


static func _media(pts: PackedVector3Array, filtro: Callable) -> Vector3:
	var soma := Vector3.ZERO
	var n := 0
	for p in pts:
		if filtro.call(p):
			soma += p
			n += 1
	return soma / maxi(n, 1)


## malha só com os triângulos que passam no filtro (vértices compactados e
## deslocados por -origem); uma superfície por superfície de origem que tem
## algum. sups = de qual superfície veio cada uma (o material)
static func _malha(m: ArrayMesh, arrs: Array, filtro: Callable, origem: Vector3) -> Dictionary:
	var out := ArrayMesh.new()
	var sups := PackedInt32Array()
	for s in arrs.size():
		var a: Array = arrs[s]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var novo := {}
		var ix2 := PackedInt32Array()
		for t in range(0, ix.size(), 3):
			if not filtro.call(Vector2i(s, t)):
				continue
			for d in 3:
				var i := ix[t + d]
				if not novo.has(i):
					novo[i] = novo.size()
				ix2.append(novo[i])
		if ix2.is_empty():
			continue
		var ordem := PackedInt32Array()
		ordem.resize(novo.size())
		for i in novo:
			ordem[novo[i]] = i
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		for k in Mesh.ARRAY_MAX:
			if a[k] == null or k == Mesh.ARRAY_INDEX:
				continue
			b[k] = _escolher(a[k], ordem, k)
		var vs: PackedVector3Array = b[Mesh.ARRAY_VERTEX]
		for i in vs.size():
			vs[i] -= origem
		b[Mesh.ARRAY_VERTEX] = vs
		b[Mesh.ARRAY_INDEX] = ix2
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
		out.surface_set_material(out.get_surface_count() - 1, m.surface_get_material(s))
		sups.append(s)
	return {"malha": out, "sups": sups}


## os itens da lista na ordem nova (tangente = 4 floats por vértice)
static func _escolher(lista, ordem: PackedInt32Array, k: int):
	if k == Mesh.ARRAY_TANGENT:
		var t := PackedFloat32Array()
		for i in ordem:
			for j in 4:
				t.append(lista[4 * i + j])
		return t
	var out = lista.duplicate()
	out.resize(ordem.size())
	for n in ordem.size():
		out[n] = lista[ordem[n]]
	return out
