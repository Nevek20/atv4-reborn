extends SceneTree
## Lama nas rodas (carro/visual/sujeira.gd, UNI_TyreOverlay do jogo) em toda
## a frota: cada roda ganha a "Camada" com o material da lama. Com o
## aro_redondo (NOSSO) a malha da roda é nova e sem caminho: sem o meta
## malha_path a sujeira não achava o <roda>_camada.obj e só as motos (sem aro
## redondo) sujavam o pneu (dez/2026). Confere também a cor no shader (byte
## cor·128 em sRGB, Sujeira.cor_lama) e que os pneus da loja têm a camada
## (menos o DIRT_PROTOTYPE: o modelo do jogo não tem a 2ª textura). Uso:
##   godot --headless --path . -s res://tests/teste_lama_rodas.gd
const Car := preload("res://carro/car.gd")
const Main := preload("res://main.gd")
const Sujeira := preload("res://carro/visual/sujeira.gd")
const POEIRA := Color(0.6, 0.51, 0.4, 0.8)     # DustColour do RX01 e WheelDirtAlpha da terra

var i := -1
var car = null
var falhas := 0
var lista: Array
var sem_camada := {}


func _initialize() -> void:
	lista = Main.frota_jogo()


func _falha(t: String) -> void:
	print("  FALHA: " + t)
	falhas += 1


func _conferir() -> void:
	var nome := String(car.vehicle_name)
	if car.sujeira == null or car.sujeira.lama == null:
		_falha("%s sem a lama (sem lama_pneu.png? rode o fx_jogo)" % nome)
		return
	var com := 0
	for w in car.wheels:
		for c in (w.pivot as Node).find_children("Camada", "MeshInstance3D", true, false):
			if c.material_override == car.sujeira.lama:
				com += 1
				break
	if com != car.wheels.size():
		_falha("%s: %d de %d rodas com a lama" % [nome, com, car.wheels.size()])
	car.sujeira.atualizar(0.5, POEIRA)
	var cor: Color = car.sujeira.lama.get_shader_parameter("cor")
	var alvo := Sujeira.cor_lama(POEIRA)
	if not cor.is_equal_approx(alvo):
		_falha("%s: cor da lama %s, esperado %s" % [nome, cor, alvo])
	# pneus da loja (pecas.json "pneus"): todo arquivo de roda tem a camada
	for tipo: String in car.pecas.get("pneus", {}):
		var rd: Dictionary = car.pecas.pneus[tipo]
		for k in ["FrontWheel", "RearWheel"]:
			if not rd.has(k):
				continue
			var p: String = car.asset_dir.path_join(rd[k]).simplify_path()
			if not FileAccess.file_exists(p.get_basename() + "_camada.obj"):
				sem_camada[p.get_file()] = tipo
	print("  %-16s %d rodas com lama" % [nome, com])


func _process(_dt: float) -> bool:
	if car != null:
		_conferir()
		car.free()
		car = null
	i += 1
	if i >= lista.size():
		var fora := []
		for f in sem_camada:
			if not String(sem_camada[f]).contains("PROTOTYPE"):
				fora.append("%s (%s)" % [f, sem_camada[f]])
		print("  pneus da loja sem camada: %d (todos DIRT_PROTOTYPE fora estes: %s)" % [sem_camada.size(), fora])
		if not fora.is_empty():
			_falha("pneu da loja sem _camada.obj: %s" % [fora])
		print("teste_lama_rodas: ok" if falhas == 0 else "teste_lama_rodas: FALHA (%d)" % falhas)
		return true
	car = Car.new()
	Main.configurar(car, lista[i])
	root.add_child(car)
	car.set_physics_process(false)
	return false
