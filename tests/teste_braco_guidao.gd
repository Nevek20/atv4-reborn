extends SceneTree
## Câmera do guidão do ATV com as luvas (luvas_guidao, NOSSO): os defeitos da
## malha_fp (antebraços e coxas cortados do piloto) não podem aparecer.
##   C  corte: a borda do corte (cotovelo, quadril; tampada ou não) na tela
##   N  perto: o plano de corte de perto (NearClip 0.28) fatiando a malha
##      dentro da tela (aparece o lado de dentro, o braço "oco")
## Pra cada pose (direção x inclinação do piloto, acelerando, 8 manobras):
## parado, e com o olhar livre (guidao_livre.gd) pedindo cada direção do
## comando, depois do limite do jogo. Confere: pilotando a tela parada fica
## limpa e as luvas não somem; com o limite, nenhum defeito em pose nenhuma
## (onde o corte entra na tela parado, as luvas somem: main._luvas_some);
## parado o olhar chega a 90° pros lados e 10° pra baixo. ~1 min.
## Uso: godot --headless --path . -s res://tests/teste_braco_guidao.gd -- [ATV_10] [aspecto 1.778]
## Variáveis: PARTE=antebraço (só essa parte), LIMITE=0 (mapa sem o limite),
## COTOVELO=55,60 (car.COTOVELO_*, graus), MANOBRAS=0 (sem) ou todas (as da
## tabela do veículo; o padrão são 8), FP_OSSOS=... (piloto.ossos_fp)

var main
var veh := 0
var aspecto := 16.0 / 9.0
var filtro := OS.get_environment("PARTE")   # PARTE=antebraço: só os antebraços
var limite := OS.get_environment("LIMITE") != "0"   # LIMITE=0: o mapa sem o limite do olhar livre
const GuidaoLivre := preload("res://camera/guidao_livre.gd")
var frames := 0
var casos := []
var k := -1
var espera := 0
var amostras := 0
var _ultimo := -1
var _tabela: Array = []
var dados := {}                   # malha_fp: pos, bones, pesos, idx, n0
# o que o comando pede (guidao_livre LADO, CIMA, BAIXO)
var lados := range(-100, 105, 5)
var cimas := range(-45, 35, 5)
var falhas: Array[String] = []
var pior := {}                    # Vector2i(lado, cima) -> "C" / "N" / "CN"
var pior_caso := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var vid := args[0] if args.size() > 0 else "ATV_10"
	if args.size() > 1:
		aspecto = float(args[1])
	var ids: Array = preload("res://main.gd").frota_jogo().map(func(x): return x.id)
	veh = maxi(ids.find(vid), 0)
	for s in [-1.0, 0.0, 1.0]:
		for l in [-1.0, 0.0, 1.0]:
			casos.append({"steer": s, "lean": l, "thr": 0.0})
	casos.append({"steer": 0.0, "lean": 0.0, "thr": 1.0})
	casos.append({"steer": 1.0, "lean": 1.0, "thr": 1.0})
	casos.append({"steer": -1.0, "lean": 1.0, "thr": 1.0})
	# manobras (MANOBRAS=0 sem, MANOBRAS=todas as da tabela do veículo): o
	# piloto segurando a pose, como o print_tela MANOBRA
	if OS.get_environment("MANOBRAS") == "todas":
		casos.append({"steer": 0.0, "lean": 0.0, "thr": 0.0, "manobra": "*"})
	elif OS.get_environment("MANOBRAS") != "0":
		for m in ["No_Hander", "Superman", "Rodeo", "Heel_Clicker", "Point_Back", "Saran_Wrap", "Cliffhanger", "Indian_Air"]:
			casos.append({"steer": 0.0, "lean": 0.0, "thr": 0.0, "manobra": m})
	if OS.has_environment("FP_OSSOS"):         # FP_OSSOS=right_upper_arm,left_upper_arm: outros pedaços
		load("res://carro/piloto/piloto.gd").ossos_fp = PackedStringArray(OS.get_environment("FP_OSSOS").split(",", false))
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _preparar() -> void:
	var pil = main.car.piloto
	var arr: Array = pil.malha_fp.mesh.surface_get_arrays(0)
	dados = {"pos": arr[Mesh.ARRAY_VERTEX], "bon": arr[Mesh.ARRAY_BONES], "pes": arr[Mesh.ARRAY_WEIGHTS],
		"idx": arr[Mesh.ARRAY_INDEX], "n0": pil.malha.mesh.surface_get_array_len(0)}
	# parte de cada triângulo: o osso do ossos_fp de onde desce o osso
	# principal do 1º vértice (na tampa o 1º é o centro)
	var sk: Skeleton3D = pil.skel
	var raiz := {}
	for nome in pil.ossos_fp:
		raiz[sk.find_bone(nome)] = nome.replace("_lower_arm", " antebraço").replace("_upper_arm", " braço").replace("_thigh", " coxa")
	var gr := PackedStringArray()
	var idx: PackedInt32Array = dados.idx
	for t in idx.size() / 3:
		var v := idx[3 * t]
		var m := 0
		for j in 4:
			if dados.pes[4 * v + j] > dados.pes[4 * v + m]:
				m = j
		var o: int = dados.bon[4 * v + m]
		while o >= 0 and not raiz.has(o):
			o = sk.get_bone_parent(o)
		gr.append(raiz.get(o, "?"))
	dados.gr = gr
	# borda aberta (buraco sem tampa): aresta de um triângulo só, com os
	# vértices na mesma posição contados como um (costura de UV)
	var pos: PackedVector3Array = dados.pos
	var unico := {}
	var can := PackedInt32Array()
	can.resize(pos.size())
	for i in pos.size():
		var kk := Vector3i((pos[i] * 10000.0).round())
		if not unico.has(kk):
			unico[kk] = i
		can[i] = unico[kk]
	var conta := {}
	for t in idx.size() / 3:
		for e in 3:
			var a := can[idx[3 * t + e]]
			var b := can[idx[3 * t + (e + 1) % 3]]
			var kk := Vector2i(mini(a, b), maxi(a, b))
			conta[kk] = conta.get(kk, 0) + 1
	# no corpo inteiro: só conta a borda que o corte abriu (a luva e a manga
	# têm bordas próprias, que no jogo não aparecem)
	var idx_t: PackedInt32Array = pil.malha.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var conta_t := {}
	for t in idx_t.size() / 3:
		for e in 3:
			var a := can[idx_t[3 * t + e]]
			var b := can[idx_t[3 * t + (e + 1) % 3]]
			var kk := Vector2i(mini(a, b), maxi(a, b))
			conta_t[kk] = conta_t.get(kk, 0) + 1
	var borda := PackedInt32Array()        # pares de vértices + parte
	var gb := PackedStringArray()
	for t in idx.size() / 3:
		for e in 3:
			var a := idx[3 * t + e]
			var b := idx[3 * t + (e + 1) % 3]
			var kk := Vector2i(mini(can[a], can[b]), maxi(can[a], can[b]))
			if conta[kk] == 1 and conta_t.get(kk, 0) > 1:
				borda.append_array([a, b])
				gb.append(gr[t])
	dados.borda = borda
	dados.gb = gb
	var por := {}
	for g in gb:
		por[g] = por.get(g, 0) + 1
	print("borda do corte (arestas): ", por)


## vértices da malha_fp no mundo (pele feita na mão: osso x bind). Mistura no
## frame do esqueleto, como a placa de vídeo: os pesos da malha somam 0.99998
## e misturando já no mundo (origem a ~800 m) o vértice errava ~1 cm
func _pele() -> PackedVector3Array:
	var pil = main.car.piloto
	var sk: Skeleton3D = pil.skel
	var skin: Skin = pil.malha_fp.skin
	var skt: Transform3D = sk.get_global_transform_interpolated()
	var m: Array = []
	for b in skin.get_bind_count():
		m.append(sk.get_bone_global_pose(skin.get_bind_bone(b)) * skin.get_bind_pose(b))
	var pos: PackedVector3Array = dados.pos
	var bon: PackedInt32Array = dados.bon
	var pes: PackedFloat32Array = dados.pes
	var out := PackedVector3Array()
	out.resize(pos.size())
	for i in pos.size():
		var v := Vector3.ZERO
		for j in 4:
			var w := pes[4 * i + j]
			if w > 0.0:
				v += w * (m[bon[4 * i + j]] * pos[i])
		out[i] = skt * v
	return out


## defeitos com a câmera girada (lado, cima em rad) a partir da base b
func _defeitos(p: PackedVector3Array, b: Basis, o: Vector3, near: float, tv: float) -> Dictionary:
	var th := tv * aspecto
	var loc := PackedVector3Array()
	loc.resize(p.size())
	var bt := b.transposed()
	for i in p.size():
		loc[i] = bt * (p[i] - o)
	var idx: PackedInt32Array = dados.idx
	var n0: int = dados.n0
	var gr: PackedStringArray = dados.gr
	var r := {}
	for t in idx.size() / 3:
		var g := gr[t]
		if filtro != "" and not g.contains(filtro):
			continue
		var ja: String = r.get(g, "")
		var c := ja.contains("C")
		var n := ja.contains("N")
		if c and n:
			continue
		var a := loc[idx[3 * t]]
		var bb := loc[idx[3 * t + 1]]
		var cc := loc[idx[3 * t + 2]]
		var tampa := idx[3 * t] >= n0
		if tampa and not c:
			for q in [a, bb, cc, (a + bb + cc) / 3.0]:
				var d: float = -q.z
				if d > near and absf(q.x) < th * d and absf(q.y) < tv * d:
					c = true
					break
		if not n:
			var vs := [a, bb, cc]
			for e in 3:
				var p1: Vector3 = vs[e]
				var p2: Vector3 = vs[(e + 1) % 3]
				var d1 := -p1.z - near
				var d2 := -p2.z - near
				if d1 * d2 < 0.0:
					var q := p1.lerp(p2, d1 / (d1 - d2))
					if absf(q.x) < th * near and absf(q.y) < tv * near:
						n = true
						break
		var novo := ("C" if c else "") + ("N" if n else "")
		if novo != "":
			r[g] = novo
	# borda aberta: o buraco aparece por dentro (oco), conta como corte
	var borda: PackedInt32Array = dados.borda
	for e in borda.size() / 2:
		var g: String = dados.gb[e]
		if filtro != "" and not g.contains(filtro):
			continue
		var ja: String = r.get(g, "")
		if ja.contains("C"):
			continue
		var a := loc[borda[2 * e]]
		var a2 := loc[borda[2 * e + 1]]
		for q in [a, a2, (a + a2) * 0.5]:
			var d: float = -q.z
			if d > near and absf(q.x) < th * d and absf(q.y) < tv * d:
				r[g] = ja + "C"
				break
	return r


func _junta(r: Dictionary) -> String:
	var c := false
	var n := false
	for g in r:
		c = c or r[g].contains("C")
		n = n or r[g].contains("N")
	return ("C" if c else "") + ("N" if n else "")


func _medir() -> void:
	var cam: Camera3D = main.cam
	# câmera e esqueleto no mesmo instante (andando, o quadro de atraso dava 20 cm)
	main._update_camera(0.0)
	var p := _pele()
	var tv := tan(deg_to_rad(cam.fov * 0.5))
	var b0 := cam.global_transform.basis.orthonormalized()
	var o := cam.global_position
	var base := _defeitos(p, b0, o, cam.near, tv)
	# a menor distância de cada parte à câmera
	var dmin := {}
	var idx: PackedInt32Array = dados.idx
	for t in idx.size() / 3:
		var g: String = dados.gr[t]
		for e in 3:
			dmin[g] = minf(dmin.get(g, 1e9), p[idx[3 * t + e]].distance_to(o))
	var caso: Dictionary = casos[k]
	var chave := "vira %+.0f inclina %+.0f acel %.0f" % [caso.steer, caso.lean, caso.thr]
	if caso.has("manobra"):
		chave = "manobra %s" % caso.manobra
	var livres := 0
	# borda do corte no mundo, pro limite do olhar livre (o mesmo do jogo)
	var cortes := PackedVector3Array()
	var skt: Transform3D = main.car.piloto.skel.get_global_transform_interpolated()
	for c in main.car.piloto.cortes_fp():
		cortes.append(skt * c)
	var base_t := Transform3D(b0, o)
	var alcance := [0.0, 0.0, 0.0, 0.0]   # esquerda, direita, cima, baixo (graus)
	# com o corte na tela ou o plano de perto fatiando mesmo sem girar, as
	# luvas somem (main._luvas_some; piloto.fatia_fp)
	var somem: bool = limite and (GuidaoLivre.na_tela(Vector2.ZERO, base_t, cortes, tv, aspecto, cam.near, 0.0)
		or main.car.piloto.fatia_fp(base_t.affine_inverse() * skt, cam.near, tv * aspecto, tv))
	var some_dir := 0
	var some_atoa := 0
	var memo := {}
	for la in (lados if not somem else []):
		for ci in cimas:
			var gq := Vector2(deg_to_rad(la), deg_to_rad(ci))
			if limite:
				gq = GuidaoLivre.limitar(gq, base_t, cortes, tv, aspecto, cam.near)
			if limite and main.car.piloto.fatia_fp(Transform3D(GuidaoLivre.girar(b0, gq), o).affine_inverse() * skt,
					cam.near, tv * aspecto, tv):
				some_dir += 1           # olhando pra lá o plano de perto fatia: as luvas somem
				livres += 1
				# sumiu sem defeito de verdade (o critério do jogo é mais largo que o exato)
				if not _junta(_defeitos(p, GuidaoLivre.girar(b0, gq), o, cam.near, tv)).contains("N"):
					some_atoa += 1
				continue
			if ci == 0:
				alcance[0] = maxf(alcance[0], rad_to_deg(gq.x))
				alcance[1] = maxf(alcance[1], -rad_to_deg(gq.x))
			if la == 0:
				alcance[2] = maxf(alcance[2], rad_to_deg(gq.y))
				alcance[3] = maxf(alcance[3], -rad_to_deg(gq.y))
			var mk := Vector2i(roundi(rad_to_deg(gq.x) * 10.0), roundi(rad_to_deg(gq.y) * 10.0))
			if not memo.has(mk):
				memo[mk] = _junta(_defeitos(p, GuidaoLivre.girar(b0, gq), o, cam.near, tv))
			var d: String = memo[mk]
			var kk := Vector2i(la, ci)
			if d != "":
				var velho: String = pior.get(kk, "")
				for ch in d:
					if not velho.contains(ch):
						velho += ch
				pior[kk] = velho
				if not pior_caso.has(kk):
					pior_caso[kk] = chave
			else:
				livres += 1
	if amostras == 0:
		var ds := []
		for g in dmin:
			ds.append("%s %.2f" % [g, dmin[g]])
		print("  %s: parado na tela %s, perto: %s; %d de %d direções livres" % [chave, base, ", ".join(ds), livres, lados.size() * cimas.size()])
		if somem:
			print("    as luvas somem (o corte entra na tela ou o plano de perto fatia)")
		elif some_dir > 0:
			print("    as luvas somem olhando pra %d de %d direções (o plano de perto fatia; %d sem fatiar de verdade)" % [some_dir, lados.size() * cimas.size(), some_atoa])
		elif limite:
			print("    olhar livre chega a: esquerda %.0f°, direita %.0f°, cima %.0f°, baixo %.0f°" % alcance)
	if not caso.has("manobra") and (not base.is_empty() or somem) and not falhas.has("%s: corte na tela parado" % chave):
		falhas.append("%s: corte na tela parado" % chave)
	if limite and amostras == 0 and caso.steer == 0.0 and caso.lean == 0.0 and caso.thr == 0.0 and not caso.has("manobra"):
		if alcance[0] < 89.0 or alcance[1] < 89.0 or alcance[3] < 10.0:
			falhas.append("parado o olhar livre só chega a %.0f° / %.0f° pros lados e %.0f° pra baixo" % [alcance[0], alcance[1], alcance[3]])


func _mapa() -> void:
	print("\nmapa do olhar livre %s(pior das poses; linhas = cima pedido em graus, colunas = lado de -100 a 100 de 5 em 5)" % ("com o limite do jogo " if limite else "sem limite "))
	print("  . livre   C corte do cotovelo   N corte de perto (oco)   X os dois")
	var cab := "      "
	for la in lados:
		cab += "|" if la == 0 else ("+" if la % 30 == 0 else " ")
	print(cab)
	for ci in range(cimas.size() - 1, -1, -1):
		var linha := "%+4d  " % cimas[ci]
		for la in lados:
			var d: String = pior.get(Vector2i(la, cimas[ci]), "")
			linha += "." if d == "" else ("X" if d.length() > 1 else d)
		print(linha)
	# maior retângulo simétrico em volta do zero sem defeito
	var melhor := Vector3.ZERO
	for la in range(0, 105, 5):
		for cima in range(0, 35, 5):
			for baixo in range(0, 50, 5):
				var ok := true
				for x in range(-la, la + 5, 5):
					for y in range(-baixo, cima + 5, 5):
						if pior.has(Vector2i(x, y)):
							ok = false
							break
					if not ok:
						break
				if ok and la * (cima + baixo) > melhor.x * (melhor.y + melhor.z):
					melhor = Vector3(la, cima, baixo)
	print("\nmaior caixa livre: lado ±%d, cima %d, baixo %d (graus)" % [melhor.x, melhor.y, melhor.z])
	if limite and not pior.is_empty():
		var kk: Vector2i = pior.keys()[0]
		falhas.append("%d direções com defeito depois do limite (ex. lado %d cima %d: %s em %s)" % [pior.size(), kk.x, kk.y, pior[kk], pior_caso[kk]])
	for f in falhas:
		print("  FALHA: " + f)
	print("teste_braco_guidao: %s" % ("ok" if falhas.is_empty() else "FALHA"))


func _process(_dt: float) -> bool:
	frames += 1
	if frames == 2:
		main.car.queue_free()
		main.spawn_vehicle(veh, main.spawn_point(), deg_to_rad(main.spawn_yaw()))
	if frames == 3:
		main.cam_mode = 2
		if OS.has_environment("COTOVELO"):      # COTOVELO=55,50: lado e baixo do cotovelo na câmera (graus)
			var cv := OS.get_environment("COTOVELO").split(",")
			main.car.COTOVELO_LADO = deg_to_rad(float(cv[0]))
			main.car.COTOVELO_CIMA = deg_to_rad(float(cv[1]))
	if frames < 20 or main.car == null or main.car.piloto == null or main.car.piloto.malha_fp == null:
		return false
	if dados.is_empty():
		_preparar()
		print("ATV %s, câmera do guidão, near %.2f, fov %.1f, aspecto %.3f" % [main.car.chave() if main.car.has_method("chave") else "", main.cam.near, main.cam.fov, aspecto])
	var f := Engine.get_physics_frames() - espera
	if k >= 0 and f < 90:
		if f >= 85 and f != _ultimo:
			_ultimo = f
			_medir()
			amostras += 1
		return false
	k += 1
	amostras = 0
	if k >= casos.size():
		_mapa()
		quit()
		return true
	main.car.reset_to(main.spawn_point(), deg_to_rad(main.spawn_yaw()))
	main.car.test_input = casos[k]
	if casos[k].has("manobra") and main.car.manobra_anim:
		var tab: Array = main.car.manobras.tabela if main.car.manobras else _tabela
		_tabela = tab
		if casos[k].manobra == "*":          # MANOBRAS=todas: uma por nome da tabela
			casos.remove_at(k)
			var nomes := {}
			for t in tab:
				if not nomes.has(t.nome):
					nomes[t.nome] = true
					casos.insert(k + nomes.size() - 1, {"steer": 0.0, "lean": 0.0, "thr": 0.0, "manobra": t.nome})
		for t in tab:
			if t.nome == casos[k].manobra:
				main.car.manobra_anim.comecar(t)
		main.car.manobras = null
	espera = Engine.get_physics_frames()
	return false
