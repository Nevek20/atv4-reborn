extends SceneTree
## Pneu comprado (carro/dados/pecas.gd slot Tire, oficina aba Upgrade): os 11 pneus
## do catálogo (componentes.xml) pra buggy e truck; cada um troca a roda pelo
## modelo TYRE_<pneu>_<tamanho> do jogo (pecas.json "pneus", gerar_buggies) e
## o atrito na terra pelo Override do material (terrain.atrito). De fábrica
## (DIRT_BUDGET) o jogo põe a TYRE_GENERIC (RAM); aqui a TYRE_DIRT_BUDGET com
## cravos (NOSSO, carro_base DIRT_BUDGET_CRAVOS) quando o pecas.json tem ela
## (gerar_buggies novo). Aro (Alloy): os 7 do
## catálogo; troca a textura ALLOY da roda pela IG_WHEEL_HEAVYCLASS_0N. Sem
## compra, o da DefaultConfig (buggy WHEEL_01 = a ALLOY; ATV a
## IG_WHEEL_Douglas_Alloy_04, a da RAM, não a ALLOY de 5 furos do modelo).
## ATV (nov/2026): o de fábrica (Wheel_Generic) também troca pela
## TYRE_DIRT_BUDGET_ATV com cravos quando o pecas.json tem ela. A roda é
## desenhada dos 2 lados (os cravos são caixas abertas; o PS2 desenha os 2).
## Aro redondo (NOSSO, carro_rodas_visual._aro_redondo): o ALLOY refeito com
## AROS_LADOS lados e a textura plana (uv / raio igual em cada face chata).
## Uso: godot --headless --path . -s res://tests/teste_pneu.gd

const PECAS := preload("res://carro/dados/pecas.gd")
var main
var q := 0
var falhas := 0
var fab := {}


func _initialize() -> void:
	for cls in ["Buggy", "Truck", "ATV"]:
		var op: Dictionary = PECAS.opcoes(cls)
		var n: int = op.slots.get("Tire", []).size()
		print("  %s: %d pneus (%s)" % [cls, n, ", ".join(op.slots.get("Tire", []).map(func(p): return PECAS.rotulo(p)))])
		if n != 11:
			_falha("%s devia ter 11 pneus" % cls)
		var na: int = op.slots.get("Alloy", []).size()
		print("  %s: %d aros (%s)" % [cls, na, ", ".join(op.slots.get("Alloy", []).map(func(p): return PECAS.rotulo(p)))])
		if na != 8:
			_falha("%s devia ter 8 aros (%s)" % [cls, "os 8 do catálogo" if cls == "ATV" else "7 do catálogo + o 8 extra"])
		if cls == "ATV" and op.slots.get("Alloy", []).has("WHEEL_08"):
			_falha("o aro 8 extra é só de buggy e truck")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _falha(t: String) -> void:
	print("  FALHA: " + t)
	falhas += 1


func _process(_d: float) -> bool:
	q += 1
	if q == 40:               # carro de fábrica assentado no chão
		fab = _medir()
		print("  de fábrica: %s, roda %s, atrito %s" % [fab.pneu, fab.roda.get_file(), fab.mu])
		var pjf = JSON.parse_string(FileAccess.get_file_as_string(main.car.asset_dir.path_join("pecas.json")))
		if pjf.get("pneus", {}).has("DIRT_BUDGET"):
			var cravos: String = String(pjf.pneus.DIRT_BUDGET.FrontWheel).get_file()
			print("  de fábrica com cravos (NOSSO): roda %s (a do pecas.json %s)" % [fab.roda.get_file(), cravos])
			if not fab.roda.ends_with(cravos):
				_falha("de fábrica devia usar a TYRE_DIRT_BUDGET com cravos")
		else:
			print("  (pecas.json sem DIRT_BUDGET: rode o gerar_buggies; fica a genérica)")
		# roda dos 2 lados (shader do borrão ou o material comum)
		var lados := true
		for w in main.car.wheels:
			var mi: MeshInstance3D = w.get("malha_roda")
			if mi == null:
				continue
			for i in mi.mesh.get_surface_count():
				var m = mi.get_surface_override_material(i)
				if m is ShaderMaterial:
					lados = lados and "cull_disabled" in (m as ShaderMaterial).shader.code
				elif m is BaseMaterial3D:
					lados = lados and (m as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED
		print("  roda dos 2 lados: %s" % str(lados))
		_conferir_aro(main.car, "de fábrica")
		if not lados:
			_falha("a roda tem que ser desenhada dos 2 lados (os cravos são caixas abertas)")
		# ATV de fábrica: a TYRE_DIRT_BUDGET_ATV com cravos
		for v in main.frota_jogo():
			if v.id != "ATV_10":
				continue
			var atv = load("res://carro/car.gd").new()
			main.configurar(atv, v)
			atv.terrain = main.terrain
			root.add_child(atv)
			var pja = JSON.parse_string(FileAccess.get_file_as_string(atv.asset_dir.path_join("pecas.json")))
			var cr: String = String(pja.get("pneus", {}).get("DIRT_BUDGET", {}).get("FrontWheel", ""))
			print("  ATV_10: %d pneus no pecas.json, roda de fábrica %s, aro %s" % [pja.get("pneus", {}).size(), String(atv.wheel_front_file).get_file(), _aro(atv)])
			if pja.get("aros", {}).size() != 8:
				print("  (pecas.json do ATV sem os 8 aros: rode o gerar_buggies --classe atv)")
			elif not _aro(atv).contains("Douglas_Alloy_04"):
				_falha("ATV de fábrica devia ter o aro IG_WHEEL_Douglas_Alloy_04 (DefaultConfig, RAM)")
			_conferir_aro(atv, "ATV_10")
			if cr == "":
				print("  (pecas.json do ATV sem pneus: rode o gerar_buggies --classe atv)")
			elif not String(atv.wheel_front_file).ends_with(cr.get_file()):
				_falha("ATV de fábrica devia usar a TYRE_DIRT_BUDGET_ATV com cravos")
			atv.queue_free()
		main.car.queue_free()
		var c = main.car
		var p: Vector3 = c.global_position
		var i: int = main.veh_idx
		main.car = null
		var Car = load("res://carro/car.gd")
		var novo = Car.new()
		main.configurar(novo, main.frota()[i])
		novo.pecas_escolhidas = {"Tire": "SAND_BUDGET", "Alloy": "WHEEL_08"}
		novo.terrain = main.terrain
		novo.objetos = main.objetos
		main.add_child(novo)
		main.car = novo
		novo.reset_to(p, c.global_rotation.y)
	if q == 80:
		var com := _medir()
		print("  Areia Budget: %s, roda %s, atrito %s" % [com.pneu, com.roda.get_file(), com.mu])
		if com.pneu != "SAND_BUDGET":
			_falha("a física não pegou o pneu")
		if com.roda == fab.roda:
			_falha("a roda não trocou de modelo")
		var pj = JSON.parse_string(FileAccess.get_file_as_string(main.car.asset_dir.path_join("pecas.json")))
		if not com.roda.ends_with(String(pj.pneus.SAND_BUDGET.FrontWheel).get_file()):
			_falha("a roda não é a do pneu no pecas.json")
		# atrito na terra comum (DIRT/COMMON) pelo material do terreno, pro pneu de cada um
		var t = main.terrain
		var terra := -1
		for m in t.materials.size():
			if t.material_name(m) == "DIRT/COMMON":
				terra = m
		var a0: float = t.atrito(terra, fab.pneu)
		var a1: float = t.atrito(terra, com.pneu)
		print("  na terra comum: de fábrica %.2f, Areia Budget %.2f (no asfalto do spawn os dois %.2f)" % [a0, a1, com.mu])
		if terra < 0 or a1 >= a0:
			_falha("areia na terra devia agarrar menos que o de fábrica")
		print("  aro: de fábrica %s, com WHEEL_08 (extra) %s" % [fab.aro, com.aro])
		if not fab.aro.contains("HEAVYCLASS_01") or not com.aro.contains("HEAVYCLASS_08"):
			_falha("a textura do aro não trocou")
		print("teste_pneu: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
		quit()
		return true
	return false


func _medir() -> Dictionary:
	var c = main.car
	var mus: Array = []
	for w in c.wheels:
		mus.append(snappedf(float(w.get("mu", 0.0)), 0.01))
	return {"pneu": c.pneu, "roda": String(c.wheel_front_file), "mu": mus.max(), "aro": _aro(c)}


## textura do aro na roda da frente (material ALLOY / IG_WHEEL_*)
func _aro(c) -> String:
	var aro := ""
	for mi in c.wheels[0].spin_node.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m = mi.get_surface_override_material(i)
			var tx = m.get_shader_parameter("tex") if m is ShaderMaterial else (m.albedo_texture if m is StandardMaterial3D else null)
			if tx:
				var f: String = tx.resource_path.get_file()
				if f.contains("ALLOY") or f.contains("IG_WHEEL"):
					aro = f
	return aro


## aro redondo (NOSSO): a malha ALLOY da roda foi refeita (mais vértices que a
## do jogo, de 12 lados) e nas faces chatas o raio no uv / raio na roda é o
## mesmo em todo vértice (projeção plana: o parafuso não estica)
func _conferir_aro(c, nome: String) -> void:
	var mi: MeshInstance3D = c.wheels[0].get("malha_roda")
	if mi == null or not c._tem("aro_redondo"):
		return
	var orig: Mesh = load(c.wheel_front_file if c.wheels[0].front else c.wheel_rear_file)
	var mesh: Mesh = mi.mesh
	for s in mesh.get_surface_count():
		var m = mesh.surface_get_material(s)
		if not (m is StandardMaterial3D and m.albedo_texture and m.albedo_texture.resource_path.get_file().contains("ALLOY")):
			continue
		var arr := mesh.surface_get_arrays(s)
		var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var Nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var U: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var V0: PackedVector3Array = orig.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		var n0: int = V0.size()
		var do_jogo := {}
		for p in V0:
			do_jogo[p.snapped(Vector3.ONE * 1e-4)] = true
		var faixa := {}
		for i in V.size():
			if absf(Nn[i].x) < 0.99 or do_jogo.has(V[i].snapped(Vector3.ONE * 1e-4)):
				continue                 # só as faces chatas novas (a aba atrás do pneu fica a do jogo)
			var r := Vector2(V[i].y, V[i].z).length()
			if r < 0.05:
				continue
			var k := (U[i] - Vector2(0.5, 0.5)).length() / r
			var lado := signf(Nn[i].x)
			if not faixa.has(lado):
				faixa[lado] = [k, k]
			faixa[lado] = [minf(faixa[lado][0], k), maxf(faixa[lado][1], k)]
		var pior := 0.0
		for l in faixa:
			pior = maxf(pior, faixa[l][1] / faixa[l][0] - 1.0)
		print("  aro redondo (%s): %d vértices (o do jogo %d), uv/raio nas faces chatas varia %.1f%%" % [nome, V.size(), n0, pior * 100.0])
		if V.size() <= n0 * 4 or faixa.size() < 2:
			_falha("%s: o aro não foi refeito (redondo, as 2 faces)" % nome)
		if pior > 0.03:
			_falha("%s: textura do aro não ficou plana (o parafuso estica)" % nome)
