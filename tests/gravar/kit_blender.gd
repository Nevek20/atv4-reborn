extends SceneTree
## Referências do kit do Blender (tools/kit_blender.py chama isto; modelo_editado):
## no frame do .obj da carroceria do jogo,
##  - pneus_parados.obj: os pneus no curso parado (w.xp, o mesmo do corte do para-lama);
##  - pneus_topo.obj: os pneus no topo do curso (Maximum_position);
##  - corte_automatico.obj: a carroceria com o corte automático de agora (paralama.gd);
##  - info.json: caminho do modelo do jogo e onde a editada vai.
## Uso: $GODOT --headless --path . -s res://tests/gravar/kit_blender.gd -- BUGGY_11 <pasta>

const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const ModeloEditado := preload("res://carro/visual/modelo_editado.gd")


var feito := false


func _process(_dt: float) -> bool:
	if feito:
		return true
	feito = true
	_exportar()
	return true


func _exportar() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("uso: -- <ID do carro, ex. BUGGY_11> <pasta de saída>")
		quit(1)
		return
	var v := {}
	for x in Main.frota_jogo():
		if String(x.id) == args[0] or String(x.name) == args[0]:
			v = x
	if v.is_empty():
		print("carro %s não achado" % args[0])
		quit(1)
		return
	var out: String = args[1]
	DirAccess.make_dir_recursive_absolute(out)
	var car = Car.new()
	Main.configurar(car, v)
	car.desligadas = ["modelo_editado"]
	root.add_child(car)
	car.set_physics_process(false)
	car.set_process(false)
	if car.body_mi == null:
		print("sem a carroceria (rode o montar_assets)")
		quit(1)
		return
	_obj(out.path_join("pneus_parados.obj"), "REF_PNEU", _pneus(car, "parado"))
	_obj(out.path_join("pneus_topo.obj"), "REF_PNEU_TOPO", _pneus(car, "topo"))
	_obj(out.path_join("corte_automatico.obj"), "REF_CORTE", [["corte_automatico", Transform3D(), car.body_mi.mesh]])
	var info := {
		"carro": v.id, "nome": v.name,
		"modelo": ProjectSettings.globalize_path(car.model_path),
		"destino": ModeloEditado.caminho(car.model_path).trim_prefix("res://"),
	}
	var f := FileAccess.open(out.path_join("info.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(info, "  "))
	f.close()
	print("kit_blender: %s ok (%s)" % [v.name, out])
	quit(0)


## [nome, transform pro frame da carroceria, malha] de cada pneu, no curso
## parado (como o _rodas_paradas do carro_modelo) ou no topo
func _pneus(car, curso: String) -> Array:
	for w in car.wheels:
		var x: float = w.get("xp", w.get("xs", 0.0)) if curso == "parado" else w.max
		w.x = clampf(x, w.min, w.max)
		w.jit = 0.0
		w.pivot.position = Vector3(w.px, w.y0 + w.x, w.pz) * car.ESPELHO
		w.pivot.rotation = Vector3.ZERO
	if car.susp_vis:
		car.susp_vis.update(0.0)
	var inv: Transform3D = car.body_mi.global_transform.affine_inverse()
	var out := []
	for k in car.wheels.size():
		var mi: MeshInstance3D = car.wheels[k].get("malha_roda")
		if mi and mi.mesh:
			out.append(["pneu_%d" % k, inv * mi.global_transform, mi.mesh])
	return out


## .obj só com a forma (referência): um objeto por item, um material só
func _obj(path: String, material: String, itens: Array) -> void:
	var linhas := PackedStringArray(["# referência do kit do Blender (ATV4 Reborn)"])
	var base := 1
	for it in itens:
		var t: Transform3D = it[1]
		var mesh: Mesh = it[2]
		var vira := t.basis.determinant() < 0.0     # roda da esquerda (espelhada)
		linhas.append("o " + String(it[0]))
		linhas.append("usemtl " + material)
		var vs := []
		var fs := []
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ix = a[Mesh.ARRAY_INDEX]
			if ix == null or (ix as PackedInt32Array).is_empty():
				ix = PackedInt32Array(range(V.size()))
			var b0 := base + vs.size()
			for p in V:
				vs.append(t * p)
			for i in range(0, (ix as PackedInt32Array).size(), 3):
				var c := [ix[i] + b0, ix[i + 1] + b0, ix[i + 2] + b0]
				# Godot: horário de frente; .obj: anti-horário
				fs.append("f %d %d %d" % ([c[0], c[1], c[2]] if vira else [c[0], c[2], c[1]]))
		for p: Vector3 in vs:
			linhas.append("v %.6f %.6f %.6f" % [p.x, p.y, p.z])
		linhas.append_array(PackedStringArray(fs))
		base += vs.size()
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("\n".join(linhas) + "\n")
	f.close()
