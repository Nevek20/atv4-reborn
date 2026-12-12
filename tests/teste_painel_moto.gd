extends SceneTree
## Painelzinho do guidão (melhoria nossa, painel_moto, dez/2026): nos 10 ATVs
## e só nas motos que têm painel de verdade (car.PAINEL_MOTOS: DR-Z400E,
## CRF450X, XR650R e XR650L com trip meter / velocímetro). As de motocross não
## têm, e a KLR650 (BIKE_08) já tem os 2 relógios no modelo do jogo.
## Confere em cada veículo:
##  - painel só onde deve (ATV e PAINEL_MOTOS), preso na malha do guidão
##    (gira com ele);
##  - tela virada pro olho da câmera do guidão (PosOffset do MountOnHandlebars;
##    menos de 6°: a caixa vira pro olho a partir do ponto onde senta);
##  - nada na frente: do olho, a tela inteira (15 pontos) e os cantos da
##    caixa (2 mm pra dentro) aparecem, sem malha do veículo no caminho (o
##    piloto fica de fora: a câmera do guidão esconde ele). Pega painel
##    escondido atrás da máscara do farol (a 1ª versão na Vandal). Na moto
##    os 8 cantos (caixa atravessando a máscara deixa o fundo atrás dela);
##    no ATV só os 4 da frente: o fundo afunda na mesa de propósito (não
##    flutua; a versão aprovada).
## Uso: godot --headless --path . -s res://tests/teste_painel_moto.gd
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Painel := preload("res://carro/visual/painel_moto.gd")

var lista: Array = []
var i := -1
var car = null
var falhas := 0


func _initialize() -> void:
	lista = Main.ATVS + Main.MOTOS


func _process(_dt: float) -> bool:
	if car != null:
		_conferir()
		car.free()
		car = null
	i += 1
	if i >= lista.size():
		print("teste_painel_moto: %s" % ("ok" if falhas == 0 else "FALHA"))
		return true
	car = Car.new()
	Main.configurar(car, lista[i])     # com a suspensão visual: o painel vai na malha do guidão
	root.add_child(car)
	car.set_physics_process(false)
	car.set_process(false)
	return false


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _conferir() -> void:
	var v: Dictionary = lista[i]
	var moto: bool = car.piloto != null and car.piloto.moto
	var quer: bool = v.get("atv", false) or (moto and v.id in Car.PAINEL_MOTOS)
	var p = car.painel_moto
	print("%s %s: painel %s (esperado %s)" % [v.id, v.name, p != null, quer])
	if (p != null) != quer:
		_falha("painel onde não devia ou faltando")
	if p == null:
		return
	var hb: MeshInstance3D = car.susp_vis.truck.Handlebar.mi
	if p.get_parent() != hb:
		_falha("fora da malha do guidão")
		return
	# tudo no frame da malha do guidão (= frame do jogo com o guidão reto)
	var olho: Vector3 = Painel.OLHO_MOTO if moto else Painel.OLHO
	var t: Transform3D = p.transform
	var vira: float = t.basis.z.normalized().dot((olho - t.origin).normalized())
	# pontos que têm que aparecer: tela (5 x 3, 5% pra dentro da borda) e cantos da caixa
	var pts: Array[Vector3] = []
	for ix in 5:
		for iy in 3:
			var q := Vector2((ix / 4.0 - 0.5) * 0.9 * Painel.LCD.x, (iy / 2.0 - 0.5) * 0.9 * Painel.LCD.y + Painel.LCD_Y)
			pts.append(t * Vector3(q.x, q.y, 0.001))
	var meio := t * Vector3(0.0, 0.0, -Painel.CAIXA.z * 0.5)
	for z in ([0.0, -Painel.CAIXA.z] if moto else [0.0]):
		var k: float = 1.0 if z == 0.0 else Painel.AFINA
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var c := t * Vector3(sx * Painel.CAIXA.x * 0.5 * k, sy * Painel.CAIXA.y * 0.5 * k, z)
				pts.append(c + (meio - c).normalized() * 0.002)
	# triângulos do veículo perto do caminho olho -> painel (sem o painel e o piloto)
	var caixa := AABB(olho, Vector3.ZERO)
	for q in pts:
		caixa = caixa.expand(q)
	caixa = caixa.grow(0.01)
	var tris := PackedVector3Array()
	var inv := hb.global_transform.affine_inverse()
	for mi in car.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree() or p.is_ancestor_of(mi) \
				or (car.piloto and car.piloto.is_ancestor_of(mi)):
			continue
		var tm: Transform3D = inv * mi.global_transform
		if not (tm * mi.get_aabb()).intersects(caixa):
			continue
		var f: PackedVector3Array = mi.mesh.get_faces()
		for j in range(0, f.size(), 3):
			var a := tm * f[j]
			var b := tm * f[j + 1]
			var c := tm * f[j + 2]
			if AABB(a, Vector3.ZERO).expand(b).expand(c).intersects(caixa):
				tris.append_array([a, b, c])
	var tapados := 0
	for q in pts:
		var d := q - olho
		var dist := d.length()
		d /= dist
		for j in range(0, tris.size(), 3):
			var h = Geometry3D.ray_intersects_triangle(olho, d, tris[j], tris[j + 1], tris[j + 2])
			if h != null and olho.distance_to(h) < dist - 0.0005:
				tapados += 1
				break
	print("  tela pro olho %.4f, %d triângulos perto, %d de %d pontos tapados" % [vira, tris.size() / 3, tapados, pts.size()])
	if vira < 0.995:
		_falha("tela não está virada pro olho")
	if tapados > 0:
		_falha("tem malha na frente do painel")
