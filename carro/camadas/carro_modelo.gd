extends "res://carro/camadas/carro_cabine.gd"
## Carroceria: modelo do jogo, peças do corpo, acessórios comprados,
## triângulos com giro trocado e a face de dentro da cabine fechada.
## Camadas do car.gd, de baixo pra cima (uma só chama as de baixo): carro_base,
## carro_materiais, carro_rodas_visual, carro_cabine, carro_modelo,
## carro_efeitos, carro_motor, carro_pneus, carro_rodas, carro_atv,
## carro_dados, car.gd.



func _load_model() -> void:
	var mi := MeshInstance3D.new()
	var mesh: Mesh = null
	if model_path != "" and ResourceLoader.exists(model_path):
		mesh = load(model_path) as Mesh
	if mesh == null:
		push_warning("Modelo não encontrado em %s. Rode o tools/gerar_buggies.py (docs/comandos.md)." % model_path)
		var bm := BoxMesh.new()
		bm.size = Vector3(2.2, 1.0, 4.6)
		mi.mesh = bm
		mi.position = Vector3(0, 1.0, 0)
		model_root.add_child(mi)
		return
	# a origem do carro sai sempre do modelo do jogo (a editada pode mudar a caixa)
	var aabb := mesh.get_aabb()
	# MODELO_EDITADO=0 (rodar_tudo): não procura o _editado.obj do lado do modelo
	# (os testes medem o do jogo); o caminho dado (modelo_editado_path) vale sempre
	var ed := modelo_editado_path
	if ed == "" and OS.get_environment("MODELO_EDITADO") != "0":
		ed = ModeloEditado.caminho(model_path)
	if ed != "" and _tem("modelo_editado") and FileAccess.file_exists(ed):
		var m2 := ModeloEditado.ler(ed, mesh)
		if m2:
			mesh = m2
			malha_editada = m2
			corpo_editado = true
	if mesh is ArrayMesh and _tem("acertar_giro"):
		mesh = _acertar_giro(mesh)
	mi.mesh = mesh
	# pintura: a carroceria usa a textura "white", que o jogo gera em tempo
	# real juntando camadas (Base/Primary/Secondary/Detail + cores do XML).
	# O gerar_pintura.py faz isso e salva pintura.png do lado do modelo.
	var livery: Texture2D = null
	var lp := pasta_carro().path_join(livery_file)
	if ResourceLoader.exists(lp):
		livery = load(lp)
	if not cores_pintura.is_empty() or piloto_escolhas.has("numero"):
		var t := _textura_pintura(cores_pintura)
		if t:
			livery = t
	livery_atual = livery
	_materiais_corpo(mi, mesh, livery)
	# chassi trocado (ATV, NOSSO): a origem do carro sai da carroceria de
	# fábrica, senão as rodas e o CoM andam uns mm (física igual à de fábrica)
	if corpo_fabrica != "" and ResourceLoader.exists(corpo_fabrica):
		aabb = (load(corpo_fabrica) as Mesh).get_aabb()
	var c := aabb.get_center()
	model_offset = Vector3(-c.x, -aabb.position.y + 0.12, -c.z)
	mi.position = model_offset
	model_root.add_child(mi)
	body_mi = mi
	if chave() in CABINE_FECHADA:
		_face_de_dentro(mi)
	_load_pecas_corpo(livery)
	_load_defletor()
	_load_steering_wheel()


## Para-lama aberto (NOSSO, paralama_aberto, pedido do Matheus dez/2026;
## paralama.gd, teste_paralama): a lataria (carroceria, peças do corpo, a face
## de dentro e a camada de sujeira, que tem as mesmas posições) sai de dentro do
## pneu parado. Roda parada = a conta visual de sempre (suspension_visual) com
## o curso em PARALAMA_CURSOS em volta do xp (carro_dados: o parado com o peso
## pelos pontos das rodas; o assentado passa até 1.5 cm dele, TRUCK_10). Só as
## rodas que atravessam a malha (Paralama.tocadas); os filhos (face de dentro,
## camada de sujeira) usam a mesma lista. Chamado pelo car.gd depois das rodas e da suspensão visual; a
## sujeira pega a lista no meta "paralama"
const PARALAMA_CURSOS := [-0.02, 0.0, 0.02]


func _abrir_paralama() -> void:
	# sem a suspensão visual (suspension = false, testes) a roda fica no ponto
	# da física e não onde o jogo desenha: fica a malha do jogo
	if not _tem("paralama_aberto") or susp_vis == null or body_mi == null or not (body_mi.mesh is ArrayMesh):
		return
	var rodas := _rodas_paradas()
	if rodas.is_empty():
		return
	var malhas: Array = [body_mi]
	for k in pecas_corpo:
		malhas.append(pecas_corpo[k])
	for mi: MeshInstance3D in malhas:
		if mi == null or not (mi.mesh is ArrayMesh) or not mi.transform.basis.is_equal_approx(Basis()):
			continue
		# frame da malha = frame do jogo menos a posição dela (model_offset)
		var r_mi := []
		var folga: float = PARALAMA_FOLGA.get(chave(), Paralama.MARGEM)
		for r in rodas:
			r_mi.append({"h": r.h - mi.position, "u": r.u, "r": r.r, "w": r.w, "k": r.k, "f": folga})
		r_mi = Paralama.tocadas(mi.mesh, r_mi)
		if r_mi.is_empty():
			continue
		mi.set_meta("paralama", r_mi)
		_troca_malha(mi, Paralama.abrir(mi.mesh, r_mi))
		for c in mi.get_children():
			if c is MeshInstance3D and c.mesh is ArrayMesh:
				_troca_malha(c, Paralama.abrir(c.mesh, r_mi))


## o centro de cada pneu parado (frame do jogo, como o pivô da roda), um por
## curso de PARALAMA_CURSOS
func _rodas_paradas() -> Array:
	var guarda := []
	for w in wheels:
		guarda.append([w.x, w.get("jit", 0.0), w.pivot.position, w.pivot.rotation])
	var out := []
	for dx in PARALAMA_CURSOS:
		for w in wheels:
			w.x = clampf(w.get("xp", w.get("xs", 0.0)) + dx, w.min, w.max)
			w.jit = 0.0
			w.pivot.position = Vector3(w.px, w.y0 + w.x, w.pz) * ESPELHO
			w.pivot.rotation = Vector3.ZERO
		if susp_vis:
			susp_vis.update(0.0)
		for k in wheels.size():
			var w: Dictionary = wheels[k]
			var mi: MeshInstance3D = w.malha_roda
			if mi == null or mi.mesh == null:
				continue
			var bb: AABB = mi.mesh.get_aabb()
			out.append({"h": w.pivot.position, "u": (w.pivot.basis * Vector3.RIGHT).normalized(),
				"r": bb.size.y * 0.5, "w": bb.size.x * 0.5, "k": k})
	for i in wheels.size():
		var w: Dictionary = wheels[i]
		w.x = guarda[i][0]
		w.jit = guarda[i][1]
		w.pivot.position = guarda[i][2]
		w.pivot.rotation = guarda[i][3]
	return out


## troca a malha guardando os materiais por superfície
func _troca_malha(mi: MeshInstance3D, mesh: Mesh) -> void:
	if mesh == mi.mesh:
		return
	var mats := []
	for s in mi.get_surface_override_material_count():
		mats.append(mi.get_surface_override_material(s))
	mi.mesh = mesh
	for s in mini(mats.size(), mesh.get_surface_count()):
		mi.set_surface_override_material(s, mats[s])


## peças presas na carroceria (Position="Body": cCompPlace_Body 0x1fc100 =
## identidade). Só o ATV tem (Fairing, Exhaust, Nerfbar; o buggy e o truck
## trazem tudo no Chassis): "Body/<tipo>" no pecas.json, no frame do modelo
func _load_pecas_corpo(livery: Texture2D) -> void:
	var pc: Dictionary = pecas.get("pecas", {})
	for k: String in pc:
		if not k.begins_with("Body/"):
			continue
		var path := _caminho_peca_corpo(k.get_slice("/", 1), pc[k])
		var mesh: Mesh = load(path) as Mesh if ResourceLoader.exists(path) else null
		if mesh == null:
			push_warning("sem %s: rode o tools/gerar_buggies.py" % path)
			faltando.append(path)
			continue
		if mesh is ArrayMesh and _tem("acertar_giro"):
			mesh = _acertar_giro(mesh)
		var mi := MeshInstance3D.new()
		mi.name = k.get_slice("/", 1)
		mi.mesh = mesh
		mi.set_meta("malha_path", path)      # sujeira.gd: a _camada.obj do lado
		_materiais_corpo(mi, mesh, livery)
		mi.position = model_offset
		model_root.add_child(mi)
		pecas_corpo[String(mi.name)] = mi


## bolha da carenagem transparente (NOSSO, defletor.gd; car.DEFLETORES)
func _load_defletor() -> void:
	if DEFLETORES.has(chave()) and _tem("defletor_transparente"):
		defletor_mi = preload("res://carro/visual/defletor.gd").separar(self, DEFLETORES[chave()])


## ATV: o escape e o nerf bar seguem a peça escolhida (oficina, Upgrade):
## o modelo do catálogo (pecas.json "escapes" e "nerfbars"; Exhaust_Level3a
## -> Exhaust_ATV_06, NERFBAR_ATV_NEW_0N). Sem escolha, o de fábrica
const CORPO_TROCA := {"Exhaust": "escapes", "Nerfbar": "nerfbars"}


func _caminho_peca_corpo(tipo: String, padrao: String) -> String:
	var lista: Dictionary = pecas.get(CORPO_TROCA.get(tipo, ""), {})
	var esc := String(pecas_escolhidas.get(tipo, ""))
	if lista.has(esc):
		return asset_dir.path_join(lista[esc]).simplify_path()
	return asset_dir.path_join(padrao)


## ATV (NOSSO, fumaça e escape tremendo): a boca do escape na peça
## Body/Exhaust. O EXHAUST do jogo (o mesmo nos 10) fica na FRENTE do
## abafador, onde ele encosta no cano que vem do motor; a boca é o anel mais
## de trás da peça (o cano de saída, ~5 cm), virada pra trás. [ponto, direção]
## no frame do jogo; [] sem a peça
func boca_escape_peca() -> Array:
	var mi: MeshInstance3D = pecas_corpo.get("Exhaust")
	if mi == null or not (mi.mesh is ArrayMesh):
		return []
	var vs := PackedVector3Array()
	for s in mi.mesh.get_surface_count():
		vs.append_array(mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
	if vs.is_empty():
		return []
	var z_min := INF
	for v in vs:
		z_min = minf(z_min, v.z)
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for v in vs:
		if v.z < z_min + BOCA_ANEL:
			lo = lo.min(v)
			hi = hi.max(v)
	return [Vector3((lo.x + hi.x) * 0.5, (lo.y + hi.y) * 0.5, z_min), Vector3(0.0, 0.0, -1.0)]


## materiais do modelo do jogo: pintura no "white", furo, vidro, cor do vértice
func _materiais_corpo(mi: MeshInstance3D, mesh: Mesh, livery: Texture2D) -> void:
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i)
		var m2: StandardMaterial3D
		if m is StandardMaterial3D:
			m2 = m.duplicate()
		else:
			m2 = StandardMaterial3D.new()
			m2.albedo_color = Color(0.85, 0.85, 0.85)
		if livery and m and m.resource_name.ends_with("_white"):
			m2.albedo_texture = livery
			_mats_pintura.append(m2)
		# textura com furo no jogo (redes das janelas, treliça do Trident):
		# tools/alfa_texturas.py devolve o alfa e aqui vira recorte
		if m2.albedo_texture and _tem_alfa(m2.albedo_texture):
			m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m2.alpha_scissor_threshold = ALFA_CORTE
		# vidro (só o Lazarus tem: Dakar_window_Index): o lote do .pingu vem
		# marcado transparente (+0x00 = 1, como decalques, sombras e o carro
		# fantasma), mas a textura _Index tem alfa cheio e o vidro saía uma
		# placa azul opaca por fora. A mesma imagem na Truck/Textures/Generic
		# (Dakar_window_8) tem alfa 0x1B = 21%: é o que vale aqui
		if m2.albedo_texture and m2.albedo_texture.resource_path.get_file().to_lower().contains("window"):
			m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m2.albedo_color.a = VIDRO_ALFA
		material_do_jogo(m2)
		mi.set_surface_override_material(i, m2)


## acessórios comprados (oficina, Upgrade; só visuais, mIsPhysical="false":
## sem casco, sem massa): o modelo do jogo no ponto do .pts (matriz
## identidade), no frame do modelo como a carroceria; tools/gerar_buggies.py
## põe a lista e o ponto no pecas.json. De fábrica é NOT_INSTALLED; o
## RallyCompMap (Storm, Chimera) não tem nenhum dos dois. ATV: o ponto é o
## Body (cCompPlace_Body = identidade: a origem do modelo).
## Bumper: FrontBumper no BUMPER. Lighting: a barra de luz do teto
## (LIGHTING) no LIGHTRIG, do tamanho do carro (vehicles.xml LightRigCategory)
## Moto (BikeCompMap): barra de luz (LIGHTRIG_MX) e protetor de mão
## (HandGuard) no Handlebar, protetor de cárter (SkidPlate) no Body. Os
## modelos já vêm no frame do modelo; os do Handlebar giram com o guidão
## (cCompPlace_Handlebar, como o HBarCover: acessorios_no_guidao)
const ACESSORIOS := {"Bumper": ["parachoques", "ponto_parachoque", "ParaChoque"],
	"Lighting": ["luzes", "ponto_luzes", "BarraDeLuz"],
	"HandGuard": ["protetores_mao", "ponto_protetor_mao", "ProtetorMao"],
	"SkidPlate": ["protetores_carter", "ponto_protetor_carter", "ProtetorCarter"]}
const PONTOS_ORIGEM := ["Body", "Handlebar"]   # acessório na origem do modelo


func tem_acessorio(slot: String) -> bool:
	var a: Array = ACESSORIOS[slot]
	var pt := String(pecas.get(a[1], ""))
	return pt != "" and (pt in PONTOS_ORIGEM or points.has(pt)) and not (pecas.get(a[0], {}) as Dictionary).is_empty()


func tem_parachoque() -> bool:
	return tem_acessorio("Bumper")


## depois da física (precisa dos pontos BUMPER e LIGHTRIG)
func _load_acessorios() -> void:
	acessorios = {}
	for slot in ACESSORIOS:
		var mi := _load_acessorio(slot)
		if mi:
			acessorios[slot] = mi
	parachoque_mi = acessorios.get("Bumper")
	luzes_mi = acessorios.get("Lighting")


## moto: o acessório do ponto Handlebar entra nas malhas do guidão do
## susp_vis (gira com a direção, GDScript e C++). Depois do susp_vis.build
func acessorios_no_guidao() -> void:
	if susp_vis == null or not susp_vis.truck.has("Handlebar"):
		return
	var mudou := false
	for slot in acessorios:
		if String(pecas.get(ACESSORIOS[slot][1], "")) == "Handlebar":
			susp_vis.truck.Handlebar.mis.append(acessorios[slot])
			mudou = true
	if mudou:
		susp_vis.liga_cpp()


func _load_acessorio(slot: String) -> MeshInstance3D:
	var a: Array = ACESSORIOS[slot]
	var esc := String(pecas_escolhidas.get(slot, ""))
	var lista: Dictionary = pecas.get(a[0], {})
	if not lista.has(esc) or not tem_acessorio(slot):
		return null
	var path := asset_dir.path_join(lista[esc]).simplify_path()
	var mesh: Mesh = load(path) as Mesh if ResourceLoader.exists(path) else null
	if mesh == null:
		push_warning("sem %s: rode o tools/gerar_buggies.py" % path)
		faltando.append(path)
		return null
	if mesh is ArrayMesh and _tem("acertar_giro"):
		mesh = _acertar_giro(mesh)
	var mi := MeshInstance3D.new()
	mi.name = a[2]
	mi.mesh = mesh
	mi.set_meta("malha_path", path)      # sujeira.gd: a _camada.obj do lado
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i)
		var m2: StandardMaterial3D = m.duplicate() if m is StandardMaterial3D else StandardMaterial3D.new()
		if m2.albedo_texture and _tem_alfa(m2.albedo_texture):
			m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR      # mesh_grey
			m2.alpha_scissor_threshold = ALFA_CORTE
		material_do_jogo(m2)
		mi.set_surface_override_material(i, m2)
	var pt := String(pecas[a[1]])
	mi.position = model_offset + (Vector3.ZERO if pt in PONTOS_ORIGEM else points[pt])
	model_root.add_child(mi)
	return mi


## Triângulo com o giro trocado no modelo do jogo (nov/2026, ELF atrás da
## cabine do Hammerhead): num quadrado, um dos 2 triângulos vem virado pro
## outro lado. No PS2 não aparece (empate na profundidade: ganha o último
## desenhado), aqui com a face de trás descartada vira buraco, ou o forro de
## dentro fica pra fora no plano da pintura e briga com ela (a diagonal no
## ELF). Vizinhos que são o MESMO pedaço de superfície: mesma superfície,
## aresta com os mesmos 2 pontos E o mesmo UV, quase no mesmo plano (|cos|
## > 0.7) e um de cada lado da aresta (sobrepostos = painel de 2 lados, fica).
## Em cada grupo ligado assim, vira os triângulos que discordam da maioria
## (área); empate ou grupo contraditório fica como está. O virado ganha
## vértices próprios, com a normal do lado da convenção do modelo.
static func _acertar_giro(mesh: ArrayMesh) -> ArrayMesh:
	var novo := ArrayMesh.new()
	var total := 0
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix := PackedInt32Array(range(vs.size()))
		if a[Mesh.ARRAY_INDEX] != null:
			ix = a[Mesh.ARRAY_INDEX]
		var uvs = a[Mesh.ARRAY_TEX_UV]
		var nt := ix.size() / 3
		var nrm := PackedVector3Array()
		var area := PackedFloat32Array()
		nrm.resize(nt)
		area.resize(nt)
		for t in nt:
			var c := (vs[ix[3 * t + 1]] - vs[ix[3 * t]]).cross(vs[ix[3 * t + 2]] - vs[ix[3 * t]])
			area[t] = c.length()
			nrm[t] = c / area[t] if area[t] > 1e-12 else Vector3.ZERO
		var pk := func(i: int) -> Vector4i:
			var p: Vector3 = vs[i]
			var u: Vector2 = uvs[i] if uvs != null else Vector2.ZERO
			return Vector4i(roundi(p.x * 1e4), roundi(p.y * 1e4), roundi(p.z * 1e4),
				roundi(u.x * 1e4) * 100003 + roundi(u.y * 1e4))
		var arestas := {}
		for t in nt:
			if area[t] <= 1e-12:
				continue
			for e in 3:
				var i0 := ix[3 * t + e]
				var i1 := ix[3 * t + (e + 1) % 3]
				var k0: Vector4i = pk.call(i0)
				var k1: Vector4i = pk.call(i1)
				var frente := k0 < k1
				var k := [k0, k1] if frente else [k1, k0]
				if not arestas.has(k):
					arestas[k] = []
				arestas[k].append([t, frente, i0, i1, ix[3 * t + (e + 2) % 3]])
		var viz := {}                 # t -> [[outro, mesmo_giro]]
		for k in arestas:
			var l: Array = arestas[k]
			if l.size() != 2:
				continue
			var t1: int = l[0][0]
			var t2: int = l[1][0]
			if t1 == t2 or absf(nrm[t1].dot(nrm[t2])) < 0.7:
				continue
			var p0: Vector3 = vs[l[0][2]]
			var ed: Vector3 = (vs[l[0][3]] - p0).normalized()
			var w1: Vector3 = vs[l[0][4]] - p0
			var w2: Vector3 = vs[l[1][4]] - p0
			w1 -= ed * w1.dot(ed)
			w2 -= ed * w2.dot(ed)
			if w1.dot(w2) >= 0.0:
				continue              # sobrepostos: painel de 2 lados
			var mesmo: bool = l[0][1] != l[1][1]
			if not viz.has(t1):
				viz[t1] = []
			if not viz.has(t2):
				viz[t2] = []
			viz[t1].append([t2, mesmo])
			viz[t2].append([t1, mesmo])
		var vira := {}
		var visto := {}
		for t0 in viz:
			if visto.has(t0):
				continue
			var lado := {t0: false}
			var fila := [t0]
			var ok := true
			visto[t0] = true
			while not fila.is_empty():
				var t: int = fila.pop_back()
				for v in viz[t]:
					var quer: bool = lado[t] if v[1] else not lado[t]
					if lado.has(v[0]):
						if lado[v[0]] != quer:
							ok = false
					else:
						lado[v[0]] = quer
						visto[v[0]] = true
						fila.append(v[0])
			if not ok:
				continue
			var a0 := 0.0
			var a1 := 0.0
			for t in lado:
				if lado[t]:
					a1 += area[t]
				else:
					a0 += area[t]
			if absf(a0 - a1) < 1e-9:
				continue
			for t in lado:
				if lado[t] == (a1 < a0):
					vira[t] = true
		if vira.is_empty():
			novo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		else:
			# vértices próprios pros virados (com a normal trocada)
			var b: Array = a.duplicate()
			var novos_ix := PackedInt32Array(ix)
			for att in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
				if b[att] != null:
					b[att] = b[att].duplicate()
			b[Mesh.ARRAY_TANGENT] = null
			# sinal da normal: o mesmo dos triângulos certos do modelo (normal
			# do vértice x normal do giro). O jogo às vezes erra só o giro e
			# deixa a normal certa: inverter sempre escurecia o triângulo
			var conv := 1.0
			var ns = a[Mesh.ARRAY_NORMAL]
			if ns != null:
				var soma := 0.0
				for t in nt:
					if not vira.has(t):
						soma += (ns[ix[3 * t]] + ns[ix[3 * t + 1]] + ns[ix[3 * t + 2]]).dot(nrm[t]) * area[t]
				conv = 1.0 if soma >= 0.0 else -1.0
			var n0: int = vs.size()
			var k := 0
			for t in vira:
				for j in [0, 2, 1]:
					var i := ix[3 * t + j]
					for att in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
						if b[att] != null:
							b[att].append(b[att][i])
					if b[Mesh.ARRAY_NORMAL] != null:
						var nv: Vector3 = ns[i]
						b[Mesh.ARRAY_NORMAL].append(nv if nv.dot(-nrm[t]) * conv >= 0.0 else -nv)
					novos_ix[3 * t + [0, 2, 1].find(j)] = n0 + k
					k += 1
			b[Mesh.ARRAY_INDEX] = novos_ix
			novo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
			total += vira.size()
		novo.surface_set_material(s, mesh.surface_get_material(s))
		novo.surface_set_name(s, mesh.surface_get_name(s))
	if total > 0 and OS.has_environment("GIRO_DEBUG"):
		print("acertar_giro: %d triângulos virados" % total)
	return novo


## copia virada (ordem dos vértices e normal) de cada triângulo que não tem
## gêmeo do outro lado (mesmos 3 pontos); fica numa malha filha
func _face_de_dentro(mi: MeshInstance3D) -> void:
	var mesh: Mesh = mi.mesh
	var chave := func(a: Vector3, b: Vector3, c: Vector3) -> Array:
		var k := [Vector3i((a * 1000.0).round()), Vector3i((b * 1000.0).round()), Vector3i((c * 1000.0).round())]
		k.sort()
		return k
	var existe := {}
	var arrs: Array = []
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		arrs.append(a)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix := PackedInt32Array(range(vs.size()))
		if a[Mesh.ARRAY_INDEX] != null:
			ix = a[Mesh.ARRAY_INDEX]
		for t in range(0, ix.size(), 3):
			var k: Array = chave.call(vs[ix[t]], vs[ix[t + 1]], vs[ix[t + 2]])
			existe[k] = existe.get(k, 0) + 1
	var costas := _com_costas(arrs)
	var dentro := ArrayMesh.new()
	var mats: Array = []
	var forro := StandardMaterial3D.new()
	forro.albedo_color = FORRO
	forro.roughness = 0.9
	forro.cull_mode = MODEL_CULL
	for s in arrs.size():
		# vidro (textura *window*, o Lazarus tem os vidros fechados no modelo):
		# fica sem face de dentro, senão de dentro a janela vira parede
		var ms := mi.get_active_material(s) as BaseMaterial3D
		if ms and ms.albedo_texture and ms.albedo_texture.resource_path.get_file().to_lower().contains("window"):
			continue
		var a: Array = arrs[s].duplicate()
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix := PackedInt32Array(range(vs.size()))
		if a[Mesh.ARRAY_INDEX] != null:
			ix = a[Mesh.ARRAY_INDEX]
		var novo := PackedInt32Array()
		var painel := PackedInt32Array()     # painel de 2 lados: a cópia leva o material de fora
		for t in range(0, ix.size(), 3):
			if existe[chave.call(vs[ix[t]], vs[ix[t + 1]], vs[ix[t + 2]])] > 1:
				continue                  # chapa de 2 faces: já tem o lado de dentro
			var ct: int = costas.get(Vector2i(s, t), 0)
			if ct == 1:
				continue                  # idem, com os triângulos cortados diferente
			if ct == 2:
				painel.append_array([ix[t], ix[t + 2], ix[t + 1]])
				continue
			novo.append_array([ix[t], ix[t + 2], ix[t + 1]])
		if novo.is_empty() and painel.is_empty():
			continue
		if a[Mesh.ARRAY_NORMAL] != null:
			var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for i in ns.size():
				ns[i] = -ns[i]
			a[Mesh.ARRAY_NORMAL] = ns
		a[Mesh.ARRAY_TANGENT] = null
		var m: Material = mi.get_active_material(s)
		if not novo.is_empty():
			a[Mesh.ARRAY_INDEX] = novo
			dentro.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			mats.append(forro if m and m.resource_name.ends_with("_white") else m)
		if not painel.is_empty():
			a[Mesh.ARRAY_INDEX] = painel
			dentro.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			mats.append(m)
	if dentro.get_surface_count() == 0:
		return
	var d := MeshInstance3D.new()
	d.name = "FaceDeDentro"
	d.mesh = dentro
	for s in mats.size():
		d.set_surface_override_material(s, mats[s])
	mi.add_child(d)


## triângulos que já têm o lado de trás modelado com outra divisão em
## triângulos (o mesmo quadrado cortado pela outra diagonal, virado pro outro
## lado): o centro deles cai num triângulo de sentido oposto no mesmo plano (até
## 3 mm), ou o centro dele cai neles. No painel do ELF atrás da cabine do Hammerhead a cópia de dentro
## desses ficava no plano da pintura de fora, com o forro cinza, e piscava
## (nov/2026). Devolve {Vector2i(superfície, índice do 1º vértice): 1}; e 2
## quando o triângulo não é coberto mas divide uma aresta com um do outro
## lado no mesmo plano: o painel é de 2 lados no jogo (o ELF aparece dos 2
## lados) e a cópia leva a pintura em vez do forro
static func _com_costas(arrs: Array) -> Dictionary:
	const CEL := 0.25
	var tris: Array = []              # [s, t, a, b, c, normal]
	var grade := {}
	for s in arrs.size():
		var a: Array = arrs[s]
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix := PackedInt32Array(range(vs.size()))
		if a[Mesh.ARRAY_INDEX] != null:
			ix = a[Mesh.ARRAY_INDEX]
		for t in range(0, ix.size(), 3):
			var p0 := vs[ix[t]]
			var p1 := vs[ix[t + 1]]
			var p2 := vs[ix[t + 2]]
			var n := (p1 - p0).cross(p2 - p0)
			if n.length_squared() < 1e-14:
				continue
			var k := tris.size()
			tris.append([s, t, p0, p1, p2, n.normalized()])
			var lo := Vector3i((p0.min(p1).min(p2) / CEL).floor())
			var hi := Vector3i((p0.max(p1).max(p2) / CEL).floor())
			if (hi - lo).length_squared() > 64:
				continue                  # placa enorme: não é desses painéis
			for x in range(lo.x, hi.x + 1):
				for y in range(lo.y, hi.y + 1):
					for z in range(lo.z, hi.z + 1):
						var c := Vector3i(x, y, z)
						if not grade.has(c):
							grade[c] = []
						grade[c].append(k)
	var out := {}
	for tr in tris:
		var g: Vector3 = (tr[2] + tr[3] + tr[4]) / 3.0
		var n: Vector3 = tr[5]
		for k in grade.get(Vector3i((g / CEL).floor()), []):
			var u: Array = tris[k]
			var nu: Vector3 = u[5]
			if nu.dot(n) > -0.99 or absf((g - u[2]).dot(nu)) > 0.003:
				continue
			var bc := Geometry3D.get_triangle_barycentric_coords(g, u[2], u[3], u[4])
			var gu: Vector3 = (u[2] + u[3] + u[4]) / 3.0
			var bu := Geometry3D.get_triangle_barycentric_coords(gu, tr[2], tr[3], tr[4])
			if (bc.x > 0.0 and bc.y > 0.0 and bc.z > 0.0) or (bu.x > 0.0 and bu.y > 0.0 and bu.z > 0.0):
				out[Vector2i(tr[0], tr[1])] = 1
				break
			var comum := 0
			for p in [tr[2], tr[3], tr[4]]:
				for q in [u[2], u[3], u[4]]:
					if (p as Vector3).distance_squared_to(q) < 1e-6:
						comum += 1
			if comum >= 2:
				out[Vector2i(tr[0], tr[1])] = 2
	return out


func flip_model() -> void:
	model_root.rotation.y = PI - model_root.rotation.y
