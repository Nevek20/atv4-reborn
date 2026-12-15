extends Node3D
## Farol aceso (melhoria nossa, car.gd FAROL; H no jogo liga e desliga), com a
## mesma cara da lanterna de freio (luzes.gd: lente acesa nos pixels claros +
## brilho suave virado pra câmera; escolha do Matheus, que achou o halo do
## jogo com raios mais feio). O jogo tem um farol pronto e não usa: o
## VehicleHaloMap.xml liga os pontos HEAD_LIGHT* ao halo "ReverseLight" com o
## comportamento Night, mas nenhum carro do jogo tem ponto HEAD_LIGHT
## (docs/engenharia_reversa.md, Halos).
##
## As lâmpadas saem das faces com textura de farol do modelo (LAMPADAS),
## agrupadas pelos vértices e viradas pra frente pela normal do jogo (a ordem
## dos vértices vem virada do pingu2obj): Hurricane (2) e Storm (2 faróis + 4
## milhas no para-choque). No Mosquito a light_64 é a lanterna de trás; os
## outros não têm farol no modelo. Trucks: Shockwave, Jericho, Goliath e
## Chimera (2 cada), Lazarus nos 2 redondos do para-choque; no Shinto e no Punisher a light_64 é luz de teto virada
## pra trás e a cadilac_light do Fireball é lanterna.
## Para-choque e barra de luz do teto comprados (carro_modelo
## _load_acessorios): as light_64 deles acendem junto (pedido do Matheus),
## procuradas na malha de cada um do mesmo jeito. O para-choque 3 e a barra 3
## não têm light_64: as lentes são um pedaço do atlas chassis_comp03
## (LAMPADAS_ATLAS, só nos acessórios: as carrocerias também usam esse atlas
## e o farol delas não muda). A barra fica no teto, atrás da roda da frente:
## o z_min (Goliath) só vale na carroceria.

const Luzes := preload("res://carro/visual/luzes.gd")
# nome da textura (minúsculo) das lentes. Trucks: a desert_jeep_style_light
# (Shockwave) é um atlas de farol + lanterna e a trophy_truck_light (Goliath)
# de farol + relógio, a preRunnerTruck_light (Lazarus) de farol + lanterna;
# o lado vem da normal (lanterna e relógio olham pra trás)
const LAMPADAS := ["light_64", "headlight", "desert_jeep_style_light", "trophy_truck_light",
	"prerunnertruck_light"]
# lâmpada desenhada num atlas: textura -> retângulo da lente na UV (v de cima
# pra baixo, como no Godot). chassis_comp03: o farol com refletor (u 0.45-0.69,
# v 0-0.30); o vidro amassado do lado não é usado em lente nenhuma
const LAMPADAS_ATLAS := {"chassis_comp03": Rect2(0.44, 0.0, 0.26, 0.31)}
# ATV (NOSSO, car._tem("farol_atv"), pedido do Matheus): 5 ATVs têm farol
# desenhado na carenagem (peça Body/Fairing), sem textura própria: material
# do lote (nome no .mtl) -> retângulo da lente na UV (v de cima pra baixo).
# Nomad, Misfit e Hawk: o disco claro do atlas GEN_Components (u 0.70-0.80,
# v 0.38-0.48; 2, 1 e 2 lentes); Ikon: 2 lentes pequenas em outro pedaço
# do mesmo atlas; Wildcat: os 2 discos da placa de metal pintada na pintura
# (x 17-34, y 292-309 de 512). Achados com o print_tela PICK
const LAMPADAS_ATV := {
	"ATV_01": {"GEN_Components": Rect2(0.69, 0.37, 0.12, 0.12)},
	"ATV_02": {"GEN_Components": Rect2(0.69, 0.37, 0.12, 0.12)},
	"ATV_04": {"GEN_Components": Rect2(0.69, 0.37, 0.12, 0.12)},
	"ATV_05": {"GEN_Components": Rect2(0.62, 0.22, 0.07, 0.06)},
	"ATV_08": {"_white": Rect2(0.029, 0.564, 0.041, 0.043)},
}
# trucks sem textura de farol (NOSSO, o Matheus pediu dez/2026): a lente num
# pedaço de atlas (chave -> material, pelo nome do lote, do material ou da
# textura -> retângulo(s) da lente na UV, v de cima pra baixo; achados com o
# tests/medir/mapa_lente.gd FRENTE=1 TEX=1). O Herbst TT tem os faróis desenhados
# na pintura em triângulos grandes (nenhuma face cabe na lente): vai pelo
# luzes.gd, tipo "farol", com os pontos HEAD_LIGHT nossos
const LAMPADAS_CARRO := {
	# Buccaneer: o farol quadrado cromado no canto de baixo do atlas de detalhes
	"TRUCK_01": {"willys_jeep_style_details01": Rect2(0.54, 0.60, 0.47, 0.46)},
	# Hammerhead: o farol com refletor no começo da chassis_tri02
	"TRUCK_09": {"chassis_tri02": Rect2(0.0, 0.0, 0.15, 0.48)},
}
const FRENTE_MIN := 0.5      # lente conta como farol com a normal média nesse cone pra frente
const JUNTA := 0.002         # m: vértices mais perto que isso ligam as faces (mesma lâmpada)
const HALO_COR := Color(1.0, 0.95, 0.85)
const MIOLO := Color(0.35, 0.33, 0.30)
const MODO := 1              # máscara branca do luzes.gd (a da luz de ré)

static var ligado := true    # H no jogo (main.gd); vale pra todos os carros

var car = null
var lampadas := []           # [{c, n, tam, faces}] no frame do jogo (c), faces na malha delas
var faces := 0
var halos := 0
var aceso := 0.0
var _mats := []
var _nos := []                  # lente e brilhos (escondidos apagados, como no luzes.gd)


## acha as lâmpadas na carroceria e no para-choque comprado e monta a lente
## acesa e o brilho de cada uma. false = carro sem farol
func montar(c) -> bool:
	car = c
	var z_min := -INF
	if car.points.has("WHEEL_FRONT_LEFT"):
		z_min = car.points["WHEEL_FRONT_LEFT"].z
	for mi in [car.body_mi, car.parachoque_mi, car.luzes_mi]:
		if mi != null and mi.mesh is ArrayMesh:
			# frame da malha -> frame do jogo (acessório no ponto BUMPER/LIGHTRIG)
			var reg: Dictionary = LAMPADAS_CARRO.get(car.chave(), {}) if mi == car.body_mi else {}
			_montar_malha(mi, mi.position - car.model_offset, z_min if mi == car.body_mi else -INF, reg)
	var fairing: MeshInstance3D = car.pecas_corpo.get("Fairing")
	if fairing and fairing.mesh is ArrayMesh and LAMPADAS_ATV.has(car.vehicle_id) and car._tem("farol_atv"):
		_montar_malha(fairing, fairing.position - car.model_offset, -INF, LAMPADAS_ATV[car.vehicle_id])
	lampadas.sort_custom(func(x, y): return x.c.x < y.c.x)
	return not lampadas.is_empty()


func _montar_malha(mi: MeshInstance3D, desloc: Vector3, z_min: float, regioes := {}) -> void:
	var achadas := achar_lampadas(mi, z_min - desloc.z, mi != car.body_mi, regioes)
	if achadas.is_empty():
		return
	var sh := Shader.new()
	sh.code = Luzes.SHADER % Luzes.GLSL_MASCARA
	var sh_halo := Shader.new()
	sh_halo.code = Luzes.SHADER_HALO
	# lente: as faces das lâmpadas por superfície, com o shader da lanterna
	var por_sup := {}
	for l in achadas:
		for f in l.faces:
			if not por_sup.has(f[0]):
				por_sup[f[0]] = PackedInt32Array()
			por_sup[f[0]].append_array(PackedInt32Array([f[1], f[2], f[3]]))
	var mesh: ArrayMesh = mi.mesh
	var malha := ArrayMesh.new()
	for s in por_sup:
		var arr: Array = mesh.surface_get_arrays(s).duplicate()
		arr[Mesh.ARRAY_INDEX] = por_sup[s]
		arr[Mesh.ARRAY_TANGENT] = null
		malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var m := mi.get_active_material(s) as StandardMaterial3D
		var mat := ShaderMaterial.new()
		mat.shader = sh
		# desenhado na pintura: a lente pela pintura de fábrica (luzes.gd)
		var tex: Texture2D = Luzes.pintura_fabrica(car, m.albedo_texture) if m.resource_name.ends_with("_white") else m.albedo_texture
		mat.set_shader_parameter("tex", tex)
		mat.set_shader_parameter("tem_tex", tex != null)
		mat.set_shader_parameter("ganho", Luzes.GANHO)
		mat.set_shader_parameter("afasta", Luzes.AFASTA)
		mat.set_shader_parameter("cor_k", car.cor_k())
		mat.set_shader_parameter("modo", MODO)
		mat.set_shader_parameter("miolo", Vector3(MIOLO.r, MIOLO.g, MIOLO.b))
		malha.surface_set_material(malha.get_surface_count() - 1, mat)
		_mats.append(mat)
		faces += por_sup[s].size() / 3
	var lente := MeshInstance3D.new()
	lente.name = "Lente_farol"
	lente.mesh = malha
	lente.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(lente)
	lente.visible = false
	_nos.append(lente)
	# brilho: um por lâmpada, no centro, do tamanho dela (os limites do freio)
	for l in achadas:
		var q := QuadMesh.new()
		var mat := ShaderMaterial.new()
		mat.shader = sh_halo
		mat.set_shader_parameter("tam", clampf(1.6 * l.tam, Luzes.HALO_TAM.x, Luzes.HALO_TAM.y))
		mat.set_shader_parameter("frente", l.n)
		mat.set_shader_parameter("cor", Vector3(HALO_COR.r, HALO_COR.g, HALO_COR.b))
		mat.set_shader_parameter("forca", Luzes.HALO_FORCA)
		q.material = mat
		var h := MeshInstance3D.new()
		h.name = "Halo_farol"
		h.mesh = q
		h.position = l.c + l.n * 0.02
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.extra_cull_margin = 1.0
		mi.add_child(h, true)
		h.visible = false
		_nos.append(h)
		_mats.append(mat)
		halos += 1
	for l in achadas:
		l.c += desloc
		lampadas.append(l)


## liga e desliga como a lâmpada do freio (Luzes.ACENDE / APAGA)
static var _TEM_FAROL := OS.has_environment("FAROL")     # print_tela: 1 aceso, 0 apagado
static var _FAROL_LIGADO := OS.get_environment("FAROL") == "1"
var _aplicado = null            # último aceso mandado pro shader


## 1 aceso, 0 apagado: o H (ligado) ou o FAROL do print_tela (luzes.gd usa
## também, no farol desenhado na pintura)
static func alvo() -> float:
	if _TEM_FAROL:
		return 1.0 if _FAROL_LIGADO else 0.0
	return 1.0 if ligado else 0.0


func atualizar(delta: float) -> void:
	var alvo := alvo()
	aceso = move_toward(aceso, alvo, delta / (Luzes.ACENDE if alvo > aceso else Luzes.APAGA))
	# CPU: só manda pro shader quando muda
	if _aplicado == null or aceso != _aplicado:
		for m in _mats:
			m.set_shader_parameter("aceso", aceso)
		for n in _nos:
			n.visible = aceso > 0.0      # apagado soma zero (luzes.gd _anda)
		_aplicado = aceso


## faces com textura de farol, agrupadas pelas que se tocam (cada grupo é uma
## lâmpada); fica o grupo virado pra frente e na frente da roda dianteira
## (z_min: no Goliath um pedaço da trophy_truck_light acende dentro da cabine).
## Centro e normal pela área, tam = maior lado da caixa. faces = [superfície, i0, i1, i2]
## atlas: também as faces com a UV dentro da lente de LAMPADAS_ATLAS (para-choque)
## regioes: SÓ as faces dos materiais do lote (nome no .mtl contém a chave)
## com a UV dentro do retângulo (ATV, LAMPADAS_ATV)
static func achar_lampadas(mi: MeshInstance3D, z_min := -INF, atlas := false, regioes := {}) -> Array:
	var tris := []                 # [v0, v1, v2, normal da face, superfície, i0, i1, i2]
	var mesh: ArrayMesh = mi.mesh
	for s in mesh.get_surface_count():
		var m := mi.get_active_material(s) as StandardMaterial3D
		if m == null or m.albedo_texture == null or m.albedo_color.a <= 0.0:
			continue
		var nome := m.albedo_texture.resource_path.get_file().to_lower()
		var lente := Rect2()
		var lentes: Array = []          # retângulos da lente na UV (regioes: um ou mais)
		if not regioes.is_empty():
			var lote := mesh.surface_get_material(s)
			# o nome do lote (.mtl), o do material ou o da textura
			var nl := (lote.resource_name.to_lower() if lote else "") + "|" + String(m.resource_name).to_lower() + "|" + nome
			for k: String in regioes:
				if nl.contains(k.to_lower()):
					lentes = regioes[k] if regioes[k] is Array else [regioes[k]]
			if lentes.is_empty():
				continue
		elif not LAMPADAS.any(func(x): return nome.contains(x)):
			if not atlas:
				continue
			for k in LAMPADAS_ATLAS:
				if nome.contains(k.to_lower()):
					lente = LAMPADAS_ATLAS[k]
			if not lente.has_area():
				continue
		var a := mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nrs = a[Mesh.ARRAY_NORMAL]
		var uvs = a[Mesh.ARRAY_TEX_UV]
		var ix := PackedInt32Array(range(vs.size()))
		if a[Mesh.ARRAY_INDEX] != null:
			ix = a[Mesh.ARRAY_INDEX]
		if lente.has_area():
			lentes = [lente]
		for t in range(0, ix.size(), 3):
			if not lentes.is_empty() and (uvs == null or not _na_lente(lentes, uvs[ix[t]], uvs[ix[t + 1]], uvs[ix[t + 2]])):
				continue
			var v0 := vs[ix[t]]
			var v1 := vs[ix[t + 1]]
			var v2 := vs[ix[t + 2]]
			# área pela face, lado pela normal do jogo (a ordem dos vértices não diz)
			var n := (v1 - v0).cross(v2 - v0)
			if nrs != null and n.dot(nrs[ix[t]] + nrs[ix[t + 1]] + nrs[ix[t + 2]]) < 0.0:
				n = -n
			tris.append([v0, v1, v2, n, s, ix[t], ix[t + 1], ix[t + 2]])
	# grupos: faces que dividem um vértice (a menos de JUNTA)
	var grupo := range(tris.size())
	var donos := {}
	for i in tris.size():
		for k in 3:
			var chave: Vector3i = Vector3i((tris[i][k] / JUNTA).round())
			if donos.has(chave):
				_une(grupo, i, donos[chave])
			else:
				donos[chave] = i
	var soma := {}
	for i in tris.size():
		var g: int = _raiz(grupo, i)
		var t: Array = tris[i]
		var area: float = t[3].length() * 0.5
		if not soma.has(g):
			soma[g] = {"c": Vector3.ZERO, "n": Vector3.ZERO, "a": 0.0, "lo": Vector3.INF,
				"hi": -Vector3.INF, "faces": []}
		var s: Dictionary = soma[g]
		s.c += (t[0] + t[1] + t[2]) / 3.0 * area
		s.n += t[3]
		s.a += area
		s.faces.append([t[4], t[5], t[6], t[7]])
		for k in 3:
			s.lo = s.lo.min(t[k])
			s.hi = s.hi.max(t[k])
	var out := []
	for g in soma:
		var s: Dictionary = soma[g]
		if s.a <= 0.0 or s.n.length() <= 0.0:
			continue
		var n: Vector3 = s.n.normalized()
		if n.z < FRENTE_MIN or s.c.z / s.a < z_min:
			continue
		var ext: Vector3 = s.hi - s.lo
		out.append({"c": s.c / s.a, "n": n, "tam": maxf(ext.x, maxf(ext.y, ext.z)), "faces": s.faces})
	out.sort_custom(func(x, y): return x.c.x < y.c.x)
	return out


## os 3 UV da face dentro de um dos retângulos da lente
static func _na_lente(lentes: Array, a: Vector2, b: Vector2, c: Vector2) -> bool:
	for r: Rect2 in lentes:
		if r.has_point(a) and r.has_point(b) and r.has_point(c):
			return true
	return false


static func _raiz(g: Array, i: int) -> int:
	while g[i] != i:
		g[i] = g[g[i]]
		i = g[i]
	return i


static func _une(g: Array, a: int, b: int) -> void:
	g[_raiz(g, a)] = _raiz(g, b)
