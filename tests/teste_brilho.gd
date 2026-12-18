extends SceneTree
## Brilho da lataria (carro/visual/brilho.gd = a passada do 0x22ace8):
##  - lê o Lighting/Specular do environment.xml do RX01 (Power 9, Max 0.9,
##    Fresnel 0.25..1, some de 20 a 30 m, Dir do jogo -> remake);
##  - força = Max x (1 - sujeira) x fade da distância da câmera;
##  - o Renegade no RX01 liga a passada em TODOS os materiais da pintura.
## Uso: godot --headless --path . -s res://tests/teste_brilho.gd

const Brilho := preload("res://carro/visual/brilho.gd")
var falhas := 0
var main
var q := 0


func _falha(m: String) -> void:
	falhas += 1
	print("  FALHA: " + m)


func _perto(a: float, b: float, m: String) -> void:
	if absf(a - b) > 1e-4:
		_falha("%s: %.5f (esperado %.5f)" % [m, a, b])


func _initialize() -> void:
	var c := Brilho.ler("res://data/pistas/rx01/environment.xml")
	_perto(c.power, 9.0, "Power")
	_perto(c.max, 0.9, "Max")
	_perto(c.fres.x, 0.25, "FresnelMin")
	_perto(c.fres.y, 1.0, "FresnelMax")
	_perto(c.fade.x, 20.0, "MultipassFadeStart")
	_perto(c.fade.y, 30.0, "MultipassFadeEnd")
	_perto(c.sombra, 0.2, "InShadowMultiply")
	var d := Vector3(0.483, -0.78, 0.396).normalized()
	if c.dir.distance_to(d) > 1e-3:
		_falha("Dir %s (esperado %s)" % [c.dir, d])
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	q += 1
	if q < 5:
		return false
	var car = main.car
	var b = car.brilho
	if b == null:
		_falha("carro sem brilho")
	else:
		for m in car._mats_pintura:
			if m.next_pass != b.mat:
				_falha("material da pintura sem a passada do brilho")
				break
		print("  materiais da pintura: %d" % car._mats_pintura.size())
		b.atualizar(0.0, 5.0)
		_perto(b.mat.get_shader_parameter("forca"), 0.9, "limpo e perto")
		b.atualizar(0.5, 5.0)
		_perto(b.mat.get_shader_parameter("forca"), 0.45, "meia sujeira")
		b.atualizar(0.0, 25.0)
		_perto(b.mat.get_shader_parameter("forca"), 0.45, "25 m (meio do fade)")
		b.atualizar(0.0, 40.0)
		_perto(b.mat.get_shader_parameter("forca"), 0.0, "40 m (sumiu)")
		b.atualizar(1.0, 5.0)
		_perto(b.mat.get_shader_parameter("forca"), 0.0, "sujeira cheia")
	print("teste_brilho: " + ("ok" if falhas == 0 else "%d FALHA(S)" % falhas))
	quit(1 if falhas else 0)
	return true
