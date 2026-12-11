extends SceneTree
## Carroceria editada à mão (melhoria nossa, modelo_editado, carro/visual/
## modelo_editado.gd). Confere:
##  - o modelo do jogo lido pelo modelo_editado.gd sai igual ao do importador
##    do Godot (posição, UV, cor e normal de cada triângulo, por material);
##  - um _editado.obj (aqui: o Hurricane com o corte automático, escrito em
##    user://) entra no lugar do jogo: corpo_editado, o corte automático não
##    entra (nenhum pneu encosta mais), a origem do carro igual, nenhum pneu
##    parado dentro, a camada de sujeira cobrindo todos os triângulos da
##    pintura dele;
##  - com a melhoria desligada fica o do jogo;
##  - com Blender (BLENDER= ou no PATH): ida e volta pelo kit sem mexer sai
##    igual (e o corte automático abre as mesmas rodas do jogo nela) e
##    subindo uns pontos o carro sobe junto.
## Uso: godot --headless --path . -s res://tests/teste_modelo_editado.gd
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const ModeloEditado := preload("res://carro/visual/modelo_editado.gd")
const TesteParalama := preload("res://tests/teste_paralama.gd")
const Paralama := preload("res://carro/visual/paralama.gd")

const PARIDADE := ["BUGGY_11", "TRUCK_10", "BUGGY_10"]
const CARRO := "BUGGY_11"
const ARQ := "user://teste_modelo_editado/20825_bloco_editado.obj"
const CAIXA := [0.8, 1.3, 0.9, 1.3, 1.1, 2.3]   # em cima do pneu da frente direita (frame do .obj)
const SOBE := 0.03

var falhas := 0
var feito := false


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _process(_dt: float) -> bool:
	if feito:
		return true
	feito = true
	var frota := {}
	for v in Main.frota_jogo():
		frota[v.id] = v
	# 1) paridade com o importador
	for id in PARIDADE:
		var car = _carro(frota[id], ["modelo_editado"], "")
		var path: String = car.model_path
		car.free()
		if not ResourceLoader.exists(path):
			print("teste_modelo_editado: FALHA (sem os carros: rode o tools/montar_assets.py)")
			quit(1)
			return true
		var imp: Mesh = load(path)
		var t0 := Time.get_ticks_msec()
		var lido := ModeloEditado.ler(path, imp)
		var ms := Time.get_ticks_msec() - t0
		var a := _por_material(imp)
		var b := _por_material(lido)
		var difs := 0
		for k in a.keys() + b.keys():
			var d := _diferentes(a.get(k, {}), b.get(k, {})) + _diferentes(b.get(k, {}), a.get(k, {}))
			if d > 0:
				difs += 1
				print("    %s %s: %d triângulos diferentes" % [id, k, d])
		print("  paridade %-9s %d materiais, %s (%d ms)" % [id, a.size(), "igual" if difs == 0 else "%d diferentes" % difs, ms])
		if difs > 0:
			_falha("%s: lido pelo modelo_editado.gd diferente do importado" % id)
	# 2) um editado de verdade: o Hurricane com o corte automático
	var base = _carro(frota[CARRO], [], "")
	var aberta: Mesh = Paralama.abrir(load(base.model_path), base.body_mi.get_meta("paralama"))
	var offset: Vector3 = base.model_offset
	DirAccess.make_dir_recursive_absolute(ARQ.get_base_dir())
	_escreve_obj(aberta, ARQ)
	base.free()
	var t1 := Time.get_ticks_msec()
	var car = _carro(frota[CARRO], [], ARQ)
	var ms_carro := Time.get_ticks_msec() - t1
	if not car.corpo_editado:
		_falha("o _editado.obj não entrou")
	if car.body_mi.has_meta("paralama"):
		_falha("o corte automático entrou numa roda que a editada já abriu")
	if not car.model_offset.is_equal_approx(offset):
		_falha("origem do carro mudou com a editada: %s x %s" % [car.model_offset, offset])
	var nt_ed := _n_tris(car.body_mi.mesh)
	var r_mi := []
	for r in car._rodas_paradas():
		r_mi.append({"h": r.h - car.body_mi.position, "u": r.u, "r": r.r, "w": r.w})
	var pior: float = TesteParalama._pior(car.body_mi.mesh, r_mi)
	if pior < 0.0:
		_falha("pneu parado %.0f mm dentro da editada" % (-pior * 1000.0))
	# camada de sujeira: refeita do modelo do jogo sem editar = a do jogo; da
	# editada = mesma área (o corte só empurra a lataria uns cm)
	var cam_path: String = car.model_path.get_basename() + "_camada.obj"
	var cam: MeshInstance3D = car.body_mi.get_node_or_null("Camada")
	var area_ed := 0.0
	var area_jogo := 0.0
	if cam == null or not ResourceLoader.exists(cam_path):
		print("  sem a camada de sujeira (assets/efeitos): pulado")
	else:
		var jogo: Mesh = load(cam_path)
		var refeita := ModeloEditado.camada(load(car.model_path), jogo, load(car.model_path))
		var d := _diferentes(_por_material_cam(jogo), _por_material_cam(refeita)) + _diferentes(_por_material_cam(refeita), _por_material_cam(jogo))
		print("  camada do jogo refeita: %d triângulos (o jogo %d), %d diferentes" % [_n_tris(refeita), _n_tris(jogo), d])
		if d > 0 or _n_tris(refeita) != _n_tris(jogo):
			_falha("camada refeita do modelo do jogo diferente da do jogo")
		area_ed = _area(cam.mesh)
		area_jogo = _area(jogo)
		var uv: PackedVector2Array = cam.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		for x in uv:
			if not (is_finite(x.x) and is_finite(x.y)):
				_falha("camada com UV inválido")
				break
		if absf(area_ed / area_jogo - 1.0) > 0.1:
			_falha("camada da editada com %.2f m², a do jogo %.2f" % [area_ed, area_jogo])
	print("  editado  %s: %d triângulos, pior %+.0f mm, camada %.2f m² (jogo %.2f), carro em %d ms" % [
		CARRO, nt_ed, pior * 1000.0, area_ed, area_jogo, ms_carro])
	car.free()
	# 3) melhoria desligada: o do jogo
	var fiel = _carro(frota[CARRO], ["modelo_editado"], ARQ)
	if fiel.corpo_editado:
		_falha("com modelo_editado desligada entrou a editada")
	fiel.free()
	DirAccess.remove_absolute(ARQ)
	# 4) ida e volta pelo Blender, como o kit (tools/kit_blender.py)
	_blender(frota[CARRO])
	print("teste_modelo_editado: " + ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	quit(0 if falhas == 0 else 1)
	return true


## o modelo do jogo pelo Blender (importa e exporta como o kit): sem mexer sai
## igual; subindo os pontos em cima do pneu da frente direita, o carro usa
## eles. Sem Blender (BLENDER= ou no PATH) fica de fora
func _blender(v: Dictionary) -> void:
	var bl := OS.get_environment("BLENDER")
	if bl == "":
		bl = "blender"
	var saida := []
	if OS.execute(bl, ["--version"], saida) != 0:
		print("  sem Blender (BLENDER= ou no PATH): ida e volta pulada")
		return
	var kit := ProjectSettings.globalize_path("res://tools/kit_blender.py")
	var dir := ProjectSettings.globalize_path(ARQ.get_base_dir())
	var base = _carro(v, ["modelo_editado"], "")
	var modelo: String = ProjectSettings.globalize_path(base.model_path)
	var jogo: Mesh = load(base.model_path)
	var na_caixa := _na_caixa(jogo, CAIXA)        # os do jogo (sem o corte automático)
	var abertas_jogo := _abertas(base)
	base.free()
	var t0 := Time.get_ticks_msec()
	var sem := dir.path_join("sem_mexer.obj")
	var com := ProjectSettings.globalize_path(ARQ)
	OS.execute(bl, ["-b", "--factory-startup", "--python-exit-code", "1", "-P", kit, "--",
		"--ida-e-volta", modelo, sem], saida)
	var args := ["-b", "--factory-startup", "--python-exit-code", "1", "-P", kit, "--", "--ida-e-volta", modelo, com]
	for x in CAIXA:
		args.append(str(x))
	args.append(str(SOBE))
	OS.execute(bl, args, saida)
	var lido := ModeloEditado.ler(sem, jogo)
	if lido == null:
		_falha("o Blender não exportou")
		return
	var a := _por_material(jogo)
	var b := _por_material(lido)
	var difs := 0
	for k in a.keys() + b.keys():
		difs += _diferentes(a.get(k, {}), b.get(k, {})) + _diferentes(b.get(k, {}), a.get(k, {}))
	var car = _carro(v, [], ARQ)
	# cada ponto da caixa tem que estar SOBE mais alto na carroceria do carro
	var no_carro := {}
	for s in car.body_mi.mesh.get_surface_count():
		for p: Vector3 in car.body_mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			no_carro[ModeloEditado._chave(p)] = true
	var subiram := 0
	for p: Vector3 in na_caixa:
		if no_carro.has(ModeloEditado._chave(p + Vector3(0, SOBE, 0))):
			subiram += 1
	print("  Blender  %s: sem mexer %d triângulos diferentes; subindo %.0f mm, %d de %d pontos subiram no carro (%d ms)" % [
		v.id, difs, SOBE * 1000.0, subiram, na_caixa.size(), Time.get_ticks_msec() - t0])
	if difs > 0:
		_falha("ida e volta pelo Blender sem mexer mudou %d triângulos" % difs)
	if not car.corpo_editado or na_caixa.is_empty() or subiram < na_caixa.size():
		_falha("a editada no Blender não entrou no carro")
	car.free()
	# a editada sem mexer: o corte automático continua nas rodas que encostam
	var igual = _carro(v, [], sem)
	print("  Blender  %s: editada sem mexer abre as rodas %s (o jogo %s)" % [v.id, _abertas(igual), abertas_jogo])
	if not igual.corpo_editado or _abertas(igual) != abertas_jogo or abertas_jogo.is_empty():
		_falha("editada sem mexer: o corte automático tinha que abrir as mesmas rodas do jogo")
	igual.free()
	DirAccess.remove_absolute(sem)
	DirAccess.remove_absolute(ARQ)


## as rodas que o corte automático abriu na carroceria (k do meta)
static func _abertas(car) -> Array:
	var ks := []
	for r in car.body_mi.get_meta("paralama", []):
		if not r.k in ks:
			ks.append(r.k)
	ks.sort()
	return ks


## as posições da malha dentro da caixa (x0 x1 y0 y1 z0 z1), sem repetir
static func _na_caixa(mesh: Mesh, c: Array) -> Array:
	var out := {}
	for s in mesh.get_surface_count():
		for p: Vector3 in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			if p.x > c[0] and p.x < c[1] and p.y > c[2] and p.y < c[3] and p.z > c[4] and p.z < c[5]:
				out[ModeloEditado._chave(p)] = p
	return out.values()


func _carro(v: Dictionary, desligadas: Array, editado: String):
	var car = Car.new()
	Main.configurar(car, v)
	car.desligadas = desligadas
	car.modelo_editado_path = editado
	root.add_child(car)
	car.set_physics_process(false)
	car.set_process(false)
	return car


## triângulos por nome de material: chave = posições (arredondadas, começando
## pelo menor canto, o sentido fica) -> [UV, cor, normal] de cada canto. O
## importador parte o material em 2 superfícies quando o usemtl repete: aqui
## junta
static func _por_material(mesh: Mesh) -> Dictionary:
	var out := {}
	for s in mesh.get_surface_count():
		var m := mesh.surface_get_material(s)
		var nome: String = m.resource_name if m else "?"
		var a := mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv = a[Mesh.ARRAY_TEX_UV]
		var cs = a[Mesh.ARRAY_COLOR]
		var ns = a[Mesh.ARRAY_NORMAL]
		var ix = a[Mesh.ARRAY_INDEX]
		if ix == null or (ix as PackedInt32Array).is_empty():
			ix = PackedInt32Array(range(vs.size()))
		if not out.has(nome):
			out[nome] = {}
		for t in (ix as PackedInt32Array).size() / 3:
			var q0 := vs[ix[3 * t]]
			if (vs[ix[3 * t + 1]] - q0).cross(vs[ix[3 * t + 2]] - q0).length_squared() < 1e-16:
				continue      # sem área (2 cantos no mesmo ponto): não aparece, a normal dele não conta
			var ps := []
			for k in 3:
				ps.append(str(vs[ix[3 * t + k]].snapped(Vector3.ONE * 1e-4)))
			var m0 := 0
			for k in 3:
				if ps[k] < ps[m0]:
					m0 = k
			var chave := ""
			var att := []
			for j in 3:
				var k := (m0 + j) % 3
				var i: int = ix[3 * t + k]
				chave += ps[k] + "/"
				att.append([uv[i] if uv != null else Vector2.ZERO,
					Color(cs[i].r, cs[i].g, cs[i].b) if cs != null else Color(),
					ns[i].normalized() if ns != null else Vector3.ZERO])
			if not out[nome].has(chave):
				out[nome][chave] = []
			out[nome][chave].append(att)
	return out


## quantos triângulos de a não têm um igual em b (UV 3e-4, cor 2e-3, normal
## 0.02: o importador comprime a malha)
static func _diferentes(a: Dictionary, b: Dictionary) -> int:
	var n := 0
	for chave in a:
		var la: Array = a[chave]
		var lb: Array = b.get(chave, []).duplicate()
		for x in la:
			var achou := -1
			for j in lb.size():
				var y: Array = lb[j]
				var ok := true
				for k in 3:
					ok = ok and (x[k][0] as Vector2).distance_to(y[k][0]) < 3e-4
					var cx: Color = x[k][1]
					var cy: Color = y[k][1]
					ok = ok and absf(cx.r - cy.r) + absf(cx.g - cy.g) + absf(cx.b - cy.b) < 2e-3
					ok = ok and (x[k][2] as Vector3).distance_to(y[k][2]) < 0.02
				if ok:
					achou = j
					break
			if achou < 0:
				n += 1
			else:
				lb.remove_at(achou)
	return n


## a camada não tem material: tudo num nome só
static func _por_material_cam(mesh: Mesh) -> Dictionary:
	var d := _por_material(mesh)
	var out := {}
	for k in d:
		out.merge(d[k])
	return out


static func _area(mesh: Mesh) -> float:
	var a := 0.0
	for s in mesh.get_surface_count():
		var ar := mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
		var ix = ar[Mesh.ARRAY_INDEX]
		if ix == null or (ix as PackedInt32Array).is_empty():
			ix = PackedInt32Array(range(vs.size()))
		for t in (ix as PackedInt32Array).size() / 3:
			a += (vs[ix[3 * t + 1]] - vs[ix[3 * t]]).cross(vs[ix[3 * t + 2]] - vs[ix[3 * t]]).length() * 0.5
	return a


static func _n_tris_s(mesh: Mesh, s: int) -> int:
	var a := mesh.surface_get_arrays(s)
	var ix = a[Mesh.ARRAY_INDEX]
	if ix == null or (ix as PackedInt32Array).is_empty():
		return (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return (ix as PackedInt32Array).size() / 3


static func _n_tris(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		n += _n_tris_s(mesh, s)
	return n


## .obj como o Blender escreve (v com cor, vt, vn, usemtl, faces): o canto
## volta pra ordem do arquivo (o leitor faz 1 0 2)
static func _escreve_obj(mesh: Mesh, path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_line("o teste")
	var base := 1
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var cs: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var ix = a[Mesh.ARRAY_INDEX]
		if ix == null or (ix as PackedInt32Array).is_empty():
			ix = PackedInt32Array(range(vs.size()))
		for i in vs.size():
			f.store_line("v %.6f %.6f %.6f %.4f %.4f %.4f" % [vs[i].x, vs[i].y, vs[i].z, cs[i].r, cs[i].g, cs[i].b])
		for i in vs.size():
			f.store_line("vt %.6f %.6f" % [uv[i].x, 1.0 - uv[i].y])
		for i in vs.size():
			f.store_line("vn %.4f %.4f %.4f" % [ns[i].x, ns[i].y, ns[i].z])
		var m := mesh.surface_get_material(s)
		f.store_line("usemtl " + (m.resource_name if m else "nada"))
		for t in (ix as PackedInt32Array).size() / 3:
			var c := [ix[3 * t] + base, ix[3 * t + 1] + base, ix[3 * t + 2] + base]
			f.store_line("f %d/%d/%d %d/%d/%d %d/%d/%d" % [c[1], c[1], c[1], c[0], c[0], c[0], c[2], c[2], c[2]])
		base += vs.size()
	f.close()
