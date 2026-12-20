extends Node3D
## Piloto do jogo sentado no carro (cDriverComponentFactory_Seated ->
## AObjectRider 0x1829c8). Malha MALE_HIGH com 47 ossos, esqueleto
## InGame_Mid e a animação STEER_LEFT do Truck_Riding, tirados do jogo pelo
## tools/piloto.py (assets/piloto/piloto.json + piloto.png).
##
## Fica dentro do espelho do carro (frame do jogo), com o osso ROOT em cima do
## ponto ARSE do modelo. O jogo (0x190e50) toca o STEER_LEFT no tempo
## |s| x duração (1/6 s), s = direção suavizada do piloto (0x187060), e
## espelha a pose quando s > 0 (virando pra direita no jogo): cada osso pega
## o do outro lado (tabela de espelho do .skl) com x da posição e y, z da
## rotação trocados de sinal.

var skel: Skeleton3D
var malha: MeshInstance3D
var root_pos := Vector3.ZERO      # osso ROOT na animação: vai em cima do ARSE
# câmera do piloto (nossa, não existe no buggy do jogo): o capacete some (osso
# head encolhido) e ficam o corpo, os braços e as mãos no volante
var sem_cabeca := false
var malha_fp: MeshInstance3D       # o que aparece na primeira pessoa do ATV
var _corte_pos := PackedVector3Array()   # borda do corte da malha_fp (cortes_fp)
var _corte_bon := PackedInt32Array()
var _corte_pes := PackedFloat32Array()
var _skin_fp: Skin = null
# a câmera fatiando a malha_fp de perto (fatia_fp): vértices por osso
# principal no frame do osso, a esfera de cada grupo, a pele e as arestas
const PERTO_E := 0.04                     # m: erro da pele rígida (só escolhe candidatos)
const FATIA_EPS := 0.001                  # m: sobra na beira (o float do mundo erra ~0.05 mm)
var _perto_osso := PackedInt32Array()
var _perto_pts: Array[PackedVector3Array] = []
var _perto_vid: Array[PackedInt32Array] = []
var _perto_m: Array[PackedFloat32Array] = []   # sobra de cada vértice: a maior aresta dele + PERTO_E
var _perto_c := PackedVector3Array()
var _perto_r := PackedFloat32Array()            # raio da esfera + a maior sobra do grupo
var _perto_viz: Array[PackedInt32Array] = []   # vizinhos de cada vértice (arestas)
var _fp_pos := PackedVector3Array()
var _fp_bon := PackedInt32Array()
var _fp_pes := PackedFloat32Array()
# primeira pessoa do ATV (NOSSO): estes ossos e os filhos entram na malha_fp
# (o tronco e a cabeça ficam de fora: o olho fica em cima e atrás da cabeça e
# eles tampavam a tela)
# ("-osso" tira o osso e os filhos)
static var ossos_fp := PackedStringArray(["right_lower_arm", "left_lower_arm", "left_thigh", "right_thigh"])
# o que chega perto da câmera some aos poucos (pontilhado): (some, aparece) em m; 0 = desligado
static var fade_fp := Vector2.ZERO


## primeira pessoa do ATV: só a malha_fp aparece (o resto do corpo e o rabo somem).
## O rabo some também na câmera do piloto (sem_cabeca): o main chama isto todo
## quadro e antes religava o rabo na 1ª pessoa do buggy (cabelo na tela)
func so_fp(v: bool) -> void:
	if malha_fp == null:
		return
	malha_fp.visible = v
	if malha:
		malha.visible = not v
	if rabo:
		rabo.visible = not v and not sem_cabeca
var rabo = null                    # carro/piloto/rabo.gd (piloto feminino: o rabo de cavalo balançando)
var _cabeca := -1
var _esp := PackedInt32Array()
var _tempos := PackedFloat32Array()
var _dur := 0.0
var _pos: Array = []              # [quadro][osso] Vector3
var _rot: Array = []              # [quadro][osso] Quaternion
var _pais := PackedInt32Array()
var _lp: Array = []               # pose local de agora (posição, rotação)
var _lr: Array = []

# Mãos no volante (melhoria nossa, car.gd MAOS_NO_VOLANTE: no buggy do jogo o
# volante não gira e o piloto não segue ele, mRiderMatchSteer = 0). O centro
# do punho de cada mão fica preso num ponto do aro, que gira com o volante; o
# braço chega lá por IK de dois ossos e o resto do corpo é a animação do jogo.
# O giro do volante sai da própria animação: em cada quadro do STEER_LEFT, a
# média do quanto os dois punhos giraram em volta do centro do aro.
var _vol := false
var _vc := Vector3.ZERO           # centro do aro (frame do esqueleto)
var _ve := Vector3.UP             # eixo do aro
var _giro := PackedFloat32Array() # giro do volante em cada quadro (rad, em volta de _ve)
var _maos: Array = []             # {sup, inf, mao, cent (punho no frame da mão), pega}
var _punho := {}                  # osso da mão -> centro do punho no frame dela
var alcance := 0.0                # conferência: distância até o alvo / braço esticado (> 1 = não alcança)
# onde as mãos pegam o aro, em graus a partir do topo (melhoria nossa; ~9h30
# e 2h30 como no vídeo de referência do Matheus). O quadro 0 do jogo dá 44°
const PEGA_GRAUS := 65.0
# braço natural (melhoria nossa, nov/2026: "braço quebrado", Matheus). Medido
# no teste_volante: o pulso dobrava 23° a 115° em relação à animação do jogo
# (a mão ia sempre com o pulso no eixo do volante e o antebraço do IK chegava
# por outro ângulo) e torcia até 60°.
# ROLA_MAX: quanto a mão pode rolar em volta do aro (o único giro que mantém a
# pegada) pro pulso seguir o antebraço; ROLA_PESO = custo de rolar (rad de
# dobra por rad de giro: sem ele, com o antebraço na linha do aro, o giro
# fica solto e pula de um quadro pro outro)
const ROLA_MAX := 75.0
const ROLA_PESO := 0.12
# e inclinar (em volta do raio do aro: o aro atravessa o punho meio de
# diagonal), até INCLINA_MAX graus; mais caro que rolar
const INCLINA_MAX := 30.0
const INCLINA_PESO := 0.35
# metade da torção da mão vai pro antebraço (sem osso de torção no esqueleto:
# toda no pulso vira "pano torcido")
const TORCAO_ANTEBRACO := 0.5
# cotovelo: entre pra baixo (0°) e COTOVELO_FORA graus pra fora do corpo (a
# animação deixava até 76°, braço de galinha no volante todo). Dentro da faixa
# ele vai onde o antebraço chega na direção que a mão pede (pulso reto)
const COTOVELO_FORA := 55.0
# cotovelo longe da carroceria (car.gd _paredes_do_piloto): pelo menos
# PAREDE_FOLGA da porta (a manga tem ~5 cm); se precisar ele vai pra dentro,
# até COTOVELO_DENTRO graus (Fireball: varava 6.4 cm a porta)
const PAREDE_FOLGA := 0.07
# cotovelo aberto no mínimo isso pra fora (graus; car.gd COTOVELO_MIN_CARRO);
# a porta ainda puxa pra dentro. COT_MIN=graus testa (diagnóstico)
var cotovelo_min := float(OS.get_environment("COT_MIN")) if OS.get_environment("COT_MIN") != "" else 0.0
# por carro (car.gd PAREDE_FOLGA_CARRO); PAREDE=m testa (diagnóstico)
var parede_folga := float(OS.get_environment("PAREDE")) if OS.get_environment("PAREDE") != "" else PAREDE_FOLGA
# a parede vale pros 2 braços (espelhada no plano do volante): no Fireball só
# o cotovelo esquerdo batia na porta e ia pra dentro (-2°) e o direito ficava
# a 56° pra fora: braços diferentes ("o esquerdo mais torto", Matheus, nov/2026)
const PAREDE_SIMETRICA := true
const COTOVELO_DENTRO := 30.0
var paredes := {}                 # car.gd _paredes_do_piloto (frame do esqueleto)
# a solução (giro da mão e cotovelo) é tabelada em TAB_N direções do volante
const TAB_N := 41
const SUAVIZA := 6          # passadas de [1 2 1]/4 na tabela (~1.7 casa)
# pose em C++ (fisica_cpp/src/piloto.cpp, a mesma conta): null = GDScript
var _cpp: RefCounted = null
var _cpp_vol := false          # o C++ foi configurado já com o volante (a tabela)


## (re)copia tudo pro C++ depois de montar (carregar, prender_no_volante)

## oficina (aba Piloto): troca a textura do piloto (carro/piloto/piloto_pintura.gd)
func pintar(tex: Texture2D) -> void:
	for mi in [malha, malha_fp]:
		if mi and mi.mesh:
			var m := (mi as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D
			if m:
				m.albedo_texture = tex

func _liga_cpp() -> void:
	_cpp = null
	_cpp_vol = false
	if preload("res://carro/camadas/carro_base.gd").usar_cpp and ClassDB.class_exists("PilotoCpp"):
		_cpp = ClassDB.instantiate("PilotoCpp")
		if not _cpp.configurar(self):
			_cpp = null
		else:
			_cpp_vol = _vol


## monta tudo a partir de dir/piloto.json; false se o asset não existe
func carregar(dir: String, cull: int, arquivo := "piloto.json") -> bool:
	var arq := dir.path_join(arquivo)
	if not FileAccess.file_exists(arq):
		return false
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(arq))
	var ossos: Array = d.ossos
	var n := ossos.size()
	skel = Skeleton3D.new()
	add_child(skel)
	var skin := Skin.new()
	var glob: Array = []
	for b in n:
		skel.add_bone(ossos[b].nome)
		var m: Array = ossos[b].inv              # 4x4, translação em 12..14
		var inv := Transform3D(Basis(Vector3(m[0], m[1], m[2]), Vector3(m[4], m[5], m[6]),
			Vector3(m[8], m[9], m[10])), Vector3(m[12], m[13], m[14]))
		skin.add_bind(b, inv)
		glob.append(inv.affine_inverse())
		_esp.append(int(ossos[b].espelho))
		_pais.append(int(ossos[b].pai))
	for b in n:
		var pai: int = ossos[b].pai
		if pai >= 0:
			skel.set_bone_parent(b, pai)
			skel.set_bone_rest(b, glob[pai].affine_inverse() * glob[b])
		else:
			skel.set_bone_rest(b, glob[b])

	# malha: o .srd vem com o triângulo no sentido da normal do jogo (anti-
	# horário de frente); o Godot quer horário
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	var p: Array = d.pos
	var q: Array = d.normal
	var t: Array = d.uv
	for i in p.size() / 3:
		pos.append(Vector3(p[3 * i], p[3 * i + 1], p[3 * i + 2]))
		nrm.append(Vector3(q[3 * i], q[3 * i + 1], q[3 * i + 2]).normalized())
		uv.append(Vector2(t[2 * i], t[2 * i + 1]))
	var pes := PackedFloat32Array(d.pesos)
	for i in pes.size() / 4:                     # o jogo soma 254/255 às vezes
		var s := pes[4 * i] + pes[4 * i + 1] + pes[4 * i + 2] + pes[4 * i + 3]
		if s > 0.0:
			for k in 4:
				pes[4 * i + k] /= s
	_ponta_polegar(pos, pes, d.ossos_v, skin)
	_pontas_dedos(pos, pes, d.ossos_v, skin)
	var tri: Array = d.tris
	var idx := PackedInt32Array()
	for i in tri.size() / 3:
		idx.append_array([tri[3 * i], tri[3 * i + 2], tri[3 * i + 1]])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_BONES] = PackedInt32Array(d.ossos_v)
	arr[Mesh.ARRAY_WEIGHTS] = pes
	arr[Mesh.ARRAY_INDEX] = idx
	# pose de repouso em CUSTOM0/1: a sujeira (sujeira.gd) projeta por ela e
	# fica grudada na roupa (a posição do vertex() já vem animada)
	var rp := PackedFloat32Array()
	var rn := PackedFloat32Array()
	for i in pos.size():
		rp.append_array([pos[i].x, pos[i].y, pos[i].z])
		rn.append_array([nrm[i].x, nrm[i].y, nrm[i].z])
	arr[Mesh.ARRAY_CUSTOM0] = rp
	arr[Mesh.ARRAY_CUSTOM1] = rn
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {},
		(Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		| (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _textura(dir.path_join("piloto.png"))
	mat.cull_mode = cull
	am.surface_set_material(0, mat)
	malha = MeshInstance3D.new()
	malha.mesh = am
	malha.skin = skin
	skel.add_child(malha)
	malha.skeleton = NodePath("..")
	# primeira pessoa do ATV (NOSSO, dez/2026): só os pedaços do ossos_fp
	# (triângulos com os 3 vértices puxados por um desses ossos ou filho
	# deles), pro corpo não tampar a câmera quando o piloto se inclina
	var bracos := {}
	for b in skel.get_bone_count():
		for nome_o in ossos_fp:
			var r := skel.find_bone(nome_o.trim_prefix("-"))
			if r >= 0 and (b == r or _desce_de(b, r)):
				if nome_o.begins_with("-"):
					bracos.erase(b)
				else:
					bracos[b] = true
	var ovb := PackedInt32Array(d.ossos_v)
	var idx_b := PackedInt32Array()
	for i in idx.size() / 3:
		var ok := true
		for k in 3:
			var v := idx[3 * i + k]
			var m := 0
			for j in 4:
				if pes[4 * v + j] > pes[4 * v + m]:
					m = j
			if not bracos.has(ovb[4 * v + m]):
				ok = false
				break
		if ok:
			idx_b.append_array([idx[3 * i], idx[3 * i + 1], idx[3 * i + 2]])
	if idx_b.size() > 0:
		_guardar_corte(pos, pes, ovb, idx, idx_b, skin)
		var arr_b := arr.duplicate()
		arr_b[Mesh.ARRAY_INDEX] = idx_b
		_tampar(arr_b)
		_guardar_perto(arr_b, skin)
		var amb := ArrayMesh.new()
		amb.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr_b, [], {},
			(Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			| (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		# as 2 faces (NOSSO): a câmera chega perto e às vezes entra no
		# antebraço; com uma face só o braço ficava invisível por dentro (e
		# o corte no cotovelo, na cintura, mostrava o vazio)
		var mat_b: StandardMaterial3D = mat.duplicate()
		mat_b.cull_mode = BaseMaterial3D.CULL_DISABLED
		if fade_fp.y > 0.0:
			mat_b.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
			mat_b.distance_fade_min_distance = fade_fp.x
			mat_b.distance_fade_max_distance = fade_fp.y
		amb.surface_set_material(0, mat_b)
		malha_fp = MeshInstance3D.new()
		malha_fp.mesh = amb
		malha_fp.skin = skin
		malha_fp.visible = false
		skel.add_child(malha_fp)
		malha_fp.skeleton = NodePath("..")

	# animação
	var a: Dictionary = d.steer_left
	_dur = a.dur
	_tempos = PackedFloat32Array(a.tempos)
	for qd in a.quadros:
		var ps: Array = []
		var rs: Array = []
		for o in qd:
			ps.append(Vector3(o[0], o[1], o[2]))
			rs.append(Quaternion(o[3], o[4], o[5], o[6]).normalized())
		_pos.append(ps)
		_rot.append(rs)
	# ROOT no quadro 0 = MAIN_CONTROL x ROOT local (0, 1.1315, 0.3032 no Renegade)
	_cabeca = skel.find_bone("head")
	var raiz := skel.find_bone("ROOT")
	var pai_raiz := skel.get_bone_parent(raiz)
	root_pos = _pos[0][pai_raiz] + _rot[0][pai_raiz] * _pos[0][raiz]
	_lp.resize(n)
	_lr.resize(n)

	# centro de cada punho = média dos vértices da mão (osso principal da mão
	# ou dos dedos) no quadro 0, guardado no frame do osso da mão
	var g0 := _globais_quadro(0)
	var ov := PackedInt32Array(d.ossos_v)
	for nome in ["right_hand", "left_hand"]:
		var mao := skel.find_bone(nome)
		var soma := Vector3.ZERO
		var cnt := 0
		for i in pos.size():
			var o := ov[4 * i]
			if pes[4 * i] < 0.5 or (o != mao and not _desce_de(o, mao)):
				continue
			var v := Vector3.ZERO
			for k in 4:
				if pes[4 * i + k] > 0.0:
					var ob := ov[4 * i + k]
					v += pes[4 * i + k] * (g0[ob] * (glob[ob].affine_inverse() * pos[i]))
			soma += v
			cnt += 1
		if cnt > 0:
			_punho[mao] = g0[mao].affine_inverse() * (soma / cnt)
	pose(0.0)
	_liga_cpp()
	# rabo de cavalo: modelo à parte, no espaço do corpo (o mesmo do esqueleto)
	if d.has("rabo"):
		rabo = preload("res://carro/piloto/rabo.gd").new()
		add_child(rabo)
		rabo.montar(d.rabo, mat, self)
	return true


## rabo de cavalo: um quadro da tela (v = |v| do carro em m/s). Some junto
## com a cabeça (câmera do piloto)
func rabo_passo(dt: float, v: float) -> void:
	if rabo:
		rabo.visible = not sem_cabeca
		rabo.avancar(dt, v)


## fecha os buracos da malha_fp (cotovelo, quadril: onde o resto do corpo
## saiu) com um leque do centro de cada laço da borda (NOSSO): com as 2 faces o
## vazio do tubo aparecia por dentro (a manga "oca" na print do Matheus).
## Vértices na mesma posição (costura de UV) contam como um só. A tampa é de
## uma cor só (o UV de um ponto da borda) e segue os ossos da borda.
func _tampar(arr: Array) -> void:
	# cópias: Packed* dentro do Array é o mesmo da malha inteira (referência)
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX].duplicate()
	var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL].duplicate()
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV].duplicate()
	var bon: PackedInt32Array = arr[Mesh.ARRAY_BONES].duplicate()
	var wei: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS].duplicate()
	var c0: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0].duplicate()
	var c1: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM1].duplicate()
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX].duplicate()
	var unico := {}
	var can := PackedInt32Array()
	can.resize(pos.size())
	for i in pos.size():
		var k := Vector3i((pos[i] * 10000.0).round())
		if not unico.has(k):
			unico[k] = i
		can[i] = unico[k]
	var conta := {}
	for t in idx.size() / 3:
		for e in 3:
			var a := can[idx[3 * t + e]]
			var b := can[idx[3 * t + (e + 1) % 3]]
			var k := Vector2i(mini(a, b), maxi(a, b))
			conta[k] = conta.get(k, 0) + 1
	var prox := {}                       # borda do buraco: contrário do triângulo
	for t in idx.size() / 3:
		for e in 3:
			var a := can[idx[3 * t + e]]
			var b := can[idx[3 * t + (e + 1) % 3]]
			if conta[Vector2i(mini(a, b), maxi(a, b))] == 1:
				prox[b] = a
	var feitos := {}
	for ini in prox.keys():
		if feitos.has(ini):
			continue
		var laco: Array[int] = []
		var v: int = ini
		while not feitos.has(v) and prox.has(v) and laco.size() < 256:
			feitos[v] = true
			laco.append(v)
			v = prox[v]
		if v != ini or laco.size() < 3:
			continue
		var cen := Vector3.ZERO
		for i in laco:
			cen += pos[i]
		cen /= laco.size()
		var n := Vector3.ZERO                # Newell
		for j in laco.size():
			n += (pos[laco[j]] - cen).cross(pos[laco[(j + 1) % laco.size()]] - cen)
		n = n.normalized()
		var soma := {}                       # pesos: média da borda, os 4 maiores
		for i in laco:
			for j in 4:
				soma[bon[4 * i + j]] = soma.get(bon[4 * i + j], 0.0) + wei[4 * i + j]
		var os_: Array = soma.keys()
		os_.sort_custom(func(x, y): return soma[x] > soma[y])
		var b4 := PackedInt32Array([0, 0, 0, 0])
		var w4 := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
		var tot := 0.0
		for j in mini(4, os_.size()):
			b4[j] = os_[j]
			w4[j] = soma[os_[j]]
			tot += w4[j]
		for j in 4:
			w4[j] /= maxf(tot, 1e-6)
		var u: Vector2 = uv[laco[0]]
		var c := pos.size()
		pos.append(cen)
		nrm.append(n)
		uv.append(u)
		bon.append_array(b4)
		wei.append_array(w4)
		c0.append_array([cen.x, cen.y, cen.z])
		c1.append_array([n.x, n.y, n.z])
		for i in laco:                       # cópias da borda com o UV da tampa
			pos.append(pos[i])
			nrm.append(n)
			uv.append(u)
			for j in 4:
				bon.append(bon[4 * i + j])
				wei.append(wei[4 * i + j])
			c0.append_array([pos[i].x, pos[i].y, pos[i].z])
			c1.append_array([n.x, n.y, n.z])
		for j in laco.size():
			idx.append_array([c, c + 1 + j, c + 1 + (j + 1) % laco.size()])
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_BONES] = bon
	arr[Mesh.ARRAY_WEIGHTS] = wei
	arr[Mesh.ARRAY_CUSTOM0] = c0
	arr[Mesh.ARRAY_CUSTOM1] = c1
	arr[Mesh.ARRAY_INDEX] = idx


func _desce_de(b: int, ancestral: int) -> bool:
	while b >= 0:
		b = _pais[b]
		if b == ancestral:
			return true
	return false


## transforms globais (frame do esqueleto) de todos os ossos num quadro da animação
func _globais_quadro(k: int) -> Array:
	var g: Array = []
	g.resize(_pais.size())
	for b in _pais.size():
		var t := Transform3D(Basis(_rot[k][b]), _pos[k][b])
		g[b] = t if _pais[b] < 0 else g[_pais[b]] * t
	return g


## liga as mãos no volante: centro, eixo e raio do aro no frame do esqueleto
func prender_no_volante(centro: Vector3, eixo: Vector3, raio: float) -> void:
	if _punho.size() < 2:
		return
	_vc = centro
	_ve = eixo.normalized()
	var g0 := _globais_quadro(0)
	_maos.clear()
	# a mão esquerda pega o aro e a direita é o espelho dela no plano do
	# volante (no quadro 0 do jogo a direita fica a 22° do topo e a esquerda a
	# 44°: na câmera do piloto os braços saíam tortos)
	var esq := skel.find_bone("left_hand")
	var c_esq: Vector3 = g0[esq] * _punho[esq]
	var rel := c_esq - _vc
	rel -= _ve * rel.dot(_ve)
	var no_aro := _vc + rel.normalized() * raio
	# a mão gira (o mínimo) até a linha dos nós dos dedos (indicador ->
	# anelar) ficar ao longo do aro: na animação ela fica 25° a 43° torta e o
	# aro saía de lado do punho (mão "mal encostando")
	var nos: Vector3 = g0[skel.find_bone("left_ring_01")].origin - g0[skel.find_bone("left_index_01")].origin
	var tang := _ve.cross(rel.normalized())
	if tang.dot(nos) < 0.0:
		tang = -tang
	var b_esq: Basis = Basis(Quaternion(nos.normalized(), tang)) * g0[esq].basis
	var pega_esq := Transform3D(b_esq, no_aro - b_esq * _punho[esq])
	# desce pela borda do aro até PEGA_GRAUS do topo, girando junto com ele
	# (a 44° os braços subiam na frente da câmera do piloto)
	var cima := (Vector3.UP - _ve * _ve.y).normalized()
	var ang := cima.signed_angle_to(rel, _ve)
	var gira := Basis(_ve, deg_to_rad(PEGA_GRAUS) * signf(ang) - ang)
	pega_esq = Transform3D(gira, _vc - gira * _vc) * pega_esq
	no_aro = _vc + gira * (no_aro - _vc)
	tang = gira * tang
	# pulso reto atrás do punho: a mão gira em volta da linha dos nós até o
	# pulso ficar na direção do eixo do volante, pro lado do piloto. Nos
	# carros bons ele já ficava assim (-28° a +10°); seguir o antebraço do IK
	# não serve no Renegade (volante perto e deitado: o antebraço fica quase
	# na linha do aro e o pulso ia 7 cm pra dentro, braço em zigue-zague)
	var h: Vector3 = pega_esq.basis * _punho[esq].normalized()
	var phi := (h - tang * h.dot(tang)).signed_angle_to(-_ve, tang)
	var r := Basis(tang, phi)
	pega_esq = Transform3D(r * pega_esq.basis, no_aro + r * (pega_esq.origin - no_aro))
	# reflexão no plano do volante (normal = lado do carro) e, nos ossos, a
	# troca de lado do esqueleto (x negado, como o espelho da animação)
	var nl := _ve.cross(Vector3.UP).normalized()
	var S := Basis(Vector3.RIGHT - 2.0 * nl * nl.x, Vector3.UP - 2.0 * nl * nl.y, Vector3.BACK - 2.0 * nl * nl.z)
	var reflexo := Transform3D(S, 2.0 * nl * nl.dot(_vc))
	var dir_ := skel.find_bone("right_hand")
	var pega_dir := Transform3D(S * pega_esq.basis * Basis.FLIP_X, reflexo * pega_esq.origin)
	pega_dir = pega_dir.translated(reflexo * no_aro - pega_dir * _punho[dir_])
	for lado in [["right_upper_arm", "right_lower_arm", dir_, pega_dir], ["left_upper_arm", "left_lower_arm", esq, pega_esq]]:
		var bi := skel.find_bone(lado[1])
		var bm: int = lado[2]
		# rel0 = mão no frame do antebraço na animação; ax = direção do
		# antebraço (cotovelo -> pulso) no frame da mão: com o pulso reto, a
		# mão no mundo leva ax pra direção do antebraço
		var rel0: Basis = g0[bi].basis.inverse() * g0[bm].basis
		var ax: Vector3 = (g0[bm].basis.inverse() * (g0[bm].origin - g0[bi].origin)).normalized()
		var pega: Transform3D = lado[3]
		var r0: Vector3 = pega * _punho[bm] - _vc
		r0 -= _ve * r0.dot(_ve)
		_maos.append({"sup": skel.find_bone(lado[0]), "inf": bi, "mao": bm,
			"cent": _punho[bm], "pega": pega, "rel0": rel0, "ax": ax,
			"ang0": cima.signed_angle_to(r0, _ve)})
	_giro.clear()
	for k in _tempos.size():
		var gk := _globais_quadro(k)
		var soma := 0.0
		for m in _maos:
			var a0: Vector3 = g0[m.mao] * m.cent - _vc
			var a1: Vector3 = gk[m.mao] * m.cent - _vc
			soma += (a0 - _ve * a0.dot(_ve)).signed_angle_to(a1 - _ve * a1.dot(_ve), _ve)
		_giro.append(soma / _maos.size())
	_vol = true
	_montar_tabela()
	_liga_cpp()


func no_volante() -> bool:
	return _vol


## giro do volante (rad, em volta do eixo do aro) pra direção suavizada s do
## remake, o mesmo que as mãos fazem no STEER_LEFT (espelhado: sinal trocado)
func giro_volante(s: float) -> float:
	if _cpp and _cpp_vol:
		return _cpp.giro_volante(s)
	var kf := _quadro(absf(s) * _dur)
	var g := lerpf(_giro[int(kf.x)], _giro[int(kf.x) + 1], kf.y)
	return -g if -s > 0.0 else g


## quadro e fração no tempo tm do STEER_LEFT
func _quadro(tm: float) -> Vector2:
	var k := 0
	while k < _tempos.size() - 2 and tm > _tempos[k + 1]:
		k += 1
	return Vector2(k, clampf((tm - _tempos[k]) / maxf(_tempos[k + 1] - _tempos[k], 1e-6), 0.0, 1.0))


func _textura(caminho: String) -> Texture2D:
	if ResourceLoader.exists(caminho):
		return load(caminho)
	var img := Image.load_from_file(ProjectSettings.globalize_path(caminho))
	return ImageTexture.create_from_image(img) if img else null


## s = direção suavizada do piloto do remake (car.gd rider_s, + = esquerda);
## no jogo é -s. extra = giro a mais do volante (rad, car.gd treme): as mãos
## acompanham
func pose(s: float, extra := 0.0) -> void:
	if skel == null or atv or moto:    # o do ATV é o pose_atv, o da moto o pose_moto
		return
	if _cpp and _cpp.pose(s, extra):
		return
	_anima(s)
	if _vol:
		_segura_volante(giro_volante(s) + extra, s)
	for b in skel.get_bone_count():
		skel.set_bone_pose_position(b, _lp[b])
		skel.set_bone_pose_rotation(b, _lr[b])
	if _cabeca >= 0:
		skel.set_bone_pose_scale(_cabeca, Vector3.ONE * (0.001 if sem_cabeca else 1.0))


## pose da animação STEER_LEFT do jogo pra direção s em _lp/_lr
func _anima(s: float) -> void:
	var s_jogo := -s
	var esp := s_jogo > 0.0
	var kf := _quadro(absf(s_jogo) * _dur)
	var k := int(kf.x)
	var f := kf.y
	for b in skel.get_bone_count():
		var src := _esp[b] if esp else b
		var p: Vector3 = _pos[k][src].lerp(_pos[k + 1][src], f)
		var r: Quaternion = _rot[k][src].slerp(_rot[k + 1][src], f)
		if esp:
			p.x = -p.x
			r = Quaternion(r.x, -r.y, -r.z, r.w)
		_lp[b] = p
		_lr[b] = r


## cada punho no seu ponto do aro, girado com o volante; o braço (ombro ->
## cotovelo -> pulso) chega lá por IK de dois ossos e a mão gira junto com o
## volante. Por cima (braço natural): a mão rola e inclina no aro e o cotovelo
## vai pro lado onde o pulso fica reto; esses 3 ângulos saem da tabela do
## carro (_montar_tabela) interpolada em s. busca = montando a tabela: a
## solução vizinha de cada mão ([Vector3(rola, inclina, cotovelo), ângulo do
## cotovelo sem limite]); devolve as escolhidas
func _segura_volante(giro: float, s: float, busca: Array = []) -> Array:
	var g: Array = []
	g.resize(_pais.size())
	for b in _pais.size():
		var t := Transform3D(Basis(_lr[b]), _lp[b])
		g[b] = t if _pais[b] < 0 else g[_pais[b]] * t
	var rot := Basis(_ve, giro)
	var gira := Transform3D(rot, _vc - rot * _vc)
	var escolhas: Array = []
	for hi in _maos.size():
		var m: Dictionary = _maos[hi]
		var alvo: Transform3D = gira * m.pega
		var sup: int = m.sup
		var inf: int = m.inf
		var mao: int = m.mao
		var a: Vector3 = g[sup].origin
		var b0: Vector3 = g[inf].origin
		var w0: Vector3 = g[mao].origin
		var l1 := a.distance_to(b0)
		var l2 := b0.distance_to(w0)
		# volante longe (5 carros: braço esticado não chega): o ombro avança,
		# girando a clavícula na direção do aro até o pulso alcançar (até 35°)
		var omb: int = _pais[sup]
		var s0: Vector3 = g[omb].origin
		var alc := (l1 + l2) * 0.98
		alcance = maxf(alcance, (alvo.origin - a).length() / (l1 + l2))
		var eixo := (a - s0).cross(alvo.origin - s0)
		if (alvo.origin - a).length() > alc and eixo.length_squared() > 1e-10:
			eixo = eixo.normalized()
			var lo := 0.0
			var hi_ := deg_to_rad(35.0)
			for it in 12:
				var meio := (lo + hi_) * 0.5
				if (alvo.origin - (s0 + Basis(eixo, meio) * (a - s0))).length() > alc:
					lo = meio
				else:
					hi_ = meio
			var q := Basis(eixo, hi_)
			_lr[omb] = (g[_pais[omb]].basis.inverse() * (q * g[omb].basis)).get_rotation_quaternion()
			for o in [omb, sup, inf, mao]:
				g[o] = Transform3D(q * g[o].basis, s0 + q * (g[o].origin - s0))
			a = g[sup].origin
			b0 = g[inf].origin
			w0 = g[mao].origin
		var fora := Vector3(signf(a.x - g[_pais[omb]].origin.x), 0.0, 0.0)
		var punho: Vector3 = alvo * m.cent
		var raio_p := punho - _vc
		raio_p = (raio_p - _ve * raio_p.dot(_ve)).normalized()
		var tg := _ve.cross(raio_p).normalized()
		var ax_m: Vector3 = m.ax
		var sol := Vector3.ZERO
		if busca.size() > hi:
			var achada: Array = _busca_mao(a, l1, l2, alvo, punho, raio_p, tg, ax_m, fora, b0 - a, busca[hi])
			sol = achada[0]
			escolhas.append(achada)
		elif m.has("tab"):
			var tab: PackedVector3Array = m.tab
			var x := clampf((s + 1.0) * 0.5, 0.0, 1.0) * (tab.size() - 1)
			var k0 := mini(int(x), tab.size() - 2)
			sol = tab[k0].lerp(tab[k0 + 1], x - k0)
		var rr := Basis(raio_p, sol.y) * Basis(tg, sol.x)
		alvo = Transform3D(rr * alvo.basis, punho + rr * (alvo.origin - punho))
		var para := alvo.origin - a
		var d := clampf(para.length(), absf(l1 - l2) + 1e-4, l1 + l2 - 1e-4)
		var dir := para.normalized()
		var cot: Vector3
		if m.has("tab") or busca.size() > hi:
			cot = _cotovelo_ang(a, alvo.origin, l1, l2, sol.z, fora, b0 - a)
		else:
			cot = _cotovelo_ang(a, alvo.origin, l1, l2,
				_limita_cotovelo(a, alvo.origin, l1, l2, _angulo_polo(a, alvo.origin, b0 - a, fora, 0.0), fora, b0 - a), fora, b0 - a)
		var r1 := Quaternion((b0 - a).normalized(), (cot - a).normalized())
		var w1: Vector3 = cot + r1 * (w0 - b0)
		var r2 := Quaternion((w1 - cot).normalized(), (a + dir * d - cot).normalized())
		var b_sup: Basis = Basis(r1) * g[sup].basis
		var b_inf: Basis = Basis(r2 * r1) * g[inf].basis
		# parte da torção da mão (em volta do antebraço) vai pro antebraço
		var f := (a + dir * d - cot).normalized()
		var rel0_m: Basis = m.rel0
		var q: Quaternion = (alvo.basis * (b_inf * rel0_m).inverse()).get_rotation_quaternion()
		var tor := wrapf(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(f), q.w), -PI, PI)
		b_inf = Basis(f, tor * TORCAO_ANTEBRACO) * b_inf
		_lr[sup] = (g[_pais[sup]].basis.inverse() * b_sup).get_rotation_quaternion()
		_lr[inf] = (b_sup.inverse() * b_inf).get_rotation_quaternion()
		_lr[mao] = (b_inf.inverse() * alvo.basis).get_rotation_quaternion()
	return escolhas


## folga do cotovelo e até a carroceria pro lado de fora dele (paredes do
## car.gd; INF fora da grade)
func _folga_parede(e: Vector3, fora: Vector3) -> float:
	if paredes.is_empty():
		return INF
	var lado := 1 if fora.x > 0.0 else -1
	var f := _folga_lado(e, lado)
	if PAREDE_SIMETRICA and _vol:
		# o mesmo cotovelo espelhado no plano do volante contra a parede do
		# outro lado: a porta de um lado segura os dois braços igual
		var nl := _ve.cross(Vector3.UP).normalized()
		f = minf(f, _folga_lado(e - 2.0 * nl * nl.dot(e - _vc), -lado))
	return f


func _folga_lado(e: Vector3, lado: int) -> float:
	var passo: Vector2 = paredes.passo
	var n: Vector2i = paredes.n
	var i := floori((e.y - paredes.y0) / passo.x)
	var j := floori((e.z - paredes.z0) / passo.y)
	if i < 0 or j < 0 or i >= n.x or j >= n.y:
		return INF
	var d: PackedFloat32Array = paredes.dist[lado]
	return d[i * n.y + j] - (e.x - paredes.x) * lado


## ângulo do cotovelo final: preso em 0..COTOVELO_FORA e, se o cotovelo fica a
## menos de PAREDE_FOLGA da carroceria, vai pra dentro (até COTOVELO_DENTRO)
func _limita_cotovelo(a: Vector3, w: Vector3, l1: float, l2: float, th: float, fora: Vector3, ref: Vector3) -> float:
	var t := clampf(th, deg_to_rad(cotovelo_min), deg_to_rad(COTOVELO_FORA))
	if paredes.is_empty():
		return t
	var passo := deg_to_rad(5.0)
	while t > -deg_to_rad(COTOVELO_DENTRO) and _folga_parede(_cotovelo_ang(a, w, l1, l2, t, fora, ref), fora) < parede_folga:
		t -= passo
	return t


## melhor (rola, inclina, cotovelo) de uma mão perto da solução vizinha (viz;
## em s = 0 a grade inteira): a mão rola em volta do aro (tg) e inclina em volta
## do raio (raio_p) no punho, e o cotovelo vai onde o antebraço chega na
## direção que a mão pede (preso na faixa do COTOVELO_FORA, contínuo com o do
## vizinho). Custo = dobra do pulso + ROLA_PESO/INCLINA_PESO
func _busca_mao(a: Vector3, l1: float, l2: float, alvo: Transform3D, punho: Vector3, raio_p: Vector3,
		tg: Vector3, ax_m: Vector3, fora: Vector3, ref: Vector3, viz) -> Array:
	var lim := Vector2(deg_to_rad(ROLA_MAX), deg_to_rad(INCLINA_MAX))
	var best: Array = [Vector3.ZERO, 0.0]
	var custo_min := INF
	var centro := Vector2.ZERO
	var passo := Vector2(deg_to_rad(ROLA_MAX) / 6.0, deg_to_rad(INCLINA_MAX) / 2.0)
	var nk := Vector2i(6, 2)
	var polo_viz := _angulo_polo(a, alvo.origin, ref, fora, 0.0)
	if viz != null:
		var vs: Vector3 = viz[0]
		centro = Vector2(vs.x, vs.y)
		passo = Vector2(deg_to_rad(2.0), deg_to_rad(1.5))
		nk = Vector2i(3, 2)
		polo_viz = viz[1]
	for fase in 3:
		var c0 := centro
		for kp in range(-nk.x, nk.x + 1):
			for ki in range(-nk.y, nk.y + 1):
				var ang := (c0 + Vector2(kp * passo.x, ki * passo.y)).clamp(-lim, lim)
				var r := Basis(raio_p, ang.y) * Basis(tg, ang.x)
				var w := punho + r * (alvo.origin - punho)
				var u := (r * alvo.basis) * ax_m
				var bruto := _angulo_polo(a, w, (w - u * l2) - a, fora, polo_viz)
				var th := _limita_cotovelo(a, w, l1, l2, bruto, fora, ref)
				var e := _cotovelo_ang(a, w, l1, l2, th, fora, ref)
				var custo: float = u.angle_to(w - e) + ROLA_PESO * absf(ang.x) + INCLINA_PESO * absf(ang.y)
				if custo < custo_min:
					custo_min = custo
					best = [Vector3(ang.x, ang.y, th), bruto]
					centro = ang
		passo /= 4.0
		nk = Vector2i(3, 2)
	return best


## tabela do braço natural: a solução de cada mão em TAB_N direções do volante
## (-1..1), partindo do volante reto (grade inteira) e andando pros dois lados
## sempre perto da vizinha: os ângulos variam liso com o volante (busca solta
## por quadro trocava de solução e a mão estalava: até 62° e 26 cm por passo
## de 2% do volante)
func _montar_tabela() -> void:
	var n := TAB_N
	var tabs: Array = []
	var brutos: Array = []
	for m in _maos:
		var t := PackedVector3Array()
		t.resize(n)
		tabs.append(t)
		var bt := PackedFloat32Array()
		bt.resize(n)
		brutos.append(bt)
		m.erase("tab")
	var meio := n / 2
	var ordem: Array = [meio]
	for k in range(meio + 1, n):
		ordem.append(k)
	for k in range(meio - 1, -1, -1):
		ordem.append(k)
	for k in ordem:
		var s: float = -1.0 + 2.0 * k / (n - 1)
		var viz: Array = []
		for h in tabs.size():
			var kv: int = k - 1 if k > meio else k + 1
			viz.append(null if k == meio else [tabs[h][kv], brutos[h][kv]])
		_anima(s)
		var sol: Array = _segura_volante(giro_volante(s), s, viz)
		for h in tabs.size():
			tabs[h][k] = sol[h][0]
			brutos[h][k] = sol[h][1]
	# tudo suavizado ao longo do volante: perto do volante todo o braço fica
	# quase esticado, a direção do cotovelo fica mal definida e mudava 70° numa
	# casa da tabela (Fireball)
	for h in _maos.size():
		var t: PackedVector3Array = tabs[h]
		for passada in SUAVIZA:
			var u := t.duplicate()
			for k in range(1, n - 1):
				u[k] = t[k - 1] * 0.25 + t[k] * 0.5 + t[k + 1] * 0.25
			t = u
		_maos[h]["tab"] = t


## ângulo do cotovelo (0 = pra baixo, + = pra fora) pro cotovelo ir na
## direção de ref (em volta da linha ombro -> pulso), contínuo com o perto
## (sem pular de +180° pra -180°). SEM o limite: a tabela guarda esse e o
## limite (0..COTOVELO_FORA) entra no _cotovelo_ang; preso antes, passar por
## "pra cima" virava um pulo de 0° pra 55° (9 cm no Fireball)
func _angulo_polo(a: Vector3, w: Vector3, ref: Vector3, fora: Vector3, perto: float) -> float:
	var dir := (w - a).normalized()
	var baixo := Vector3.DOWN - dir * Vector3.DOWN.dot(dir)
	if baixo.length_squared() < 1e-8:
		return perto
	baixo = baixo.normalized()
	var lado := dir.cross(baixo)
	if lado.dot(fora) < 0.0:
		lado = -lado
	var polo := ref - dir * ref.dot(dir)
	var ang := atan2(polo.dot(lado), polo.dot(baixo))
	return perto + wrapf(ang - perto, -PI, PI)


## cotovelo do IK de dois ossos (ombro a, pulso w) com a direção dada pelo
## ângulo th (0 = pra baixo, + = pra fora do corpo, fora = lado do braço),
## preso em -COTOVELO_DENTRO..COTOVELO_FORA
func _cotovelo_ang(a: Vector3, w: Vector3, l1: float, l2: float, th: float, fora: Vector3, ref: Vector3) -> Vector3:
	var para := w - a
	var d := clampf(para.length(), absf(l1 - l2) + 1e-4, l1 + l2 - 1e-4)
	var dir := para.normalized()
	var baixo := Vector3.DOWN - dir * Vector3.DOWN.dot(dir)
	var polo: Vector3
	if baixo.length_squared() > 1e-8:
		baixo = baixo.normalized()
		var lado := dir.cross(baixo)
		if lado.dot(fora) < 0.0:
			lado = -lado
		var t := clampf(th, -deg_to_rad(COTOVELO_DENTRO), deg_to_rad(COTOVELO_FORA))
		polo = baixo * cos(t) + lado * sin(t)
	else:
		polo = ref - dir * ref.dot(dir)
		if polo.length_squared() < 1e-10:
			polo = dir.cross(_ve)
		polo = polo.normalized()
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	return a + dir * x + polo * sqrt(maxf(l1 * l1 - x * x, 0.0))


## transforms globais da pose de agora, lidos do esqueleto (o pose() grava
## lá o _lp/_lr, no GDScript ou no C++)
func _globais_agora() -> Array:
	var g: Array = []
	g.resize(_pais.size())
	for b in _pais.size():
		var t := Transform3D(Basis(skel.get_bone_pose_rotation(b)), skel.get_bone_pose_position(b))
		g[b] = t if _pais[b] < 0 else g[_pais[b]] * t
	return g


## conferência (tests/teste_volante.gd): distância de cada punho até o seu
## ponto no aro e do cotovelo até o da animação, na pose de agora (m)
func erro_maos(s: float, extra := 0.0) -> Array:
	var g := _globais_agora()
	# o ponto de cada mão no aro girado com o volante (giro + tremida): a mão
	# não pode escorregar (nov/2026 testamos a mão de fora parando a 40° do
	# topo com o volante girando por baixo: no teclado, volante todo quase
	# sempre, uma mão ficava parada e não tremia junto; o Matheus achou bugado)
	var rot := Basis(_ve, giro_volante(s) + extra)
	var gira := Transform3D(rot, _vc - rot * _vc)
	var out: Array = []
	for m in _maos:
		var alvo: Vector3 = (gira * m.pega) * m.cent
		out.append((g[m.mao] * m.cent).distance_to(alvo))
	return out


## conferência (tests/teste_volante.gd), na pose de agora, por braço
## (direito, esquerdo): ângulo do cotovelo (180 = esticado), dobra e torção do
## pulso em relação à animação do jogo (quadro 0, graus) e pra onde o cotovelo
## aponta (0 = pra baixo, + = pra fora do corpo, - = pra dentro, 180 = pra cima)
func medidas_bracos() -> Array:
	var g := _globais_agora()
	var g0 := _globais_quadro(0)
	var meio: Vector3 = g[skel.find_bone("upper_back")].origin
	var out: Array = []
	for m in _maos:
		var a: Vector3 = g[m.sup].origin
		var c: Vector3 = g[m.inf].origin
		var w: Vector3 = g[m.mao].origin
		var rel: Basis = g[m.inf].basis.inverse() * g[m.mao].basis
		var rel0: Basis = g0[m.inf].basis.inverse() * g0[m.mao].basis
		var d: Quaternion = (rel0.inverse() * rel).get_rotation_quaternion()
		var ax: Vector3 = (rel0.inverse() * (g0[m.inf].basis.inverse() * (g0[m.mao].origin - g0[m.inf].origin))).normalized()
		var tw := ax * Vector3(d.x, d.y, d.z).dot(ax)
		var twist := Quaternion(tw.x, tw.y, tw.z, d.w).normalized()
		var swing := d * twist.inverse()
		var polo := (c - a) - (w - a).normalized() * (c - a).dot((w - a).normalized())
		var fora := Vector3(signf(a.x - meio.x), 0.0, 0.0)
		out.append({"cotovelo": rad_to_deg((a - c).angle_to(w - c)),
			"pulso": rad_to_deg(2.0 * acos(clampf(absf(swing.w), 0.0, 1.0))),
			"torcao": rad_to_deg(2.0 * acos(clampf(absf(twist.w), 0.0, 1.0))),
			"aponta": rad_to_deg(atan2(polo.dot(fora), polo.dot(Vector3.DOWN)))})
	return out


## conferência: cotovelo e mão de cada braço na pose de agora (frame do
## esqueleto), pra medir pulos de um quadro pro outro
func juntas_bracos() -> Array:
	var g := _globais_agora()
	var out: Array = []
	for m in _maos:
		out.append([g[m.inf].origin, g[m.mao].basis.get_rotation_quaternion()])
	return out


## posição do osso da cabeça no mundo (pra conferir a câmera do piloto)
func cabeca_global() -> Vector3:
	return skel.global_transform * skel.get_bone_global_pose(_cabeca).origin


# ---------------------------------------------------- piloto do ATV (1c)
# Driver="ATV": ATV_Riding (Setup/RiderAnimation.xml), 11 poses de 2 quadros
# (assets/piloto/piloto_atv.json, tools/piloto.py) misturadas pelo grafo do
# 0x18d5d0 com o estado do piloto (0x186670, car: piloto_atv). A origem do
# piloto fica fixa (RAM: rider+0x300 = ARSE - ROOT do TURN_CENTRE_SLOW no
# quadro 0) e o quadril anda com a pose. Mãos: IK de 2 ossos da palma até
# o HAND_RIGHT (e o espelho dele) girado com o guidão (0x1a1650).
var atv := false
var _cp: Array = []               # [clipe][quadro][osso] Vector3
var _cr: Array = []               # [clipe][quadro][osso] Quaternion
var _braco_atv: Array = []        # por mão (direita, esquerda): [braço, antebraço, palma]
var _cpp_atv := false             # PilotoCpp.pose_atv (os mesmos números)
var _braco_rel: Array = []        # por mão: braço no frame do antebraço, pose parada (antebraco_fixo)
var _polegar: Array = []          # [right_thumb_01, right_thumb_02, ponta no frame do _02] (polegar_em)
var _dedos := {}                  # "right_index" etc. -> [osso _01, osso _02, ponta no frame do _02] (dedo_em)
# manobras (ATV_Stunts / Bike_Stunts, assets/piloto/manobras_<atv|moto>.json): quadros de cada
# clipe; carro/piloto/manobra_anima.gd diz qual clipe, o tempo e a mistura
var _mp: Array = []               # [clipe][quadro][osso] Vector3
var _mr: Array = []               # [clipe][quadro][osso] Quaternion
var _mt: Array = []               # [clipe] PackedFloat32Array dos tempos
var _mid := {}                    # nome -> clipe

const ATV_ARQUIVO := "piloto_atv.json"
const MANOBRAS_ARQUIVO := "manobras_atv.json"
const MANOBRAS_MOTO := "manobras_moto.json"

# moto (Bike_Riding, assets/piloto/piloto_moto.json do tools/piloto.py): os
# 14 clipes na ordem da tabela 0x54d5e0 (o grafo 0x18f1f8 lê clipe k em
# param_2[k + 2]), cada um com os seus quadros, tempos e duração (+0x40)
var moto := false
var _kp: Array = []               # [clipe][quadro][osso] Vector3
var _kr: Array = []               # [clipe][quadro][osso] Quaternion
var _kt: Array = []               # [clipe] PackedFloat32Array dos tempos
var _kd := PackedFloat32Array()   # [clipe] duração
var _cpp_moto := false            # PilotoCpp.pose_moto (os mesmos números)
var _mascara_base := PackedInt32Array()  # dedos e panos (_saida_moto, _saida_atv)
const MOTO_ARQUIVO := "piloto_moto.json"
const MOTO_CLIPES := 14
# máscara base do jogo (0x7f4718 +0x20, RAM dos saves da moto): os 23 ossos
# de dedo e de pano, fora da máscara do corpo (+0x2c) que os nós do ATV e da
# moto usam. Pelo nome: o esqueleto do jogo é um só
const MASCARA_BASE := ["cloth", "_index_", "_ring_", "_thumb_"]


func _encher_mascara_base() -> void:
	_mascara_base = PackedInt32Array()
	for b in skel.get_bone_count():
		var nb := skel.get_bone_name(b)
		for m in MASCARA_BASE:
			if nb.contains(m):
				_mascara_base.append(b)
				break


func carregar_atv(dir: String) -> bool:
	var arq := dir.path_join(ATV_ARQUIVO)
	if skel == null or not FileAccess.file_exists(arq):
		return false
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(arq))
	_cp.clear()
	_cr.clear()
	for c in d.clipes:
		var ps: Array = []
		var rs: Array = []
		for qd in c.quadros:
			var p: Array = []
			var r: Array = []
			for o in qd:
				p.append(Vector3(o[0], o[1], o[2]))
				r.append(Quaternion(o[3], o[4], o[5], o[6]).normalized())
			ps.append(p)
			rs.append(r)
		_cp.append(ps)
		_cr.append(rs)
	if _cp.size() != 11:
		return false
	# origem = ARSE - ROOT da pose parada (TURN_CENTRE_SLOW, quadro 0)
	var raiz := skel.find_bone("ROOT")
	var pai := skel.get_bone_parent(raiz)
	root_pos = _cp[0][0][pai] + _cr[0][0][pai] * _cp[0][0][raiz]
	_braco_atv.clear()
	for lado in ["right", "left"]:
		_braco_atv.append([skel.find_bone(lado + "_upper_arm"), skel.find_bone(lado + "_lower_arm"),
			skel.find_bone(lado + "_palm")])
	_encher_mascara_base()
	_vol = false
	atv = true
	_carregar_manobras(dir)
	_carregar_queda(dir)
	_cpp_atv = _cpp != null and _cpp.configurar_atv(self)
	pose_atv(0.0, 0.0, 0.0, 0.0, 0.0)
	# braço em relação ao antebraço na pose parada (antebraco_fixo)
	_braco_rel.clear()
	for k in _braco_atv.size():
		_braco_rel.append(skel.get_bone_global_pose(_braco_atv[k][1]).affine_inverse()
			* skel.get_bone_global_pose(_braco_atv[k][0]))
	return true


## moto (Driver BIKE): os clipes do Bike_Riding. Origem como no ATV
## (0x182ee8: ARSE - ROOT da 1ª avaliação, estado zerado = TURN_CENTRE_SLOW
## no quadro 0); mãos no guidão pelo mesmo IK (0x1a15a0 / 0x1a1650)
func carregar_moto(dir: String) -> bool:
	var arq := dir.path_join(MOTO_ARQUIVO)
	if skel == null or not FileAccess.file_exists(arq):
		return false
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(arq))
	_kp.clear()
	_kr.clear()
	_kt.clear()
	_kd = PackedFloat32Array()
	for c in d.clipes:
		var ps: Array = []
		var rs: Array = []
		for qd in c.quadros:
			var p: Array = []
			var r: Array = []
			for o in qd:
				p.append(Vector3(o[0], o[1], o[2]))
				r.append(Quaternion(o[3], o[4], o[5], o[6]).normalized())
			ps.append(p)
			rs.append(r)
		if ps.is_empty() or (ps[0] as Array).size() != _pais.size():
			return false
		_kp.append(ps)
		_kr.append(rs)
		_kt.append(PackedFloat32Array(c.tempos))
		_kd.append(float(c.dur))
	if _kp.size() != MOTO_CLIPES:
		return false
	var raiz := skel.find_bone("ROOT")
	var pai := skel.get_bone_parent(raiz)
	root_pos = _kp[1][0][pai] + _kr[1][0][pai] * _kp[1][0][raiz]
	_braco_atv.clear()
	for lado in ["right", "left"]:
		_braco_atv.append([skel.find_bone(lado + "_upper_arm"), skel.find_bone(lado + "_lower_arm"),
			skel.find_bone(lado + "_palm")])
	_encher_mascara_base()
	_vol = false
	moto = true
	_carregar_queda(dir)              # o Crash é genérico (grupo Light_High, ATV e moto)
	_carregar_manobras(dir, MANOBRAS_MOTO)
	_cpp_moto = _cpp != null and _cpp.configurar_moto(self)
	var zero := PackedFloat32Array()
	zero.resize(ESTADO_MOTO)
	pose_moto(zero)
	# braço em relação ao antebraço na pose parada (antebraco_fixo, como no ATV)
	_braco_rel.clear()
	for k in _braco_atv.size():
		_braco_rel.append(skel.get_bone_global_pose(_braco_atv[k][1]).affine_inverse()
			* skel.get_bone_global_pose(_braco_atv[k][0]))
	return true


## câmera do guidão com as luvas (luvas_guidao, NOSSO): o cotovelo vai pra
## uma direção fixa da câmera, fora da tela (olho = câmera sem o olhar livre,
## frame do esqueleto; lado e cima em rad, o lado com o sinal da mão na
## tela), no ponto da reta a um antebraço do pulso; a mão fica onde está e o
## braço vai junto como na pose parada (a borda do cotovelo puxa pelos dois).
## O cotovelo da pose entra na tela quando o piloto se inclina pra frente ou
## vira (o corte aparecia, "oco", Matheus dez/2026; tests/teste_braco_guidao.gd).
## Depois do pose_atv ou do pose_moto
func antebraco_fixo(olho: Transform3D, lado: float, cima: float) -> void:
	for k in mini(_braco_atv.size(), _braco_rel.size()):
		var sup: int = _braco_atv[k][0]
		var inf: int = _braco_atv[k][1]
		var mao := skel.get_bone_parent(_braco_atv[k][2])
		var gi := skel.get_bone_global_pose(inf)
		var gm := skel.get_bone_global_pose(mao)
		var w := gm.origin
		var ant := gi.origin - w
		var l := ant.length()
		var bx := olho.basis.orthonormalized()
		var lw := bx.transposed() * (w - olho.origin)
		var sx := signf(lw.x) if lw.x != 0.0 else 1.0
		var a := (bx * Vector3(sx * tan(lado), -tan(cima), -1.0)).normalized()
		# |olho + t a - w| = l: dos 2 pontos, o mais perto do cotovelo da pose
		var ow := olho.origin - w
		var bq := a.dot(ow)
		var disc := bq * bq - (ow.length_squared() - l * l)
		var e: Vector3
		if disc >= 0.0:
			var t1 := -bq - sqrt(disc)
			var t2 := -bq + sqrt(disc)
			var e1 := olho.origin + a * t1
			var e2 := olho.origin + a * t2
			e = e1 if t1 > 0.0 and e1.distance_to(gi.origin) < e2.distance_to(gi.origin) else e2
		else:
			# a reta não chega a um antebraço do pulso: o ponto dela mais perto
			e = w + (olho.origin + a * maxf(-bq, 0.0) - w).normalized() * l
		var q := Quaternion(ant / l, (e - w).normalized())
		var gi2 := Transform3D(Basis(q) * gi.basis, e)
		_pose_global(sup, gi2 * _braco_rel[k])
		_pose_global(inf, gi2)
		_pose_global(mao, gm)


## mão girando em volta da manopla (comandos_moto, NOSSO): a mão k (0 =
## direita) gira ang em volta do eixo pelo centro (frame do esqueleto) e o
## braço acompanha. Depois do pose_moto e antes do antebraco_fixo (que segura
## a mão e só mexe o antebraço)
func torcer_mao(k: int, eixo: Vector3, centro: Vector3, ang: float) -> void:
	if absf(ang) < 1e-5 or k >= _braco_atv.size() or eixo.length_squared() < 1e-10:
		return
	_girar_ponta(_braco_atv[k][0], _braco_atv[k][1], skel.get_bone_parent(_braco_atv[k][2]), eixo, centro, ang)


## pé da moto no pedal (comandos_moto, NOSSO): o pé k (0 = direito) rola na
## pedaleira, ang em volta do eixo pelo pivô (frame do esqueleto; + = dedão
## pra baixo em volta do x do jogo), e a perna acompanha. Depois do pose_moto
func girar_pe(k: int, ang: float, pivo: Vector3, eixo := Vector3.RIGHT) -> void:
	if absf(ang) < 1e-5 or skel == null:
		return
	var lado := "right" if k == 0 else "left"
	var coxa := skel.find_bone(lado + "_thigh")
	var canela := skel.find_bone(lado + "_calf")
	var pe := skel.find_bone(lado + "_foot")
	if coxa < 0 or skel.get_bone_parent(canela) != coxa or skel.get_bone_parent(pe) != canela:
		return
	_girar_ponta(coxa, canela, pe, eixo, pivo, ang)


## o osso fim gira ang em volta do eixo pelo centro (frame do esqueleto) e
## os 2 de cima vão atrás: IK de 2 ossos até a origem nova dele, o cotovelo
## ou o joelho do mesmo lado (como o _ik_mao)
func _girar_ponta(sup: int, inf: int, fim: int, eixo: Vector3, centro: Vector3, ang: float) -> void:
	var gs := skel.get_bone_global_pose(sup)
	var gi := skel.get_bone_global_pose(inf)
	var gm := skel.get_bone_global_pose(fim)
	var r := Basis(eixo.normalized(), ang)
	var alvo := centro + r * (gm.origin - centro)
	var s := gs.origin
	var e := gi.origin
	var w := gm.origin
	var a := e.distance_to(s)
	var b := w.distance_to(e)
	var para := alvo - s
	var c := clampf(para.length(), absf(a - b) + 1e-4, a + b - 1e-4)
	var n := (e - s).cross(w - s)
	if n.length_squared() < 1e-10 or a < 1e-5 or b < 1e-5:
		return
	n = n.normalized()
	var dir := para.normalized()
	var angc := acos(clampf((a * a + c * c - b * b) / (2.0 * a * c), -1.0, 1.0))
	var e2 := s + dir.rotated(n, -angc) * a
	var q1 := Quaternion((e - s).normalized(), (e2 - s).normalized())
	var w1 := e2 + q1 * (w - e)
	var q2 := Quaternion((w1 - e2).normalized(), (s + dir * c - e2).normalized())
	_pose_global(sup, Transform3D(Basis(q1) * gs.basis, s))
	_pose_global(inf, Transform3D(Basis(q2 * q1) * gi.basis, e2))
	_pose_global(fim, Transform3D(r * gm.basis, s + dir * c))


## vértices da borda que o corte da malha_fp abriu (cotovelo, quadril):
## aresta de um triângulo só na malha_fp e de dois no corpo inteiro (a luva e
## a manga têm bordas próprias, que não aparecem). Vértices na mesma posição
## contam como um (costura de UV). Guarda posição, ossos e pesos pra pele na
## mão (cortes_fp)
func _guardar_corte(pos: PackedVector3Array, pes: PackedFloat32Array, ovb: PackedInt32Array,
		idx: PackedInt32Array, idx_b: PackedInt32Array, skin: Skin) -> void:
	var unico := {}
	var can := PackedInt32Array()
	can.resize(pos.size())
	for i in pos.size():
		var k := Vector3i((pos[i] * 10000.0).round())
		if not unico.has(k):
			unico[k] = i
		can[i] = unico[k]
	var contas: Array = []
	for lista in [idx, idx_b]:
		var c := {}
		for t in lista.size() / 3:
			for e in 3:
				var a := can[lista[3 * t + e]]
				var b := can[lista[3 * t + (e + 1) % 3]]
				var k := Vector2i(mini(a, b), maxi(a, b))
				c[k] = c.get(k, 0) + 1
		contas.append(c)
	var vs := {}
	for k in contas[1]:
		if contas[1][k] == 1 and contas[0].get(k, 0) > 1:
			vs[k.x] = true
			vs[k.y] = true
	_corte_pos = PackedVector3Array()
	_corte_bon = PackedInt32Array()
	_corte_pes = PackedFloat32Array()
	for i in vs:
		_corte_pos.append(pos[i])
		for j in 4:
			_corte_bon.append(ovb[4 * i + j])
			_corte_pes.append(pes[4 * i + j])
	_skin_fp = skin


## dados do fatia_fp (a malha_fp já tampada): vértices separados pelo osso
## principal no frame do osso, a esfera de cada grupo e as arestas
func _guardar_perto(arr: Array, skin: Skin) -> void:
	_fp_pos = arr[Mesh.ARRAY_VERTEX]
	_fp_bon = arr[Mesh.ARRAY_BONES]
	_fp_pes = arr[Mesh.ARRAY_WEIGHTS]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var viz: Array = []
	viz.resize(_fp_pos.size())
	var grupos := {}
	for t in idx.size() / 3:
		for e in 3:
			var a := idx[3 * t + e]
			var b := idx[3 * t + (e + 1) % 3]
			for par in [[a, b], [b, a]]:
				if viz[par[0]] == null:
					viz[par[0]] = {}
				viz[par[0]][par[1]] = true
	_perto_viz.clear()
	for v in _fp_pos.size():
		_perto_viz.append(PackedInt32Array(viz[v].keys()) if viz[v] != null else PackedInt32Array())
		if viz[v] == null:
			continue
		var m := 0
		for j in 4:
			if _fp_pes[4 * v + j] > _fp_pes[4 * v + m]:
				m = j
		var o := _fp_bon[4 * v + m]
		if not grupos.has(o):
			grupos[o] = [[], [], []]
		var aresta := 0.0
		for n in viz[v]:
			aresta = maxf(aresta, _fp_pos[v].distance_to(_fp_pos[n]))
		grupos[o][0].append(skin.get_bind_pose(o) * _fp_pos[v])
		grupos[o][1].append(v)
		grupos[o][2].append(aresta + PERTO_E)
	for o in grupos:
		var pts := PackedVector3Array(grupos[o][0])
		var ms := PackedFloat32Array(grupos[o][2])
		var caixa := AABB(pts[0], Vector3.ZERO)
		for q in pts:
			caixa = caixa.expand(q)
		var c := caixa.get_center()
		var r := 0.0
		for i in pts.size():
			r = maxf(r, pts[i].distance_to(c) + ms[i])
		_perto_osso.append(o)
		_perto_pts.append(pts)
		_perto_vid.append(PackedInt32Array(grupos[o][1]))
		_perto_m.append(ms)
		_perto_c.append(c)
		_perto_r.append(r)


## o plano de perto da câmera fatiando a malha_fp na tela: o lado de dentro
## aparece (o braço "oco"; a coxa da moto no Rodeo passa pelo olho). Fatia =
## aresta cruzando o plano dentro do retângulo dele (a mesma conta do
## teste_braco_guidao). inv = esqueleto -> câmera (olha pra -Z), th e tv =
## tangentes da meia tela; folga > 0 conta também o que passa a menos disso.
## Candidatos pela pele rígida (osso principal; sobra = a maior aresta do
## vértice + PERTO_E: o modelo do PS2 tem aresta longa na coxa), confirmados
## com a pele de verdade: a câmera do guidão esconde as luvas
func fatia_fp(inv: Transform3D, near: float, th: float, tv: float, folga := 0.0) -> bool:
	var esc := inv.basis.x.length()
	var raio := near * sqrt(1.0 + th * th + tv * tv) + folga
	var lx := th * near + folga
	var ly := tv * near + folga
	var pele := {}
	for k in _perto_osso.size():
		var t := inv * skel.get_bone_global_pose(_perto_osso[k])
		if (t * _perto_c[k]).length() > raio + esc * _perto_r[k]:
			continue
		var loc: PackedVector3Array = t * _perto_pts[k]
		var ms: PackedFloat32Array = _perto_m[k]
		for i in loc.size():
			var q := loc[i]
			var m := esc * ms[i]
			if absf(-q.z - near) < m + folga and absf(q.x) < lx + m and absf(q.y) < ly + m:
				if _fatia_v(_perto_vid[k][i], inv, near, th, tv, folga, pele):
					return true
	return false


## as arestas do vértice v cruzando o plano de perto dentro do retângulo (fatia_fp)
func _fatia_v(v: int, inv: Transform3D, near: float, th: float, tv: float, folga: float, pele: Dictionary) -> bool:
	var a := _pele_v(v, inv, pele)
	var e := folga + FATIA_EPS
	for n in _perto_viz[v]:
		var b := _pele_v(n, inv, pele)
		var da := -a.z - near
		var db := -b.z - near
		var q: Vector3
		if da * db <= 0.0 and da != db:
			q = a.lerp(b, da / (da - db))
		elif minf(absf(da), absf(db)) < e:
			q = a if absf(da) < absf(db) else b
		else:
			continue
		if absf(q.x) < th * near + e and absf(q.y) < tv * near + e:
			return true
	return false


## vértice v da malha_fp com a pele de verdade (os 4 ossos), no frame inv
func _pele_v(v: int, inv: Transform3D, pele: Dictionary) -> Vector3:
	if pele.has(v):
		return pele[v]
	var p := Vector3.ZERO
	for j in 4:
		var w := _fp_pes[4 * v + j]
		if w > 0.0:
			var o := _fp_bon[4 * v + j]
			p += w * (skel.get_bone_global_pose(o) * (_skin_fp.get_bind_pose(o) * _fp_pos[v]))
	p = inv * p
	pele[v] = p
	return p


## a borda do corte da malha_fp agora (frame do esqueleto): o olhar livre da
## câmera do guidão para antes dela entrar na tela (camera/guidao_livre.gd)
func cortes_fp() -> PackedVector3Array:
	var out := PackedVector3Array()
	if _skin_fp == null:
		return out
	var m := {}
	out.resize(_corte_pos.size())
	for i in _corte_pos.size():
		var v := Vector3.ZERO
		for j in 4:
			var w := _corte_pes[4 * i + j]
			if w <= 0.0:
				continue
			var b := _corte_bon[4 * i + j]
			if not m.has(b):
				m[b] = skel.get_bone_global_pose(b) * _skin_fp.get_bind_pose(b)
			v += w * ((m[b] as Transform3D) * _corte_pos[i])
		out[i] = v
	return out


## ponta do polegar direito no frame do right_thumb_02: a média dos 4
## vértices da luva (peso maior no _02) mais longe do osso, pela pose de
## ligação (polegar_em)
func _ponta_polegar(pos: PackedVector3Array, pes: PackedFloat32Array, ov: Array, skin: Skin) -> void:
	_polegar = []
	var b1 := skel.find_bone("right_thumb_01")
	var b2 := skel.find_bone("right_thumb_02")
	if b1 < 0 or b2 < 0:
		return
	var ponta := _ponta_osso(pos, pes, ov, skin, b2)
	if ponta.is_finite():
		_polegar = [b1, b2, ponta]


## pontas do indicador e do anelar (o anelar puxa os 3 de fora) das 2 mãos,
## como a do polegar (dedo_em: dedos nas manetes da moto, comandos_moto)
func _pontas_dedos(pos: PackedVector3Array, pes: PackedFloat32Array, ov: Array, skin: Skin) -> void:
	_dedos = {}
	for lado in ["right", "left"]:
		for dedo in ["index", "ring"]:
			var nome: String = lado + "_" + dedo
			var b1 := skel.find_bone(nome + "_01")
			var b2 := skel.find_bone(nome + "_02")
			if b1 < 0 or b2 < 0:
				continue
			var ponta := _ponta_osso(pos, pes, ov, skin, b2)
			if ponta.is_finite():
				_dedos[nome] = [b1, b2, ponta]


## média dos 4 vértices (osso principal = b) mais longe do osso b, no frame
## dele (pose de ligação); INF sem vértice
func _ponta_osso(pos: PackedVector3Array, pes: PackedFloat32Array, ov: Array, skin: Skin, b2: int) -> Vector3:
	var inv := skin.get_bind_pose(b2)
	var pts: Array = []
	for i in pos.size():
		var wm := 0.0
		var bm := -1
		for k in 4:
			if pes[4 * i + k] > wm:
				wm = pes[4 * i + k]
				bm = int(ov[4 * i + k])
		if bm == b2:
			pts.append(inv * pos[i])
	if pts.is_empty():
		return Vector3.INF
	pts.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.length_squared() > b.length_squared())
	var ponta := Vector3.ZERO
	var n := mini(4, pts.size())
	for i in n:
		ponta += pts[i]
	return ponta / n


## acelerador_polegar (NOSSO, carro/visual/acelerador.gd): a ponta do polegar
## direito no "alvo" (IK de 2 ossos, right_thumb_01 e _02; o nó dobra pro
## lado do "polo"). Frame do esqueleto. Depois do pose_atv (e do antebraco_fixo)
func polegar_em(alvo: Vector3, polo: Vector3) -> void:
	if _polegar.is_empty() or skel == null:
		return
	_dedo_ik(_polegar[0], _polegar[1], _polegar[2], alvo, polo)


## dedo da moto na manete (comandos_moto, NOSSO): "right_index",
## "right_ring" (os 3 de fora), "left_index" ou "left_ring" com a ponta no
## alvo, dobrando pro polo (frame do esqueleto); peso 0..1 = da pose de agora
## (na manopla) até o IK
func dedo_em(nome: String, alvo: Vector3, polo: Vector3, peso: float) -> void:
	if peso <= 0.0 or not _dedos.has(nome) or skel == null:
		return
	var d: Array = _dedos[nome]
	_dedo_ik(d[0], d[1], d[2], alvo, polo, minf(peso, 1.0))


## onde está o nó do dedo (o osso _01) agora (frame do esqueleto); INF sem o dedo
func no_dedo(nome: String) -> Vector3:
	if not _dedos.has(nome) or skel == null:
		return Vector3.INF
	return skel.get_bone_global_pose(_dedos[nome][0]).origin


## IK de 2 ossos (b1 -> b2 -> ponta no frame do b2): a ponta no alvo, a
## junta pro lado do polo (frame do esqueleto); peso < 1 mistura com a pose
## de agora
func _dedo_ik(b1: int, b2: int, ponta_l: Vector3, alvo: Vector3, polo: Vector3, peso := 1.0) -> void:
	var r1 := skel.get_bone_pose_rotation(b1)
	var r2 := skel.get_bone_pose_rotation(b2)
	var g1 := skel.get_bone_global_pose(b1)
	var g2 := skel.get_bone_global_pose(b2)
	var o := g1.origin
	var l1 := (g2.origin - o).length()
	var l2 := (g2 * ponta_l - g2.origin).length()
	var ao := alvo - o
	if ao.length_squared() < 1e-10 or l1 < 1e-5 or l2 < 1e-5:
		return
	var d := clampf(ao.length(), absf(l1 - l2) + 1e-4, l1 + l2 - 1e-4)
	var u := ao.normalized()
	# a junta: u girado pro polo pelo ângulo do triângulo (lei dos cossenos)
	var a := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var n := u.cross(polo - o)
	if n.length_squared() < 1e-12:
		return
	var j := o + (Basis(n.normalized(), a) * u) * l1
	var q1 := Quaternion((g2.origin - o).normalized(), (j - o).normalized())
	_pose_global(b1, Transform3D(Basis(q1) * g1.basis, o))
	g2 = skel.get_bone_global_pose(b2)
	var ponta := g2 * ponta_l
	var q2 := Quaternion((ponta - g2.origin).normalized(), (o + u * d - g2.origin).normalized())
	_pose_global(b2, Transform3D(Basis(q2) * g2.basis, g2.origin))
	if peso < 1.0:
		skel.set_bone_pose_rotation(b1, r1.slerp(skel.get_bone_pose_rotation(b1), peso))
		skel.set_bone_pose_rotation(b2, r2.slerp(skel.get_bone_pose_rotation(b2), peso))


## onde está a ponta do polegar direito agora (frame do esqueleto)
func ponta_polegar() -> Vector3:
	if _polegar.is_empty() or skel == null:
		return Vector3.INF
	return skel.get_bone_global_pose(_polegar[1]) * (_polegar[2] as Vector3)


## leva o osso pro global "alvo" girando o pose local (posição e rotação; a
## escala do pose fica: os ossos espelhados têm escala -1 que o pose_atv não
## mexe, e o set_bone_global_pose quebrava nela)
func _pose_global(b: int, alvo: Transform3D) -> void:
	var pai := skel.get_bone_parent(b)
	var pg := skel.get_bone_global_pose(pai) if pai >= 0 else Transform3D.IDENTITY
	var r := skel.get_bone_pose_rotation(b)
	var lt := Transform3D(Basis(r) * Basis.from_scale(skel.get_bone_pose_scale(b)), skel.get_bone_pose_position(b))
	var m := pg.affine_inverse() * (alvo * (pg * lt).affine_inverse()) * pg
	skel.set_bone_pose_position(b, m * lt.origin)
	skel.set_bone_pose_rotation(b, (m.basis.get_rotation_quaternion() * r).normalized())


## clipes das manobras (tools/piloto.py --so-manobras); sem o arquivo o
## piloto fica na pilotagem durante a manobra
func _carregar_manobras(dir: String, nome := MANOBRAS_ARQUIVO) -> void:
	_mp.clear()
	_mr.clear()
	_mt.clear()
	_mid.clear()
	var arq := dir.path_join(nome)
	if not FileAccess.file_exists(arq):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(arq))
	if not d is Dictionary:
		return
	var nomes: Array = d.clipes.keys()
	nomes.sort()
	for nm in nomes:
		var c: Dictionary = d.clipes[nm]
		var ps: Array = []
		var rs: Array = []
		for qd in c.quadros:
			var p: Array = []
			var r: Array = []
			for o in qd:
				p.append(Vector3(o[0], o[1], o[2]))
				r.append(Quaternion(o[3], o[4], o[5], o[6]).normalized())
			ps.append(p)
			rs.append(r)
		_mid[nm] = _mp.size()
		_mp.append(ps)
		_mr.append(rs)
		_mt.append(PackedFloat32Array(c.tempos))


## um clipe de manobra no tempo t (s), entre os 2 quadros vizinhos
func _clipe_manobra(c: int, t: float) -> Array:
	var tt: PackedFloat32Array = _mt[c]
	var nq := tt.size()
	var k := 0
	while k < nq - 2 and tt[k + 1] <= t:
		k += 1
	var f := 0.0
	if nq > 1 and tt[k + 1] > tt[k]:
		f = clampf((t - tt[k]) / (tt[k + 1] - tt[k]), 0.0, 1.0)
	var k1 := mini(k + 1, nq - 1)
	var n := _pais.size()
	var op: Array = []
	var orr: Array = []
	op.resize(n)
	orr.resize(n)
	var p0: Array = _mp[c][k]
	var p1: Array = _mp[c][k1]
	var r0: Array = _mr[c][k]
	var r1: Array = _mr[c][k1]
	for b in n:
		op[b] = (p0[b] as Vector3).lerp(p1[b], f)
		orr[b] = (r0[b] as Quaternion).slerp(r1[b], f)
	return [op, orr]


## pose da entrada k da mistura da manobra (0 pilotagem, 1 principal, 2 saída)
func _entrada_manobra(k: int, pil: Array, mb: Array) -> Array:
	if k == 0:
		return pil
	var nome := String(mb[3] if k == 1 else mb[5])
	if not _mid.has(nome):
		return pil
	return _clipe_manobra(int(_mid[nome]), float(mb[4] if k == 1 else mb[6]))


## um clipe do ATV no tempo |d| x duração (2 quadros: o 0 é a direção no
## centro e o 1 a direção toda), espelhado como no STEER_LEFT. Entre os 2
## quadros em linha reta, sem normalizar (o mesmo decodificador da moto,
## 0x22f230; a RAM dos 6 saves do ATV bate assim)
func _clipe_atv(c: int, f: float, esp: bool) -> Array:
	return _amostra(_cp[c][0], _cp[c][1], _cr[c][0], _cr[c][1], f, esp, true)


## um clipe da moto na fração fr da duração (0x22f200: tempo = fr x +0x40),
## entre os 2 quadros vizinhos, espelhado como no _clipe_atv. Entre os
## quadros o quatérnio vai em LINHA RETA, sem normalizar (a RAM dos 5 saves
## da moto bate assim, até no voando com o tempo no meio do quadro)
func _clipe_moto(c: int, fr: float, esp: bool) -> Array:
	var tt: PackedFloat32Array = _kt[c]
	var t := fr * _kd[c]
	var nq := tt.size()
	var k := 0
	while k < nq - 2 and tt[k + 1] <= t:
		k += 1
	var f := 0.0
	if nq > 1 and tt[k + 1] > tt[k]:
		f = clampf((t - tt[k]) / (tt[k + 1] - tt[k]), 0.0, 1.0)
	var k1 := mini(k + 1, nq - 1)
	return _amostra(_kp[c][k], _kp[c][k1], _kr[c][k], _kr[c][k1], f, esp, true)


## linear = true: o quatérnio em linha reta sem normalizar (o jogo: ATV e
## moto); false: slerp (as manobras, ainda sem RAM)
func _amostra(p0: Array, p1: Array, r0: Array, r1: Array, f: float, esp: bool, linear := false) -> Array:
	var n := _pais.size()
	var op: Array = []
	var orr: Array = []
	op.resize(n)
	orr.resize(n)
	for b in n:
		var src := _esp[b] if esp else b
		var p: Vector3 = p0[src].lerp(p1[src], f)
		var r: Quaternion
		if linear:
			r = r0[src] + (r1[src] - r0[src]) * f
		else:
			r = r0[src].slerp(r1[src], f)
		if esp:
			p.x = -p.x
			r = Quaternion(r.x, -r.y, -r.z, r.w)
		op[b] = p
		orr[b] = r
	return [op, orr]


## mistura com slerp (manobra e queda, ainda sem RAM pra conferir; o grafo
## de pilotagem usa o _mx, o 0x230ad8 do jogo): peso 0 = A, 1 = B
static func _mistura_atv(a: Array, b: Array, w: float) -> Array:
	if w <= 0.0:
		return a
	if w >= 1.0:
		return b
	var n: int = a[0].size()
	var op: Array = []
	var orr: Array = []
	op.resize(n)
	orr.resize(n)
	for k in n:
		op[k] = (a[0][k] as Vector3).lerp(b[0][k], w)
		orr[k] = (a[1][k] as Quaternion).slerp(b[1][k], w)
	return [op, orr]


## saída do grafo do ATV: o jogo não tem Mask_Base (0x18d5d0) e os nós só
## calculam os ossos do corpo (0x7f4718 +0x2c); nas matrizes do esqueleto os
## dedos e panos ficam FIXOS no TURN_CENTRE_SLOW quadro 0, sem espelho (RAM
## dos 6 saves do ATV; o atv_2rodas separa). Normaliza no fim, como a moto
func _saida_atv(out: Array) -> Array:
	var op: Array = (out[0] as Array).duplicate()
	var orr: Array = (out[1] as Array).duplicate()
	for b in _mascara_base:
		op[b] = _cp[0][0][b]
		orr[b] = _cr[0][0][b]
	for b in orr.size():
		orr[b] = (orr[b] as Quaternion).normalized()
	return [op, orr]


## pose do ATV (0x18d5d0). Tudo nos sinais do jogo: d = direção do piloto
## (+ = direita), r = rolagem (y do eixo da direita), i = inclinação (+ =
## pra frente), ar e vel em 0..1. alvos = [mão direita, mão esquerda] no
## frame do esqueleto (vazio = sem IK). mb = a manobra (manobra_anima.pose:
## [a, b, w, clipe principal, t, clipe da saída, t, IK direita, IK
## esquerda]; vazio = só a pilotagem). lod = o fator que o jogo multiplica
## em todos os pesos (holder +0x54..+0x70, RiderAnimationLOD; 1 perto: o
## LOD do piloto ainda não foi portado, 0.72 na RAM da largada da CL01)
func pose_atv(d: float, r: float, i: float, ar: float, vel: float, alvos: Array = [], mb: Array = [],
		lod := 1.0) -> void:
	if skel == null or not atv:
		return
	if _cpp_atv and _cpp.pose_atv(d, r, i, ar, vel, alvos, mb, lod):
		return
	var esp := d < 0.0
	var f := absf(d)
	# centro: lento / rápido pela velocidade, depois o do ar
	var wv := vel * lod
	var n8: Array
	if wv <= 0.0:
		n8 = _clipe_atv(0, f, esp)
	elif wv >= 1.0:
		n8 = _clipe_atv(1, f, esp)
	else:
		n8 = _mx(_clipe_atv(0, f, esp), _clipe_atv(1, f, esp), wv)
	var wa := ar * lod
	var n9 := n8 if wa <= 0.0 else _mx(n8, _clipe_atv(2, f, esp), wa)
	# frente / trás pela inclinação (chão e ar)
	var ia := absf(i)
	var n13 := n9
	if ia > 0.0:
		var g := 7 if i >= 0.0 else 9
		var n10 := _clipe_atv(g, f, esp)
		if wa > 0.0:
			n10 = _mx(n10, _clipe_atv(g + 1, f, esp), wa)
		n13 = _mx(n9, n10, ia * lod)
	# lados pela rolagem x 2 (o clipe sai pelo lado da rolagem e da direção)
	var r2 := clampf(2.0 * r, -1.0, 1.0)
	var lento: int
	var esp_r: bool
	if r2 > 0.0:
		lento = 3 if esp else 5
		esp_r = false
	else:
		lento = 5 if esp else 3
		esp_r = true
		r2 = -r2
	var out := n13
	if r2 > 0.0:
		var n11: Array
		if wv <= 0.0:
			n11 = _clipe_atv(lento, f, esp_r)
		elif wv >= 1.0:
			n11 = _clipe_atv(lento + 1, f, esp_r)
		else:
			n11 = _mx(_clipe_atv(lento, f, esp_r), _clipe_atv(lento + 1, f, esp_r), wv)
		var n12 := _mx(n9, n11, r2 * lod)
		out = _mx(n13, n12, r2 / (r2 + ia) * lod)
	_manobra(_saida_atv(out), alvos, mb)


## manobra (nó 0x191de8; a entrada base+1 = a saída do grafo de pilotagem,
## 0x191100): a mistura do jogo entre pilotagem, clipe principal e saída;
## depois o IK de cada mão com o peso da máscara. ATV e moto
func _manobra(out: Array, alvos: Array, mb: Array) -> void:
	var w_ik := [1.0, 1.0]
	if mb.size() >= 9:
		var pa := _entrada_manobra(int(mb[0]), out, mb)
		var pb := pa if int(mb[1]) == int(mb[0]) else _entrada_manobra(int(mb[1]), out, mb)
		out = _mistura_atv(pa, pb, float(mb[2]))
		w_ik = [float(mb[7]), float(mb[8])]
	_aplicar_pose(out, alvos, w_ik)


## a pose do grafo no esqueleto, com o IK de cada mão (peso da máscara)
func _aplicar_pose(out: Array, alvos: Array, w_ik: Array) -> void:
	_lp = (out[0] as Array).duplicate()
	_lr = (out[1] as Array).duplicate()
	for k in mini(alvos.size(), 2):
		_ik_mao(_braco_atv[k], alvos[k], w_ik[k])
	for b in skel.get_bone_count():
		skel.set_bone_pose_position(b, _lp[b])
		skel.set_bone_pose_rotation(b, _lr[b])
	if _cabeca >= 0:
		skel.set_bone_pose_scale(_cabeca, Vector3.ONE * (0.001 if sem_cabeca else 1.0))


## estado do piloto da moto (rider+0x2d8, 0x186940; carro_cabine
## _estado_piloto_moto): 0 direção, 1 rolagem, 2 frente/trás, 3 ar, 4 e 5
## deitado na curva (quanto e pra onde), 7 parado, 8..10 a mola do corpo
## (x, z, y), 18 empinando, 19 a mistura do empinar, 20 tempo da de trás no ar
const ESTADO_MOTO := 21


## 0x230ad8 sem calcular o lado que não entra (peso 0 ou 1: o outro é null).
## No meio é o 0x230b70 -> 0x22cd08 (VU0): posição E quatérnio em linha reta,
## sem normalizar (|q| cai até uns 5% na RAM; o slerp errava 0.03), com o B
## virado pro lado do A (o espelho do jogo troca o sinal do quatérnio, w < 0
## na RAM, e a mistura com um sem espelho ainda bate: o VU0 alinha)
static func _mx(a, b, w: float) -> Array:
	if w <= 0.0:
		return a
	if w >= 1.0:
		return b
	var n: int = a[0].size()
	var op: Array = []
	var orr: Array = []
	op.resize(n)
	orr.resize(n)
	for k in n:
		op[k] = (a[0][k] as Vector3).lerp(b[0][k], w)
		var ra: Quaternion = a[1][k]
		var rb: Quaternion = b[1][k]
		if ra.dot(rb) < 0.0:
			rb = -rb
		orr[k] = ra + (rb - ra) * w
	return [op, orr]


## Merge_Mask (nó 20, 0x230430 -> 0x22dbd0): a saída do grafo (nó 18) com os
## ossos da máscara base (0x7f4718 +0x20: dedos e panos) trocados pelo
## Mask_Base (nó 19 = TURN_CENTRE_SLOW no tempo 0, sem espelho, 0x18eea0).
## Os outros nós só calculam os ossos da máscara +0x2c (o resto do corpo).
## Normaliza no fim (o Basis do Godot já divide por |q|^2; o IK precisa)
func _saida_moto(out: Array) -> Array:
	var op: Array = (out[0] as Array).duplicate()
	var orr: Array = (out[1] as Array).duplicate()
	for b in _mascara_base:
		op[b] = _kp[1][0][b]
		orr[b] = _kr[1][0][b]
	for b in orr.size():
		orr[b] = (orr[b] as Quaternion).normalized()
	return [op, orr]


## pose da moto (grafo 0x18f1f8, nós da tabela 0x54d538), no estado s do
## jogo. alvos = [mão direita, mão esquerda] no frame do esqueleto; mb = a
## manobra (manobra_anima.pose, como no pose_atv)
func pose_moto(s: PackedFloat32Array, alvos: Array = [], mb: Array = []) -> void:
	if skel == null or not moto or s.size() < ESTADO_MOTO:
		return
	if _cpp_moto and _cpp.pose_moto(s, alvos, mb):
		return
	var f14 := -s[0]
	var lr := clampf(s[1] * 0.75 + s[8] * 0.75, -1.0, 1.0)
	var fb := clampf(s[2] * 0.75 + s[9] * 0.75, -1.0, 1.0)
	var pe := clampf(s[3] * 0.75 + s[10] * 0.75, 0.0, 1.0)
	var td := absf(f14)
	var esp_d := f14 < 0.0
	var esp_l := lr < 0.0
	var lra := absf(lr)
	var f13 := maxf(0.0, -f14 if esp_l else f14)
	var frente := fb >= 0.0
	var fba := absf(fb)
	var w16 := s[4] * lra
	var w15 := absf(s[5])
	# quem entra (peso 0 ou 1 corta o outro lado da mistura)
	var q16 := s[7] < 1.0
	var q12 := q16 and w16 < 1.0
	var q15 := q16 and w16 > 0.0
	var q8 := q12 and pe < 1.0
	var q11 := q12 and pe > 0.0
	var q4 := q8 and lra < 1.0
	var q7 := q8 and lra > 0.0
	var n16 = null
	if q16:
		var n12 = null
		if q12:
			var n8 = null
			if q8:
				var n4 = null
				if q4:
					var n2 = null
					if fba > 0.0:
						if frente:
							n2 = _clipe_moto(2, td, esp_d)
						else:
							n2 = _mx(_clipe_moto(3, td, esp_d) if s[19] < 1.0 else null,
								_clipe_moto(13, 0.0, false) if s[19] > 0.0 else null, s[19])
					n4 = _mx(_clipe_moto(1, td, esp_d) if fba < 1.0 else null, n2, fba)
				var n7 = null
				if q7:
					n7 = _mx(_clipe_moto(7, f13, esp_l) if fba < 1.0 else null,
						_clipe_moto(8 if frente else 9, f13, esp_l) if fba > 0.0 else null, fba)
				n8 = _mx(n4, n7, lra)
			var n11 = null
			if q11:
				n11 = _mx(_clipe_moto(4, td, esp_d) if fba < 1.0 else null,
					_clipe_moto(5 if frente else 6, td, esp_d) if fba > 0.0 else null, fba)
			n12 = _mx(n8, n11, pe)
		var n15 = null
		if q15:
			n15 = _mx(_clipe_moto(10, f13, esp_l) if w15 < 1.0 else null,
				_clipe_moto(11 if s[5] <= 0.0 else 12, f13, esp_l) if w15 > 0.0 else null, w15)
		n16 = _mx(n12, n15, w16)
	var n17 = _clipe_moto(0, (1.0 - f14) * 0.5, false) if s[7] > 0.0 else null
	_manobra(_saida_moto(_mx(n16, n17, s[7])), alvos, mb)


## globais de _lp/_lr (frame do esqueleto)
func _globais_lp() -> Array:
	var g: Array = []
	g.resize(_pais.size())
	for b in _pais.size():
		var t := Transform3D(Basis(_lr[b]), _lp[b])
		g[b] = t if _pais[b] < 0 else g[_pais[b]] * t
	return g


## IK de 2 ossos: o braço e o antebraço giram pra palma chegar no alvo, com
## a mão presa no antebraço (o jeito dela fica o da animação) e o cotovelo
## no mesmo plano da pose. (O solver do jogo, 0x19fd20, não foi lido: é o
## IK de 2 ossos comum, conferir com a RAM quando tiver save state virando)
func _ik_mao(ossos: Array, alvo: Vector3, peso := 1.0) -> void:
	if peso <= 0.0:
		return
	var sup: int = ossos[0]
	var inf: int = ossos[1]
	var palma: int = ossos[2]
	var antes := [_lr[sup], _lr[inf]]
	var g := _globais_lp()
	var s: Vector3 = g[sup].origin
	var e: Vector3 = g[inf].origin
	var p: Vector3 = g[palma].origin
	var a := e.distance_to(s)
	var bb := p.distance_to(e)
	var para := alvo - s
	var c := clampf(para.length(), absf(a - bb) + 1e-4, a + bb - 1e-4)
	var n := (e - s).cross(p - s)
	if n.length_squared() < 1e-10:
		n = (e - s).cross(Vector3.UP)
	n = n.normalized()
	var dir := para.normalized()
	var ang := acos(clampf((a * a + c * c - bb * bb) / (2.0 * a * c), -1.0, 1.0))
	# n = (e - s) x (p - s): girar em volta de n leva o cotovelo pra palma,
	# então da palma pro cotovelo é o giro NEGATIVO (com + o cotovelo
	# espelhava pro outro lado da reta ombro-palma)
	var e2 := s + dir.rotated(n, -ang) * a
	# braço: leva o cotovelo pro lugar novo
	var q1 := Quaternion((e - s).normalized(), (e2 - s).normalized())
	var r_sup: Quaternion = q1 * g[sup].basis.get_rotation_quaternion()
	var r_pai_sup: Quaternion = g[_pais[sup]].basis.get_rotation_quaternion()
	_lr[sup] = (r_pai_sup.inverse() * r_sup).normalized()
	# antebraço: leva a palma pro alvo
	var p1 := e2 + q1 * (p - e)
	var q2 := Quaternion((p1 - e2).normalized(), (alvo - e2).normalized())
	var r_inf: Quaternion = q2 * q1 * g[inf].basis.get_rotation_quaternion()
	_lr[inf] = (r_sup.inverse() * r_inf).normalized()
	if peso < 1.0:                  # entrando / saindo (0.05 s, 0x194bb0)
		_lr[sup] = (antes[0] as Quaternion).slerp(_lr[sup], peso)
		_lr[inf] = (antes[1] as Quaternion).slerp(_lr[inf], peso)


# ---- queda (nó do crash 0x195760, ragdoll 0x196298 e Post_Crash 0x19a528)
const QUEDA_ARQUIVO := "queda.json"  # tools/piloto.py (Generic/Crash do ATV_Riding)
const QUEDA_MISTURA := 0.2           # as 2 entradas da fila (0x193d68): 0.2 s
var _qp: Array = []                  # [clipe][quadro][osso] Vector3
var _qr: Array = []
var _qt: Array = []
var _qid := {}
var _q_ini: Array = []               # pose de quando caiu (de onde mistura)
var _q_a := -1                       # Crash_Forward / Crash_Backward
var _q_b := -1                       # o *_Finish
var queda_t := -1.0                  # tempo desde a queda (< 0 = em cima do carro)
var _q_post := -1                    # POST_CRASH_ON_BACK / _ON_FRONT
var _post_t := 0.0
var _post_mix := 0.5
var _post_ini: Array = []


func _carregar_queda(dir: String) -> void:
	_qp.clear()
	_qr.clear()
	_qt.clear()
	_qid.clear()
	var arq := dir.path_join(QUEDA_ARQUIVO)
	if not FileAccess.file_exists(arq):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(arq))
	if not d is Dictionary:
		return
	for nm in d.clipes:
		var c: Dictionary = d.clipes[nm]
		var ps: Array = []
		var rs: Array = []
		for qd in c.quadros:
			var p: Array = []
			var r: Array = []
			for o in qd:
				p.append(Vector3(o[0], o[1], o[2]))
				r.append(Quaternion(o[3], o[4], o[5], o[6]).normalized())
			ps.append(p)
			rs.append(r)
		_qid[nm] = _qp.size()
		_qp.append(ps)
		_qr.append(rs)
		_qt.append(PackedFloat32Array(c.tempos))


func _clipe_queda(c: int, t: float) -> Array:
	var tt: PackedFloat32Array = _qt[c]
	var nq := tt.size()
	var k := 0
	while k < nq - 2 and tt[k + 1] <= t:
		k += 1
	var f := 0.0
	if nq > 1 and tt[k + 1] > tt[k]:
		f = clampf((t - tt[k]) / (tt[k + 1] - tt[k]), 0.0, 1.0)
	var k1 := mini(k + 1, nq - 1)
	var op: Array = []
	var orr: Array = []
	op.resize(_pais.size())
	orr.resize(_pais.size())
	for b in _pais.size():
		op[b] = (_qp[c][k][b] as Vector3).lerp(_qp[c][k1][b], f)
		orr[b] = (_qr[c][k][b] as Quaternion).slerp(_qr[c][k1][b], f)
	return [op, orr]


func _dur_queda(c: int) -> float:
	var tt: PackedFloat32Array = _qt[c]
	return tt[tt.size() - 1] if tt.size() > 0 else 0.0


## 0x195bc0: as 5 esferas do corpo do piloto (raio 0.2) nos ossos da pose de
## agora: ROOT, cabeça, os 2 antebraços e o meio dos pés (no mundo)
func pontos_queda() -> PackedVector3Array:
	var out := PackedVector3Array()
	if skel == null:
		return out
	var g := skel.global_transform
	for nm in ["ROOT", "head", "right_lower_arm", "left_lower_arm"]:
		var b := skel.find_bone(nm)
		if b >= 0:
			out.append(g * skel.get_bone_global_pose(b).origin)
	var pe_e := skel.find_bone("left_foot")
	var pe_d := skel.find_bone("right_foot")
	if pe_e >= 0 and pe_d >= 0:
		out.append(g * ((skel.get_bone_global_pose(pe_e).origin + skel.get_bone_global_pose(pe_d).origin) * 0.5))
	return out


## 0x195760: caiu. Pra trás (frente . velocidade < 0) Crash_Backward, senão
## Crash_Forward, misturando 0.2 s da pose de agora; depois o *_Finish (0.2
## s). Sem IK nas mãos (0x19f550(ik, 0))
func comecar_queda(tras: bool) -> bool:
	var a := "CRASH_BACKWARD" if tras else "CRASH_FORWARD"
	if not (_qid.has(a) and _qid.has(a + "_FINISH")) or _lp.is_empty():
		return false
	_q_a = int(_qid[a])
	_q_b = int(_qid[a + "_FINISH"])
	_q_ini = [(_lp as Array).duplicate(), (_lr as Array).duplicate()]
	queda_t = 0.0
	return true


## caiu no ragdoll (carro/fisica/ragdoll.gd): guarda a pose montada pra
## volta; sem clipe, os ossos vêm dos membros (pose_membros)
func comecar_ragdoll() -> void:
	# a pose de agora do esqueleto (com o IK das mãos e do polegar, que não
	# passa pelo _lp/_lr): sem isso o desenho do ragdoll saía 0.2 a 0.35 m
	# fora dos membros já no 1º passo
	for b in skel.get_bone_count():
		_lp[b] = skel.get_bone_pose_position(b)
		_lr[b] = skel.get_bone_pose_rotation(b)
	_q_ini = [(_lp as Array).duplicate(), (_lr as Array).duplicate()]
	queda_t = 0.0
	_q_a = -1
	_q_b = -1
	_q_post = -1


## ragdoll: os ossos mapeados tomam a rotação e a origem do membro (espaço
## do esqueleto); os outros seguem o pai. mapa = osso -> membro (-1 = fica a
## pose local de antes); o membro 0 (ROOT) fica
func pose_membros(mapa: PackedInt32Array, rots: Array, origens: Array) -> void:
	if skel == null or _lp.is_empty():
		return
	var n := skel.get_bone_count()
	var g: Array = []
	g.resize(n)
	for b in n:
		var p := _pais[b]
		var t := Transform3D(Basis(_lr[b] as Quaternion), _lp[b])
		var gb: Transform3D = t if p < 0 else (g[p] as Transform3D) * t
		var i := mapa[b]
		if i > 0:
			var want := Transform3D(rots[i] as Basis, origens[i] as Vector3)
			var pt: Transform3D = Transform3D() if p < 0 else (g[p] as Transform3D)
			var loc := pt.affine_inverse() * want
			var q := loc.basis.get_rotation_quaternion()
			_lr[b] = q
			_lp[b] = loc.origin
			skel.set_bone_pose_rotation(b, q)
			skel.set_bone_pose_position(b, loc.origin)
			gb = want
		g[b] = gb


func _global_de(lp: Array, lr: Array, b: int) -> Transform3D:
	var t := Transform3D(Basis(lr[b] as Quaternion), lp[b])
	var p := _pais[b]
	while p >= 0:
		t = Transform3D(Basis(lr[p] as Quaternion), lp[p]) * t
		p = _pais[p]
	return t


## 0x19a528: parou no chão. O clipe Post_Crash misturando da pose do ragdoll
## (0x195090, 0.5 s). No ragdoll o jogo copia a posição E a rotação inteira
## do tronco pro corpo do piloto a cada passo (0x19a180: membro 0 +0x20 e
## +0x60..+0x80 -> piloto+0x60), e o clipe toca nesse quadro: ele é gravado
## DEITADO (coluna no y do esqueleto, peito no z; de costas ele senta, de
## bruços sobe o quadril). Aqui: a coluna do clipe (t = 0) na coluna de
## agora, com a rotação inteira (em pé ele virava um sentado dobrando pro
## chão). Coluna, não o ROOT: o tronco do ragdoll é o quadro ROOT -> neck
## (ragdoll.gd); pelo ROOT, quadril dobrado inclinava tudo e as pernas
## ficavam no ar
func comecar_post(nome: String, mistura: float) -> void:
	if skel == null or not _qid.has(nome):
		return
	var c := int(_qid[nome])
	var f0 := _clipe_queda(c, 0.0)
	var r := skel.find_bone("ROOT")
	if r < 0:
		return
	var g_ag := skel.global_transform
	var w_ag := g_ag * _global_de(_lp, _lr, r)
	# o esqueleto onde a coluna do clipe (t = 0) cai na coluna de agora; o
	# espelho (mão esquerda) vem junto no g_ag
	var gp := g_ag * _coluna(_lp, _lr) * _coluna(f0[0], f0[1]).affine_inverse()
	global_transform = gp * skel.transform.affine_inverse()
	# a pose de agora no esqueleto novo: só o ROOT muda (o resto é local)
	var ini_p: Array = (_lp as Array).duplicate()
	var ini_r: Array = (_lr as Array).duplicate()
	var pai := _pais[r]
	var gpai := _global_de(_lp, _lr, pai) if pai >= 0 else Transform3D()
	var loc := gpai.affine_inverse() * (gp.affine_inverse() * w_ag)
	ini_p[r] = loc.origin
	ini_r[r] = loc.basis.get_rotation_quaternion()
	_post_ini = [ini_p, ini_r]
	_q_post = c
	_post_t = 0.0
	_post_mix = mistura
	pose_queda(0.0)


## quadro da coluna no espaço do esqueleto (como o tronco do ragdoll): origem
## no ROOT, y pro pescoço, x = o x do ROOT tirado o que vai no y
func _coluna(lp: Array, lr: Array) -> Transform3D:
	var r := skel.find_bone("ROOT")
	var n := skel.find_bone("neck")
	var t := _global_de(lp, lr, r)
	if n < 0:
		return t
	var yy := (_global_de(lp, lr, n).origin - t.origin).normalized()
	var xx := (t.basis.x - yy * t.basis.x.dot(yy)).normalized()
	return Transform3D(Basis(xx, yy, xx.cross(yy)), t.origin)


## quanto falta do clipe do Post_Crash (0 = sem ele ou já acabou;
## carro_atv._levantando, melhoria levantar_espera)
func post_falta() -> float:
	if _q_post < 0 or queda_t < 0.0:
		return 0.0
	return maxf(_dur_queda(_q_post) - _post_t, 0.0)


## anda o clipe da queda e põe a pose
func pose_queda(dt: float) -> void:
	if skel == null or queda_t < 0.0:
		return
	if _q_post >= 0:
		queda_t += dt
		_post_t += dt
		var po := _mistura_atv(_post_ini, _clipe_queda(_q_post, minf(_post_t, _dur_queda(_q_post))),
			minf(_post_t / maxf(_post_mix, 1e-3), 1.0))
		_lp = (po[0] as Array).duplicate()
		_lr = (po[1] as Array).duplicate()
		for b in skel.get_bone_count():
			skel.set_bone_pose_position(b, _lp[b])
			skel.set_bone_pose_rotation(b, _lr[b])
		return
	if _q_a < 0:
		return
	queda_t += dt
	var da := _dur_queda(_q_a)
	var out: Array
	if queda_t < da:
		out = _mistura_atv(_q_ini, _clipe_queda(_q_a, queda_t), minf(queda_t / QUEDA_MISTURA, 1.0))
	else:
		var t2 := minf(queda_t - da, _dur_queda(_q_b))
		out = _mistura_atv(_clipe_queda(_q_a, da), _clipe_queda(_q_b, t2), minf((queda_t - da) / QUEDA_MISTURA, 1.0))
	_lp = (out[0] as Array).duplicate()
	_lr = (out[1] as Array).duplicate()
	for b in skel.get_bone_count():
		skel.set_bone_pose_position(b, _lp[b])
		skel.set_bone_pose_rotation(b, _lr[b])


## de volta no carro (reposto): a pose de antes da queda (montado) até o
## próximo quadro de pose, senão uma queda logo depois começaria da pose de caído
func terminar_queda() -> void:
	if _q_ini.size() == 2 and skel:
		_lp = (_q_ini[0] as Array).duplicate()
		_lr = (_q_ini[1] as Array).duplicate()
		for b in mini(skel.get_bone_count(), _lp.size()):
			skel.set_bone_pose_position(b, _lp[b])
			skel.set_bone_pose_rotation(b, _lr[b])
	queda_t = -1.0
	_q_a = -1
	_q_b = -1
	_q_ini = []
	_q_post = -1
	_post_ini = []


# ------------------------------------------------------------------ garagem
## piloto parado na garagem (carregador 0x3de5c0, por quadro 0x3dedc0): os
## clipes do FrontEnd (assets/piloto/piloto_menu.json, tools/piloto.py menu).
## Qual toca e quando: menu/vitrine.gd _piloto_passo
const MENU_ARQUIVO := "piloto_menu.json"
var _np: Array = []                  # [clipe][quadro][osso] Vector3
var _nr: Array = []                  # [clipe][quadro][osso] Quaternion
var _nt: Array = []                  # [clipe] PackedFloat32Array dos tempos
var _nd := PackedFloat32Array()      # [clipe] duração (+0x40 do .bac)
var _nid := {}                       # nome -> clipe


func carregar_menu(dir: String) -> bool:
	_np.clear()
	_nr.clear()
	_nt.clear()
	_nd.clear()
	_nid.clear()
	var arq := dir.path_join(MENU_ARQUIVO)
	if not FileAccess.file_exists(arq):
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(arq))
	if not d is Dictionary:
		return false
	for nm in d.clipes:
		var c: Dictionary = d.clipes[nm]
		var ps: Array = []
		var rs: Array = []
		for qd in c.quadros:
			var p: Array = []
			var r: Array = []
			for o in qd:
				p.append(Vector3(o[0], o[1], o[2]))
				r.append(Quaternion(o[3], o[4], o[5], o[6]).normalized())
			ps.append(p)
			rs.append(r)
		_nid[nm] = _np.size()
		_np.append(ps)
		_nr.append(rs)
		_nt.append(PackedFloat32Array(c.tempos))
		_nd.append(float(c.dur))
	return not _nid.is_empty()


func tem_menu(nome: String) -> bool:
	return _nid.has(nome)


func dur_menu(nome: String) -> float:
	return _nd[int(_nid[nome])] if _nid.has(nome) else 0.0


## o clipe nome no tempo t (s): entre os 2 quadros vizinhos com o quatérnio
## em linha reta (o decodificador do jogo, como na moto) e normalizado no fim
func pose_menu(nome: String, t: float) -> void:
	if not _nid.has(nome) or skel == null:
		return
	var c := int(_nid[nome])
	var tt: PackedFloat32Array = _nt[c]
	var nq := tt.size()
	var k := 0
	while k < nq - 2 and tt[k + 1] <= t:
		k += 1
	var f := 0.0
	if nq > 1 and tt[k + 1] > tt[k]:
		f = clampf((t - tt[k]) / (tt[k + 1] - tt[k]), 0.0, 1.0)
	var k1 := mini(k + 1, nq - 1)
	var out := _amostra(_np[c][k], _np[c][k1], _nr[c][k], _nr[c][k1], f, false, true)
	_lp = (out[0] as Array).duplicate()
	_lr = (out[1] as Array).duplicate()
	for b in skel.get_bone_count():
		skel.set_bone_pose_position(b, _lp[b])
		skel.set_bone_pose_rotation(b, (_lr[b] as Quaternion).normalized())
