extends SceneTree
## Suspensão da moto (melhoria nossa, carro/visual/suspensao_moto.gd) nas 10
## motos, nos cursos mínimo, parado e máximo da roda da frente e da de trás:
##  - garfo: o topo do tubo de baixo (FrontShock) fica no eixo de direção
##    (dentro do tubo de cima, que é da malha do guidão: < 1 mm do eixo) e
##    sobe o mesmo curso do jogo; o jogo (subindo reto) sai de lado
##    x eixo.z (15 cm no máximo);
##  - a roda da frente anda junto com o garfo: o ponto do garfo que fica no
##    cubo com o curso 0 (onde o jogo desenha os dois) continua no cubo (< 1 mm);
##  - amortecedor de trás fora da carroceria, o olho de cima parado e o de
##    baixo preso na balança (< 1 mm);
##  - desligada: o garfo e a roda do jogo, sem o nó do amortecedor.
## Uso: godot --headless --path . -s res://tests/teste_suspensao_moto.gd

const Main := preload("res://main.gd")
const SM := preload("res://carro/visual/suspensao_moto.gd")
const Melhorias := preload("res://melhorias.gd")

var main
var lista: Array = []
var i := -1
var f := 0
var f0 := 0
var falhas := 0
var piores := {}


func _initialize() -> void:
	# pela pasta: as motos antigas (bônus) têm o id da Racoon e da Seismo
	for v in Main.MOTOS:
		lista.append(String(v.dir).get_file().to_upper())
	lista.append("BIKE_05:off")         # a mesma com a melhoria desligada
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


func _process(_d: float) -> bool:
	f += 1
	if i < 0 or f - f0 == 40:
		if i >= 0:
			_conferir()
		i += 1
		if i >= lista.size():
			for k in piores:
				print("  %-34s %+.4f .. %+.4f" % [k, piores[k][0], piores[k][1]])
			print("teste_suspensao_moto: %s" % ("ok" if falhas == 0 else "FALHA"))
			quit()
			return true
		var id: String = lista[i].split(":")[0]
		Melhorias.desligadas = PackedStringArray(["suspensao_moto"] if lista[i].ends_with(":off") else [])
		var ids: Array = Main.frota_jogo().map(func(x): return String(x.dir).get_file().to_upper())
		main.car.queue_free()
		main.spawn_vehicle(ids.find(id), main.spawn_point(), deg_to_rad(main.spawn_yaw()))
		f0 = f
	return false


## o meio dos vértices da malha na faixa de y [lo, hi] (frame do modelo)
static func _meio(m: Mesh, lo: float, hi: float, x_lo := -INF, x_hi := INF) -> Vector3:
	var soma := Vector3.ZERO
	var n := 0
	for s in m.get_surface_count():
		for p in (m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			if p.y >= lo and p.y <= hi and p.x >= x_lo and p.x <= x_hi:
				soma += p
				n += 1
	return soma / maxi(n, 1)


func _conferir() -> void:
	var car = main.car
	var sv = car.susp_vis
	var off: bool = lista[i].ends_with(":off")
	var sm = car.suspensao_moto
	if off:
		if sm != null or car.body_mi.get_parent().has_node("Amortecedor"):
			_falha("%s: desligada e com o amortecedor separado" % lista[i])
	elif sm == null or sm.mi_amort == null:
		_falha("%s: sem a suspensao_moto" % lista[i])
		return
	var g: Dictionary = sv.truck.FrontShock
	var e: Vector3 = g.eixo
	# a malha dos tubos (a mais alta: o protetor vem antes no pecas.json de algumas)
	var garfo: MeshInstance3D = g.mis[0]
	for mi in g.mis:
		if (mi as MeshInstance3D).mesh.get_aabb().size.y > garfo.mesh.get_aabb().size.y:
			garfo = mi
	# topo do tubo de baixo (o da direita: x > 0)
	var topo0 := _meio(garfo.mesh, 0.78, 0.82, 0.0)
	var wf
	var wt
	for w in car.wheels:
		if w.front:
			wf = w
		else:
			wt = w
	for curso in ["min", "nat", "max"]:
		for w in [wf, wt]:
			w.x = w.min if curso == "min" else (w.max if curso == "max" else w.xp)
			w.jit = 0.0
		car._update_visuals(0.0, 0.0)
		var x: float = wf.x
		# frame do modelo: o nó tem off + pose
		var pose: Transform3D = Transform3D(Basis(), -sv.off) * garfo.transform
		var topo: Vector3 = pose * topo0
		var d := topo - topo0
		var lado := (d - e * d.dot(e)).length()            # fora do eixo de direção
		var cubo: Vector3 = Vector3(wf.pivot.position) - sv.off
		var cubo0: Vector3 = Vector3(wf.px, wf.y0, wf.pz) * car.ESPELHO - sv.off   # curso 0
		var no_eixo: float = cubo.distance_to(pose * cubo0)
		print("%s %s: x %+.3f, topo do tubo %.4f fora do eixo (sobe %+.3f), roda a %.4f do eixo do garfo" % [
			lista[i], curso, x, lado, d.y, no_eixo])
		if off:
			_faixa("jogo: topo fora do eixo / |x eixo.z|", lado / maxf(absf(x * e.z), 1e-4), 0.99, 1.01)
			_faixa("jogo: roda x garfo (m)", no_eixo, 0.0, 0.001)
			continue
		_faixa("topo do tubo fora do eixo (m)", lado, 0.0, 0.001)
		_faixa("topo sobe - x (m)", d.y - x, -0.001, 0.001)
		_faixa("roda x eixo do garfo (m)", no_eixo, 0.0, 0.001)
		# amortecedor: olho de cima parado, o de baixo na balança
		var corpo: MeshInstance3D = car.body_mi
		var am: Transform3D = corpo.transform.affine_inverse() * sm.mi_amort.transform
		var braco: Node3D = sv.truck.RearAxle.mis[0]
		var b1: Vector3 = corpo.global_transform.affine_inverse() * (braco.global_transform * sm.b)
		_faixa("olho de cima andou (m)", (am * sm.t).distance_to(sm.t), 0.0, 0.001)
		_faixa("olho de baixo x balança (m)", (am * sm.b).distance_to(b1), 0.0, 0.001)
		if curso == "max":
			_faixa("amortecedor no máximo / parado", (b1 - sm.t).length() / (sm.b - sm.t).length(), 0.6, 0.98)
