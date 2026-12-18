extends SceneTree
## Borrão de movimento das rodas (NOSSO, carro/visual/roda_borrao.gd): todas as rodas
## do carro usam o shader, o giro do quadro = |ω| x dt (preso em GIRO_MAX) e
## segue a velocidade: parado 0, andando > 0. A roda do jogador tem COPIAS-1
## cópias (borrão da forma: cravos, contorno) escondidas parado e visíveis
## rápido, sem a camada de lama da sujeira. Moto (BIKE_05): o aro raiado
## recortado pelo alfa (o PS2 recorta; sem isso era um disco preto com os
## raios) na roda e nas cópias, e o aro do jogo (sem o aro_redondo, que é do
## aro de 12 lados). Uso:
##   godot --headless --path . -s res://tests/teste_borrao_rodas.gd
var main
var q := 0
var falhas := 0
var parado := 0.0


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _falha(t: String) -> void:
	print("  FALHA: " + t)
	falhas += 1


func _giro() -> float:
	# o giro inteiro do quadro (a roda com cópias borra só a fatia dela)
	var g := 0.0
	for w in main.car.wheels:
		g = maxf(g, main.car.RodaBorrao.giro(w.omega, 1.0 / Engine.physics_ticks_per_second))
	return g


func _process(_d: float) -> bool:
	q += 1
	if q == 10:
		var n := 0
		for w in main.car.wheels:
			var mi: MeshInstance3D = w.get("malha_roda")
			if mi == null:
				_falha("roda sem malha_roda")
				continue
			for i in mi.mesh.get_surface_count():
				if not (mi.get_surface_override_material(i) is ShaderMaterial):
					_falha("material da roda sem o borrão")
			n += 1
		print("  %d rodas com o shader" % n)
		for w in main.car.wheels:
			var fa: Array = w.get("fantasmas", [])
			if fa.size() != main.car.RodaBorrao.COPIAS - 1:
				_falha("roda com %d cópias (esperado %d)" % [fa.size(), main.car.RodaBorrao.COPIAS - 1])
			for f in fa:
				if f.visible:
					_falha("cópia visível parado")
				for c in f.get_children():
					if c.name == "Camada":
						_falha("cópia ganhou a camada de lama")
				# antes dos outros transparentes (a poeira é 0): com prioridade
				# positiva as cópias pintavam a roda por cima da poeira na frente
				for i in f.mesh.get_surface_count():
					var m = f.get_surface_override_material(i)
					if m and (m.render_priority >= 0 or m.render_priority <= main.car.RodaBorrao.PRIORIDADE_LAMA):
						_falha("cópia com render_priority %d (tem que ficar entre a lama e 0)" % m.render_priority)
		parado = _giro()
		main.car.test_input = {"thr": 1.0, "brk": 0.0, "steer": 0.0}
	if q == 160:
		var g := _giro()
		var v: float = main.car.linear_velocity.length() * 3.6
		print("  giro do borrão: parado %.3f rad, a %.0f km/h %.3f rad (máx %.1f)" % [parado, v, g, main.car.RodaBorrao.GIRO_MAX])
		if parado > 0.02:
			_falha("parado devia ser ~0")
		if g <= 0.05:
			_falha("andando devia borrar")
		var vis := 0
		for w in main.car.wheels:
			for f in w.get("fantasmas", []):
				vis += int(f.visible)
		print("  cópias visíveis andando: %d" % vis)
		if g >= main.car.RodaBorrao.GIRO_FANTASMA and vis == 0:
			_falha("rápido as cópias deviam aparecer")
		var ids: Array = main.frota_jogo().map(func(x): return x.id)
		main.car.queue_free()
		main.spawn_vehicle(ids.find("BIKE_05"), main.spawn_point(), deg_to_rad(main.spawn_yaw()))
	if q == 170:
		_moto()
		print("teste_borrao_rodas: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
		quit()
		return true
	return false


func _moto() -> void:
	var car = main.car
	for w in car.wheels:
		var mi: MeshInstance3D = w.get("malha_roda")
		var arq: String = car.wheel_front_file if w.front else car.wheel_rear_file
		if mi == null or mi.mesh.resource_path != arq:
			_falha("moto: roda sem a malha do jogo (%s)" % (mi.mesh.resource_path if mi else "sem malha"))
			continue
		var cortes := 0
		var aro := 0
		for i in mi.mesh.get_surface_count():
			var m = mi.get_surface_override_material(i)
			var tex = m.get_shader_parameter("tex") if m is ShaderMaterial else null
			if tex and String(tex.resource_path).contains("IG_WHEEL_MX"):
				aro += 1
				if m.get_shader_parameter("corte") == null:
					_falha("moto: aro raiado sem o recorte")
			if m is ShaderMaterial and m.get_shader_parameter("corte") != null:
				cortes += 1
		var fc := 0
		for f in w.get("fantasmas", []):
			for i in f.mesh.get_surface_count():
				var m = f.get_surface_override_material(i)
				if m is ShaderMaterial and m.get_shader_parameter("corte") != null:
					fc += 1
		print("  moto roda %s: %d superfícies recortadas (aro %d), cópias recortadas %d" % ["frente" if w.front else "trás", cortes, aro, fc])
		if aro < 1:
			_falha("moto: roda sem o aro IG_WHEEL_MX")
		if fc != cortes * (car.RodaBorrao.COPIAS - 1):
			_falha("moto: cópias sem o recorte (%d de %d)" % [fc, cortes * (car.RodaBorrao.COPIAS - 1)])
