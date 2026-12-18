extends SceneTree
## Modo fiel (melhorias.gd): com MODO_FIEL=1 todas as melhorias NOSSAS da
## LISTA saem e o que é porta do jogo fica (poeira, pedras, lascas, sujeira).
## Abre o treino livre e confere no carro, na câmera, no som, no HUD e na
## pista. Sem MODO_FIEL confere o contrário (tudo ligado, como sempre foi).
## O rodar_tudo roda com MODO_FIEL=1.
## Uso: set MODO_FIEL=1& godot --headless --path . -s res://tests/teste_modo_fiel.gd

const Melhorias := preload("res://melhorias.gd")

var main
var q := 0
var falhas := []


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _conf(cond: bool, txt: String) -> void:
	if not cond:
		falhas.append(txt)


func _process(_d: float) -> bool:
	q += 1
	if q < 30:
		return false
	var fiel: bool = Melhorias.fiel
	var car = main.car
	# a LISTA inteira segue a chave
	for nome in Melhorias.LISTA:
		_conf(Melhorias.ligada(nome) != fiel, "ligada(%s)" % nome)
	# porta do jogo não é melhoria: fica nos 2 modos
	for nome in ["poeira", "pedras", "lascas", "sujeira", "piloto"]:
		_conf(car._tem(nome), "porta do jogo %s desligou" % nome)
	# carro
	for nome in ["volante_gira", "volante_nosso", "maos", "painel", "fumaca", "som_motor", "luzes", "farol"]:
		_conf(car._tem(nome) != fiel, "car._tem(%s)" % nome)
	_conf((car.fumaca == null) == fiel, "fumaça")
	_conf((car.painel == null) == fiel, "painel")
	_conf((car.luzes == null) == fiel, "luzes")
	_conf(car.farol == null or not fiel, "farol")   # o carro padrão nem sempre tem (farol.gd)
	_conf((car.motor_treme == null) == fiel, "motor_treme")
	_conf((car.som == null) == fiel, "som do motor")
	_conf(car.DIRT_BUDGET_CRAVOS != fiel, "pneu com cravos")
	_conf(car.BORRAO_RODAS != fiel or OS.get_environment("BORRAO_RODAS") == "0", "borrão das rodas")
	if car.sfx != null:
		_conf(car.sfx.SO_DERRAPANDO != fiel, "som do pneu só derrapando")
	# câmera, pista e HUD
	_conf(main.ORBITA != fiel, "órbita")
	_conf(main.TREMIDA_PILOTO != fiel, "tremida do piloto")
	_conf(main.terrain.CHAO_HD != fiel, "chão HD")
	if main.ceu != null:
		_conf(main.ceu.CEU_HD != fiel, "céu HD")
	if main.objetos != null:
		_conf(main.objetos.CONGELA_BLOCOS != fiel, "blocos congelados")
	if main.hud_jogo != null and main.hud_jogo.is_inside_tree():
		_conf(main.hud_jogo.SCORE_CENTRADO != fiel, "score centrado")
		_conf(main.hud_jogo.BEST_LAP_ALINHADO != fiel, "best lap alinhado")
	print("  modo %s, %d melhorias na LISTA" % ["fiel" if fiel else "normal", Melhorias.LISTA.size()])
	for f in falhas:
		print("  FALHA: " + f)
	print("teste_modo_fiel: %s" % ("ok (%s)" % ("fiel" if fiel else "normal") if falhas.is_empty() else "FALHA (%d)" % falhas.size()))
	return true
