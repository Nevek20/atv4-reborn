extends SceneTree
## Para-lama aberto (melhoria nossa, paralama_aberto, carro/visual/paralama.gd;
## dez/2026). No jogo o pneu parado atravessa a lataria de alguns carros
## (Hurricane 12 cm atrás; o Matheus conferiu no original). Confere, com o
## pneu parado nos cursos do carro_modelo.PARALAMA_CURSOS:
##  - todos os carros (frota_jogo): nenhum pneu dentro da lataria (carroceria,
##    peças do corpo e os filhos delas: camada de sujeira, face de dentro);
##  - os que encostam no jogo (BUGGY_01, BUGGY_11, BUGGY_12, TRUCK_10,
##    TRUCK_11) foram abertos; o Renegade (BUGGY_10) fica a malha do jogo;
##  - roda aberta com a folga do corte (MARGEM ou a do carro_base.PARALAMA_FOLGA:
##    Hurricane 7 cm, a do topo do arco do jogo);
##  - com a melhoria desligada o Hurricane volta pro jogo (pneu > 10 cm dentro).
## Uso: godot --headless --path . -s res://tests/teste_paralama.gd
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Paralama := preload("res://carro/visual/paralama.gd")

const ABERTOS := ["BUGGY_01", "BUGGY_11", "BUGGY_12", "TRUCK_10", "TRUCK_11"]
const INTACTO := "BUGGY_10"
const JOGO := "BUGGY_11"
const JOGO_MIN := -0.10       # o Hurricane do jogo: -119 mm (levantamento, dez/2026)

var falhas := 0
var fila: Array = []
var abertos: Array = []
var sem_assets := false


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _initialize() -> void:
	for v in Main.frota_jogo():
		if String(v.id).begins_with("BIKE"):
			continue        # motos: sem para-lama aberto até o garfo e a balança (main.DESLIGAR_MOTO)
		fila.append([v, true])
	for v in Main.frota_jogo():
		if v.id == JOGO:
			fila.append([v, false])


func _process(_dt: float) -> bool:
	if fila.is_empty():
		_fim()
		return true
	var item: Array = fila.pop_front()
	var v: Dictionary = item[0]
	var ligada: bool = item[1]
	var car = Car.new()
	Main.configurar(car, v)
	if not ligada:
		car.desligadas = ["paralama_aberto"]
	root.add_child(car)
	car.set_physics_process(false)
	car.set_process(false)
	if car.body_mi == null or car.body_mi.mesh == null:
		sem_assets = true
		print("  %s: sem a carroceria (rode o tools/montar_assets.py)" % v.id)
		car.free()
		return false
	var rodas: Array = car._rodas_paradas()
	var pior := INF
	var pior_aberta := INF        # só as rodas abertas
	var aberto := false
	var ks := {}
	for mi in [car.body_mi] + car.pecas_corpo.values():
		if mi != null and mi.has_meta("paralama"):
			for r in mi.get_meta("paralama"):
				ks[r.k] = true
	var malhas: Array = [car.body_mi]
	for k in car.pecas_corpo:
		malhas.append(car.pecas_corpo[k])
	for mi: MeshInstance3D in malhas:
		if mi == null or not mi.transform.basis.is_equal_approx(Basis()):
			continue
		if mi.has_meta("paralama"):
			aberto = true
		var r_mi := []
		var r_ab := []
		for r in rodas:
			r_mi.append({"h": r.h - mi.position, "u": r.u, "r": r.r, "w": r.w})
			if ks.has(r.k):
				r_ab.append(r_mi[-1])
		var todas: Array = [mi]
		for c in mi.get_children():
			if c is MeshInstance3D and c.mesh != null and c.transform.is_equal_approx(Transform3D()):
				todas.append(c)
		for m: MeshInstance3D in todas:
			if m.mesh != null:
				pior = minf(pior, _pior(m.mesh, r_mi))
				if not r_ab.is_empty():
					pior_aberta = minf(pior_aberta, _pior(m.mesh, r_ab, Paralama.MARGEM + Paralama.PAINEL))
	if aberto:
		abertos.append(v.id)
	var folga: float = car.PARALAMA_FOLGA.get(car.chave(), Paralama.MARGEM)
	var txt := "%-10s %s pior %s%s" % [v.id, "ligada " if ligada else "jogo   ",
		"%+.0f mm" % (pior * 1000.0) if pior < INF else "longe",
		" (aberto: %+.0f mm, folga %.0f)" % [pior_aberta * 1000.0, folga * 1000.0] if aberto else ""]
	print("  " + txt)
	if ligada:
		if pior < 0.0:
			_falha("%s: pneu %.0f mm dentro da lataria" % [v.id, -pior * 1000.0])
		if v.id == INTACTO and aberto:
			_falha("%s: abriu o para-lama (não encosta, tinha que ficar a malha do jogo)" % v.id)
		if aberto and pior_aberta < folga - 0.005:
			_falha("%s: roda aberta com %.0f mm do pneu (a folga do corte é %.0f)" % [v.id, pior_aberta * 1000.0, folga * 1000.0])
	else:
		if pior > JOGO_MIN:
			_falha("%s sem a melhoria: pneu %.0f mm dentro (o jogo: > %.0f)" % [v.id, -pior * 1000.0, -JOGO_MIN * 1000.0])
		if aberto:
			_falha("%s sem a melhoria: abriu o para-lama" % v.id)
	car.free()
	return false


## folga do pneu (raio do ponto - raio do pneu, só |eixo| <= meia largura, +
## "fora" do lado de fora do carro, e até FUNDO pra dentro), o menor de todas
## as rodas; INF = longe
static func _pior(mesh: Mesh, rodas: Array, fora := 0.0) -> float:
	var pior := INF
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix = a[Mesh.ARRAY_INDEX]
		var tem_ix: bool = ix != null and (ix as PackedInt32Array).size() > 0
		var nt: int = ((ix as PackedInt32Array).size() if tem_ix else vs.size()) / 3
		for r in rodas:
			var h: Vector3 = r.h
			var u: Vector3 = r.u * (1.0 if (r.h as Vector3).dot(r.u) >= 0.0 else -1.0)   # + = pra fora
			var rr: float = r.r
			var ww := Vector2(r.w, r.w + fora)          # dentro, fora
			var alc := Vector2(rr, ww.y).length()
			for t in nt:
				var p0: Vector3 = vs[ix[3 * t] if tem_ix else 3 * t] - h
				var p1: Vector3 = vs[ix[3 * t + 1] if tem_ix else 3 * t + 1] - h
				var p2: Vector3 = vs[ix[3 * t + 2] if tem_ix else 3 * t + 2] - h
				var c := (p0 + p1 + p2) / 3.0
				var rs := sqrt(maxf(c.distance_squared_to(p0), maxf(c.distance_squared_to(p1), c.distance_squared_to(p2))))
				if c.length() - rs > alc:
					continue
				pior = minf(pior, _tri(p0, p1, p2, rs, u, rr, ww, pior))
	return pior


static func _tri(p0: Vector3, p1: Vector3, p2: Vector3, rs: float, u: Vector3, rr: float, ww: Vector2, pior: float) -> float:
	var c := (p0 + p1 + p2) / 3.0
	var ax := c.dot(u)
	if ax - rs > ww.y or -ax - rs > ww.x:
		return INF
	var rad := (c - u * ax).length()
	if rad + rs < rr - Paralama.FUNDO or rad - rs - rr >= pior:
		return INF
	if rs <= 0.005:
		var m := INF
		for q in [c, p0, p1, p2]:
			var qa: float = (q as Vector3).dot(u)
			if qa > ww.y or -qa > ww.x:
				continue
			var qr: float = ((q as Vector3) - u * qa).length()
			if qr > rr - Paralama.FUNDO:
				m = minf(m, qr - rr)
		return m
	var m01 := (p0 + p1) * 0.5
	var m12 := (p1 + p2) * 0.5
	var m20 := (p2 + p0) * 0.5
	var h := rs * 0.5
	var m := _tri(p0, m01, m20, h, u, rr, ww, pior)
	m = minf(m, _tri(m01, p1, m12, h, u, rr, ww, minf(pior, m)))
	m = minf(m, _tri(m20, m12, p2, h, u, rr, ww, minf(pior, m)))
	m = minf(m, _tri(m01, m12, m20, h, u, rr, ww, minf(pior, m)))
	return m


func _fim() -> void:
	if sem_assets:
		print("teste_paralama: FALHA (sem os carros: rode o tools/montar_assets.py)")
		return
	print("  abertos: %s" % ", ".join(abertos))
	for id in ABERTOS:
		if not id in abertos:
			_falha("%s: o pneu atravessa a lataria no jogo e o para-lama não abriu" % id)
	print("teste_paralama: " + ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
