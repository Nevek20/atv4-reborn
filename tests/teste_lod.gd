extends SceneTree
## LOD dos veículos (carro/visual/lod.gd = 0x49f4b0 / 0x49f6f0 / 0x49fe28):
##  - valor t pelas faixas do ScreenFill e o nível (t > 0.75 4K, > 0.5 2K,
##    > 0.25 1K, senão 500); atrás da câmera = 0 (500);
##  - limite de 2 por nível na ordem da lista, o jogador ocupando um no 4K;
##  - os 7 rivais no RX01 montam os 4 níveis, o 500 tem bem menos vértices,
##    voltar pro 4K devolve a malha e os materiais de antes; lod_suave com
##    transição (fantasma some, o carro volta opaco).
## Uso: godot --headless --path . --fixed-fps 50 -s res://tests/teste_lod.gd

const Lod := preload("res://carro/visual/lod.gd")
var falhas := 0
var main
var q := 0
var fase := 0
var ia


func _falha(m: String) -> void:
	falhas += 1
	print("  FALHA: " + m)


func _initialize() -> void:
	_unidade()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


class LodFalso:
	var nivel := 0
	func por(n: int, _fade: bool) -> void:
		nivel = n
	func passo(_dt: float) -> void:
		pass


func _unidade() -> void:
	var f := [0.24, 0.055, 0.0175]
	# no valor exato da faixa t = 0.75 / 0.5 / 0.25 e o jogo já desce (t > 0.75)
	var casos := [[0.5, 0], [0.25, 0], [0.24, 1], [0.056, 1], [0.055, 2], [0.018, 2], [0.0175, 3], [0.0, 3]]
	for c in casos:
		var n := Lod.nivel_de(Lod.valor(c[0], f[0], f[1], f[2]))
		if n != c[1]:
			_falha("fill %.4f: nível %d (esperado %d)" % [c[0], n, c[1]])
	if absf(Lod.valor(0.24, 0.24, 0.055, 0.0175) - 0.75) > 1e-6:
		_falha("t no High tem que ser 0.75")


func _process(dt: float) -> bool:
	q += 1
	if main.car == null or main.corrida == null:
		if q > 300:
			_falha("sem corrida")
			return _fim()
		return false
	match fase:
		0:
			if q < 20:
				return false
			main.corrida.comecar()
			main.corrida.comecar()
			ia = main.corrida.ia
			fase = 1
			q = 0
		1:
			if q < 20:
				return false
			_orcamento()
			_rivais()
			return _fim()
	return false


## 7 carros grudados na câmera: 1 no 4K (o jogador tem o outro), 2 no 2K, 2 no 1K, 2 no 500
func _orcamento() -> void:
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	var p: Vector3 = cam.global_position - cam.global_transform.basis.z * 2.0
	var lista := []
	for i in 7:
		lista.append({"lod": LodFalso.new(), "pos": p, "faixa": [0.24, 0.055, 0.0175]})
	Lod.escolher(lista, cam, false, 0.02)
	var nv := lista.map(func(x): return x.lod.nivel)
	if nv != [0, 1, 1, 2, 2, 3, 3]:
		_falha("orçamento: %s" % [nv])
	# atrás da câmera: 500 (fiel); no lod_suave vale a distância
	var atras: Vector3 = cam.global_position + cam.global_transform.basis.z * 2.0
	if Lod.fracao(atras, cam) != 0.0 or Lod.fracao(atras, cam, false) <= 0.0:
		_falha("atrás da câmera")
	print("  orçamento: %s" % [nv])


func _rivais() -> void:
	if ia == null or ia.rivais.size() != 7:
		_falha("sem rivais")
		return
	var n_ok := 0
	for x in ia.rivais:
		var l = x.get("lod_obj")
		if l == null:
			if not x.car.pecas.has("lods"):
				_falha("%s sem os modelos de LOD: rode o tools/gerar_lod.py" % x.nome)
			else:
				_falha("%s sem LOD" % x.nome)
			continue
		var body: MeshInstance3D = x.car.body_mi
		var a0: Dictionary = l.alvos.filter(func(a): return a.mi == body)[0]
		var m4: Mesh = a0.malhas[0]
		var v4 := _verts(m4)
		var v500 := _verts(a0.malhas[3])
		if v500 <= 0 or v500 >= v4:
			_falha("%s: 500 com %d vértices (4K %d)" % [x.nome, v500, v4])
		l.por(3, false)
		if body.mesh != a0.malhas[3]:
			_falha("%s: corpo não trocou" % x.nome)
		l.por(0, true)
		for i in 30:
			l.passo(0.02)
		if body.mesh != m4 or body.transparency != 0.0 or not l._fantasmas.is_empty():
			_falha("%s: não voltou pro 4K" % x.nome)
		if body.get_surface_override_material(0) != a0.mats[0][0]:
			_falha("%s: material do 4K" % x.nome)
		n_ok += 1
		print("  %-10s peças %d, corpo 4K %d / 2K %d / 1K %d / 500 %d vértices" % [x.nome, l.alvos.size(), v4,
			_verts(a0.malhas[1]), _verts(a0.malhas[2]), v500])
	if n_ok != 7:
		_falha("rivais com LOD: %d" % n_ok)


func _verts(m: Mesh) -> int:
	if m == null:
		return 0
	var n := 0
	for i in m.get_surface_count():
		n += m.surface_get_array_len(i)
	return n


func _fim() -> bool:
	print("teste_lod: " + ("ok" if falhas == 0 else "%d FALHA(S)" % falhas))
	quit(1 if falhas else 0)
	return true
