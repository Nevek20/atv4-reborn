extends RefCounted
## Defletor de vento (bolha da carenagem) transparente: melhoria nossa,
## "defletor_transparente". O Matheus pediu (dez/2026): "a Phoenix tem esse
## defletor de vento q poderia ser um pouco transparente, pra dar um charme
## na moto". No jogo a bolha é opaca: cor chapada escura da pintura (o
## triângulo inteiro num texel só do UV, com as 2 faces).
##
## As faces da bolha saem da peça (car.pecas_corpo) e vão pra um nó filho
## "Defletor" com o mesmo material, transparente (ALFA) e um pouco liso (a
## luz do Godot brilha nela). A borda clara da bolha (outro texel) fica
## opaca, como o friso de uma bolha de verdade. A camada de sujeira da peça
## continua inteira (sujeira.gd lê a _camada.obj): bolha suja é normal.
##
## car.DEFLETORES: chave -> [peça, texel da cor (px), y mínimo do centro do
## triângulo no frame da malha]. A mesma cor também pinta a máscara embaixo
## do painel: o y separa (DEFLETOR_COR=1 pinta a bolha de vermelho, prints).

const ALFA := 0.5
const LISO := 0.25            # roughness: brilho de leve, como acrílico
const TOL := 1.5              # px: o triângulo inteiro dentro de 1.5 px do texel


## tira a bolha da peça e monta o nó dela; null se a peça não tem a bolha
static func separar(car, regra: Array) -> MeshInstance3D:
	var mi: MeshInstance3D = car.pecas_corpo.get(regra[0])
	if mi == null or not (mi.mesh is ArrayMesh):
		return null
	var mesh: ArrayMesh = mi.mesh
	var texel: Vector2 = Vector2(regra[1]) + Vector2(0.5, 0.5)
	var y_min: float = regra[2]
	var resto := ArrayMesh.new()
	var bolha := ArrayMesh.new()
	var mats := []
	var faces := 0
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var m := mi.get_active_material(s) as StandardMaterial3D
		var ii: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var sai := PackedInt32Array()
		var fica := PackedInt32Array()
		if m and m.albedo_texture and not ii.is_empty():
			var lado := Vector2(m.albedo_texture.get_size())
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			for t in range(0, ii.size(), 3):
				var dentro := true
				for j in 3:
					if (uv[ii[t + j]] * lado).distance_to(texel) > TOL:
						dentro = false
						break
				var cy := (vs[ii[t]].y + vs[ii[t + 1]].y + vs[ii[t + 2]].y) / 3.0
				if dentro and cy >= y_min:
					sai.append_array([ii[t], ii[t + 1], ii[t + 2]])
				else:
					fica.append_array([ii[t], ii[t + 1], ii[t + 2]])
		if sai.is_empty() or fica.is_empty():
			resto.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		else:
			var a2: Array = arr.duplicate()
			a2[Mesh.ARRAY_INDEX] = fica
			resto.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
			var b: Array = arr.duplicate()
			b[Mesh.ARRAY_INDEX] = sai
			b[Mesh.ARRAY_TANGENT] = null
			bolha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
			var n := _material(m)
			# a oficina repinta na hora trocando a textura dos materiais da
			# pintura (car.pintar): a cópia da bolha entra na lista junto
			if m in car._mats_pintura and n.albedo_texture:
				car._mats_pintura.append(n)
			mats.append(n)
			faces += sai.size() / 3
		resto.surface_set_material(s, mesh.surface_get_material(s))
	if faces == 0:
		return null
	# troca a malha da peça guardando os materiais de cada superfície
	var guarda := []
	for s in mi.get_surface_override_material_count():
		guarda.append(mi.get_surface_override_material(s))
	mi.mesh = resto
	for s in guarda.size():
		mi.set_surface_override_material(s, guarda[s])
	for s in mats.size():
		bolha.surface_set_material(s, mats[s])
	var d := MeshInstance3D.new()
	d.name = "Defletor"
	d.mesh = bolha
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.set_meta("faces", faces)
	mi.add_child(d)
	if car._tem("fundo_painel"):
		_fundo_painel(mi, bolha)
	return d


## Fundo do painel (melhoria nossa, "fundo_painel"; o Matheus dez/2026: "com
## o para-brisa transparente o painel fica invisível olhando de fora pra
## dentro"): as faces do painel olham pro piloto e só têm esse lado; com a
## bolha opaca ninguém via por trás. Aqui as faces da peça atrás da bolha
## (no x dela, do y dela menos FUNDO_ABAIXO pra cima, do z dela menos
## FUNDO_ATRAS até a frente) viradas pra trás ganham uma cópia virada pra
## frente, plástico escuro: de fora se vê o fundo do painel, como numa de
## verdade
const FUNDO_ABAIXO := 0.2         # m
const FUNDO_ATRAS := 0.3          # m
const FUNDO_COR := Color(0.05, 0.05, 0.055)


static func _fundo_painel(mi: MeshInstance3D, bolha: ArrayMesh) -> void:
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for s in bolha.get_surface_count():
		var ar := bolha.surface_get_arrays(s)
		var vv: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
		for i: int in (ar[Mesh.ARRAY_INDEX] as PackedInt32Array):
			lo = lo.min(vv[i])
			hi = hi.max(vv[i])
	var mesh: ArrayMesh = mi.mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_faces := 0
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var ii: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		if ns.is_empty() or ii.is_empty():
			continue
		for t in range(0, ii.size(), 3):
			var a := vs[ii[t]]
			var b := vs[ii[t + 1]]
			var c := vs[ii[t + 2]]
			var ce := (a + b + c) / 3.0
			var nn := (ns[ii[t]] + ns[ii[t + 1]] + ns[ii[t + 2]]).normalized()
			if nn.z >= -0.2 or ce.x < lo.x or ce.x > hi.x or ce.y < lo.y - FUNDO_ABAIXO \
					or ce.z < lo.z - FUNDO_ATRAS or ce.z > hi.z:
				continue
			# a mesma face com a ordem trocada e a normal pra frente
			for p in [a, c, b]:
				st.set_normal(-nn)
				st.add_vertex(p)
			n_faces += 1
	if n_faces == 0:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = FUNDO_COR
	mat.roughness = 0.7
	var f := MeshInstance3D.new()
	f.name = "FundoPainel"
	f.mesh = st.commit()
	f.material_override = mat
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.set_meta("faces", n_faces)
	mi.add_child(f)


static func _material(m: StandardMaterial3D) -> StandardMaterial3D:
	var n: StandardMaterial3D = m.duplicate()
	if OS.get_environment("DEFLETOR_COR") == "1":
		n.albedo_texture = null
		n.vertex_color_use_as_albedo = false
		n.albedo_color = Color(1.0, 0.0, 0.0)
		n.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		return n
	n.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	n.albedo_color.a = ALFA
	n.roughness = LISO
	return n
