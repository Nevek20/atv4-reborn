extends RefCounted
## Carroceria editada à mão (melhoria nossa, modelo_editado; o Matheus no
## Blender, dez/2026; teste_modelo_editado). O <modelo>_editado.obj do lado do
## modelo do jogo (o kit do Blender, tools/kit_blender.py, exporta ali) entra
## no lugar dele:
##  - lido aqui e não pelo importador do Godot: os materiais são os do modelo
##    do jogo pelo nome (o .mtl do Blender fica de fora: Ks, Ns e illum dele
##    mudariam o brilho) e funciona sem reimportar. A conta é a do importador
##    (resource_importer_obj: v com cor, vt com 1 - v, vn como vem, canto 1 0 2)
##    e o teste confere que o modelo do jogo lido aqui sai igual ao importado;
##  - normal: triângulo igual ao do jogo (os mesmos 3 pontos, do mesmo lado)
##    fica com as do jogo (o Blender troca umas 160 normais do Hurricane só de
##    abrir e salvar); ponto no lugar num triângulo mudado, a do jogo mais
##    parecida com a do arquivo; ponto movido ou novo, a da forma nova (o
##    Blender guarda a normal antiga);
##  - a camada de sujeira tem cópia das posições: é refeita pela editada
##    (camada()): o que não mexeu fica a do jogo, o movido ou novo segue o
##    triângulo do jogo mais perto (com camada: o 2º UV dela projetado).
## A origem do carro (model_offset) continua a do modelo do jogo. O corte
## automático do para-lama (paralama.gd) só entra nas rodas cujo pneu ainda
## atravessa a editada (tocadas): o arco que foi arrumado à mão fica como está e
## o que não foi mexido continua aberto.

const MAX_CAMADA := 0.30     # triângulo novo pega o UV da camada até essa distância (m)


static func caminho(model_path: String) -> String:
	return model_path.get_basename() + "_editado.obj"


static func _chave(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x * 1e5), roundi(p.y * 1e5), roundi(p.z * 1e5))


## lê o .obj; original = o modelo do jogo (materiais pelo nome e normais dos
## vértices que não saíram do lugar). null se não der pra ler
static func ler(path: String, original: Mesh) -> ArrayMesh:
	var txt := FileAccess.get_file_as_string(path)
	if txt == "":
		push_warning("modelo editado: não consegui ler %s" % path)
		return null
	var mats := {}
	var tri_jogo := {}          # 3 pontos -> [[pontos], [normais]] do jogo
	var n_jogo := {}            # posição -> normais do jogo
	for s in original.get_surface_count():
		var m := original.surface_get_material(s)
		if m:
			mats[m.resource_name] = m
		var tr := _tris(original, s)
		var P: PackedVector3Array = tr[0][Mesh.ARRAY_VERTEX]
		var NJ = tr[0][Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = tr[1]
		for t in range(0, ix.size(), 3):
			var ps := [P[ix[t]], P[ix[t + 1]], P[ix[t + 2]]]
			var ns := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
			if NJ != null and not (NJ as PackedVector3Array).is_empty():
				ns = [NJ[ix[t]], NJ[ix[t + 1]], NJ[ix[t + 2]]]
			var k := _pontos(ps[0], ps[1], ps[2])
			if not tri_jogo.has(k):
				tri_jogo[k] = []
			tri_jogo[k].append([ps, ns, false])      # false: ainda não usado
			for j in 3:
				var ch := _chave(ps[j])
				if not n_jogo.has(ch):
					n_jogo[ch] = []
				n_jogo[ch].append(ns[j])
	var V := PackedVector3Array()
	var C := PackedColorArray()
	var T := PackedVector2Array()
	var N := PackedVector3Array()
	var grupos := {}            # material -> [corner: [v, vt, vn]]
	var ordem := []
	var atual := ""
	for linha in txt.split("\n", false):
		var l := linha.strip_edges()
		if l.begins_with("v "):
			var c := l.split(" ", false)
			V.append(Vector3(c[1].to_float(), c[2].to_float(), c[3].to_float()))
			if c.size() >= 7:
				while C.size() < V.size() - 1:
					C.append(Color(1, 1, 1))
				C.append(Color(c[4].to_float(), c[5].to_float(), c[6].to_float()))
			elif not C.is_empty():
				C.append(Color(1, 1, 1))
		elif l.begins_with("vt "):
			var c := l.split(" ", false)
			T.append(Vector2(c[1].to_float(), 1.0 - c[2].to_float()))
		elif l.begins_with("vn "):
			var c := l.split(" ", false)
			N.append(Vector3(c[1].to_float(), c[2].to_float(), c[3].to_float()))
		elif l.begins_with("usemtl "):
			atual = l.substr(7).strip_edges()
		elif l.begins_with("f "):
			var c := l.split(" ", false)
			if not grupos.has(atual):
				grupos[atual] = []
				ordem.append(atual)
			var cantos := []
			for i in range(1, c.size()):
				var f := c[i].split("/")
				var iv := _ind(f[0], V.size())
				var it := _ind(f[1], T.size()) if f.size() >= 2 and f[1] != "" else -1
				var ino := _ind(f[2], N.size()) if f.size() >= 3 and f[2] != "" else -1
				cantos.append(Vector3i(iv, it, ino))
			for i in range(2, cantos.size()):     # leque, canto 1 0 2 como o importador
				grupos[atual].append_array([cantos[i - 1], cantos[0], cantos[i]])
	if ordem.is_empty():
		return null
	# normal da forma nova: média das faces (pela área) em volta de cada posição,
	# com o lado da normal do arquivo
	var nova := {}
	for g in ordem:
		var cs: Array = grupos[g]
		for t in range(0, cs.size(), 3):
			var a := V[cs[t].x]
			var n := (V[cs[t + 2].x] - a).cross(V[cs[t + 1].x] - a)
			for k in 3:
				var ch := _chave(V[cs[t + k].x])
				nova[ch] = nova.get(ch, Vector3.ZERO) + n
	var out := ArrayMesh.new()
	out.resource_name = original.resource_name
	for g in ordem:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var cs: Array = grupos[g]
		for t in range(0, cs.size(), 3):
			var ps := [V[cs[t].x], V[cs[t + 1].x], V[cs[t + 2].x]]
			var igual = _igual(tri_jogo, ps, [N[cs[t].z] if cs[t].z >= 0 else Vector3.ZERO,
				N[cs[t + 1].z] if cs[t + 1].z >= 0 else Vector3.ZERO, N[cs[t + 2].z] if cs[t + 2].z >= 0 else Vector3.ZERO])
			for j in 3:
				var c: Vector3i = cs[t + j]
				var p: Vector3 = ps[j]
				if c.z >= 0:
					var n := N[c.z]
					var ch := _chave(p)
					if igual != null:
						for q in 3:
							if _chave(igual[0][q]) == ch:
								n = igual[1][q]
					elif n_jogo.has(ch):
						var melhor := -2.0
						var arq := n.normalized()
						for nj: Vector3 in n_jogo[ch]:
							if nj.normalized().dot(arq) > melhor:
								melhor = nj.normalized().dot(arq)
								n = nj
					else:
						var nf: Vector3 = nova[ch]
						if nf.length_squared() > 1e-20:
							nf = nf.normalized()
							n = nf if n.dot(nf) >= 0.0 else -nf
					st.set_normal(n)
				if c.y >= 0:
					st.set_uv(T[c.y])
				if not C.is_empty():
					st.set_color(C[c.x])
				st.add_vertex(p)
		if N.is_empty():
			st.generate_normals()
		if not T.is_empty():
			st.generate_tangents()
		st.index()
		# nome repetido no Blender ganha ".001"
		st.set_material(mats.get(g, mats.get(_sem_sufixo(g), null)))
		st.commit(out)
		out.surface_set_name(out.get_surface_count() - 1, g)
	return out


## o triângulo do jogo com os mesmos 3 pontos e do mesmo lado ([pontos,
## normais, usado]) ou null; repetido (o jogo tem triângulo dobrado com outra
## normal e o Blender junta as duas): um ainda não usado, o de normais mais
## parecidas com as do arquivo (ns)
static func _igual(tri_jogo: Dictionary, ps: Array, ns: Array):
	var lado: Vector3 = (ps[2] - ps[0]).cross(ps[1] - ps[0])
	var achou = null
	var melhor := -INF
	for x in tri_jogo.get(_pontos(ps[0], ps[1], ps[2]), []):
		var q: Array = x[0]
		if (q[2] - q[0]).cross(q[1] - q[0]).dot(lado) <= 0.0:
			continue
		var nota := -10.0 if x[2] else 0.0
		for j in 3:
			for k in 3:
				if _chave(q[k]) == _chave(ps[j]):
					nota += (x[1][k] as Vector3).normalized().dot((ns[j] as Vector3).normalized())
		if nota > melhor:
			melhor = nota
			achou = x
	if achou != null:
		achou[2] = true
	return achou


static func _sem_sufixo(nome: String) -> String:
	var i := nome.rfind(".")
	if i > 0 and nome.substr(i + 1).is_valid_int():
		return nome.substr(0, i)
	return nome


static func _ind(s: String, n: int) -> int:
	var i := s.to_int()
	return i - 1 if i > 0 else n + i


static func _tris(mesh: Mesh, s: int) -> Array:
	var a := mesh.surface_get_arrays(s)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix = a[Mesh.ARRAY_INDEX]
	if ix == null or (ix as PackedInt32Array).is_empty():
		ix = PackedInt32Array(range(vs.size()))
	return [a, ix]


## a camada de sujeira da carroceria editada (editado = como saiu do arquivo,
## antes do acertar_giro; original = o modelo do jogo):
##  - triângulo da camada do jogo cujos 3 pontos a editada ainda tem: fica
##    igual (sem editar sai a camada do jogo; painel de 2 lados = 2 triângulos
##    nos mesmos pontos, um pra cada lado);
##  - triângulo da editada que o jogo não tem (movido ou novo): segue o do jogo
##    mais perto do centro dele (até MAX_CAMADA, do mesmo lado): se esse tem
##    camada, entra com o 2º UV dela projetado no plano dela.
## A pintura que não tem camada no jogo (Hurricane: 929 de 1290) fica sem
static func camada(editado: Mesh, cam_jogo: Mesh, original: Mesh) -> ArrayMesh:
	var ca := _tris(cam_jogo, 0)
	var cv: PackedVector3Array = ca[0][Mesh.ARRAY_VERTEX]
	var cuv: PackedVector2Array = ca[0][Mesh.ARRAY_TEX_UV]
	var cn = ca[0][Mesh.ARRAY_NORMAL]
	var cc = ca[0][Mesh.ARRAY_COLOR]
	var cix: PackedInt32Array = ca[1]
	var cam_por_pontos := {}               # 3 pontos -> triângulos da camada
	for t in cix.size() / 3:
		var k := _pontos(cv[cix[3 * t]], cv[cix[3 * t + 1]], cv[cix[3 * t + 2]])
		if not cam_por_pontos.has(k):
			cam_por_pontos[k] = []
		cam_por_pontos[k].append(t)
	# triângulos do jogo: pontos, normal da face e qual da camada (-1 = sem)
	var OP := PackedVector3Array()
	var ON := PackedVector3Array()
	var OC := PackedInt32Array()
	var do_jogo := {}
	var grade := {}                         # célula -> triângulos do jogo até MAX_CAMADA
	for s in original.get_surface_count():
		var oa := _tris(original, s)
		var ov: PackedVector3Array = oa[0][Mesh.ARRAY_VERTEX]
		var oix: PackedInt32Array = oa[1]
		for t in oix.size() / 3:
			var q0 := ov[oix[3 * t]]
			var q1 := ov[oix[3 * t + 1]]
			var q2 := ov[oix[3 * t + 2]]
			var k := _pontos(q0, q1, q2)
			do_jogo[k] = true
			var n := (q2 - q0).cross(q1 - q0)
			var j := OC.size()
			OP.append_array([q0, q1, q2])
			ON.append(n.normalized() if n.length_squared() > 1e-20 else Vector3.ZERO)
			var c := -1
			for tc in cam_por_pontos.get(k, []):      # o do mesmo lado
				var m := (cv[cix[3 * tc + 2]] - cv[cix[3 * tc]]).cross(cv[cix[3 * tc + 1]] - cv[cix[3 * tc]])
				if c < 0 or m.dot(n) > 0.0:
					c = tc
			OC.append(c)
			var lo := _celula(q0.min(q1).min(q2) - Vector3.ONE * MAX_CAMADA)
			var hi := _celula(q0.max(q1).max(q2) + Vector3.ONE * MAX_CAMADA)
			for x in range(lo.x, hi.x + 1):
				for y in range(lo.y, hi.y + 1):
					for z in range(lo.z, hi.z + 1):
						var kc := Vector3i(x, y, z)
						if not grade.has(kc):
							grade[kc] = PackedInt32Array()
						grade[kc].append(j)
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var UV := PackedVector2Array()
	var tem_n := cn != null
	var tem_c := cc != null
	# 1) o que a editada não mexeu: a camada do jogo
	var na_editada := {}
	for s in editado.get_surface_count():
		var ea := _tris(editado, s)
		var ev: PackedVector3Array = ea[0][Mesh.ARRAY_VERTEX]
		var eix: PackedInt32Array = ea[1]
		for t in eix.size() / 3:
			na_editada[_pontos(ev[eix[3 * t]], ev[eix[3 * t + 1]], ev[eix[3 * t + 2]])] = true
	for k in cam_por_pontos:
		if not na_editada.has(k):
			continue
		for t in cam_por_pontos[k]:
			for j in 3:
				var i := cix[3 * t + j]
				V.append(cv[i])
				UV.append(cuv[i])
				if tem_n:
					N.append(cn[i])
				if tem_c:
					C.append(cc[i])
	# 2) movido ou novo: segue o triângulo do jogo mais perto
	for s in editado.get_surface_count():
		var ea := _tris(editado, s)
		var ev: PackedVector3Array = ea[0][Mesh.ARRAY_VERTEX]
		var en = ea[0][Mesh.ARRAY_NORMAL]
		var ec = ea[0][Mesh.ARRAY_COLOR]
		var eix: PackedInt32Array = ea[1]
		for t in eix.size() / 3:
			var p0 := ev[eix[3 * t]]
			var p1 := ev[eix[3 * t + 1]]
			var p2 := ev[eix[3 * t + 2]]
			if do_jogo.has(_pontos(p0, p1, p2)):
				continue
			var c := (p0 + p1 + p2) / 3.0
			var n := (p2 - p0).cross(p1 - p0).normalized()
			var melhor := MAX_CAMADA
			var o := -1
			for j in grade.get(_celula(c), PackedInt32Array()):
				# do mesmo lado: o painel de 2 lados tem os 2 no mesmo lugar
				var d := _dist_tri(c, OP[3 * j], OP[3 * j + 1], OP[3 * j + 2]) + (0.0 if ON[j].dot(n) >= 0.0 else 0.01)
				if d < melhor:
					melhor = d
					o = j
			if o < 0 or OC[o] < 0:
				continue
			var f := OC[o]
			var q0 := cv[cix[3 * f]]
			var q1 := cv[cix[3 * f + 1]]
			var q2 := cv[cix[3 * f + 2]]
			for k in 3:
				var i := eix[3 * t + k]
				var b := _bari(ev[i], q0, q1, q2)
				V.append(ev[i])
				UV.append(cuv[cix[3 * f]] * b.x + cuv[cix[3 * f + 1]] * b.y + cuv[cix[3 * f + 2]] * b.z)
				if tem_n:
					N.append(en[i] if en != null else n)
				if tem_c:
					C.append(ec[i] if ec != null else Color(1, 1, 1))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_TEX_UV] = UV
	if tem_n:
		arr[Mesh.ARRAY_NORMAL] = N
	if tem_c:
		arr[Mesh.ARRAY_COLOR] = C
	var out := ArrayMesh.new()
	if not V.is_empty():
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


## os 3 pontos de um triângulo, sem ordem (chave)
static func _pontos(a: Vector3, b: Vector3, c: Vector3) -> String:
	var l := [_chave(a), _chave(b), _chave(c)]
	l.sort()
	return str(l)


const CELULA := 0.25


static func _celula(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x / CELULA), floori(p.y / CELULA), floori(p.z / CELULA))


## distância de p até o triângulo (dentro: até o plano; fora: até a aresta)
static func _dist_tri(p: Vector3, q0: Vector3, q1: Vector3, q2: Vector3) -> float:
	var b := _bari(p, q0, q1, q2)
	if b.x >= 0.0 and b.y >= 0.0 and b.z >= 0.0:
		return p.distance_to(q0 * b.x + q1 * b.y + q2 * b.z)
	return minf(p.distance_to(Geometry3D.get_closest_point_to_segment(p, q0, q1)),
		minf(p.distance_to(Geometry3D.get_closest_point_to_segment(p, q1, q2)),
		p.distance_to(Geometry3D.get_closest_point_to_segment(p, q2, q0))))


## coordenadas baricêntricas de p projetado no plano de q0 q1 q2 (podem sair
## de 0..1: o UV continua a conta do triângulo)
static func _bari(p: Vector3, q0: Vector3, q1: Vector3, q2: Vector3) -> Vector3:
	var e1 := q1 - q0
	var e2 := q2 - q0
	var d := p - q0
	var a := e1.dot(e1)
	var b := e1.dot(e2)
	var c := e2.dot(e2)
	var den := a * c - b * b
	if absf(den) < 1e-14:
		return Vector3(1, 0, 0)
	var u := (c * e1.dot(d) - b * e2.dot(d)) / den
	var v := (a * e2.dot(d) - b * e1.dot(d)) / den
	return Vector3(1.0 - u - v, u, v)
