extends "res://carro/camadas/carro_pneus.gd"
## Rodas e casco: mola, amortecedor e contato com o chão (o C++ faz a mesma
## conta em fisica_cpp/src/rodas.cpp), esferas do casco e das rodas, batida
## e água.
## Camadas do car.gd, de baixo pra cima (uma só chama as de baixo): carro_base,
## carro_materiais, carro_rodas_visual, carro_cabine, carro_modelo,
## carro_efeitos, carro_motor, carro_pneus, carro_rodas, carro_atv,
## carro_dados, car.gd.


## casco de colisão contra o mundo = as ESFERAS do VehicleWorld.hsc do jogo
## pelo id do veículo (tools/casco.py -> data/vehicles/<id>_casco.json). Os
## planos do arquivo não entram: nos save states do Fireball de lado e
## capotado (out/2026) o contato do corpo cai exatamente na superfície de uma
## esfera, num caso 3.4 cm FORA dos planos. Até out/2026 era uma caixa de 2.1
## x 0.8 x 4.8 m igual pra todos (o teto dos trucks ficava 1 m acima dela).
## Sem o .json volta a caixa
func _casco() -> void:
	var path := "res://data/vehicles/%s_casco.json" % vehicle_id.to_lower()
	var info = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if info is Dictionary and info.has("esferas"):
		var i := 0
		for e in info.esferas:
			var cs := CollisionShape3D.new()
			cs.name = "Casco%d" % i
			var sph := SphereShape3D.new()
			sph.radius = e[3]
			cs.shape = sph
			cs.position = corpo(Vector3(e[0], e[1], e[2]))
			add_child(cs)
			i += 1
		return
	push_warning("sem %s: casco de colisão genérico (rode tools/casco.py)" % path)
	var shape := CollisionShape3D.new()
	shape.name = "Casco"
	var box := BoxShape3D.new()
	box.size = Vector3(2.1, 0.8, 4.8)
	shape.shape = box
	shape.position = Vector3(0, 0.95, 0)
	add_child(shape)



## roda como esfera (0x248768, Cosine_maximum_collision_angle): contato com o
## chão até ~50° do eixo da suspensão é da mola; fora disso (carro de lado,
## capotado, roda batendo de lado) a roda vira uma esfera do raio dela e bate
## como o corpo. Fireball de lado (save state do Matheus, out/2026): um dos 2
## contatos do corpo fica a 0.567 m do centro da roda dianteira = o raio dela.
## Até out/2026 a roda de lado entrava no chão
func _esferas_das_rodas() -> void:
	for w in wheels:
		var cs := CollisionShape3D.new()
		cs.name = "Roda" + ("F" if w.front else "T") + ("E" if w.left else "D")
		var sph := SphereShape3D.new()
		sph.radius = w.r
		cs.shape = sph
		cs.disabled = true
		cs.position = Vector3(w.px, w.y0, w.pz)
		add_child(cs)
		w.esfera = cs
		var q := SphereShape3D.new()
		q.radius = w.r + 0.03                # acha o chão um pouco antes de encostar
		w.esfera_teste = q



## liga a esfera de cada roda quando o chão perto dela está fora do cone da
## suspensão (chamado a cada passo, depois do contato das molas)
func _passo_esferas_rodas(space: PhysicsDirectSpaceState3D, up: Vector3) -> void:
	for w in wheels:
		var cs: CollisionShape3D = w.get("esfera")
		if cs == null:
			continue
		var c := Vector3(w.px, w.y0 + clampf(w.x, w.min, w.max), w.pz)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = w.esfera_teste
		q.transform = Transform3D(Basis(), global_transform * c)
		q.exclude = [get_rid()] + outros_carros
		var info := space.get_rest_info(q)
		# roda de lado na cerca: o jogo mede pelo 0x153390 (0x154088, rodas)
		# antes do contato; quebrou, a esfera não liga (senão vira parede)
		if objetos and not info.is_empty() and (info.normal as Vector3).dot(up) < w.cos_max \
				and objetos.roda_na_cerca(instance_from_id(info.collider_id), info.point, info.normal):
			q.exclude = q.exclude + [info.rid]
			info = space.get_rest_info(q)
		var off: bool = info.is_empty() or (info.normal as Vector3).dot(up) >= w.cos_max
		# CPU: mexer na forma (posição, disabled) atualiza o corpo no motor de
		# física; só quando ela está ligada / quando o estado muda (até nov/2026
		# era a cada passo nas 4 rodas dos 8 carros). O efeito é o mesmo
		if not off:
			cs.position = c
		if off != w.get("esfera_off", true) or off != cs.disabled:
			cs.set_deferred("disabled", off)
			w.esfera_off = off



## Mola do jogo (0x248a80): F = k x curva(x normalizado) x x, em kN.
## Normaliza por Maximum_position comprimindo e por Minimum_position esticando;
## esticada (x < 0) com a roda no chão, ela puxa o carro pra baixo.
func _spring(w: Dictionary, x: float) -> float:
	var u := 0.0
	if x >= 0.0 and w.max > 0.0:
		u = x / w.max
	elif x < 0.0 and w.min < 0.0:
		u = x / w.min
	return w.k * VehicleData.sample(w.kc, u) * x * 1000.0



func _damper(w: Dictionary, v: float) -> float:
	return w.c * VehicleData.sample(w.dc, absf(v)) * v * 1000.0



## 0x2484c8: curso de cada roda anda com a massa dela, com a força do passo
## anterior (no chão, a mola + amortecedor guardados em w.f). No ar a mola e
## o amortecedor levam a roda de volta pro meio (x = 0)
func _integra_rodas(dt: float) -> void:
	for w in wheels:
		var fw: float
		if w.hit:
			fw = -w.f
		else:
			var damp: float = -_damper(w, w.v)
			var dv: float = damp / w.mw * dt
			if absf(dv) > absf(w.v) and absf(dv) > 1e-6:
				damp *= absf(w.v / dv)
			fw = -_spring(w, w.x) + damp
		w.v = clampf(w.v + fw / w.mw * dt, -w.vmax, w.vmax)
		w.x = clampf(w.x + w.v * dt, w.min, w.max)



## 0x23f6c0: soma correções de posição; no mesmo sentido fica a maior
func _add_corr(c: Vector3, d: Vector3) -> Vector3:
	for i in 3:
		if signf(c[i]) == signf(d[i]) or c[i] == 0.0:
			if absf(d[i]) > absf(c[i]):
				c[i] = d[i]
		else:
			c[i] += d[i]
	return c



func _solve_static(w: Dictionary, f_load: float) -> float:
	var lo := 0.0
	var hi: float = w.max
	for i in 40:
		var mid := (lo + hi) * 0.5
		if _spring(w, mid) < f_load:
			lo = mid
		else:
			hi = mid
	return lo



## Rodas e molas no GDScript (sem a biblioteca C++; fisica_cpp/src/rodas.cpp é
## a mesma conta). Resultado em _r_* pro _physics_process.
var _r_com_w := Vector3.ZERO
var _r_n_sum := Vector3.ZERO
var _r_rear_g := 0
var _r_h_sum := 0.0
var _r_corr := Vector3.ZERO
func _rodas_gd(dt: float, space: PhysicsDirectSpaceState3D, up: Vector3) -> void:
	_integra_rodas(dt)
	var com_w := global_transform * center_of_mass
	grounded = 0
	var n_sum := Vector3.ZERO
	var rear_g := 0
	var h_sum := 0.0
	var corr := Vector3.ZERO                # correção de posição (batente), 0x23f6c0
	var ignorar: Array = objetos.ignorar_roda() if objetos else []
	# a mesma consulta pras 4 rodas (CPU: montar a lista uma vez por passo)
	var excluir: Array[RID] = [get_rid()]
	excluir.append_array(ignorar)
	excluir.append_array(outros_carros)
	var q := PhysicsRayQueryParameters3D.new()
	for w in wheels:
		var attach: Vector3 = global_transform * Vector3(w.px, w.y0, w.pz)
		var top: Vector3 = global_transform * Vector3(w.px, w.y0 + w.max, w.pz)
		var reach: float = (w.max - w.min) + w.r / maxf(w.cos_max, 0.3) + 0.05
		q.from = top
		q.to = top - up * reach
		q.exclude = excluir
		var hit := space.intersect_ray(q)
		# roda na cerca (0x154088 -> 0x153390): quebrou, o raio passa por ela
		if objetos and not hit.is_empty() and objetos.roda_na_cerca(hit.collider, hit.position, hit.normal):
			var mais: Array[RID] = excluir.duplicate()
			mais.append(hit.rid)
			q.exclude = mais
			hit = space.intersect_ray(q)
		w.hit = false
		var pen := 0.0
		if not hit.is_empty():
			var hn0: Vector3 = hit.normal
			# 0x248768 / 0x248a80: a roda é uma esfera no cubo (no curso atual);
			# quanto ela entra no chão vai pela NORMAL e soma no curso x
			# cos(normal, eixo da suspensão). Com o carro reto é o mesmo que medir
			# pelo eixo; a moto deitada (até 55°) só fica no chão assim
			var cubo: Vector3 = global_transform * Vector3(w.px, w.y0 + w.x, w.pz)
			var c: float = hn0.dot(up)
			pen = (w.r - (cubo - hit.position).dot(hn0)) * c
			w.hit = pen > 0.0 and c >= w.cos_max
		if not w.hit:
			w.f = 0.0
			continue
		var hp: Vector3 = hit.position
		var hn: Vector3 = hit.normal
		w.point = hp
		w.normal = hn
		if terrain:
			w.mat = terrain.material_at(hp.x, hp.z)
			w.mu = terrain.atrito(w.mat, pneu)
			w.amort = terrain.amortecimento(w.mat)
		grounded += 1
		n_sum += hn
		if not w.front:
			rear_g += 1
		h_sum += (com_w - hp).dot(up)
		w.x += pen
		if w.x > w.max:
			# batente: o jogo empurra o carro pra fora, sem mexer na velocidade
			corr = _add_corr(corr, hn * (w.x - w.max))
			w.x = w.max
		var vp: Vector3 = linear_velocity + angular_velocity.cross(attach - com_w)
		w.v = clampf(-hn.dot(vp) * hn.dot(up), -w.vmax, w.vmax)
		var f_s: float = _spring(w, w.x) + _damper(w, w.v)
		w.f = f_s
		apply_force(hn * f_s, attach - global_position)
		# roda em cima de corpo solto (fardo, peça da cerca): a reação vai
		# nele, senão ele vira rampa fixa (no jogo é contato entre os dois)
		if hit.collider is RigidBody3D and f_s > 0.0:
			(hit.collider as RigidBody3D).sleeping = false
			(hit.collider as RigidBody3D).apply_force(-hn * f_s, hp - (hit.collider as RigidBody3D).global_position)

	_r_com_w = com_w
	_r_n_sum = n_sum
	_r_rear_g = rear_g
	_r_h_sum = h_sum
	_r_corr = corr



## 0x215140: maior velocidade na normal dos contatos do casco no último passo,
## com a velocidade do ponto de antes desse passo (_v_antes, _w_antes)
func _batida_passo() -> void:
	batida = 0.0
	contato_som = {}
	contato_forte = {}
	contatos = 0
	var st := PhysicsServer3D.body_get_direct_state(get_rid())
	if st:
		contatos = st.get_contact_count()
		var com := global_transform * center_of_mass
		for i in st.get_contact_count():
			var vp := _v_antes + _w_antes.cross(st.get_contact_local_position(i) - com)
			batida = maxf(batida, absf(vp.dot(st.get_contact_local_normal(i))))
			_contato_forte(st, i, com, vp)
			if _contato_mundo(st, i, true):
				var vn := absf(vp.dot(st.get_contact_local_normal(i)))
				if contato_som.is_empty() or vn > contato_som.vn:
					contato_som = {"vn": vn, "r": st.get_contact_local_position(i) - com, "mat": true}
			if lascas and _contato_mundo(st, i):
				# 0x1515e0 -> 0x3bbd60: contato do casco com o mundo fixo (par 2 x 0),
				# normal saindo do que foi batido, velocidade do corpo de antes do passo
				var p := st.get_contact_local_position(i)
				var n := st.get_contact_local_normal(i)
				if n.dot(com - p) < 0.0:
					n = -n
				lascas.batida(p, n, _v_antes)
	# outro carro (carro/fisica/batida_carros.gd): som com o patch Vehicle e tremida
	if not _contato_carro.is_empty():
		contatos += 1
		batida = maxf(batida, _contato_carro.vn)
		if contato_som.is_empty() or _contato_carro.vn > contato_som.vn:
			contato_som = _contato_carro
		if contato_forte.is_empty() or _contato_carro.vn > contato_forte.vn:
			contato_forte = _contato_carro
		_contato_carro = {}
	_v_prev = _v_antes
	_w_prev = _w_antes
	_v_antes = linear_velocity
	_w_antes = angular_velocity



## 0x215248: guarda o contato do casco (esferas e rodas de lado, a lista
## corpo+0x1f0) mais forte pela velocidade na normal. outro = o objeto batido
## (cerca, fardo); chão, relevo e parede fixa = null (+0x34 = 0 no jogo)
func _contato_forte(st: PhysicsDirectBodyState3D, i: int, com: Vector3, vp: Vector3) -> void:
	var dono := shape_find_owner(st.get_contact_local_shape(i))
	var no = shape_owner_get_owner(dono) if dono >= 0 else null
	if no == null:
		return
	var nome := String(no.name)
	if not (nome.begins_with("Casco") or nome.begins_with("Roda")):
		return
	var p := st.get_contact_local_position(i)
	var n := st.get_contact_local_normal(i)
	if n.dot(com - p) < 0.0:
		n = -n
	var vn := absf(vp.dot(n))
	if not contato_forte.is_empty() and vn <= contato_forte.vn:
		return
	var outro = st.get_contact_collider_object(i)
	if outro is StaticBody3D and String(outro.name) != "Cerca":
		outro = null
	contato_forte = {"vn": vn, "n": n, "r": p - com, "outro": outro, "carro": false}



## contato do CASCO (não a esfera da roda) com o mundo fixo: relevo e colisão
## dos objetos (StaticBody), sem cerca que quebra nem corpo solto (fardo)
## (com_rodas: a esfera da roda de lado também conta, pro som)
func _contato_mundo(st: PhysicsDirectBodyState3D, i: int, com_rodas := false) -> bool:
	var dono := shape_find_owner(st.get_contact_local_shape(i))
	var no = shape_owner_get_owner(dono) if dono >= 0 else null
	if no == null:
		return false
	var nome := String(no.name)
	if not (nome.begins_with("Casco") or (com_rodas and nome.begins_with("Roda"))):
		return false
	var outro = st.get_contact_collider_object(i)
	return outro is StaticBody3D and String(outro.name) != "Cerca"



## 0x201c20: profundidade de cada roda na água (fundo = centro - raio em y, no
## mundo) pela caixa da água (objetos_rx01.agua_em = 0x1bb098); a água que fica
## é a da última roda, testando antes a do quadro anterior
func _agua_passo() -> void:
	var ant = agua
	agua = null
	if objetos == null or objetos.aguas.is_empty():
		return
	var xf := global_transform
	for i in mini(wheels.size(), agua_prof.size()):
		var w: Dictionary = wheels[i]
		var c: Vector3 = xf * Vector3(w.px, w.y0 + w.x, w.pz)
		var r: Array = objetos.agua_em(c - Vector3(0, w.r, 0), ant)
		agua = r[0]
		agua_prof[i] = r[1]
