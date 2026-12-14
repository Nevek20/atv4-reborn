extends RefCounted
## Suspensão da moto (melhoria NOSSA "suspensao_moto", o Matheus, dez/2026:
## "as suspensões das motos estão varando e saindo do lugar").
##
## Garfo: o tubo de cima (o grosso, de fora) é da malha do GUIDÃO (y 0.58 a
## 1.12) e o de baixo é o FrontShock (y 0.22 a 0.81). O jogo sobe o FrontShock
## RETO no curso da roda (0x21f488: o eixo da suspensão W+0x20 = (0, 1, 0)),
## mas o garfo é inclinado ~27° (o eixo de direção do HANDLEBAR, (0, 0.889,
## -0.459)): o tubo de baixo saía de lado do de cima (no curso máximo, 0.32,
## 15 cm: furava a carenagem; esticado, -0.2, 9 cm pro outro lado). Aqui ele
## corre no eixo de direção, s = x / eixo.y (a mesma altura do jogo), e fica
## dentro do tubo de cima no curso todo. A roda da frente vai junto com o
## eixo dele: z += x eixo.z / eixo.y (-5.7 cm parada, até -16.5 cm no fim do
## curso; numa moto de verdade a roda também anda pra trás comprimindo). A
## física (a esfera da roda) continua a do jogo.
##
## Amortecedor de trás: no jogo é da carroceria (parado) e a balança gira em
## volta do ARM_PIVOT (até 33° no curso máximo): a balança descolava dele.
## Aqui ele sai da malha da carroceria (os 8 pedaços do BikeCompMap_Generic,
## o mesmo nas 10 motos: corpo, haste, mola, adesivo e o olho de cima) e fica
## preso no olho de cima (T, no quadro) e no de baixo (B, em cima da balança,
## girado com ela), esticando entre os dois.
##
## Depois da conta do jogo (GDScript ou C++, suspension_visual.update): uma
## conta só nos dois modos.

const SV := preload("res://carro/visual/suspension_visual.gd")

## caixa dos pedaços do amortecedor na carroceria (frame do modelo): largura
## < 9 cm, no meio (|x| < 5 cm), de y 0.33 a 0.82 e z -0.40 a -0.16 (o pedaço
## de 10 faces do lado, até z -0.07, fica)
const CAIXA_LO := Vector3(-0.05, 0.33, -0.40)
const CAIXA_HI := Vector3(0.05, 0.82, -0.16)
const LARGURA := 0.09

static var _cache := {}         # malha da carroceria -> {sem, amortecedor, sups, t, b}

var car
var mi_amort: MeshInstance3D    # o amortecedor (irmão da carroceria)
var t := Vector3.ZERO           # olho de cima (frame do modelo)
var b := Vector3.ZERO           # olho de baixo


## tira o amortecedor da carroceria. false = não é moto ou não achou
func montar(c) -> bool:
	car = c
	var sv = car.susp_vis
	if sv == null or not sv.truck.has("FrontShock") or not sv.truck.has("RearAxle") or car.body_mi == null:
		return false
	var mi: MeshInstance3D = car.body_mi
	var m := mi.mesh as ArrayMesh
	if m == null:
		return false
	if not _cache.has(m):
		_cache[m] = _separar(m)
	var d: Dictionary = _cache[m]
	if d.is_empty():
		return false
	t = d.t
	b = d.b
	# materiais de agora (pintura, recorte) por superfície de origem
	var mats := []
	for s in m.get_surface_count():
		mats.append(mi.get_surface_override_material(s) if mi.get_surface_override_material(s) else m.surface_get_material(s))
	mi.mesh = d.sem
	for j in (d.sups_sem as PackedInt32Array).size():
		mi.set_surface_override_material(j, mats[d.sups_sem[j]])
	mi_amort = MeshInstance3D.new()
	mi_amort.name = "Amortecedor"
	mi_amort.mesh = d.amortecedor
	for j in (d.sups_amort as PackedInt32Array).size():
		mi_amort.set_surface_override_material(j, mats[d.sups_amort[j]])
	mi.get_parent().add_child(mi_amort)
	mi_amort.transform = mi.transform
	return true


## depois do suspension_visual.update: garfo no eixo, roda da frente junto e
## o amortecedor entre o quadro e a balança
func passo(sv, steer: float) -> void:
	var tr: Dictionary = sv.truck
	var g: Dictionary = tr.FrontShock
	var e: Vector3 = g.eixo
	for w in car.wheels:
		if not w.front:
			continue
		var x: float = clampf(w.x, w.min, w.max) + w.get("jit", 0.0)
		var xf: Transform3D = pose_garfo(g.pivot, e, x, steer)
		for mi in g.mis:
			sv._place(mi, xf)
		# absoluto (o z do _visual_rodas_gd / visual_rodas é o pz): chamado 2
		# vezes no quadro (teste_cpp) o += andava em dobro
		w.pivot.position.z = w.pz + x * e.z / e.y
	if mi_amort == null:
		return
	var braco: Node3D = tr.RearAxle.mis[0]
	var corpo: MeshInstance3D = car.body_mi
	var b1: Vector3 = corpo.global_transform.affine_inverse() * (braco.global_transform * b)
	mi_amort.transform = corpo.transform * estica(t, b, b1)


## o garfo do jogo andando no eixo de direção (frame do modelo)
static func pose_garfo(pivo: Vector3, e: Vector3, x: float, steer: float) -> Transform3D:
	return Transform3D(Basis(), e * (x / e.y)) * SV._about(pivo, Basis(e, steer))


## leva t -> t e b -> b1: gira o eixo t -> b pra t -> b1 e estica nele
static func estica(t0: Vector3, b0: Vector3, b1: Vector3) -> Transform3D:
	var u0 := (b0 - t0).normalized()
	var u1 := (b1 - t0).normalized()
	var k := (b1 - t0).length() / maxf((b0 - t0).length(), 1e-6)
	# v -> v + (k - 1)(u0 . v) u0, coluna a coluna
	var s := Basis(Vector3(1, 0, 0) + u0 * u0.x * (k - 1.0), Vector3(0, 1, 0) + u0 * u0.y * (k - 1.0),
		Vector3(0, 0, 1) + u0 * u0.z * (k - 1.0))
	var r := Basis(Quaternion(u0, u1)) if u0.cross(u1).length() > 1e-6 else Basis()
	var bb := r * s
	return Transform3D(bb, t0 - bb * t0)


## pedaços soltos da carroceria (vértices na mesma posição, por superfície)
## dentro da CAIXA; t = meio dos vértices até 6 cm do topo, b = até 3 cm do
## pé. {} se não achou
static func _separar(m: ArrayMesh) -> Dictionary:
	var sem := ArrayMesh.new()
	var amort := ArrayMesh.new()
	var sups_sem := PackedInt32Array()
	var sups_amort := PackedInt32Array()
	var pts := PackedVector3Array()
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix := PackedInt32Array(range(vs.size()))
		if a[Mesh.ARRAY_INDEX] != null:
			ix = a[Mesh.ARRAY_INDEX]
		var pai := PackedInt32Array(range(vs.size()))
		var por_pos := {}
		for i in vs.size():
			var kk := Vector3i((vs[i] * 1e4).round())
			if por_pos.has(kk):
				_unir(pai, i, por_pos[kk])
			else:
				por_pos[kk] = i
		for q in range(0, ix.size(), 3):
			_unir(pai, ix[q], ix[q + 1])
			_unir(pai, ix[q], ix[q + 2])
		var caixa := {}
		for i in vs.size():
			var r := _raiz(pai, i)
			caixa[r] = AABB(vs[i], Vector3.ZERO) if not caixa.has(r) else (caixa[r] as AABB).expand(vs[i])
		var fica := PackedInt32Array()
		var sai := PackedInt32Array()
		for q in range(0, ix.size(), 3):
			var cx: AABB = caixa[_raiz(pai, ix[q])]
			var c := cx.get_center()
			var dentro := cx.size.x < LARGURA and absf(c.x) < CAIXA_HI.x and cx.position.y > CAIXA_LO.y \
				and cx.end.y < CAIXA_HI.y and cx.position.z > CAIXA_LO.z and cx.end.z < CAIXA_HI.z
			if dentro:
				sai.append_array([ix[q], ix[q + 1], ix[q + 2]])
				for d in 3:
					pts.append(vs[ix[q + d]])
			else:
				fica.append_array([ix[q], ix[q + 1], ix[q + 2]])
		if _superficie(sem, a, fica, m.surface_get_material(s)):
			sups_sem.append(s)
		if _superficie(amort, a, sai, m.surface_get_material(s)):
			sups_amort.append(s)
	if pts.size() < 30:
		return {}
	var lo := INF
	var hi := -INF
	for p in pts:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	var tt := Vector3.ZERO
	var bb := Vector3.ZERO
	var nt := 0
	var nb := 0
	for p in pts:
		if p.y > hi - 0.06:
			tt += p
			nt += 1
		if p.y < lo + 0.03:
			bb += p
			nb += 1
	return {"sem": sem, "amortecedor": amort, "t": tt / nt, "b": bb / nb,
		"sups_sem": sups_sem, "sups_amort": sups_amort}


## põe a superfície com só esses triângulos (false = nenhum)
static func _superficie(alvo: ArrayMesh, a: Array, ix: PackedInt32Array, mat: Material) -> bool:
	if ix.is_empty():
		return false
	var a2: Array = a.duplicate()
	a2[Mesh.ARRAY_INDEX] = ix
	alvo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
	alvo.surface_set_material(alvo.get_surface_count() - 1, mat)
	return true


static func _raiz(pai: PackedInt32Array, i: int) -> int:
	while pai[i] != i:
		pai[i] = pai[pai[i]]
		i = pai[i]
	return i


static func _unir(pai: PackedInt32Array, i: int, j: int) -> void:
	var a := _raiz(pai, i)
	var c := _raiz(pai, j)
	if a != c:
		pai[a] = c
