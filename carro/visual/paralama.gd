extends RefCounted
## Para-lama aberto (melhoria nossa, paralama_aberto; teste_paralama). No jogo
## a lataria de alguns carros foi modelada com a roda no curso 0 e, parado, a
## roda sobe e o pneu atravessa o para-lama (Hurricane: 12 cm em cima atrás; o
## Matheus conferiu no jogo original, dez/2026). Aqui a lataria que fica dentro
## do pneu parado é empurrada pra fora pelo raio da roda, até a borda do pneu
## + a folga ("f" da roda: MARGEM ou a do carro, carro_base.PARALAMA_FOLGA),
## num polígono de lados retos (SEG) como o arco do jogo, com um
## lado de frente pra onde a lataria entrava: o corte vira uma reta. A física
## e a posição das rodas não mudam (são as do jogo).
##
## Só entra a roda cujo pneu atravessa a lataria (tocadas, medido na
## carroceria; a camada de sujeira e a face de dentro usam a MESMA lista): carro
## que não encosta fica igual ao jogo.
##
## Os triângulos do jogo são grandes (nenhum vértice cai dentro do pneu), então
## antes a malha é subdividida perto da roda. A divisão é por ARESTA (a aresta
## divide ou não só pelas 2 pontas dela) e o ponto do meio é (a + b) / 2: o
## triângulo vizinho divide a mesma aresta no mesmo ponto, sem rachadura, e a
## camada de sujeira e a face de dentro (as mesmas posições) saem iguais.

const MARGEM := 0.025   # folga do pneu parado (m; sem a "f" da roda)
const FUNDO := 0.30     # lataria até essa profundidade dentro do pneu é empurrada (m; Goliath: 25 cm)
const PAINEL := 0.06    # do lado de fora o empurrão inteiro vai até aqui depois do pneu (a chapa de fora do para-lama)
const BORDA := 0.04     # depois disso o empurrão some aos poucos (m)
const SUAVE := 0.04     # emenda do corte com a borda do jogo: arredondada nessa largura (m)
const SEG := deg_to_rad(40.0)   # corte em retas (estilo do jogo): lado do polígono em volta do pneu
const PASSO := 0.04     # maior aresta perto do pneu (m)
const RODADAS := 6
const AMOSTRA := 0.015  # espaço entre os pontos testados em tocadas (m)

static var _cache := {}


## as rodas (todas as entradas da mesma "k") cujo pneu atravessa a malha:
## algum ponto dela com |eixo| <= w e r - FUNDO < raio < r
static func tocadas(mesh: Mesh, rodas: Array) -> Array:
	if rodas.is_empty():
		return rodas
	var chave := "t|%s|%s" % [mesh.resource_path if mesh.resource_path != "" else str(mesh.get_rid().get_id()), str(_arredonda(rodas))]
	if _cache.has(chave):
		return _cache[chave]
	var z := _zona(rodas)
	var H: PackedVector3Array = z[0]
	var U: PackedVector3Array = z[1]
	var R: PackedFloat32Array = z[2]
	var W: PackedFloat32Array = z[3]
	var K := PackedInt32Array()
	var alcance := PackedFloat32Array()       # esfera que cobre o pneu
	for r in rodas:
		K.append(r.k)
		alcance.append(Vector2(r.r, r.w).length())
	var ks := {}
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix = a[Mesh.ARRAY_INDEX]
		var tem_ix: bool = ix != null and (ix as PackedInt32Array).size() > 0
		var nt: int = ((ix as PackedInt32Array).size() if tem_ix else vs.size()) / 3
		for t in nt:
			var p0: Vector3 = vs[ix[3 * t] if tem_ix else 3 * t]
			var p1: Vector3 = vs[ix[3 * t + 1] if tem_ix else 3 * t + 1]
			var p2: Vector3 = vs[ix[3 * t + 2] if tem_ix else 3 * t + 2]
			var c := (p0 + p1 + p2) / 3.0
			var rs := sqrt(maxf(c.distance_squared_to(p0), maxf(c.distance_squared_to(p1), c.distance_squared_to(p2))))
			for i in H.size():
				if ks.has(K[i]):
					continue
				var d := c - H[i]
				if d.length() - rs > alcance[i]:
					continue
				var axc := d.dot(U[i])
				if absf(axc) - rs > W[i]:
					continue
				var radc := (d - U[i] * axc).length()
				if radc - rs >= R[i] or radc + rs <= R[i] - FUNDO:
					continue
				if _tri_dentro(p0 - H[i], p1 - H[i], p2 - H[i], rs, U[i], R[i], W[i]):
					ks[K[i]] = true
	var out := []
	for r in rodas:
		if ks.has(r.k):
			out.append(r)
	_angulos(mesh, out)
	_cache[chave] = out
	return out


## "tc" de cada roda: pra onde o pneu entra na malha (ângulo em volta do eixo,
## 0 = pra cima), média pela área e pela profundidade. Um lado do polígono do
## corte fica de frente pra ele: o corte vira UMA reta onde a lataria entrava
static func _angulos(mesh: Mesh, rodas: Array) -> void:
	for e in _envelope(rodas):
		var h: Vector3 = e.h
		var u: Vector3 = e.u
		var e1 := (Vector3.UP - u * u.y).normalized()
		var e2 := u.cross(e1)
		var acc := Vector2.ZERO
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ix = a[Mesh.ARRAY_INDEX]
			var tem_ix: bool = ix != null and (ix as PackedInt32Array).size() > 0
			var nt: int = ((ix as PackedInt32Array).size() if tem_ix else vs.size()) / 3
			for t in nt:
				var p0: Vector3 = vs[ix[3 * t] if tem_ix else 3 * t] - h
				var p1: Vector3 = vs[ix[3 * t + 1] if tem_ix else 3 * t + 1] - h
				var p2: Vector3 = vs[ix[3 * t + 2] if tem_ix else 3 * t + 2] - h
				var c := (p0 + p1 + p2) / 3.0
				var rs := sqrt(maxf(c.distance_squared_to(p0), maxf(c.distance_squared_to(p1), c.distance_squared_to(p2))))
				if c.length() - rs > Vector2(e.r, e.w).length():
					continue
				acc += _acumula(p0, p1, p2, rs, u, e1, e2, e.r, e.w)
		var tc := atan2(acc.y, acc.x) if acc.length() > 1e-9 else NAN
		for r in rodas:
			if r.k == e.k:
				r.tc = tc


static func _acumula(p0: Vector3, p1: Vector3, p2: Vector3, rs: float, u: Vector3, e1: Vector3, e2: Vector3, rr: float, ww: float) -> Vector2:
	var c := (p0 + p1 + p2) / 3.0
	var ax := c.dot(u)
	if absf(ax) - rs > ww:
		return Vector2.ZERO
	var rv := c - u * ax
	var rad := rv.length()
	if rad - rs >= rr or rad + rs <= rr - FUNDO:
		return Vector2.ZERO
	if rs <= 0.02:
		if absf(ax) > ww or rad >= rr or rad <= rr - FUNDO:
			return Vector2.ZERO
		return Vector2(rv.dot(e1), rv.dot(e2)).normalized() * (rr - rad) * rs * rs
	var m01 := (p0 + p1) * 0.5
	var m12 := (p1 + p2) * 0.5
	var m20 := (p2 + p0) * 0.5
	var h := rs * 0.5
	return _acumula(p0, m01, m20, h, u, e1, e2, rr, ww) + _acumula(m01, p1, m12, h, u, e1, e2, rr, ww) \
		+ _acumula(m20, m12, p2, h, u, e1, e2, rr, ww) + _acumula(m01, m12, m20, h, u, e1, e2, rr, ww)


## algum ponto do triângulo dentro do pneu: divide em 4 até AMOSTRA e
## descarta o pedaço cuja esfera fica toda fora da casca do pneu
static func _tri_dentro(p0: Vector3, p1: Vector3, p2: Vector3, rs: float, u: Vector3, rr: float, ww: float) -> bool:
	var c := (p0 + p1 + p2) / 3.0
	var ax := c.dot(u)
	if absf(ax) - rs > ww:
		return false
	var rad := (c - u * ax).length()
	if rad - rs >= rr or rad + rs <= rr - FUNDO:
		return false
	if rs <= AMOSTRA:
		return _ponto_dentro(c, u, rr, ww) or _ponto_dentro(p0, u, rr, ww) \
			or _ponto_dentro(p1, u, rr, ww) or _ponto_dentro(p2, u, rr, ww)
	var m01 := (p0 + p1) * 0.5
	var m12 := (p1 + p2) * 0.5
	var m20 := (p2 + p0) * 0.5
	var h := rs * 0.5
	return _tri_dentro(p0, m01, m20, h, u, rr, ww) or _tri_dentro(m01, p1, m12, h, u, rr, ww) \
		or _tri_dentro(m20, m12, p2, h, u, rr, ww) or _tri_dentro(m01, m12, m20, h, u, rr, ww)


static func _ponto_dentro(q: Vector3, u: Vector3, rr: float, ww: float) -> bool:
	var ax := q.dot(u)
	if absf(ax) > ww:
		return false
	var rad := (q - u * ax).length()
	return rad < rr and rad > rr - FUNDO


## rodas: [{h: centro do pneu, u: eixo (unitário), r: raio, w: meia largura,
## k: qual roda, f: folga do corte (sem ela MARGEM)}], no frame da malha
static func abrir(mesh: ArrayMesh, rodas: Array) -> ArrayMesh:
	if rodas.is_empty():
		return mesh
	var chave := "%s|%s|%s" % [mesh.resource_path if mesh.resource_path != "" else str(mesh.get_rid().get_id()), mesh.get_surface_count(), str(_arredonda(rodas))]
	if _cache.has(chave):
		return _cache[chave]
	var z := _zona(_envelope(rodas))
	var out := ArrayMesh.new()
	out.resource_name = mesh.resource_name
	for s in mesh.get_surface_count():
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(s), _superficie(mesh.surface_get_arrays(s), z))
		out.surface_set_material(s, mesh.surface_get_material(s))
		out.surface_set_name(s, mesh.surface_get_name(s))
	_cache[chave] = out
	return out


static func _arredonda(rodas: Array) -> Array:
	var o := []
	for r in rodas:
		o.append([(r.h as Vector3).snapped(Vector3.ONE * 0.001), (r.u as Vector3).snapped(Vector3.ONE * 0.001), snappedf(r.r, 0.001), snappedf(r.w, 0.001),
			snappedf(r.get("f", MARGEM), 0.001)])
	return o


## as rodas em listas (mais rápido que dicionário no laço); F = de que lado
## do eixo fica o lado de fora do carro (a malha tem a origem no meio dele)
static func _zona(rodas: Array) -> Array:
	var H := PackedVector3Array()
	var U := PackedVector3Array()
	var R := PackedFloat32Array()
	var W := PackedFloat32Array()
	var F := PackedFloat32Array()
	var E1 := PackedVector3Array()
	var TC := PackedFloat32Array()
	var FG := PackedFloat32Array()
	for r in rodas:
		var u: Vector3 = r.u
		H.append(r.h)
		U.append(u)
		R.append(r.r)
		W.append(r.w)
		F.append(1.0 if (r.h as Vector3).dot(u) >= 0.0 else -1.0)
		E1.append((Vector3.UP - u * u.y).normalized())
		var tc: float = r.get("tc", NAN)
		TC.append(1e9 if is_nan(tc) else tc)
		FG.append(r.get("f", MARGEM))
	return [H, U, R, W, F, E1, TC, FG]


## um pneu por roda que cobre os cursos dela: centro no meio, raio + a maior
## distância de um curso até ele. Um círculo só (os 3 cursos empurrando um
## depois do outro deixavam a emenda torta) e o arco fica em volta do pneu
static func _envelope(rodas: Array) -> Array:
	var grupos := {}
	for r in rodas:
		if not grupos.has(r.k):
			grupos[r.k] = []
		grupos[r.k].append(r)
	var out := []
	for k in grupos:
		var g: Array = grupos[k]
		var c := Vector3.ZERO
		var u := Vector3.ZERO
		var w := 0.0
		var f := 0.0
		for r in g:
			c += r.h
			u += r.u
			w = maxf(w, r.w)
			f = maxf(f, r.get("f", MARGEM))
		c /= g.size()
		var rr := 0.0
		for r in g:
			rr = maxf(rr, r.r + (r.h as Vector3).distance_to(c))
		out.append({"h": c, "u": u.normalized(), "r": rr, "w": w, "k": k, "f": f, "tc": g[0].get("tc", NAN)})
	return out


## a aresta a-b divide? (só pelas 2 pontas: igual dos 2 lados)
static func _divide(a: Vector3, b: Vector3, z: Array) -> bool:
	var l := a.distance_to(b)
	if l <= PASSO:
		return false
	var c := (a + b) * 0.5
	var rs := l * 0.5
	var H: PackedVector3Array = z[0]
	var U: PackedVector3Array = z[1]
	var R: PackedFloat32Array = z[2]
	var W: PackedFloat32Array = z[3]
	var F: PackedFloat32Array = z[4]
	var FG: PackedFloat32Array = z[7]
	for i in H.size():
		var d := c - H[i]
		var ax := d.dot(U[i])
		var lado := ax * F[i]                 # + = pro lado de fora
		if lado - rs > W[i] + MARGEM + PAINEL + BORDA or -lado - rs > W[i] + MARGEM + BORDA:
			continue
		var rad := (d - U[i] * ax).length()
		if rad - rs > (R[i] + FG[i]) / cos(SEG * 0.5) + SUAVE or rad + rs < R[i] - FUNDO:
			continue
		return true
	return false


## posição empurrada pra fora do pneu (igual pra qualquer vértice no mesmo
## lugar). Raio novo = máximo suave entre o do jogo e a borda do pneu + folga
## (quadrático de largura SUAVE): o que está dentro vai pro círculo e a emenda
## com a borda do jogo sai redonda, sem quina. Do lado de fora o empurrão
## inteiro vai PAINEL além do pneu: a chapa de fora segue o mesmo círculo
## da parte de dentro (pela metade ela ficava torta, "cortada")
static func empurra(p: Vector3, z: Array) -> Vector3:
	var H: PackedVector3Array = z[0]
	var U: PackedVector3Array = z[1]
	var R: PackedFloat32Array = z[2]
	var W: PackedFloat32Array = z[3]
	var F: PackedFloat32Array = z[4]
	var E1: PackedVector3Array = z[5]
	var TC: PackedFloat32Array = z[6]
	var FG: PackedFloat32Array = z[7]
	for i in H.size():
		var d := p - H[i]
		var ax := d.dot(U[i])
		var lim := W[i] + MARGEM + (PAINEL if ax * F[i] > 0.0 else 0.0)
		if absf(ax) > lim + BORDA:
			continue
		var rv := d - U[i] * ax
		var rad := rv.length()
		var alvo := R[i] + FG[i]
		if TC[i] < 1e8 and rad > 1e-4:          # polígono em volta do pneu: o corte em retas
			var th := atan2(rv.dot(U[i].cross(E1[i])), rv.dot(E1[i]))
			alvo /= cos(fposmod(th - TC[i] + SEG * 0.5, SEG) - SEG * 0.5)
		var x := rad - alvo
		if x >= SUAVE or rad < R[i] - FUNDO or rad < 1e-4:
			continue
		var novo := alvo + (0.0 if x <= -SUAVE else (x + SUAVE) * (x + SUAVE) / (4.0 * SUAVE))
		var k := 1.0 if absf(ax) <= lim else 1.0 - (absf(ax) - lim) / BORDA
		k = k * k * (3.0 - 2.0 * k)          # some sem quina
		p = H[i] + U[i] * ax + rv / rad * lerpf(rad, novo, k)
	return p


static func _superficie(a: Array, z: Array) -> Array:
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns = a[Mesh.ARRAY_NORMAL]
	var ts = a[Mesh.ARRAY_TANGENT]
	var cs = a[Mesh.ARRAY_COLOR]
	var u1 = a[Mesh.ARRAY_TEX_UV]
	var u2 = a[Mesh.ARRAY_TEX_UV2]
	var ix = a[Mesh.ARRAY_INDEX]
	var tem_ix: bool = ix != null and (ix as PackedInt32Array).size() > 0
	var tris := PackedInt32Array(ix) if tem_ix else PackedInt32Array(range(vs.size()))
	# vértices novos (pontos do meio) entram no fim das listas
	var V := PackedVector3Array(vs)
	var N := PackedVector3Array(ns) if ns != null else PackedVector3Array()
	var T := PackedFloat32Array(ts) if ts != null else PackedFloat32Array()
	var C := PackedColorArray(cs) if cs != null else PackedColorArray()
	var U1 := PackedVector2Array(u1) if u1 != null else PackedVector2Array()
	var U2 := PackedVector2Array(u2) if u2 != null else PackedVector2Array()
	var meio := {}                           # Vector2i(i, j) -> vértice do meio
	var mudou := false
	for rodada in RODADAS:
		var novos := PackedInt32Array()
		var algum := false
		for t in range(0, tris.size(), 3):
			var i0 := tris[t]
			var i1 := tris[t + 1]
			var i2 := tris[t + 2]
			var d01 := _divide(V[i0], V[i1], z)
			var d12 := _divide(V[i1], V[i2], z)
			var d20 := _divide(V[i2], V[i0], z)
			var nd := int(d01) + int(d12) + int(d20)
			if nd == 0:
				novos.append(i0)
				novos.append(i1)
				novos.append(i2)
				continue
			algum = true
			# gira pra a 1ª aresta dividida ser a 0-1 (o sentido do triângulo fica)
			while not d01 or (nd == 2 and not d12):
				var tmp := i0
				i0 = i1
				i1 = i2
				i2 = tmp
				var td := d01
				d01 = d12
				d12 = d20
				d20 = td
			var m01 := _meio(i0, i1, meio, V, N, T, C, U1, U2)
			if nd == 3:
				var m12 := _meio(i1, i2, meio, V, N, T, C, U1, U2)
				var m20 := _meio(i2, i0, meio, V, N, T, C, U1, U2)
				novos.append_array([i0, m01, m20, m01, i1, m12, m20, m12, i2, m01, m12, m20])
			elif nd == 2:                    # 0-1 e 1-2
				var m12 := _meio(i1, i2, meio, V, N, T, C, U1, U2)
				novos.append_array([m01, i1, m12, i0, m01, m12, i0, m12, i2])
			else:                            # só 0-1
				novos.append_array([i0, m01, i2, m01, i1, i2])
		tris = novos
		if not algum:
			break
		mudou = true
	# empurra (os vértices de fora da casca ficam onde estão)
	for i in V.size():
		var p := empurra(V[i], z)
		if p != V[i]:
			V[i] = p
			mudou = true
	if not mudou:
		return a
	var b := a.duplicate()
	b[Mesh.ARRAY_VERTEX] = V
	if not N.is_empty():
		b[Mesh.ARRAY_NORMAL] = N
	if not T.is_empty():
		b[Mesh.ARRAY_TANGENT] = T
	if not C.is_empty():
		b[Mesh.ARRAY_COLOR] = C
	if not U1.is_empty():
		b[Mesh.ARRAY_TEX_UV] = U1
	if not U2.is_empty():
		b[Mesh.ARRAY_TEX_UV2] = U2
	b[Mesh.ARRAY_INDEX] = tris
	return b


## vértice do meio da aresta i-j (o mesmo pros 2 triângulos dela)
static func _meio(i: int, j: int, meio: Dictionary, V: PackedVector3Array, N: PackedVector3Array,
		T: PackedFloat32Array, C: PackedColorArray, U1: PackedVector2Array, U2: PackedVector2Array) -> int:
	var k := Vector2i(mini(i, j), maxi(i, j))
	if meio.has(k):
		return meio[k]
	var n := V.size()
	V.append((V[i] + V[j]) * 0.5)
	if not N.is_empty():
		N.append((N[i] + N[j]).normalized())
	if not T.is_empty():
		var t := (Vector3(T[4 * i], T[4 * i + 1], T[4 * i + 2]) + Vector3(T[4 * j], T[4 * j + 1], T[4 * j + 2])).normalized()
		T.append_array([t.x, t.y, t.z, T[4 * i + 3]])
	if not C.is_empty():
		C.append((C[i] + C[j]) * 0.5)
	if not U1.is_empty():
		U1.append((U1[i] + U1[j]) * 0.5)
	if not U2.is_empty():
		U2.append((U2[i] + U2[j]) * 0.5)
	meio[k] = n
	return n
