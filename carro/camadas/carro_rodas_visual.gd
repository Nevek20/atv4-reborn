extends "res://carro/camadas/carro_materiais.gd"
## Malha das rodas (pneu, aro de fábrica, aro redondo NOSSO) e a posição e
## o giro delas por quadro (o C++ faz o mesmo em rodas.cpp visual_rodas).
## Camadas do car.gd, de baixo pra cima (uma só chama as de baixo): carro_base,
## carro_materiais, carro_rodas_visual, carro_cabine, carro_modelo,
## carro_efeitos, carro_motor, carro_pneus, carro_rodas, carro_atv,
## carro_dados, car.gd.



# ------------------------------------------------------------------ visual
func _make_wheel_mesh(w: Dictionary) -> void:
	var pivot := Node3D.new()       # frame do jogo (dentro do espelho)
	espelho.add_child(pivot)
	var spin := Node3D.new()
	pivot.add_child(spin)
	w.pivot = pivot
	w.spin_node = spin
	var path: String = wheel_front_file if w.front else wheel_rear_file
	if path != "" and ResourceLoader.exists(path):
		var mesh: Mesh = load(path) as Mesh
		# o aro redondo é do aro de 12 lados (buggy, truck e ATV); o da moto
		# é raiado: 3 discos chatos com os raios na textura (alfa) e o anel.
		# Redondo, ele ganhava a parede do perfil do buggy e os raios
		# entortavam (o Matheus: "rodas bugadas")
		if mesh is ArrayMesh and _tem("aro_redondo") and not vehicle_id.begins_with("BIKE"):
			mesh = _aro_redondo(mesh)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		# o arquivo da roda: com o aro redondo a malha é nova e sem caminho, e
		# a sujeira acha a camada de lama da banda (<roda>_camada.obj) por ele.
		# Sem isso só a moto (sem aro redondo) sujava o pneu (o Matheus, dez/2026)
		mi.set_meta("malha_path", path)
		# aro (oficina, Upgrade): a textura do material ALLOY vira a IG_ do aro
		# (IG_WHEEL_HEAVYCLASS_0N, IG_WHEEL_Douglas_Alloy_0N...). Sem compra, o
		# da DefaultConfig: no ATV a ALLOY do modelo (5 furos) nem carrega, o
		# jogo põe a Douglas_Alloy_04 (RAM); no buggy/truck a 01 = a ALLOY
		var aro: Texture2D = null
		var al: Dictionary = pecas.get("aros", {})
		var esc_aro := String(pecas_escolhidas.get("Alloy", ""))
		if esc_aro == "":
			esc_aro = aro_fabrica()
		if al.has(esc_aro):
			var ap := asset_dir.path_join(al[esc_aro]).simplify_path()
			if ResourceLoader.exists(ap):
				aro = load(ap)
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i)
			if m is StandardMaterial3D:
				var m2: StandardMaterial3D = m.duplicate()
				if aro and m2.albedo_texture and m2.albedo_texture.resource_path.get_file().contains("ALLOY"):
					m2.albedo_texture = aro
				material_do_jogo(m2)
				# aro raiado da moto (IG_WHEEL_MX_0N, ALLOY): os raios são a
				# textura com alfa (o fundo preto com alfa 0) e o PS2 recorta;
				# sem o recorte o aro era um disco preto com os raios
				if m2.albedo_texture and _tem_alfa(m2.albedo_texture):
					m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					m2.alpha_scissor_threshold = ALFA_CORTE
				# dos 2 lados: os cravos dos pneus de terra são caixas abertas
				# (484 dos 1210 triângulos da banda do DIRT_BUDGET têm aresta
				# solta); o PS2 desenha os 2 lados e no jogo eles ficam
				# inteiros. De um lado só, vistos de trás, ficavam "meio
				# invisíveis" (o Matheus, nov/2026)
				m2.cull_mode = BaseMaterial3D.CULL_DISABLED
				# borrão de movimento (NOSSO, roda_borrao.gd): mesma cor, borra girando
				mi.set_surface_override_material(i, RodaBorrao.material(m2) if BORRAO_RODAS else m2)
		w.malha_roda = mi
		# component map (14881): Mirror="1" nas rodas da esquerda do jogo
		# (o pivô está no frame do jogo, dentro do espelho)
		if w.left:
			mi.scale.x = -1.0
		# centro do modelo = centro da roda (sem deslocamento: matriz da RAM)
		spin.add_child(mi)
		# cópias girando junto pro borrão da forma (cravos, contorno): só no
		# carro do jogador (rodas_fantasma; os rivais desligam em ia.gd)
		w.fantasmas = RodaBorrao.fantasmas(mi) if BORRAO_RODAS and rodas_fantasma else []
		return
	push_warning("Roda não encontrada em %s. Veja docs/assets.md (rodas)." % path)
	var cyl := CylinderMesh.new()
	cyl.top_radius = w.r
	cyl.bottom_radius = w.r
	cyl.height = 0.34
	cyl.radial_segments = 20
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.08, 0.08)
	mat.roughness = 0.9
	cyl.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.rotation_degrees = Vector3(0, 0, 90)
	spin.add_child(mi)
	# um risco claro pra dar pra ver a roda girando
	var mark := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.36, 0.08, w.r * 1.6)
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.35, 0.35, 0.35)
	bm.material = mm
	mark.mesh = bm
	spin.add_child(mark)


## aro de fábrica (vehicles.xml DefaultConfig, Alloy) do carro
static var _aro_fab := {}
func aro_fabrica() -> String:
	if not _aro_fab.has(vehicle_id):
		_aro_fab[vehicle_id] = String(preload("res://carro/dados/pecas.gd").fabrica(vehicle_id).config.get("Alloy", ""))
	return _aro_fab[vehicle_id]


## Aro redondo (NOSSO, o Matheus pediu: "os parafusos ficam puxados até no
## jogo"; "aro_redondo" em desligadas volta ao do jogo). O aro do modelo do
## jogo (material ALLOY, igual em buggy, truck e ATV) é um polígono de 12
## lados: disco fundo até 1/3 do raio da textura e uma parede inclinada de
## 6 a 11 cm até a borda, onde cai o anel de fora da textura (os parafusos do
## beadlock). Na parede a imagem andava 1.6x mais na descida que em volta e,
## com triângulos de 30°, entortava dentro deles: viravam cometas. Aqui cada
## face mantém o PERFIL do jogo (os mesmos anéis: disco no fundo, parede até
## a borda; "reto" o Matheus reprovou), só que redondo (AROS_LADOS) e
## dividido (DIV_ARO), com o raio no uv sem esticar (conforme: na parede a
## imagem anda igual na descida e em volta; a borda no uv da borda do jogo,
## o disco em projeção plana), na mesma orientação (giro / espelho da
## textura nos vértices do jogo) e com a cor do vértice do jogo por anel. A
## aba depois da borda (atrás do pneu) fica como no jogo.
const AROS_LADOS := 48
const DIV_ARO := 6                       # divisões de cada trecho da parede
## raio no uv onde começa a faixa dos parafusos (medido nas texturas: o anel
## deles fica de 0.39 a 0.45 em todos os aros, ATV, buggy e truck): dali até a
## borda a parede não estica; o esticado vai pra faixa lisa entre o miolo
## (o disco, igual ao jogo) e os parafusos. ARO_PARAFUSOS=x testa
static var ARO_PARAFUSOS := float(OS.get_environment("ARO_PARAFUSOS")) if OS.has_environment("ARO_PARAFUSOS") else 0.385
static var _aro_cache := {}


static func _aro_redondo(mesh: ArrayMesh) -> ArrayMesh:
	var chave := mesh.resource_path
	if chave != "" and _aro_cache.has(chave):
		return _aro_cache[chave]
	var out := ArrayMesh.new()
	var mexeu := false
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var mat := mesh.surface_get_material(s)
		var tex: Texture2D = (mat as StandardMaterial3D).albedo_texture if mat is StandardMaterial3D else null
		if tex and tex.resource_path.get_file().contains("ALLOY"):
			var novo = _aro_arrays(arr)
			if novo != null:
				arr = novo
				mexeu = true
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(s), arr)
		out.surface_set_material(out.get_surface_count() - 1, mat)
		out.surface_set_name(out.get_surface_count() - 1, mesh.surface_get_name(s))
	var r: ArrayMesh = out if mexeu else mesh
	if chave != "":
		_aro_cache[chave] = r
	return r


static func _aro_arrays(arr: Array) -> Variant:
	var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var U: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var C: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var I: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var tem_cor := C.size() == V.size()
	if V.size() < 6 or U.size() != V.size():
		return null
	if I.is_empty():
		I.resize(V.size())
		for i in V.size():
			I[i] = i
	var caixa := AABB(V[0], Vector3.ZERO)
	for p in V:
		caixa = caixa.expand(p)
	# eixo da roda = o que tem os outros 2 lados da caixa iguais (o aro é
	# redondo em volta dele; a roda de trás do ATV é mais larga que alta)
	var ax := 0
	var melhor := INF
	for k in 3:
		var dif := absf(caixa.size[(k + 1) % 3] - caixa.size[(k + 2) % 3]) / maxf(caixa.size[(k + 1) % 3], 1e-6)
		if dif < melhor:
			melhor = dif
			ax = k
	var o0 := (ax + 1) % 3
	var o1 := (ax + 2) % 3
	var cen := caixa.get_center()
	var umin := U[0]
	var umax := U[0]
	for t in U:
		umin = umin.min(t)
		umax = umax.max(t)
	var cuv := (umin + umax) * 0.5
	var rr := PackedFloat32Array()
	var aa := PackedFloat32Array()
	var ur := PackedFloat32Array()
	rr.resize(V.size())
	aa.resize(V.size())
	ur.resize(V.size())
	for i in V.size():
		var d := V[i] - cen
		rr[i] = Vector2(d[o0], d[o1]).length()
		aa[i] = d[ax]
		ur[i] = (U[i] - cuv).length()
	# convenção de giro do modelo: sinal de (cruz . normal) da maioria
	var conv := 0.0
	if N.size() == V.size():
		for t in range(0, I.size() - 2, 3):
			var cr := (V[I[t + 1]] - V[I[t]]).cross(V[I[t + 2]] - V[I[t]])
			conv += signf(cr.dot(N[I[t]] + N[I[t + 1]] + N[I[t + 2]]))
	var giro := -1.0 if conv < 0.0 else 1.0
	var eax := Vector3.ZERO
	eax[ax] = 1.0
	var e0 := Vector3.ZERO
	e0[o0] = 1.0
	var e1 := Vector3.ZERO
	e1[o1] = 1.0
	var nV := PackedVector3Array()
	var nN := PackedVector3Array()
	var nU := PackedVector2Array()
	var nC := PackedColorArray()
	var feitos := 0
	# cada face do aro é um pedaço ligado da malha (vértices pela posição): a
	# roda de trás do ATV tem os 2 discos do mesmo lado do centro, então o
	# sinal no eixo não separa as faces
	var pai := PackedInt32Array()
	pai.resize(V.size())
	var por_pos := {}
	for i in V.size():
		var kp := V[i].snapped(Vector3.ONE * 1e-4)
		pai[i] = por_pos.get(kp, i)
		if not por_pos.has(kp):
			por_pos[kp] = i
	var raiz := func(i: int) -> int:
		while pai[i] != i:
			pai[i] = pai[pai[i]]
			i = pai[i]
		return i
	for t in range(0, I.size() - 2, 3):
		var r0: int = raiz.call(I[t])
		for k in [1, 2]:
			var rk: int = raiz.call(I[t + k])
			if rk != r0:
				pai[rk] = r0
	var grupos := {}
	for i in V.size():
		var g: int = raiz.call(i)
		if not grupos.has(g):
			grupos[g] = []
		grupos[g].append(i)
	for g in grupos:
		var idx: Array = grupos[g]
		var ok := idx.size() >= 6
		var lado := 1.0
		var alip := 0.0
		var R := 0.0
		var uvl := 0.0
		var rb := 0.0
		var ab := 0.0
		if ok:
			var amax := 0.0
			for i in idx:                    # borda = o anel mais pra fora no eixo
				if absf(aa[i]) > amax:
					amax = absf(aa[i])
					alip = aa[i]
			var n := 0
			for i in idx:
				if absf(aa[i] - alip) < 0.005:
					R += rr[i]
					uvl += ur[i]
					n += 1
			R /= n
			uvl /= n
			var rmin := INF
			for i in idx:
				rmin = minf(rmin, rr[i])
			n = 0
			for i in idx:                    # disco = o anel de menor raio
				if rr[i] <= rmin + 0.005:
					rb += rr[i]
					ab += aa[i]
					n += 1
			rb /= n
			ab /= n
			lado = signf(alip - ab) if absf(alip - ab) > 1e-4 else signf(alip)
			ok = R > rb + 0.005 and uvl > 0.01
		# perfil do jogo: os anéis da face (só com a face válida); sem 2 anéis
		# a face fica como no jogo (antes sumia: superfície vazia num rival)
		var aneis: Array = []            # [r, a, u do jogo, cor]
		if ok:
			# perfil do jogo: os anéis da face do disco até a borda, na ordem do uv
			# (o mesmo formato do aro do jogo, só redondo e mais dividido)
			var soma: Array = []             # [soma r, soma a, soma u, soma cor, n]
			for i in idx:
				if ur[i] > uvl + 0.003:
					continue                     # a aba atrás do pneu
				var ach := -1
				for k in soma.size():
					var sk: Array = soma[k]
					if absf(sk[0] / sk[4] - rr[i]) < 0.006 and absf(sk[1] / sk[4] - aa[i]) < 0.006:
						ach = k
						break
				var ci: Color = C[i] if tem_cor else Color.WHITE
				if ach < 0:
					soma.append([rr[i], aa[i], ur[i], ci, 1])
				else:
					var sk: Array = soma[ach]
					sk[0] += rr[i]
					sk[1] += aa[i]
					sk[2] += ur[i]
					sk[3] = (sk[3] as Color) + ci
					sk[4] += 1
			for sk in soma:
				aneis.append([sk[0] / sk[4], sk[1] / sk[4], sk[2] / sk[4], (sk[3] as Color) / float(sk[4])])
			aneis.sort_custom(func(x, y): return x[2] < y[2])
			ok = aneis.size() >= 2
		# triângulos da face que ficam como no jogo: tudo se ela não deu, ou só
		# a aba depois da borda
		for t in range(0, I.size() - 2, 3):
			var a := I[t]
			var b := I[t + 1]
			var c := I[t + 2]
			if raiz.call(a) != g:
				continue
			if ok and minf(ur[a], minf(ur[b], ur[c])) < uvl - 0.003:
				continue                     # a aba fica além da borda na textura
			for v in [a, b, c]:
				nV.append(V[v])
				nN.append(N[v] if N.size() == V.size() else eax * lado)
				nU.append(U[v])
				nC.append(C[v] if tem_cor else Color.WHITE)
		if not ok:
			continue
		feitos += 1
		# orientação da textura: o giro (ou espelho) que leva a direção no
		# plano da roda à direção no uv, nos vértices do jogo (Procrustes 2x2)
		var ma := 0.0
		var mb := 0.0
		var mc := 0.0
		var md := 0.0
		for i in idx:
			var d := V[i] - cen
			var p := Vector2(d[o0], d[o1])
			var q := U[i] - cuv
			if p.length() < 0.01 or q.length() < 0.01:
				continue
			p = p.normalized()
			q = q.normalized()
			ma += q.x * p.x
			mb += q.x * p.y
			mc += q.y * p.x
			md += q.y * p.y
		var Q: Array
		if ma * md - mb * mc >= 0.0:
			var th := atan2(mc - mb, ma + md)
			Q = [cos(th), -sin(th), sin(th), cos(th)]
		else:
			var th := atan2(mc + mb, ma - md)
			Q = [cos(th), sin(th), sin(th), -cos(th)]
		# pontos do perfil: centro, anéis, cada trecho dividido (DIV_ARO)
		var pts: Array = [[0.0, aneis[0][1], aneis[0][3]]]       # [r, a, cor]
		for k in aneis.size():
			var de: Array = pts[-1]
			var ate: Array = aneis[k]
			var nd := 1 if k == 0 else DIV_ARO      # o disco é chato: plano, sem dividir
			for m in range(1, nd + 1):
				var f := float(m) / nd
				pts.append([lerpf(de[0], ate[0], f), lerpf(de[1], ate[1], f), (de[2] as Color).lerp(ate[3], f)])
		# raio no uv de cada ponto: borda e beira do disco no uv do jogo, o disco
		# (chato) em projeção plana; na parede, d ln u = c ds / r (c = 1 não
		# estica): c = 1 na faixa dos parafusos e o resto na faixa lisa
		var us := PackedFloat32Array()
		us.resize(pts.size())
		var k_disco := 1                      # índice da beira do disco nos pts
		var integ := PackedFloat32Array()    # ∫ ds / r acumulado da beira do disco
		integ.resize(pts.size())
		for k in range(k_disco + 1, pts.size()):
			var r1: float = pts[k - 1][0]
			var r2: float = pts[k][0]
			var ds: float = Vector2(r2 - r1, pts[k][1] - pts[k - 1][1]).length()
			integ[k] = integ[k - 1] + (ds / r1 if absf(r2 - r1) < 1e-5 else ds / (r2 - r1) * log(r2 / r1))
		var u_lip: float = aneis[-1][2]
		var tot: float = integ[pts.size() - 1]
		var u0: float = aneis[0][2]                       # beira do disco = a do jogo
		var i_par := log(u_lip / ARO_PARAFUSOS)           # a faixa dos parafusos sem esticar
		var tem_par := ARO_PARAFUSOS > u0 + 0.005 and ARO_PARAFUSOS < u_lip and i_par < tot * 0.9
		for k in range(k_disco, pts.size()):
			if tot < 1e-4:
				us[k] = u0
			elif not tem_par:                             # parede curta: esticado por igual
				us[k] = u0 * exp(log(u_lip / u0) / tot * integ[k])
			elif integ[k] >= tot - i_par:
				us[k] = u_lip * exp(integ[k] - tot)
			else:                                         # a faixa lisa leva o esticado
				us[k] = u0 * exp(log(ARO_PARAFUSOS / u0) / (tot - i_par) * integ[k])
		for k in k_disco + 1:
			us[k] = u0 * pts[k][0] / maxf(pts[k_disco][0], 1e-6)
		var ponto := func(a: float, r: float, th: float) -> Vector3:
			return cen + eax * a + e0 * (r * cos(th)) + e1 * (r * sin(th))
		var uvp := func(u: float, th: float) -> Vector2:
			var px := cos(th)
			var py := sin(th)
			return cuv + u * Vector2(Q[0] * px + Q[1] * py, Q[2] * px + Q[3] * py)
		var tri := func(ps: Array, ns: Array, uvs: Array, cs: Array) -> void:
			var cr: Vector3 = (ps[1] - ps[0]).cross(ps[2] - ps[0])
			if cr.length_squared() < 1e-14:
				return
			var ord := [0, 1, 2]
			if signf(cr.dot(ns[0] + ns[1] + ns[2])) != giro:
				ord = [0, 2, 1]
			for j in ord:
				nV.append(ps[j])
				nN.append(ns[j])
				nU.append(uvs[j])
				nC.append(cs[j])
		for k in pts.size() - 1:
			var p0: Array = pts[k]
			var p1: Array = pts[k + 1]
			# normal do trecho no plano (raio, eixo), pra fora da face
			var dr: float = p1[0] - p0[0]
			var da: float = p1[1] - p0[1]
			var n2 := Vector2(-da, dr).normalized() * lado
			for j in AROS_LADOS:
				var t0 := TAU * j / AROS_LADOS
				var t1 := TAU * (j + 1) / AROS_LADOS
				var nn0: Vector3 = ((e0 * cos(t0) + e1 * sin(t0)) * n2.x + eax * n2.y).normalized()
				var nn1: Vector3 = ((e0 * cos(t1) + e1 * sin(t1)) * n2.x + eax * n2.y).normalized()
				var q0: Vector3 = ponto.call(p0[1], p0[0], t0)
				var q1: Vector3 = ponto.call(p0[1], p0[0], t1)
				var q2: Vector3 = ponto.call(p1[1], p1[0], t1)
				var q3: Vector3 = ponto.call(p1[1], p1[0], t0)
				var w0: Vector2 = uvp.call(us[k], t0)
				var w1: Vector2 = uvp.call(us[k], t1)
				var w2: Vector2 = uvp.call(us[k + 1], t1)
				var w3: Vector2 = uvp.call(us[k + 1], t0)
				if p0[0] > 1e-5:
					tri.call([q0, q1, q2], [nn0, nn1, nn1], [w0, w1, w2], [p0[2], p0[2], p1[2]])
				tri.call([q0, q2, q3], [nn0, nn1, nn0], [w0, w2, w3], [p0[2], p1[2], p1[2]])
	if feitos == 0 or nV.is_empty():
		return null
	var novo: Array = []
	novo.resize(Mesh.ARRAY_MAX)
	novo[Mesh.ARRAY_VERTEX] = nV
	novo[Mesh.ARRAY_NORMAL] = nN
	novo[Mesh.ARRAY_TEX_UV] = nU
	if tem_cor:
		novo[Mesh.ARRAY_COLOR] = nC
	return novo


## posição e giros de cada roda (fisica_cpp rodas.cpp visual_rodas é o mesmo)
func _visual_rodas_gd(a_jogo: float) -> void:
	for w in wheels:
		var x: float = clampf(w.x, w.min, w.max) + w.jit   # 0x222078: sem clamp depois
		w.pivot.position = Vector3(w.px, w.y0 + x, w.pz) * ESPELHO
		w.pivot.rotation.y = a_jogo if w.front else 0.0
		w.spin_node.rotation.x = w.spin            # ângulo da roda (W+0x4c, _giro_rodas)
