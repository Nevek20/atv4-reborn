extends SceneTree
## Front-end (menu/frontend.gd + main.gd do_menu). Confere:
##  1. Press Start -> Main com os itens na ordem do exe (0x551ea0); item que
##     ainda não funciona toca o Back e fica; Back volta;
##  2. Single Player na ordem da tela (save states); Single Events com os
##     tipos de evento na fileira (SUPERCROSS antes do RALLYCROSS), as
##     linhas MODO / PISTA / VEÍCULO / VOLTAS (3 de começo), cima na 1ª linha
##     sobe pra fileira;
##  3. pré-corrida (o vídeo do speedrun): linhas VEHICLE e TIRES pelos lados,
##     ficha do Sphinx speedrun (2204 lbs, ~270 hp), TireSurfaceWeather (RX01
##     DIRT + TARMAC, DIRT_PREMIUM nota 10); START_RACE abre
##     o main.tscn com a pista, o veículo (índice da frota_jogo) e as voltas,
##     e a corrida começa sozinha;
##  4. Exit da Race again volta pro front-end na pré-corrida, com a escolha;
##  5. Training abre o treino livre e o Esc volta pro front-end;
##  6. Garagem (Garage.fex; itens das tabelas do exe): Garage -> VEHICLE /
##     RIDER -> CHANGE_VEHICLE / UPGRADE / TUNE_AND_SETUP / PAINT_SHOP / LOGOS
##     -> Trocar de Veículo com a linha VEHICLE pros lados (sem fileira), X
##     fica com o veículo e volta; preço e cadeado do vehicles.xml.
## Uso: godot --headless --path . -s res://tests/teste_frontend.gd

const Main := preload("res://main.gd")
const FE := preload("res://menu/frontend.gd")

var fase := 0
var q := 0
var espera := 0
var falhas := 0


func _initialize() -> void:
	FE.escolha = {"evento": "", "pista": "", "classe": "", "voltas": 0, "veh": {}}
	FE.pagina_volta = ""
	Main.do_menu = {}
	change_scene_to_file("res://menu/frontend.tscn")


func _falha(m: String) -> void:
	falhas += 1
	print("FALHA: ", m)


func _tecla(k: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = k
	ev.keycode = k
	ev.pressed = true
	root.push_input(ev)
	var solta := ev.duplicate()
	solta.pressed = false
	root.push_input(solta)


## uma ação no front-end sem esperar a animação do seletor
func _ac(f, a: String) -> void:
	f.anim = -1.0
	f.acao(a)
	f.anim = -1.0


## 6. a Garagem, saindo e voltando pra Main (a escolha volta a de começo pro
## resto do teste)
func _garagem(f) -> void:
	while f.escolhida() != "GARAGE" and f.opcao < f.opcoes.size() - 1:
		_ac(f, "dir")
	_ac(f, "ok")
	if f.pagina != "garagem" or f.opcoes != ["VEHICLE", "RIDER"]:
		_falha("Garagem: %s %s" % [f.pagina, f.opcoes])
	_ac(f, "ok")
	if f.pagina != "veiculo" or f.opcoes != ["CHANGE_VEHICLE", "UPGRADE", "TUNE_AND_SETUP", "PAINT_SHOP", "LOGOS"]:
		_falha("Veículo da garagem: %s %s" % [f.pagina, f.opcoes])
	_ac(f, "ok")
	if f.pagina != "trocar" or not f.foco_linhas or not f.opcoes.is_empty():
		_falha("Trocar de Veículo: %s foco %s opções %s" % [f.pagina, f.foco_linhas, f.opcoes])
	var antes: String = f.valor("VEHICLE")
	_ac(f, "dir")
	var escolhido: String = f.valor("VEHICLE")
	if escolhido == antes or escolhido == "":
		_falha("a seta não trocou o veículo (%s -> %s)" % [antes, escolhido])
	_ac(f, "cima")
	if f.pagina != "trocar" or not f.foco_linhas:
		_falha("cima no Trocar saiu da linha (não tem fileira)")
	_ac(f, "ok")
	if f.pagina != "veiculo" or f.valor("VEHICLE") != escolhido:
		_falha("X no Trocar: %s, veículo %s (esperado %s)" % [f.pagina, f.valor("VEHICLE"), escolhido])
	print("garagem: %s -> %s; Renegade trancado %s, ATV_02 custa %d" % [antes, escolhido,
		FE.trancado({"id": "BUGGY_10"}), FE.custo({"id": "ATV_02"})])
	if not FE.trancado({"id": "BUGGY_10"}) or FE.custo({"id": "ATV_02"}) != 15000:
		_falha("loja do vehicles.xml: trancado/custo errados")
	_ac(f, "voltar")
	_ac(f, "voltar")
	if f.pagina != "main":
		_falha("Back da Garagem não voltou pra Main (%s)" % f.pagina)
	FE.escolha = {"evento": "", "pista": "", "classe": "", "voltas": 0, "veh": {}}
	f.opcao = 0


func _fim() -> bool:
	print("teste_frontend: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	quit()
	return true


func _process(_dt: float) -> bool:
	q += 1
	if q > 6000:
		_falha("estourou na fase %d" % fase)
		return _fim()
	var cena := current_scene
	match fase:
		0:
			if cena == null or not cena.has_method("acao"):
				return false
			var f = cena
			if f.lay.is_empty():
				_falha("sem data/fex_frontend.json ou assets/ui: rode tools/fex_jogo.py")
				return _fim()
			if f.pagina != "start":
				_falha("não abriu no Press Start (%s)" % f.pagina)
			var ps: Array = FE.pistas()
			print("pistas com terreno: ", ps)
			if not "rx01" in ps:
				_falha("rx01 fora da lista de pistas")
			_tecla(KEY_ENTER)
			fase = 1
		1:
			var f = cena
			if f.pagina != "main" or f.opcoes != ["SINGLE_PLAYER", "MULTIPLAYER", "GARAGE", "TRACK_EDITOR", "OPTIONS"]:
				_falha("Main: %s %s" % [f.pagina, f.opcoes])
			_ac(f, "dir")
			_ac(f, "ok")
			if f.pagina != "main" or f.ultimo_som != f.SOM_PONTA:
				_falha("MULTIPLAYER (não portado) saiu da Main ou não tocou o Back (%s)" % f.ultimo_som)
			_ac(f, "voltar")
			if f.pagina != "start":
				_falha("Back na Main não voltou pro Press Start")
			_ac(f, "ok")
			_garagem(f)
			_ac(f, "ok")
			if f.pagina != "single" or f.escolhida() != "SINGLE_EVENTS":
				_falha("Single Player: %s %s" % [f.pagina, f.escolhida()])
			if f.opcoes != ["SINGLE_EVENTS", "STORY_MODE", "CLASSIC_MODE", "TRAINING", "RECORDS"]:
				_falha("itens da Single Player: %s" % [f.opcoes])
			_ac(f, "ok")
			# Single Events (save states 06 a 10b): os tipos de evento na
			# fileira, as linhas MODO / PISTA / VEÍCULO / VOLTAS com o foco
			print("eventos: %s, escolha %s" % [f.opcoes, FE.escolha])
			if f.pagina != "eventos" or not f.foco_linhas or f.opcoes != FE.eventos():
				_falha("Single Events: %s %s foco %s" % [f.pagina, f.opcoes, f.foco_linhas])
			if not ("SUPERCROSS" in f.opcoes and "RALLYCROSS" in f.opcoes) \
					or f.opcoes.find("SUPERCROSS") > f.opcoes.find("RALLYCROSS"):
				_falha("ordem dos eventos (SUPERCROSS antes do RALLYCROSS): %s" % [f.opcoes])
			# sobe pra fileira e vai pro RALLYCROSS: a pista vira a rx01
			_ac(f, "cima")
			if f.foco_linhas:
				_falha("cima na 1ª linha não subiu pra fileira")
			while f.escolhida() != "RALLYCROSS" and f.opcao < f.opcoes.size() - 1:
				_ac(f, "dir")
			if FE.escolha.evento != "RALLYCROSS" or FE.escolha.pista != "rx01" or FE.escolha.classe != "Buggy":
				_falha("RALLYCROSS: %s" % FE.escolha)
			if FE.classes_da("rx01") != ["Buggy", "Truck"]:
				_falha("classes da rx01: %s" % [FE.classes_da("rx01")])
			# desce pras linhas: VEÍCULO -> Truck, VOLTAS 3 -> 2
			for i in 3:
				_ac(f, "baixo")
			if f.linha_sel != 2:
				_falha("linha do TIPO DE VEÍCULO: %d" % f.linha_sel)
			_ac(f, "dir")
			if FE.escolha.classe != "Truck":
				_falha("classe: %s" % FE.escolha.classe)
			_ac(f, "baixo")
			if int(FE.escolha.voltas) != 3:
				_falha("voltas de começo (3, save states): %s" % FE.escolha.voltas)
			_ac(f, "esq")
			if int(FE.escolha.voltas) != 2:
				_falha("voltas: %s" % FE.escolha.voltas)
			_ac(f, "ok")
			if f.pagina != "pre" or f.escolhida() != "RACE_OPTIONS":
				_falha("pré-corrida: %s %s" % [f.pagina, f.escolhida()])
			if f.titulos != ["MAIN_MENU", "SINGLE_PLAYER", "SINGLE_EVENTS"]:
				_falha("histórico: %s" % [f.titulos])
			# pré-corrida do vídeo: o foco nas linhas VEHICLE / TIRES, sem o
			# STAGE_MAP (circuito), a opção atual apagada
			if f.opcoes != ["RACE_OPTIONS", "GARAGE", "START_RACE"] or not f.foco_linhas or not f.opcao_apagada:
				_falha("pré-corrida: itens %s, foco %s" % [f.opcoes, f.foco_linhas])
			_ac(f, "dir")                         # VEHICLE: o 2º truck
			if int(FE.escolha.veh.get("Truck", -1)) != 1:
				_falha("VEHICLE pelos lados: %s" % FE.escolha.veh)
			# TIRES: troca e volta (salva na oficina do teste, OFICINA_ARQ)
			_ac(f, "baixo")
			var p0: String = f.pneus()[1]
			_ac(f, "dir")
			var p1: String = f.pneus()[1]
			_ac(f, "esq")
			print("pneus: %s -> %s -> %s (%d no catálogo)" % [p0, p1, f.pneus()[1], f.pneus()[0].size()])
			if p1 == p0 or f.pneus()[1] != p0:
				_falha("TIRES pelos lados: %s %s %s" % [p0, p1, f.pneus()[1]])
			# ficha (0x1f5e90) e o TireSurfaceWeather: o Sphinx do speedrun no vídeo
			var fi := FE.ficha(Main.VEHICLES[2], "Buggy")
			print("ficha do Sphinx speedrun: %s hp, %d lbs, curva %s" % [FE.um_decimal(fi.hp), int(fi.lbs), FE.um_decimal(fi.curva)])
			if int(fi.lbs) != 2204 or absf(fi.hp - 270.0) > 0.11 or absf(fi.b_lbs - 1.0 / 2.4) > 1e-3:
				_falha("ficha: %s" % fi)
			var inf := FE.info_pista("rx01")
			print("rx01: %s, DIRT_PREMIUM nota %d; cl01: %s" % [inf, FE.nota_pneu("rx01", "DIRT_PREMIUM"), FE.info_pista("cl01")])
			if inf.get("Surface") != "DIRT" or inf.get("Surface2") != "TARMAC" or FE.nota_pneu("rx01", "DIRT_PREMIUM") != 10 \
					or FE.nota_pneu("rx01", "DIRT_BUDGET") != 8 or FE.info_pista("cl01").get("Surface") != "DIRT":
				_falha("TireSurfaceWeather")
			_ac(f, "ok")                          # sai das linhas
			if f.foco_linhas or f.opcao_apagada:
				_falha("X nas linhas não voltou pra fileira")
			for i in 2:
				_ac(f, "dir")
			if f.escolhida() != "START_RACE":
				_falha("não chegou no START_RACE (%s)" % f.escolhida())
			_ac(f, "ok")
			var esp := FE.indice_jogo("Truck", 1)
			if f.lancado != "corrida" or int(Main.do_menu.get("veh", -1)) != esp or Main.pista_atual != "rx01":
				_falha("START_RACE: %s %s %s" % [f.lancado, Main.do_menu, Main.pista_atual])
			if Main.frota_jogo()[esp].id != Main.TRUCKS[1].id:
				_falha("índice da frota_jogo: %s x %s" % [Main.frota_jogo()[esp].id, Main.TRUCKS[1].id])
			fase = 2
		2:
			# a cena do jogo, com a corrida começando sozinha
			if cena == null or not ("corrida" in cena) or cena.car == null or cena.corrida == null:
				return false
			var m = cena
			espera += 1
			if espera < 5:
				return false
			print("corrida: %s, estado %d, voltas %d, pista %s" % [m.car.vehicle_id, m.corrida.estado, m.corrida.voltas, Main.pista()])
			if m.car.vehicle_id != Main.TRUCKS[1].id:
				_falha("veículo na corrida: %s" % m.car.vehicle_id)
			if not (m.corrida.estado in [m.corrida.INTRO, m.corrida.CONTANDO]):
				_falha("a corrida não começou sozinha (estado %d)" % m.corrida.estado)
			if m.corrida.voltas != 2:
				_falha("voltas da corrida: %d" % m.corrida.voltas)
			m.resultados.abrir_menu("de_novo", ["RESTART", "EXIT"])
			m.menu_acao("de_novo", "ok", "EXIT")
			espera = 0
			fase = 3
		3:
			if cena == null or not cena.has_method("acao"):
				return false
			var f = cena
			espera += 1
			if espera < 3:
				return false
			print("voltou: página %s, escolha %s" % [f.pagina, FE.escolha])
			if f.pagina != "pre" or FE.escolha.classe != "Truck" or int(FE.escolha.voltas) != 2:
				_falha("Exit não voltou pra pré-corrida com a escolha")
			if not Main.do_menu.is_empty():
				_falha("do_menu ficou: %s" % Main.do_menu)
			# Training: treino livre (Back: sai das linhas, da pré-corrida e da Single Events)
			for i in 3:
				_ac(f, "voltar")
			if f.pagina != "single":
				_falha("Back x3 da pré-corrida: %s" % f.pagina)
			for i in 3:
				_ac(f, "dir")
			if f.escolhida() != "TRAINING":
				_falha("3 depois do SINGLE_EVENTS: %s" % f.escolhida())
			_ac(f, "ok")
			if f.lancado != "treino" or bool(Main.do_menu.get("corrida", true)):
				_falha("Training: %s %s" % [f.lancado, Main.do_menu])
			espera = 0
			fase = 4
		4:
			if cena == null or not ("corrida" in cena) or cena.car == null:
				return false
			var m = cena
			espera += 1
			if espera < 5:
				return false
			if m.corrida and m.corrida.estado != m.corrida.LIVRE:
				_falha("Training começou a corrida (estado %d)" % m.corrida.estado)
			_tecla(KEY_ESCAPE)
			espera = 0
			fase = 5
		5:
			if cena == null or not cena.has_method("acao"):
				return false
			print("Esc no treino: voltou pro front-end (%s)" % cena.pagina)
			if cena.pagina != "single":
				_falha("Esc do treino voltou pra %s" % cena.pagina)
			return _fim()
	return false
