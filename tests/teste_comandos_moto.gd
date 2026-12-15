extends SceneTree
## Comandos da moto se mexendo (melhoria nossa, comandos_moto, dez/2026):
## manopla do acelerador, manetes de freio e embreagem com os dedos e os
## pedais de freio e câmbio com os pés (carro/visual/comandos_moto.gd).
## Abre o treino livre e confere nas 12 motos (as 10 e as 2 antigas, bônus),
## com o piloto pilotando (pés nas pedaleiras, como o print_tela ANDANDO=1) e
## os comandos fixos:
##  - a malha do guidão se divide: manopla (48 faces) e as 2 manetes (40);
##    nas antigas manopla de 51 e manetes de 20 (FACES), o guidão fica sem
##    elas, e as peças ficam presas na malha do guidão;
##  - manopla gira CURSO_ACEL acelerando e a mão gira junto (MAO_ACEL);
##    manetes puxam CURSO_MANETE com a ponta vindo pro piloto (z -, pra
##    manopla: a 1ª versão jogava pra frente) e a ponta do indicador das 2
##    mãos (Comandos.DEDOS, o resto fica fechado na manopla) chega na frente
##    da manete (< 1.5 cm do alvo) e a pele dele encosta nela (até 2.5 mm,
##    5.5 nas antigas, e no máximo 3 vértices dentro);
##  - mola crítica: o botão apertado e solto anda sem passar de 0..1 e
##    assenta (manete, dedo e manopla), parado as manetes ficam soltas;
##  - pedais pela pele das botas (os triângulos da bota na pose de agora):
##    sapata do freio por baixo da sola (vão de 0 a 8 mm parado, o mesmo
##    freando: o pé rola na pedaleira junto, no mesmo eixo), pontinha do
##    câmbio por cima do dedão (0 a 10 mm, subindo e descendo a marcha), os
##    braços dos pedais sem entrar na bota (folga da quina da barra);
##  - a perna acompanha o pé (IK): o quadril fica, o tornozelo anda em volta
##    do eixo da pedaleira e o pé gira o ângulo do pedal (10° freando, 6°
##    no câmbio);
##  - o toque do câmbio: sobe e volta em TROCA, nada sem o pé na pedaleira;
##  - ATV não tem (ATV_10).
## Uso: godot --headless --path . -s res://tests/teste_comandos_moto.gd

const Main := preload("res://main.gd")
const Comandos := preload("res://carro/visual/comandos_moto.gd")
## faces da manopla direita e das 2 manetes, por moto (pela pasta)
const FACES := {"BIKE_BONUS_01": [51, 20, 20], "BIKE_BONUS_02": [51, 20, 20]}

var main
var lista: Array = []
var i := -1
var f := 0
var f0 := 0
var fis0 := 0                     # quadros de física no spawn
var t0 := -1                      # quadro em que a moto assentou (as etapas contam dali)
var etapa := 0
var falhas := 0
var piores := {}                  # medida -> [menor, maior]
var _pele := {}                   # cache por malha: posição, ossos, pesos, lado de cada vértice


func _initialize() -> void:
	# pela pasta: as motos antigas (bônus) têm o id da Racoon e da Seismo
	for v in Main.MOTOS:
		lista.append(String(v.dir).get_file().to_upper())
	lista.append("ATV_10")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _faixa(nome: String, v: float, lo: float, hi: float) -> void:
	if not piores.has(nome):
		piores[nome] = [INF, -INF]
	piores[nome][0] = minf(piores[nome][0], v)
	piores[nome][1] = maxf(piores[nome][1], v)
	if v < lo or v > hi or is_nan(v):
		_falha("%s %s = %.4f (fora de %.4f..%.4f)" % [lista[i], nome, v, lo, hi])


func _process(_dt: float) -> bool:
	f += 1
	if i < 0 or etapa == 99:
		i += 1
		if i >= lista.size():
			for k in piores:
				print("  %-26s %+.4f .. %+.4f" % [k, piores[k][0], piores[k][1]])
			print("teste_comandos_moto: %s" % ("ok" if falhas == 0 else "FALHA"))
			return true
		var ids: Array = Main.frota_jogo().map(func(x): return String(x.dir).get_file().to_upper())
		main.car.queue_free()
		main.spawn_vehicle(ids.find(lista[i]), main.spawn_point(), deg_to_rad(main.spawn_yaw()))
		f0 = f
		fis0 = Engine.get_physics_frames()
		t0 = -1
		etapa = 0
		return false
	var car = main.car
	# pés nas pedaleiras (parado ele põe no chão) e no chão: preso no carro,
	# depois da conta do quadro (aqui o carro ainda somava 1.9 x dt no 7)
	car.piloto_moto_fixo = {7: 0.0, 3: 0.0}
	var cm = car.comandos_moto
	# ATV: sem os comandos
	if lista[i].begins_with("ATV"):
		if f - f0 >= 3:
			print("%s: comandos_moto %s (esperado nenhum)" % [lista[i], cm != null])
			if cm != null:
				_falha("%s com comandos da moto" % lista[i])
			etapa = 99
		return false
	if f - f0 == 2:
		if cm == null:
			_falha("%s sem comandos_moto" % lista[i])
			etapa = 99
			return false
		cm.fixo = PackedFloat32Array([0, 0, 0, 0])
	if cm == null:
		return false
	# espera a moto cair do spawn e parar (2 s de física; sem tela os quadros
	# voam e a pose do piloto caindo é outra)
	if t0 < 0:
		if Engine.get_physics_frames() - fis0 >= 100 and car.linear_velocity.length() < 0.05:
			t0 = f
		elif Engine.get_physics_frames() - fis0 > 600:
			_falha("%s não parou (%.2f m/s)" % [lista[i], car.linear_velocity.length()])
			etapa = 99
		return false
	# cada etapa: fixa os comandos e confere 3 quadros depois (a pose já com eles)
	var t := f - t0
	if t == 3:
		_malha(car, cm)
		_parado(car, cm)
		cm.fixo = PackedFloat32Array([0, 1, 1, 0])
	elif t == 7:
		_freio(car, cm)
		cm.fixo = PackedFloat32Array([1, 0, 0, 0])
	elif t == 11:
		_acelerador(car, cm)
		cm.fixo = PackedFloat32Array([0, 0, 0, 1])
	elif t == 15:
		_pedal_cambio(car, cm, "subindo")
		cm.fixo = PackedFloat32Array([0, 0, 0, -1])
	elif t == 19:
		_pedal_cambio(car, cm, "descendo")
		_toque(car, cm)
		cm.fixo = PackedFloat32Array([0, 0, 0, 0])
		etapa = 99
	return false


# ---- malha do guidão ----

func _malha(car, cm) -> void:
	var tris := func(m: Mesh) -> int:
		var n := 0
		for s in m.get_surface_count():
			n += (m.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		return n
	var orig: Mesh = null
	for m in Comandos._cache:
		if Comandos._cache[m] == cm.div:
			orig = m
	var n_m: int = tris.call(cm.div.manopla.malha)
	var n_d: int = tris.call(cm.div.manete_d.malha)
	var n_e: int = tris.call(cm.div.manete_e.malha)
	var n_g: int = tris.call(cm.mi.mesh)
	var n_o: int = tris.call(orig) if orig else -1
	print("%s: guidão %d faces = %d + manopla %d + manetes %d e %d" % [lista[i], n_o, n_g, n_m, n_d, n_e])
	var esp: Array = FACES.get(lista[i], [48, 40, 40])
	if n_m != esp[0] or n_d != esp[1] or n_e != esp[2] or n_o != n_g + n_m + n_d + n_e:
		_falha("%s: divisão do guidão errada" % lista[i])
	if cm.get_parent() != car.susp_vis.truck.Handlebar.mi or cm.manopla.get_parent() != cm:
		_falha("%s: peças fora da malha do guidão" % lista[i])


# ---- pele das botas (frame dos pedais = frame do jogo) ----

## triângulos da bota de cada lado ("right" / "left") na pose de agora
func _botas(car) -> Dictionary:
	var pil = car.piloto
	var sk: Skeleton3D = pil.skel
	var mi: MeshInstance3D = pil.malha
	var m: ArrayMesh = mi.mesh
	var skin: Skin = mi.skin
	if not _pele.has(m):
		var pes := {}
		for lado in ["right", "left"]:
			pes[sk.find_bone(lado + "_foot")] = lado
			pes[sk.find_bone(lado + "_toe")] = lado
		var sups := []
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			if a[Mesh.ARRAY_BONES] == null:
				continue
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bo = a[Mesh.ARRAY_BONES]
			var we = a[Mesh.ARRAY_WEIGHTS]
			var nb: int = bo.size() / vs.size()
			var lado_v := []
			var ossos := []
			for v in vs.size():
				var wl := {"right": 0.0, "left": 0.0}
				var ov := []
				for j in nb:
					var w: float = we[v * nb + j]
					if w <= 0.0:
						continue
					var bind: int = bo[v * nb + j]
					var bone := skin.get_bind_bone(bind)
					if bone < 0:
						bone = sk.find_bone(skin.get_bind_name(bind))
					ov.append([bind, bone, w])
					if pes.has(bone):
						wl[pes[bone]] += w
				ossos.append(ov)
				lado_v.append("right" if wl.right > 0.5 else ("left" if wl.left > 0.5 else ""))
			var tri := {"right": PackedInt32Array(), "left": PackedInt32Array()}
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for t in range(0, ix.size(), 3):
				for lado in ["right", "left"]:
					if lado_v[ix[t]] == lado or lado_v[ix[t + 1]] == lado or lado_v[ix[t + 2]] == lado:
						tri[lado].append_array([ix[t], ix[t + 1], ix[t + 2]])
			sups.append({"vs": vs, "ossos": ossos, "tri": tri})
		_pele[m] = sups
	var inv: Transform3D = car.espelho.get_node("Pedais").global_transform.affine_inverse() * sk.global_transform
	var out := {"right": PackedVector3Array(), "left": PackedVector3Array()}
	for sp in _pele[m]:
		var pos := {}
		for lado in ["right", "left"]:
			for v in (sp.tri[lado] as PackedInt32Array):
				if not pos.has(v):
					var p := Vector3.ZERO
					for o in sp.ossos[v]:
						p += o[2] * ((sk.get_bone_global_pose(o[1]) * skin.get_bind_pose(o[0])) * sp.vs[v])
					pos[v] = inv * p
				out[lado].append(pos[v])
	return out


## pele do dedo (vértices com mais da metade do peso nos ossos dele) na pose
## de agora, no global
func _pele_dedo(car, prefixo: String) -> PackedVector3Array:
	var pil = car.piloto
	var sk: Skeleton3D = pil.skel
	var mi: MeshInstance3D = pil.malha
	var m: ArrayMesh = mi.mesh
	var skin: Skin = mi.skin
	var out := PackedVector3Array()
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		if a[Mesh.ARRAY_BONES] == null:
			continue
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bo = a[Mesh.ARRAY_BONES]
		var we = a[Mesh.ARRAY_WEIGHTS]
		var nb: int = bo.size() / vs.size()
		for v in vs.size():
			var wd := 0.0
			var p := Vector3.ZERO
			for j in nb:
				var w: float = we[v * nb + j]
				if w <= 0.0:
					continue
				var bind: int = bo[v * nb + j]
				var bone := skin.get_bind_bone(bind)
				if bone < 0:
					bone = sk.find_bone(skin.get_bind_name(bind))
				if sk.get_bone_name(bone).begins_with(prefixo):
					wd += w
				p += w * ((sk.get_bone_global_pose(bone) * skin.get_bind_pose(bind)) * vs[v])
			if wd > 0.5:
				out.append(sk.global_transform * p)
	return out


## menor distância dos pontos à malha da manete (x) e quantos ficam dentro
## dela (y: o raio cruza a malha um número ímpar de vezes)
static func _vao_manete(pts: PackedVector3Array, manete: Node3D) -> Vector2:
	var tris := PackedVector3Array()
	for mi in manete.find_children("*", "MeshInstance3D", true, false):
		var gt: Transform3D = mi.global_transform
		for s in mi.mesh.get_surface_count():
			var a = mi.mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ix = a[Mesh.ARRAY_INDEX]
			if ix == null or ix.size() == 0:
				ix = PackedInt32Array(range(vs.size()))
			for t in ix:
				tris.append(gt * vs[t])
	var vao := INF
	var dentro := 0
	var dirv := Vector3(0.3, 0.9, 0.31).normalized()
	for p in pts:
		var cruza := 0
		for t in range(0, tris.size(), 3):
			vao = minf(vao, _mais_perto(p, tris[t], tris[t + 1], tris[t + 2]).distance_to(p))
			if Geometry3D.ray_intersects_triangle(p, dirv, tris[t], tris[t + 1], tris[t + 2]) != null:
				cruza += 1
		if cruza % 2 == 1:
			dentro += 1
	return Vector2(vao, dentro)


## ponto do triângulo mais perto de p (Ericson, Real-Time Collision Detection 5.1.5)
static func _mais_perto(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp := p - c
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var den := 1.0 / (va + vb + vc)
	return a + ab * (vb * den) + ac * (vc * den)


## primeiro triângulo no raio (distância; INF sem)
static func _raio(tris: PackedVector3Array, de: Vector3, dir: Vector3) -> float:
	var melhor := INF
	for t in range(0, tris.size(), 3):
		var h = Geometry3D.ray_intersects_triangle(de, dir, tris[t], tris[t + 1], tris[t + 2])
		if h != null:
			melhor = minf(melhor, (h as Vector3).distance_to(de))
	return melhor


## dentro da bota: o raio pra baixo cruza a malha um número ímpar de vezes
static func _dentro(tris: PackedVector3Array, p: Vector3) -> bool:
	var n := 0
	for t in range(0, tris.size(), 3):
		if Geometry3D.ray_intersects_triangle(p, Vector3.DOWN, tris[t], tris[t + 1], tris[t + 2]) != null:
			n += 1
	return n % 2 == 1


## ponto mais perto no triângulo (Ericson, Real-Time Collision Detection 5.1.5)
static func _perto_tri(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp := p - c
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var den := 1.0 / (va + vb + vc)
	return a + ab * (vb * den) + ac * (vc * den)


## distância com sinal até a bota (- = dentro). A bota tem triângulo
## degenerado (dá NaN): minf(d, NaN) fica com o NaN e o mínimo saía só dos
## triângulos depois dele
static func _dist(tris: PackedVector3Array, p: Vector3) -> float:
	var d := INF
	for t in range(0, tris.size(), 3):
		var dd := p.distance_to(_perto_tri(p, tris[t], tris[t + 1], tris[t + 2]))
		if dd < d:
			d = dd
	return -d if _dentro(tris, p) else d


## folga da linha (pontos a cada ~1 cm) até a bota, menos o raio da quina da barra
static func _folga_linha(tris: PackedVector3Array, pts: Array, raio: float) -> float:
	var pior := INF
	for k in pts.size() - 1:
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[k + 1]
		var n := maxi(2, int(a.distance_to(b) / 0.01))
		for j in n + 1:
			pior = minf(pior, _dist(tris, a.lerp(b, float(j) / n)) - raio)
	return pior


## vão da sapata: do topo (meio e 4 cantos a 40%) até a sola, na normal dela
func _vao_sapata(cm, botas: Dictionary) -> Vector2:
	var pf: Node3D = cm.pedal_freio
	var y := Comandos.FREIO_SAPATA_N.normalized()
	var x := (Vector3.RIGHT - y * y.x).normalized()
	var b := pf.transform.basis * Basis(x, y, x.cross(y))
	var c := pf.transform * (Comandos.FREIO_SAPATA_C - Comandos.FREIO_PIVO)
	var vao := Vector2(INF, -INF)
	for q in [Vector2.ZERO, Vector2(-0.4, -0.4), Vector2(0.4, -0.4), Vector2(-0.4, 0.4), Vector2(0.4, 0.4)]:
		var topo := c + b * Vector3(q.x * Comandos.FREIO_SAPATA.x, Comandos.FREIO_SAPATA.y * 0.5, q.y * Comandos.FREIO_SAPATA.z)
		var d := _raio(botas.right, topo - b.y * 0.01, b.y) - 0.01
		vao = Vector2(minf(vao.x, d), maxf(vao.y, d))
	return vao


## vão da pontinha do câmbio até a bota (5 pontos no eixo dela, menos o raio)
func _vao_pino(cm, botas: Dictionary) -> float:
	var pc: Node3D = cm.pedal_cambio
	var meio := pc.transform * (Comandos.CAMBIO_PONTA - Comandos.CAMBIO_PIVO)
	var lado := pc.transform.basis.x * Comandos.CAMBIO_PINO.y * 0.45
	var vao := INF
	for j in 5:
		vao = minf(vao, _dist(botas.left, meio + lado * (j / 2.0 - 1.0)) - Comandos.CAMBIO_PINO.x)
	return vao


## quadril, tornozelo e base do pé de cada lado (frame dos pedais)
func _perna(car) -> Dictionary:
	var sk: Skeleton3D = car.piloto.skel
	var inv: Transform3D = car.espelho.get_node("Pedais").global_transform.affine_inverse() * sk.global_transform
	var out := {}
	for lado in ["right", "left"]:
		var pe: Transform3D = inv * sk.get_bone_global_pose(sk.find_bone(lado + "_foot"))
		out[lado] = [inv * sk.get_bone_global_pose(sk.find_bone(lado + "_thigh")).origin, pe.origin, pe.basis.orthonormalized()]
	return out


## o pé girou "ang" em volta do eixo da pedaleira e a perna foi junto: a
## pose do jogo de agora sem e com os comandos (refaz o que o carro faz no
## quadro: pose_moto e _comandos_piloto_moto)
func _confere_perna(car, lado: String, ang: float, nome: String) -> void:
	car.piloto.pose_moto(car.piloto_moto, car._alvos_maos_atv(), [])
	var p0: Array = _perna(car)[lado]
	car._comandos_piloto_moto(0.0)
	var p1: Array = _perna(car)[lado]
	var piv := Comandos.pivo_pe(0 if lado == "right" else 1)
	var r := Basis(Vector3.RIGHT, ang)
	var giro: float = ((p1[2] as Basis) * (r * (p0[2] as Basis)).inverse()).get_rotation_quaternion().get_angle()
	var tornozelo: float = (p1[1] as Vector3).distance_to(piv + r * ((p0[1] as Vector3) - piv))
	var quadril: float = (p1[0] as Vector3).distance_to(p0[0])
	print("%s %s: pé %.2f° (fora do giro %.3f°), tornozelo a %.4f do arco, quadril andou %.5f" % [lista[i], nome,
		rad_to_deg(ang), rad_to_deg(giro), tornozelo, quadril])
	_faixa("pé fora do giro (°) " + nome, rad_to_deg(giro), 0.0, 0.5)
	_faixa("tornozelo x arco " + nome, tornozelo, 0.0, 0.001)
	_faixa("quadril andou " + nome, quadril, 0.0, 0.0001)


# ---- etapas ----

func _parado(car, cm) -> void:
	_faixa("manete do freio parado (°)", rad_to_deg(cm.manete_d.basis.get_rotation_quaternion().get_angle()), 0.0, 0.01)
	_faixa("manete da embreagem parado (°)", rad_to_deg(cm.manete_e.basis.get_rotation_quaternion().get_angle()), 0.0, 0.01)
	_mola(car, cm)
	_emb_troca(car, cm)
	var botas := _botas(car)
	var vs := _vao_sapata(cm, botas)
	var vp := _vao_pino(cm, botas)
	var braco := [Comandos.FREIO_PIVO]
	braco.append_array(Comandos.FREIO_BRACO)
	var fb := _folga_linha(botas.right, braco, 0.0086)
	var fa := _folga_linha(botas.left, [Comandos.CAMBIO_PIVO, Comandos.CAMBIO_PONTA + Vector3(Comandos.CAMBIO_PINO.y * 0.5, 0, 0)], 0.0081)
	print("%s parado: sapata %.4f..%.4f, pontinha %.4f, braço do freio %+.4f, alavanca %+.4f" % [lista[i], vs.x, vs.y, vp, fb, fa])
	_faixa("sapata parado", vs.x, 0.0, 0.008)
	_faixa("sapata parado (maior)", vs.y, 0.0, 0.008)
	_faixa("pontinha parado", vp, 0.0, 0.01)
	_faixa("braço do freio", fb, 0.0, 1.0)
	_faixa("alavanca do câmbio", fa, 0.0, 1.0)


func _freio(car, cm) -> void:
	var botas := _botas(car)
	var vs := _vao_sapata(cm, botas)
	_faixa("sapata freando", vs.x, -0.001, 0.009)
	_faixa("sapata freando (maior)", vs.y, -0.001, 0.009)
	_faixa("manete do freio (°)", rad_to_deg(cm.manete_d.basis.get_rotation_quaternion().get_angle()), 11.9, 12.1)
	_faixa("manete da embreagem (°)", rad_to_deg(cm.manete_e.basis.get_rotation_quaternion().get_angle()), 11.9, 12.1)
	# a ponta vem pro piloto (z -, 3.3 cm: manete de ~16 cm a 12°; a manopla fica a 1.6 cm)
	for lado in [["freio", cm.manete_d, cm.div.manete_d], ["embreagem", cm.manete_e, cm.div.manete_e]]:
		var ponta: Vector3 = lado[2].ponta
		var puxada: Vector3 = (lado[1] as Node3D).basis * ponta
		_faixa("ponta da manete do %s z (m)" % lado[0], puxada.z - ponta.z, -0.04, -0.02)
	# pontas dos dedos x alvo (a frente da manete na altura do nó)
	var pil = car.piloto
	var sk: Skeleton3D = pil.skel
	var pior := 0.0
	for lado in [["right", cm.manete_d, cm.div.manete_d], ["left", cm.manete_e, cm.div.manete_e]]:
		var gx: Transform3D = (lado[1] as Node3D).global_transform
		for dedo in Comandos.DEDOS:
			var d: Array = pil._dedos.get(lado[0] + "_" + dedo, [])
			if d.is_empty():
				_falha("%s: sem o dedo %s_%s" % [lista[i], lado[0], dedo])
				continue
			var ponta: Vector3 = gx.affine_inverse() * (sk.global_transform * (sk.get_bone_global_pose(d[1]) * (d[2] as Vector3)))
			var no: Vector3 = gx.affine_inverse() * (sk.global_transform * pil.no_dedo(lado[0] + "_" + dedo))
			var alvo: Vector3 = Comandos._na_manete(lado[2], no) + Comandos.DEDO_FRENTE
			pior = maxf(pior, ponta.distance_to(alvo))
	print("%s freio e embreagem: sapata %.4f..%.4f, dedos a %.4f do alvo" % [lista[i], vs.x, vs.y, pior])
	_faixa("dedos x manete", pior, 0.0, 0.015)
	# a pele do indicador encosta na manete (o Matheus: "o dedo não alcança a
	# manete da embreagem"; a ponta no alvo não garante a pele)
	var lim := 0.0055 if String(lista[i]).begins_with("BIKE_BONUS") else 0.0025
	for lado in [["right", cm.manete_d], ["left", cm.manete_e]]:
		var pele := _pele_dedo(car, lado[0] + "_index")
		var vao := _vao_manete(pele, lado[1])
		print("%s pele do indicador %s: %.1f mm da manete, %d vértices dentro" % [lista[i], lado[0], vao.x * 1000.0, int(vao.y)])
		_faixa("pele do indicador %s x manete (m)" % lado[0], vao.x, 0.0, lim)
		_faixa("vértices do indicador %s dentro da manete" % lado[0], vao.y, 0.0, 3.0)
	_confere_perna(car, "right", Comandos.CURSO_FREIO_PE, "freando")     # refaz a pose (sem os dedos)


func _acelerador(car, cm) -> void:
	var g: float = cm.manopla.basis.get_rotation_quaternion().get_angle()
	_faixa("manopla (°)", rad_to_deg(g), rad_to_deg(Comandos.CURSO_ACEL) - 0.1, rad_to_deg(Comandos.CURSO_ACEL) + 0.1)
	_faixa("giro da mão (°)", rad_to_deg(absf(cm.giro_mao())), rad_to_deg(Comandos.MAO_ACEL) - 0.1, rad_to_deg(Comandos.MAO_ACEL) + 0.1)


func _pedal_cambio(car, cm, como: String) -> void:
	var vp := _vao_pino(cm, _botas(car))
	print("%s câmbio %s: pontinha %.4f" % [lista[i], como, vp])
	_faixa("pontinha " + como, vp, -0.002, 0.011)
	_confere_perna(car, "left", cm.angulo_cambio() * Comandos.PE_CAMBIO, "câmbio " + como)


## o toque do câmbio: sobe e volta em TROCA; sem o pé na pedaleira não toca
func _toque(car, cm) -> void:
	cm.fixo = PackedFloat32Array()
	var m: int = maxi(car.gear, 1)
	cm.passo(0.0, 0.0, 0.0, 0.0, 1.0, 1.0, m, 1.0)
	cm.passo(0.0, 0.0, 0.0, 0.0, 1.0, 1.0, m + 1, 0.0)     # trocou com o pé fora: nada
	var sem_pe: float = cm.angulo_cambio()
	cm.passo(0.0, 0.0, 0.0, 0.0, 1.0, 1.0, m, 1.0)
	cm.troca_t = Comandos.TROCA
	cm.passo(0.0, 0.0, 0.0, 0.0, 1.0, 1.0, m + 1, 1.0)     # subiu
	var meio := 0.0
	for k in 3:
		cm.passo(0.05, 0.0, 0.0, 0.0, 1.0, 1.0, m + 1, 1.0)
	meio = cm.angulo_cambio()
	for k in 4:
		cm.passo(0.05, 0.0, 0.0, 0.0, 1.0, 1.0, m + 1, 1.0)
	var fim: float = cm.angulo_cambio()
	print("%s toque do câmbio: sem o pé %.3f°, no meio %.2f°, no fim %.3f°" % [lista[i], rad_to_deg(sem_pe), rad_to_deg(meio), rad_to_deg(fim)])
	_faixa("toque sem o pé (°)", rad_to_deg(sem_pe), -0.001, 0.001)
	_faixa("toque no meio (°)", rad_to_deg(meio), -rad_to_deg(Comandos.CURSO_CAMBIO) - 0.01, -rad_to_deg(Comandos.CURSO_CAMBIO) * 0.9)
	_faixa("toque no fim (°)", rad_to_deg(fim), -0.001, 0.001)
	cm.passo(0.0, 0.0, 0.0, 0.0, 1.0, 1.0, car.gear, 0.0)  # volta pra marcha do carro sem tocar
	cm.troca_t = Comandos.TROCA


## embreagem na troca de marcha: o câmbio trocando puxa a manete (o dedo vai
## e ela vem) e ela fica EMB_TROCA depois; sem troca e sem o botão, solta
## (parado a embreagem do jogo fica aberta e a manete não pode vir com ela)
func _emb_troca(car, cm) -> void:
	var fixo: PackedFloat32Array = cm.fixo
	cm.fixo = PackedFloat32Array()
	var dt := 0.02
	var m: int = maxi(car.gear, 1)
	for k in 40:                    # parado, sem troca: solta
		cm.passo(dt, 0.0, 0.0, 0.0, 1.0, 1.0, m, 1.0, false)
	var parado: float = cm.embreagem
	for k in 20:                    # 0.4 s trocando
		cm.passo(dt, 0.0, 0.0, 0.0, 1.0, 1.0, m, 1.0, true)
	var trocando: float = cm.embreagem
	for k in 5:                     # 0.1 s depois da troca: ainda puxada (EMB_TROCA 0.2)
		cm.passo(dt, 0.0, 0.0, 0.0, 1.0, 1.0, m, 1.0, false)
	var depois: float = cm.embreagem
	for k in 50:                    # 1 s depois: solta
		cm.passo(dt, 0.0, 0.0, 0.0, 1.0, 1.0, m, 1.0, false)
	print("%s embreagem na troca: parado %.3f, trocando %.3f, 0.1 s depois %.3f, 1 s depois %.4f" % [
		lista[i], parado, trocando, depois, cm.embreagem])
	_faixa("embreagem parado", parado, 0.0, 0.001)
	_faixa("embreagem trocando", trocando, 0.7, 1.0)
	_faixa("embreagem logo depois", depois, 0.7, 1.0)
	_faixa("embreagem solta", cm.embreagem, 0.0, 0.001)
	cm.fixo = fixo
	cm.passo(1.0, 0.0, 0.0, 0.0, 1.0, 1.0, m, 1.0)


## mola crítica: aperta e solta o freio (teclado, 0 ou 1) a 50 Hz. Nada passa
## de 0..1, a manete só sai com o dedo já no caminho (DEDO_PEGA), chega em
## 90% em ~0.3 s e volta a zero solto. Restaura o estado no fim
func _mola(car, cm) -> void:
	var fixo: PackedFloat32Array = cm.fixo
	cm.fixo = PackedFloat32Array()
	var dt := 0.02
	var m: int = maxi(car.gear, 1)
	var t90 := -1.0
	var antes_do_dedo := true
	var fora := 0
	for k in 40:                    # 0.8 s apertado
		cm.passo(dt, 0.0, 1.0, 1.0, 1.0, 1.0, m, 1.0)
		if cm.freio > 0.0 and cm.dedo_d < Comandos.DEDO_PEGA:
			antes_do_dedo = false
		if cm.freio < 0.0 or cm.freio > 1.0 or cm.dedo_d > 1.0 or cm.embreagem > 1.0:
			fora += 1
		if t90 < 0.0 and cm.freio >= 0.9:
			t90 = (k + 1) * dt
	var cheio: float = cm.freio
	for k in 40:                    # 0.8 s solto
		cm.passo(dt, 0.0, 0.0, 0.0, 1.0, 1.0, m, 1.0)
		if cm.freio < 0.0 or cm.dedo_d < 0.0:
			fora += 1
	print("%s mola: manete em 90%% com %.2f s, cheia %.3f, solta %.4f (dedo %.4f)" % [lista[i], t90, cheio, cm.freio, cm.dedo_d])
	if not antes_do_dedo or fora > 0:
		_falha("%s: mola da manete (antes do dedo %s, fora de 0..1 %d vezes)" % [lista[i], not antes_do_dedo, fora])
	_faixa("manete 90% (s)", t90, 0.15, 0.45)
	_faixa("manete cheia", cheio, 0.99, 1.0)
	_faixa("manete solta", cm.freio, 0.0, 0.001)
	cm.fixo = fixo
	cm.passo(1.0, 0.0, 0.0, 0.0, 1.0, 1.0, m, 1.0)
