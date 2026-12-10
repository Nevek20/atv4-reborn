extends "res://carro/camadas/carro_rodas_visual.gd"
## Cabine: piloto (montagem, paredes, banco, pintura), volante e coluna, e o
## olho da primeira pessoa.
## Camadas do car.gd, de baixo pra cima (uma só chama as de baixo): carro_base,
## carro_materiais, carro_rodas_visual, carro_cabine, carro_modelo,
## carro_efeitos, carro_motor, carro_pneus, carro_rodas, carro_atv,
## carro_dados, car.gd.



## piloto (piloto.gd): o osso ROOT da animação fica em cima do ponto ARSE
## (rider+0x2f0; no Renegade origem = ARSE - (0, 1.1315, 0.3032)), sem girar
## com a matriz do ponto
func _load_piloto() -> void:
	if not points.has("ARSE") or not _tem("piloto"):
		return
	if vehicle_id.begins_with("BIKE"):
		return                  # moto: o Bike_Riding ainda não entrou (sem o sentado do buggy)
	piloto = preload("res://carro/piloto/piloto.gd").new()
	# piloto feminino (tools/piloto.py: FEMALE_HIGH + rabo de cavalo, o mesmo
	# esqueleto); sem o piloto_f.json fica o masculino
	var arquivo := "piloto.json"
	if String(piloto_escolhas.get("sexo", "m")) == "f" and FileAccess.file_exists(PILOTO_DIR.path_join("piloto_f.json")):
		arquivo = "piloto_f.json"
	piloto_sexo = "f" if arquivo == "piloto_f.json" else "m"
	if not piloto.carregar(PILOTO_DIR, MODEL_CULL, arquivo):
		piloto.free()
		piloto = null
		return
	# ATV (Driver="ATV"): as poses do ATV_Riding; sem o piloto_atv.json
	# (tools/piloto.py antigo) fica sem piloto, não o sentado do buggy
	var eh_atv := vehicle_id.begins_with("ATV")
	if eh_atv and not piloto.carregar_atv(PILOTO_DIR):
		piloto.free()
		piloto = null
		return
	if eh_atv:
		manobra_anim = preload("res://carro/piloto/manobra_anima.gd").new()
	piloto.name = "Piloto"
	piloto.position = model_offset + banco() - piloto.root_pos
	model_root.add_child(piloto)
	if eh_atv:
		_osso_cabeca = piloto.skel.find_bone("head")
		if _osso_cabeca >= 0:
			_cabeca_repouso = _cabeca_modelo()
	if not piloto_escolhas.is_empty():
		pintar_piloto(piloto_escolhas)
	if eh_atv:
		return
	piloto.paredes = _paredes_do_piloto()
	if BRACO_ABERTO.has(chave()) and OS.get_environment("COT_MIN") == "" and OS.get_environment("PAREDE") == "":
		piloto.cotovelo_min = BRACO_ABERTO[chave()].x
		piloto.parede_folga = BRACO_ABERTO[chave()].y
	if MAOS_NO_VOLANTE and VOLANTE_GIRA and _tem("maos") and _tem("volante_gira") and sw_pivot:
		var vol: Dictionary = pecas.get("volante", {})
		# aro no frame do esqueleto (o piloto não gira em relação ao modelo)
		piloto.prender_no_volante(sw_centro() - (banco() - piloto.root_pos), SW_AXIS, vol.get("raio", 0.19))


## onde fica a carroceria dos lados do piloto, pros cotovelos não varar a
## porta (Fireball: 6.4 cm pra dentro dela; piloto.gd PAREDE_FOLGA). Grade em
## (altura, frente) em volta do banco; em cada ponto um raio sai do meio do
## banco pros 2 lados e guarda onde bate na carroceria (ignora o que fica a
## menos de PAREDE_INICIO do meio: banco e o próprio piloto). Frame do
## esqueleto do piloto. Os triângulos vão numa grade (altura, frente) pra cada
## raio testar só os dele (~5 ms)
const PAREDE_INICIO := 0.18
func _paredes_do_piloto() -> Dictionary:
	if body_mi == null or not (body_mi.mesh is ArrayMesh):
		return {}
	var b := banco()
	var desl: Vector3 = b - piloto.root_pos      # esqueleto -> frame da carroceria
	var y0 := b.y + 0.05
	var z0 := b.z - 0.35
	var passo := Vector2(0.06, 0.06)
	var n := Vector2i(13, 18)                   # 0.05..0.77 acima e -0.35..+0.67 do banco
	var tris: Array = []
	var cel := {}
	var m: ArrayMesh = body_mi.mesh
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix := PackedInt32Array(range(vs.size()))
		if a[Mesh.ARRAY_INDEX] != null:
			ix = a[Mesh.ARRAY_INDEX]
		for t in range(0, ix.size(), 3):
			var p0 := vs[ix[t]]
			var p1 := vs[ix[t + 1]]
			var p2 := vs[ix[t + 2]]
			var lo := p0.min(p1).min(p2)
			var hi := p0.max(p1).max(p2)
			if hi.x < b.x - 1.2 or lo.x > b.x + 1.2:
				continue
			var i0 := floori((lo.y - y0) / passo.x)
			var i1 := floori((hi.y - y0) / passo.x)
			var j0 := floori((lo.z - z0) / passo.y)
			var j1 := floori((hi.z - z0) / passo.y)
			if i1 < 0 or j1 < 0 or i0 >= n.x or j0 >= n.y:
				continue
			var k := tris.size()
			tris.append([p0, p1, p2])
			for i in range(maxi(i0, 0), mini(i1, n.x - 1) + 1):
				for j in range(maxi(j0, 0), mini(j1, n.y - 1) + 1):
					var c := Vector2i(i, j)
					if not cel.has(c):
						cel[c] = []
					cel[c].append(k)
	var dist := {1: PackedFloat32Array(), -1: PackedFloat32Array()}
	for lado in [1, -1]:
		var d: PackedFloat32Array = dist[lado]
		d.resize(n.x * n.y)
		for i in n.x:
			for j in n.y:
				var o := Vector3(b.x, y0 + (i + 0.5) * passo.x, z0 + (j + 0.5) * passo.y)
				var dir := Vector3(lado, 0.0, 0.0)
				var melhor := 2.0
				for k in cel.get(Vector2i(i, j), []):
					var tr: Array = tris[k]
					var r = Geometry3D.ray_intersects_triangle(o, dir, tr[0], tr[1], tr[2])
					if r != null:
						var dd: float = ((r as Vector3) - o).x * lado
						if dd > PAREDE_INICIO and dd < melhor:
							melhor = dd
				d[i * n.y + j] = melhor
	# no frame do esqueleto: x do meio do banco, y0/z0 deslocados
	return {"x": b.x - desl.x, "y0": y0 - desl.y, "z0": z0 - desl.z, "passo": passo, "n": n, "dist": dist}


## centro do aro do volante que aparece (o do jogo, ou o gerado avançado)
func sw_centro() -> Vector3:
	return SW_CENTER + SW_AXIS.normalized() * (avanco_volante() + sw_avanco)


## 0x186670 (piloto do ATV): o estado que o grafo usa, cada um com a taxa
## do jogo (nos sinais do jogo). 0x2040b8: de ré (câmbio na ré a menos de
## 1 mph pra frente) o piloto não inclina e a velocidade conta 0
func _estado_piloto_atv(dt: float) -> void:
	if dt <= 0.0:
		return
	var e := piloto_atv
	var b := global_transform.basis
	var re := gear == -1 and linear_velocity.dot(b.z) <= MPH_G
	e.d = clampf(e.d + minf(10.0, 1.0 / dt) * (-direcao_vis() - e.d) * dt, -1.0, 1.0)
	e.r = clampf(e.r + (-b.x.y - e.r) * 30.0 * minf(dt, 0.02), -1.0, 1.0)
	e.i = clampf(e.i + ((0.0 if re else lean) - e.i) * dt * 14.0, -1.0, 1.0)
	var alvo_ar := minf(1.0, air_time * 3.3333333)     # tempo sem roda (0x4e4) x 3.33
	e.ar = clampf(e.ar + (alvo_ar - e.ar) * dt * (5.0 if e.ar < alvo_ar else 11.0), 0.0, 1.0)
	var alvo_v := 0.0 if re else minf(1.0, linear_velocity.length() / 30.0)
	e.vel = clampf(e.vel + (alvo_v - e.vel) * dt * 15.0, 0.0, 1.0)


## 0x1a1650: as mãos vão no HAND_RIGHT (e no espelho dele) girado em volta
## do HANDLEBAR pelo eixo do guidão x direção do piloto x esterço máximo
## (corpo+0x3bc; aqui o mesmo ângulo do guidão desenhado). Frame do esqueleto.
## No jogo o guidão desenhado gira pela direção crua (P+0x44 = corpo+0x3c0,
## 0x21df88 / 0x21def8) e as mãos pela do piloto, que vai atrás a 10/s: a mão
## fica pra trás. "maos_guidao" (NOSSO, o Matheus pediu) põe as mãos no
## ângulo do guidão desenhado (o braço continua na animação do jogo)
func _alvos_maos_atv() -> Array:
	if not points.has("HANDLEBAR") or not points.has("HAND_RIGHT"):
		return []
	var piv: Vector3 = points.HANDLEBAR
	var eixo: Vector3 = (points_rot.get("HANDLEBAR", Basis()) as Basis).y.normalized()
	var d: float = -direcao_vis() if _tem("maos_guidao") else piloto_atv.d
	var giro := Basis(eixo, d * P.vis_steer)
	var dd: Vector3 = points.HAND_RIGHT - piv
	var origem: Vector3 = banco() - piloto.root_pos  # esqueleto -> frame do jogo
	var dir: Vector3 = piv + giro * dd - origem
	var esq: Vector3 = piv + giro * Vector3(-dd.x, dd.y, dd.z) - origem
	return [dir, esq]


## onde o piloto senta (frame do jogo): o ponto ARSE + BANCO_NOSSO
func banco() -> Vector3:
	var b: Vector3 = BANCO_NOSSO.get(chave(), Vector3.ZERO)
	if OS.has_environment("BANCO"):
		var p := OS.get_environment("BANCO").split(",")
		b = Vector3(float(p[0]), float(p[1]), float(p[2]))
	return points.get("ARSE", Vector3.ZERO) + b


## quanto o volante vem pro piloto (AVANCO_VOLANTE), além do da coluna
func avanco_volante() -> float:
	if OS.has_environment("AVANCO"):
		return float(OS.get_environment("AVANCO"))
	return AVANCO_VOLANTE.get(chave(), 0.0)


## a pintura deste carro dá pra trocar (camadas do gerar_pintura e malha com "white")
## oficina (aba Piloto): roupa, capacete, óculos, luva, bota e cores do piloto
## na hora. false = sem as camadas (rodar o tools/piloto.py)
func pintar_piloto(esc: Dictionary) -> bool:
	if piloto == null:
		return false
	if _piloto_pintura == null:
		_piloto_pintura = preload("res://carro/piloto/piloto_pintura.gd").carregar()
	if _piloto_pintura == null:
		return false
	var num_antes := String(piloto_escolhas.get("numero", "00"))
	piloto_escolhas = esc.duplicate(true)
	# o número do perfil também vai no carro (quadros do número): repinta
	if String(esc.get("numero", "00")) != num_antes and tem_camadas():
		pintar(cores_pintura)
	# trocou o sexo: outro modelo (o mesmo esqueleto), monta o piloto de novo
	var sexo := String(_piloto_pintura.completo(esc).sexo)
	if sexo != piloto_sexo and (sexo == "m" or FileAccess.file_exists(PILOTO_DIR.path_join("piloto_f.json"))):
		var overlay: Material = piloto.malha.material_overlay if piloto.malha else null
		piloto.queue_free()
		piloto = null
		_load_piloto()          # já pinta (piloto_escolhas) e prende no volante
		if piloto and piloto.malha and overlay:
			piloto.malha.material_overlay = overlay      # sujeira do piloto
			if piloto.rabo:
				piloto.rabo.malha.material_overlay = overlay
		return piloto != null
	piloto.pintar(ImageTexture.create_from_image(_piloto_pintura.montar(esc)))
	return true


func _load_steering_wheel() -> void:
	var path := model_path.get_basename() + "_volante.obj"
	var nosso := VOLANTE_NOSSO and _tem("volante_nosso")
	if not ResourceLoader.exists(path) and not (nosso and VOLANTE_SEM_MODELO.has(chave())):
		return
	var vol: Dictionary = pecas.get("volante", {})
	if vol.has("centro"):
		SW_CENTER = Vector3(vol.centro[0], vol.centro[1], vol.centro[2])
		SW_AXIS = Vector3(vol.eixo[0], vol.eixo[1], vol.eixo[2])
	if nosso:
		var ve := OS.get_environment("VOL_EIXO").split(",")
		if ve.size() == 3:
			SW_AXIS = Vector3(float(ve[0]), float(ve[1]), float(ve[2])).normalized()
		elif VOLANTE_EIXO.has(chave()):
			SW_AXIS = (VOLANTE_EIXO[chave()] as Vector3).normalized()
	sw_pivot = Node3D.new()
	sw_pivot.position = model_offset + SW_CENTER
	model_root.add_child(sw_pivot)
	var mi := MeshInstance3D.new()
	if nosso:
		sw_pivot.add_child(mi)
		sw_malha = mi
		sw_ponta_coluna = _ponta_coluna()
		_montar_volante(volante_estilo if volante_estilo != "" else Volantes.do_carro(chave()))
		return
	var mesh := load(path) as Mesh
	if mesh == null:
		return
	mi.mesh = mesh
	mi.position = -SW_CENTER
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i)
		var m2: StandardMaterial3D = m.duplicate() if m is StandardMaterial3D else StandardMaterial3D.new()
		material_do_jogo(m2)
		mi.set_surface_override_material(i, m2)
	sw_pivot.add_child(mi)


## monta o volante gerado. O centro dele é recuado pro painel (dish) e a
## coluna de direção do jogo, feita pro volante chato, termina quase no plano
## do aro: o volante avança pro piloto até a coluna acabar atrás do miolo
## (Kraken 5.5 cm, Viper 3.5, Trident 2.5, Storm 2.9; Renegade e Bulldog 0)
func _montar_volante(nome: String) -> void:
	volante_estilo = nome
	sw_malha.mesh = Volantes.montar(pecas.get("volante", {}).get("raio", 0.19), SW_AXIS, nome)
	sw_avanco = maxf(0.0, sw_ponta_coluna - avanco_volante() + 0.004 + Volantes.fundo(nome))
	sw_pivot.position = model_offset + sw_centro()
	_montar_coluna(nome)
	if piloto and piloto.no_volante():
		piloto.prender_no_volante(sw_centro() - (banco() - piloto.root_pos), SW_AXIS,
			pecas.get("volante", {}).get("raio", 0.19))


## coluna de direção nossa, quando a do modelo não encosta no volante: o volante
## trazido pro piloto (AVANCO_VOLANTE) ou sem volante no modelo
## (VOLANTE_SEM_MODELO). Vai do miolo pra trás no eixo até a ponta da coluna
## do modelo ou, sem ela, até a carroceria (raio no eixo; até COLUNA_MAX)
func _montar_coluna(nome: String) -> void:
	if sw_coluna:
		sw_coluna.queue_free()
		sw_coluna = null
	var ate := -INF                # onde a coluna acaba, no eixo a partir do SW_CENTER (- = pro painel)
	if VOLANTE_SEM_MODELO.has(chave()):
		ate = -_painel_no_eixo()
	elif avanco_volante() > 0.0 and sw_ponta_coluna > -INF:
		ate = sw_ponta_coluna - 0.02
	if ate == -INF:
		return
	var n := SW_AXIS.normalized()
	var ini := avanco_volante() + sw_avanco - Volantes.fundo(nome)    # atrás do miolo
	var comp := ini - ate
	if comp <= 0.01:
		return
	var cil := CylinderMesh.new()
	cil.top_radius = COLUNA_RAIO
	cil.bottom_radius = COLUNA_RAIO
	cil.height = comp
	cil.radial_segments = 16
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.07, 0.07, 0.075)
	m.metallic = 0.6
	m.roughness = 0.45
	cil.material = m
	sw_coluna = MeshInstance3D.new()
	sw_coluna.name = "ColunaNossa"
	sw_coluna.mesh = cil
	var y := n
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	sw_coluna.transform = Transform3D(Basis(x, y, x.cross(y)), model_offset + SW_CENTER + n * (ate + comp * 0.5))
	model_root.add_child(sw_coluna)


## distância do centro do aro até a carroceria, andando pra trás no eixo
## (o painel); COLUNA_MAX se não bater em nada
func _painel_no_eixo() -> float:
	var m := load(model_path) as Mesh
	if m == null:
		return COLUNA_MAX
	var o := SW_CENTER
	var d := -SW_AXIS.normalized()
	var melhor := COLUNA_MAX
	for si in m.get_surface_count():
		var a := m.surface_get_arrays(si)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix := PackedInt32Array(range(vs.size()))
		if a[Mesh.ARRAY_INDEX] != null:
			ix = a[Mesh.ARRAY_INDEX]
		for t in range(0, ix.size(), 3):
			var hit = Geometry3D.ray_intersects_triangle(o, d, vs[ix[t]], vs[ix[t + 1]], vs[ix[t + 2]])
			if hit == null:
				hit = Geometry3D.ray_intersects_triangle(o, d, vs[ix[t]], vs[ix[t + 2]], vs[ix[t + 1]])
			if hit != null:
				melhor = minf(melhor, o.distance_to(hit))
	return melhor


## ponta da coluna de direção na carroceria: o vértice mais pro lado do piloto
## perto do eixo do volante (até 6 cm dele e 8 cm atrás do aro). -INF = sem coluna
func _ponta_coluna() -> float:
	var m := load(model_path) as Mesh
	var ponta := -INF
	if m == null:
		return ponta
	var n := SW_AXIS.normalized()
	for si in m.get_surface_count():
		var vs: PackedVector3Array = m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
		for v in vs:
			var d := v - SW_CENTER
			var t := d.dot(n)
			if t > -0.08 and t < 0.1 and (d - n * t).length() < 0.06:
				ponta = maxf(ponta, t)
	return ponta


## troca o volante gerado (nome = "" passa pro próximo estilo); devolve o nome
func trocar_volante(nome := "") -> String:
	if sw_malha == null:
		return ""
	if nome == "":
		var lista := Volantes.nomes()
		nome = lista[(lista.find(volante_estilo) + 1) % lista.size()]
	_montar_volante(nome)
	return nome


func driver_eye() -> Vector3:
	var mr := model_root.get_global_transform_interpolated()
	if _osso_cabeca >= 0 and piloto and piloto.atv:
		# ATV (NOSSO): o olho anda com a cabeça do piloto (inclinou pra frente,
		# a câmera vai junto), só uma parte: inclinado todo a cabeça anda
		# 0.53 m pra frente e passa do guidão; parado fica no lugar calibrado
		return mr * (model_offset + DRIVER_EYE + (_cabeca_modelo() - _cabeca_repouso) * OLHO_SEGUE_CABECA)
	return mr * (model_offset + DRIVER_EYE)


var _osso_cabeca := -1
var _cabeca_repouso := Vector3.ZERO   # cabeça do piloto do ATV parado (frame do model_root)


func _cabeca_modelo() -> Vector3:
	var sk: Skeleton3D = piloto.skel
	return piloto.transform * (sk.transform * sk.get_bone_global_pose(_osso_cabeca).origin)


## posição do olho no frame do modelo (chame de novo se mudar FP_*)
func update_eye() -> void:
	var vol: Dictionary = pecas.get("volante", {})
	if FP_VOLANTE and vol.has("centro"):
		var c := Vector3(vol.centro[0], vol.centro[1], vol.centro[2])
		var e := Vector3(vol.eixo[0], vol.eixo[1], vol.eixo[2]).normalized() if vol.has("eixo") else Vector3.ZERO
		DRIVER_EYE = c + e * avanco_volante() + Vector3(0.0, FP_UP, -FP_BACK)
	elif vehicle_id.begins_with("ATV") and points.has("HAND_RIGHT") and points.has("HAND_LEFT"):
		# ATV: pelo meio das manoplas (o olho do piloto fica quase em cima do
		# guidão, inclinado pra frente; de lá o guidão nem aparece)
		var c: Vector3 = (points.HAND_RIGHT + points.HAND_LEFT) * 0.5
		DRIVER_EYE = c + Vector3(0.0, FP_UP, -FP_BACK)
	elif points.has("ARSE"):
		DRIVER_EYE = points["ARSE"] + EYE_FROM_ARSE


## transform da câmera de primeira pessoa (mundo, interpolado)
func first_person_xf() -> Transform3D:
	var eye: Vector3 = driver_eye()
	var b: Basis = get_global_transform_interpolated().basis
	var turn: float = steer / MAX_STEER
	var look_dir: Vector3 = (b.z + b.x * turn * 0.25 - b.y * FP_PITCH).normalized()
	return Transform3D(Basis.looking_at(look_dir, b.y), eye)
