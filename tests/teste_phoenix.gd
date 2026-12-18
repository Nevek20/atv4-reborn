extends SceneTree
## Phoenix (BIKE_08, KLR650), melhorias nossas da carenagem (dez/2026, pedido
## do Matheus):
##  - relogios_pintados (painel.gd PINTADOS): velocímetro na esquerda e
##    conta-giros na direita, de ponteiro, por cima dos 2 relógios pintados
##    na pintura (textura parada no jogo). Confere: os 2 montados na peça
##    Fairing, o vel com x < 0 (esquerda do jogo) e o rpm com x > 0; a cópia
##    da chapa cobre a face inteira (pontos do disco no UV do desenho caem em
##    algum triângulo: sem buraco onde o pintado apareceria); cada cópia
##    PINTADO_FRENTE na frente da chapa; do olho da câmera do guidão
##    (BikeCamSet MountOnHandlebars) o centro e 8 pontos da face aparecem
##    (só o piloto, a bolha transparente e os nossos ficam de fora); os
##    ponteiros seguem o rpm (x 1000) e a velocidade pra frente (km/h, 1.0x
##    como o HUD do PAL);
##  - defletor_transparente (defletor.gd): a bolha (cor chapada escura, y >=
##    o mínimo) sai da Fairing pra um nó transparente; a borda clara fica;
##  - com as 2 desligadas a Fairing fica inteira e sem nada nosso.
## Uso: godot --headless --path . -s res://tests/teste_phoenix.gd
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Painel := preload("res://carro/visual/painel.gd")
const Defletor := preload("res://carro/visual/defletor.gd")
const PainelMoto := preload("res://carro/visual/painel_moto.gd")

var etapa := 0
var car = null
var falhas := 0
var faces_inteira := -1        # faces da Fairing sem as melhorias


func _initialize() -> void:
	_novo([])


func _novo(desligadas: Array) -> void:
	var v := {}
	for x in Main.frota_jogo():
		if x.id == "BIKE_08":
			v = x
	car = Car.new()
	Main.configurar(car, v)
	car.desligadas = car.desligadas + desligadas
	root.add_child(car)
	car.set_physics_process(false)
	car.set_process(false)


func _process(_dt: float) -> bool:
	if car == null:
		return false
	if not car.pecas_corpo.has("Fairing"):
		print("teste_phoenix: FALHA (sem a Fairing: rode o tools/gerar_buggies.py)")
		quit(1)
		return true
	if etapa == 0:
		_ligadas()
		car.free()
		_novo(["relogios_pintados", "defletor_transparente"])
	else:
		_desligadas()
		car.free()
		car = null
		print("teste_phoenix: %s" % ("ok" if falhas == 0 else "FALHA"))
		quit(1 if falhas else 0)
		return true
	etapa += 1
	return false


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


static func _faces(mi: MeshInstance3D) -> int:
	var n := 0
	for s in mi.mesh.get_surface_count():
		n += mi.mesh.surface_get_array_index_len(s) / 3
	return n


func _ligadas() -> void:
	var fa: MeshInstance3D = car.pecas_corpo.Fairing
	# ---- defletor
	var d: MeshInstance3D = car.defletor_mi
	if d == null or d.get_parent() != fa:
		_falha("sem o defletor na Fairing")
	else:
		var nd: int = d.get_meta("faces")
		var m := d.mesh.surface_get_material(0) as StandardMaterial3D
		print("defletor: %d faces, alfa %.2f, Fairing com %d" % [nd, m.albedo_color.a, _faces(fa)])
		if nd < 60 or nd > 110:
			_falha("bolha com %d faces (esperado 60..110: as 2 faces da bolha)" % nd)
		if m.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA or absf(m.albedo_color.a - Defletor.ALFA) > 1e-4:
			_falha("material da bolha não é o transparente")
		# fundo do painel (NOSSO, fundo_painel): as faces do painel atrás da
		# bolha viradas pra frente (de fora ele sumia), plástico escuro
		var fp: MeshInstance3D = fa.get_node_or_null("FundoPainel")
		if fp == null:
			_falha("sem o fundo do painel atrás da bolha")
		else:
			var nf: int = fp.get_meta("faces")
			var ns: PackedVector3Array = fp.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
			var pra_frente := 0
			for nn in ns:
				if nn.z > 0.2:
					pra_frente += 1
			print("fundo do painel: %d faces, %d de %d normais pra frente" % [nf, pra_frente, ns.size()])
			if nf < 40 or nf > 150 or pra_frente != ns.size():
				_falha("fundo do painel com %d faces (esperado 40..150, todas pra frente)" % nf)
		# nenhuma face da bolha ficou na Fairing
		var regra: Array = car.DEFLETORES["BIKE_08"]
		var sobrou := 0
		for s in fa.mesh.get_surface_count():
			var mat := fa.get_active_material(s) as StandardMaterial3D
			if mat == null or mat.albedo_texture == null:
				continue
			var lado := Vector2(mat.albedo_texture.get_size())
			var arr := fa.mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			var ii: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for t in range(0, ii.size(), 3):
				var dentro := true
				for j in 3:
					if (uv[ii[t + j]] * lado).distance_to(Vector2(regra[1]) + Vector2(0.5, 0.5)) > Defletor.TOL:
						dentro = false
				if dentro and (vs[ii[t]].y + vs[ii[t + 1]].y + vs[ii[t + 2]].y) / 3.0 >= regra[2]:
					sobrou += 1
		if sobrou > 0:
			_falha("%d faces da bolha ficaram opacas na Fairing" % sobrou)
		faces_inteira = _faces(fa) + nd
		# repintar na oficina (car.pintar, sem remontar) leva a bolha junto
		if car.pintar({}):
			var tf: Texture2D = null
			for s in fa.mesh.get_surface_count():
				var mf := fa.get_active_material(s) as StandardMaterial3D
				if mf and mf in car._mats_pintura:
					tf = mf.albedo_texture
			print("repintada: bolha com a textura nova %s" % (m.albedo_texture == tf))
			if tf == null or m.albedo_texture != tf:
				_falha("repintando na oficina a bolha ficou com a pintura velha")
	# ---- relógios
	var p = car.painel
	if p == null or p.chapas.size() != 2:
		_falha("relógios pintados não montaram (%s)" % str(p.chapas.size() if p else "sem painel"))
		return
	var olho: Vector3 = car.susp_vis.truck.Handlebar.mi.global_transform * PainelMoto.OLHO_MOTO
	for face: MeshInstance3D in p.chapas:
		var tipo := String(face.name).trim_prefix("Relogio_")
		var arr := face.mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var st: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var x_med := 0.0
		for q in vs:
			x_med += q.x
		x_med /= vs.size()
		# face inteira coberta: disco do desenho (raio 124/256) em 7 anéis x 24
		var r_face := 124.0 / 256.0
		var furos := 0
		var amostras: Array[Vector3] = []     # pontos 3D da face (centro e anel de 0.8)
		for ia in 8:
			for ib in (1 if ia == 0 else 24):
				var raio := r_face * 0.98 * ia / 7.0
				var a := TAU * ib / 24.0
				var q := Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * raio
				var achou := false
				for t in range(0, st.size(), 3):
					if Geometry2D.point_is_inside_triangle(q, st[t], st[t + 1], st[t + 2]):
						achou = true
						if (ia == 0 or ia == 6) and ib % 3 == 0:
							var w: Vector3 = Painel._bari(q, st[t], st[t + 1], st[t + 2])
							amostras.append(face.global_transform * (vs[t] * w.x + vs[t + 1] * w.y + vs[t + 2] * w.z))
						break
				if not achou:
					furos += 1
		var tapados := _tapados(olho, amostras, p)
		print("relógio %s: %d faces, x médio %.3f, %d furos na face, %d de %d pontos tapados do olho" % [
			tipo, vs.size() / 3, x_med, furos, tapados, amostras.size()])
		if (tipo == "vel") != (x_med < 0.0):
			_falha("%s do lado errado (o velocímetro fica na esquerda, x < 0)" % tipo)
		if furos > 0:
			_falha("face do %s com %d furos (o pintado aparece)" % [tipo, furos])
		if tapados > 0 or amostras.size() < 9:
			_falha("face do %s tapada do olho da câmera do guidão" % tipo)
	# ponteiros: rpm e velocidade pra frente (o fixo do PAINEL= desliga)
	p.fixo = Vector2(-1, -1)
	car.rpm = 6000.0
	car.linear_velocity = car.global_transform.basis.z * 20.0
	for k in 60:
		p.atualizar(1.0 / 60.0)
	for m in p.mostradores:
		var quer: float = 6.0 if m.tipo == "rpm" else 72.0
		print("ponteiro %s: %.2f (esperado %.1f), escala até %.0f" % [m.tipo, m.valor, quer, m.maximo])
		if absf(m.valor - quer) > 0.02 * quer:
			_falha("ponteiro do %s não segue (%.2f)" % [m.tipo, m.valor])
	if p.rpm_max < 10.0 or p.vel_max < 100.0:
		_falha("escalas curtas: rpm %.0f, vel %.0f" % [p.rpm_max, p.vel_max])


## pontos tapados por alguma malha visível do veículo no caminho do olho (sem
## o piloto, a bolha transparente e os nossos relógios)
func _tapados(olho: Vector3, pts: Array[Vector3], p) -> int:
	var caixa := AABB(olho, Vector3.ZERO)
	for q in pts:
		caixa = caixa.expand(q)
	caixa = caixa.grow(0.01)
	var tris := PackedVector3Array()
	for mi in car.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree() or mi in p.chapas or mi == car.defletor_mi \
				or (car.piloto and car.piloto.is_ancestor_of(mi)):
			continue
		var tm: Transform3D = mi.global_transform
		if not (tm * mi.get_aabb()).intersects(caixa):
			continue
		var f: PackedVector3Array = mi.mesh.get_faces()
		for j in range(0, f.size(), 3):
			var a := tm * f[j]
			var b := tm * f[j + 1]
			var c := tm * f[j + 2]
			if AABB(a, Vector3.ZERO).expand(b).expand(c).intersects(caixa):
				tris.append_array([a, b, c])
	var n := 0
	for q in pts:
		var dv := q - olho
		var dist := dv.length()
		dv /= dist
		for j in range(0, tris.size(), 3):
			var h = Geometry3D.ray_intersects_triangle(olho, dv, tris[j], tris[j + 1], tris[j + 2])
			if h != null and olho.distance_to(h) < dist - 0.002:
				n += 1
				break
	return n


func _desligadas() -> void:
	var fa: MeshInstance3D = car.pecas_corpo.Fairing
	print("desligadas: defletor %s, painel %s, Fairing com %d faces (inteira %d)" % [
		car.defletor_mi != null, car.painel != null, _faces(fa), faces_inteira])
	if car.defletor_mi != null or car.painel != null:
		_falha("melhoria desligada montou assim mesmo")
	if faces_inteira >= 0 and _faces(fa) != faces_inteira:
		_falha("Fairing sem a melhoria não está inteira")
	for c in fa.get_children():
		if String(c.name).begins_with("Relogio_") or c.name == "Defletor":
			_falha("sobrou %s na Fairing" % c.name)
