extends SceneTree
## Menu de veículos do Tab (NOSSO, menu/selecao.gd, dez/2026): a lista única
## de 48 passava da tela e o Matheus não conseguia escolher os de baixo.
## Abre o treino livre e confere:
##  - 4 abas (Buggies, Trucks, ATVs, Motos), cada veículo da frota_jogo() em
##    uma aba só (a do começo do id), no máximo 13 por aba, bônus no fim;
##  - o menu inteiro cabe numa janela de 720 de altura em todas as abas;
##  - abre na aba do veículo de agora, com ele marcado;
##  - seta pra direita e pra esquerda trocam a aba (dando a volta);
##  - escolher na lista monta o veículo e fecha o menu.
## Uso: godot --headless --path . -s res://tests/teste_menu_veiculos.gd

const Main := preload("res://main.gd")
const Selecao := preload("res://menu/selecao.gd")

var main
var f := 0
var falhas := 0
var alvo := -1


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _falha(msg: String) -> void:
	falhas += 1
	print("  FALHA: " + msg)


func _seta(tecla: Key) -> void:
	for apertou in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = tecla
		ev.physical_keycode = tecla
		ev.pressed = apertou
		root.push_input(ev)


func _process(_dt: float) -> bool:
	f += 1
	var m = main.menu
	if f == 5:
		var frota: Array = Main.frota_jogo()
		var vistos := {}
		for k in Selecao.CLASSES.size():
			var l: Array = m.por_aba[k]
			var nomes := l.map(func(i): return Selecao.rotulo(frota[i]))
			print("%s (%d): %s" % [Selecao.CLASSES[k][1], l.size(), ", ".join(nomes)])
			if l.size() > 13 or l.is_empty():
				_falha("aba %s com %d" % [Selecao.CLASSES[k][1], l.size()])
			var bonus_antes := false
			for i in l:
				vistos[i] = vistos.get(i, 0) + 1
				if not String(frota[i].id).begins_with(Selecao.CLASSES[k][0]):
					_falha("%s na aba %s" % [frota[i].name, Selecao.CLASSES[k][1]])
				var b: bool = frota[i].get("bonus", false)
				if bonus_antes and not b:
					_falha("bônus antes de %s" % frota[i].name)
				bonus_antes = bonus_antes or b
		for i in frota.size():
			if vistos.get(i, 0) != 1:
				_falha("%s aparece %d vezes" % [frota[i].name, vistos.get(i, 0)])
		print("frota %d, no menu %d" % [frota.size(), vistos.size()])
		# abre no de agora
		main._toggle_menu()
		var k_atual := Selecao.classe(frota[main.veh_idx])
		var sel: PackedInt32Array = m.lista.get_selected_items()
		var linha := sel[0] if sel.size() > 0 else -1
		print("aberto: aba %d (esperado %d), marcado %s (esperado %s)" % [m.aba, k_atual,
			Selecao.rotulo(frota[m.por_aba[m.aba][linha]]) if linha >= 0 else "-", frota[main.veh_idx].name])
		if not m.visible or m.aba != k_atual or linha < 0 or m.por_aba[m.aba][linha] != main.veh_idx:
			_falha("não abriu no veículo de agora")
	elif f in [7, 9, 11, 13]:
		# altura de cada aba (depois do layout do quadro)
		var k: int = m.aba
		var alt: float = m.get_combined_minimum_size().y
		print("aba %s: menu com %.0f px de altura" % [Selecao.CLASSES[k][1], alt])
		if alt > 700.0:
			_falha("aba %s não cabe em 720 px" % Selecao.CLASSES[k][1])
		var antes: int = m.aba
		_seta(KEY_RIGHT)
		if m.aba != (antes + 1) % Selecao.CLASSES.size():
			_falha("seta pra direita: aba %d -> %d" % [antes, m.aba])
	elif f == 15:
		var antes: int = m.aba
		_seta(KEY_LEFT)
		print("seta pra esquerda: aba %d -> %d" % [antes, m.aba])
		if m.aba != posmod(antes - 1, Selecao.CLASSES.size()):
			_falha("seta pra esquerda")
		# escolhe a Stinger (aba Motos)
		var frota: Array = Main.frota_jogo()
		for i in frota.size():
			if frota[i].name == "Stinger 125":
				alvo = i
		m._mostrar(Selecao.classe(frota[alvo]))
		m.lista.item_activated.emit(m.por_aba[m.aba].find(alvo))
	elif f == 25:
		print("escolheu a Stinger: veh_idx %d (esperado %d), menu %s" % [main.veh_idx, alvo,
			"aberto" if m.visible else "fechado"])
		if main.veh_idx != alvo or m.visible:
			_falha("escolher não montou ou não fechou")
		if main.car == null or main.car.chave() != "BIKE_BONUS_01":
			_falha("o carro montado não é a Stinger")
		print("teste_menu_veiculos: %s" % ("ok" if falhas == 0 else "FALHA"))
		return true
	return false
