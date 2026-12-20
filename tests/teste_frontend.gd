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
##  7. telas de dentro da garagem (num oficina.json só do teste): Upgrade (X
##     instala a peça), Tune & Setup do buggy (abas do 0x3eb230, marchas só com
##     o câmbio Level3, marcha presa 0.1 abaixo da de cima, freio 100 - frente
##     gravado e lido pelo factory_tuning), ATV sem câmbio = LIGHT_MISSING,
##     Paint Shop (grade, X grava a cor da paleta), Logos (áreas + FreeCam) e
##     Piloto (CHANGE_RIDER / GEAR; o cabelo trava na piloto; o piloto 3D na
##     cena RIDER com o keyframe da linha, o Name na aba TEXT da pintura).
## Uso: godot --headless --path . -s res://tests/teste_frontend.gd

const Main := preload("res://main.gd")
const FE := preload("res://menu/frontend.gd")
const Pecas := preload("res://carro/dados/pecas.gd")
const Pintura := preload("res://carro/visual/pintura.gd")
const PilotoPintura := preload("res://carro/piloto/piloto_pintura.gd")
const VD := preload("res://carro/dados/vehicle_data.gd")
const OFICINA := "user://teste_frontend_oficina.json"   # só deste teste (o rodar_tudo roda em paralelo)

var fase := 0
var q := 0
var espera := 0
var falhas := 0


func _initialize() -> void:
	for c in [Pecas, Pintura, PilotoPintura]:
		c.SALVAS = OFICINA
	DirAccess.remove_absolute(OFICINA)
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


## 7. as telas de dentro da garagem (Upgrade, Tune, Paint Shop, Logos, Piloto)
func _dentro(f) -> void:
	while f.escolhida() != "GARAGE" and f.opcao < f.opcoes.size() - 1:
		_ac(f, "dir")
	_ac(f, "ok")
	FE.escolha.classe = "Buggy"
	FE.escolha.veh["Buggy"] = 0
	_ac(f, "ok")                                   # VEHICLE
	var chave: String = FE.chave_de(f.veiculo())
	# Upgrade: X na categoria entra nas linhas; lados vê, X instala
	_ac(f, "dir")
	_ac(f, "ok")
	if f.pagina != "upgrade" or f.opcoes.is_empty() or f.opcoes[0] != "ENGINE_EXHAUSTS":
		_falha("Upgrade: %s %s" % [f.pagina, f.opcoes])
	_ac(f, "ok")
	var k0: String = f.linhas_pag(f.pagina)[0] if not f.linhas_pag(f.pagina).is_empty() else ""
	_ac(f, "dir")
	var vista: String = f._upg_visto(k0)
	_ac(f, "ok")
	if String(Pecas.salvas(chave).get(f.UPG_SLOT.get(k0, ""), "")) != vista:
		_falha("Upgrade: X não instalou %s (%s)" % [vista, Pecas.salvas(chave)])
	_ac(f, "voltar")
	_ac(f, "voltar")
	# Tune & Setup do buggy
	while f.escolhida() != "TUNE_AND_SETUP":
		_ac(f, "dir")
	_ac(f, "ok")
	if f.opcoes != ["SHOCKS", "GEARBOX", "GEAR_RATIOS", "BRAKES"]:
		_falha("abas do Tune (buggy): %s" % [f.opcoes])
	_ac(f, "dir")
	_ac(f, "dir")
	var esc0 := Pecas.salvas(chave)
	esc0["GearboxLevel"] = "GearboxLevel_Level1"     # o de fábrica varia por buggy
	Pecas.salvar(chave, esc0)
	f._memo.clear()
	if not f.linhas_pag(f.pagina).is_empty() or f._tune_desc() != "ID_LAYER_GEAR_RATIOS_HEAVY_MISSING":
		_falha("marchas com o câmbio de fábrica: %s %s" % [f.linhas_pag(f.pagina), f._tune_desc()])
	var esc := Pecas.salvas(chave)
	esc["GearboxLevel"] = "GearboxLevel_Level3"
	Pecas.salvar(chave, esc)
	f._memo.clear()
	if f.linhas_pag(f.pagina) != ["GEAR_1", "GEAR_2", "GEAR_3", "GEAR_4", "GEAR_5", "FINAL_DRIVE"]:
		_falha("marchas com Level3: %s" % [f.linhas_pag(f.pagina)])
	_ac(f, "ok")
	_ac(f, "baixo")                               # GEAR_2
	for i in 80:
		_ac(f, "dir")
	var g1: float = f._tune_rel("GEAR_1")
	var g2: float = f._tune_rel("GEAR_2")
	print("tune: 1ª %.2f, 2ª %.2f (presa 0.1 abaixo)" % [g1, g2])
	if g2 > g1 - 0.1 + 1e-3:
		_falha("a 2ª passou da 1ª - 0.1 (%.2f, %.2f)" % [g1, g2])
	_ac(f, "voltar")
	_ac(f, "dir")                                  # BRAKES
	_ac(f, "ok")
	for i in 3:
		_ac(f, "dir")
	var fb := int(f.valor("FRONT_BIAS"))
	var ft: Dictionary = VD.factory_tuning(Pecas.VEICULOS, Pecas.UPGRADES, String(f.veiculo().id), Pecas.salvas(chave))
	print("freio: frente %d, trás %s, factory_tuning %.2f" % [fb, f.valor("REAR_BIAS"), ft.front_bias])
	if fb != 53 or int(f.valor("REAR_BIAS")) != 47 or absf(float(ft.front_bias) - 0.53) > 1e-4:
		_falha("BRAKES: frente %d trás %s factory %.3f" % [fb, f.valor("REAR_BIAS"), ft.front_bias])
	_ac(f, "voltar")
	_ac(f, "voltar")
	# ATV (atv_marchas): câmbio de fábrica = LIGHT_MISSING
	FE.escolha.classe = "ATV"
	FE.escolha.veh["ATV"] = 0
	while f.escolhida() != "TUNE_AND_SETUP":
		_ac(f, "dir")
	_ac(f, "ok")
	while f.escolhida() != "GEAR_RATIOS":
		_ac(f, "dir")
	if f._tune_desc() != "ID_LAYER_GEAR_RATIOS_LIGHT_MISSING" or "BRAKES" in f.opcoes:
		_falha("Tune do ATV: %s %s" % [f._tune_desc(), f.opcoes])
	_ac(f, "voltar")
	# Paint Shop: baixo entra na grade, X grava a cor do cursor
	FE.escolha.classe = "Buggy"
	while f.escolhida() != "PAINT_SHOP":
		_ac(f, "dir")
	_ac(f, "ok")
	if f.pagina != "pintura" or f.opcoes != ["BASE", "PRIMARY", "SECONDARY", "USE_RIDER_COLORS", "USE_DEFAULT_COLORS"]:
		_falha("Paint Shop: %s %s" % [f.pagina, f.opcoes])
	elif f.paleta().size() == 128:
		_ac(f, "baixo")
		_ac(f, "dir")
		var cor: Color = f.paleta()[f.cursor]
		_ac(f, "ok")
		var salvo = Pintura.salvas(chave).get("base")
		if not salvo is Color or (salvo as Color).to_rgba32() != cor.to_rgba32() or f.grade:
			_falha("Paint Shop: X não gravou a base (%s x %s)" % [salvo, cor])
	_ac(f, "voltar")
	# Logos: as áreas do carro + FreeCam
	while f.escolhida() != "LOGOS":
		_ac(f, "dir")
	_ac(f, "ok")
	if f.pagina != "logos" or f.opcoes.is_empty() or f.opcoes[-1] != "FreeCam":
		_falha("Logos: %s %s" % [f.pagina, f.opcoes])
	print("logos: ", f.opcoes)
	_ac(f, "voltar")
	_ac(f, "voltar")
	# Piloto: CHANGE_RIDER / GEAR com linhas; X no PAINT_SHOP abre a pintura do piloto
	_ac(f, "dir")
	_ac(f, "ok")
	if f.pagina != "piloto" or f.linhas_pag(f.pagina) != ["GENDER", "HAIR", "SKIN", "NAME", "NUMBER"]:
		_falha("Piloto: %s %s" % [f.pagina, f.linhas_pag(f.pagina)])
	# o piloto 3D: cena RIDER, Default na fileira (0x3f03e8)
	if f._cena_garagem() != ["RIDER", "Default"]:
		_falha("Piloto: cena %s (RIDER / Default)" % [f._cena_garagem()])
	var pil_3d := FileAccess.file_exists("res://assets/piloto/piloto_menu.json")
	if pil_3d:
		f._vitrine_passo(0.5)
		if f.vitrine == null or f.vitrine.modo != "piloto" or f.vitrine.piloto == null:
			_falha("Piloto: a vitrine não montou o piloto")
	if PilotoPintura.carregar() != null:
		_ac(f, "ok")
		_ac(f, "dir")                              # GENDER -> FEMALE
		_ac(f, "baixo")
		var cab: String = f.valor("HAIR")
		if String(PilotoPintura.salvas().get("sexo", "")) != "f" or f.trocar_valor("HAIR", 1) or f.valor("HAIR") != cab:
			_falha("Piloto: sexo %s, cabelo mexeu na piloto" % PilotoPintura.salvas().get("sexo", ""))
		# na linha, o keyframe dela (HAIR -> Hair); o sexo novo troca o modelo
		if f._cena_garagem() != ["RIDER", "Hair"]:
			_falha("Piloto: keyframe da linha HAIR = %s" % [f._cena_garagem()])
		if pil_3d and f.vitrine and FileAccess.file_exists("res://assets/piloto/piloto_f.json") and f.vitrine._pil_sexo != "f":
			_falha("Piloto: a vitrine não trocou pra piloto (%s)" % f.vitrine._pil_sexo)
		_ac(f, "voltar")
	while f.escolhida() != "PAINT_SHOP":
		_ac(f, "dir")
	_ac(f, "ok")
	if f.pagina != "pintura_piloto" or not "TEXT" in f.opcoes:
		_falha("Paint Shop do piloto: %s %s" % [f.pagina, f.opcoes])
	# Paint Shop do piloto: a aba TEXT leva a câmera pro Name (0x3ed5a0)
	while f.escolhida() != "TEXT" and f.opcao < f.opcoes.size() - 1:
		_ac(f, "dir")
	if f._cena_garagem() != ["RIDER", "Name"]:
		_falha("Paint Shop do piloto: TEXT = %s (RIDER / Name)" % [f._cena_garagem()])
	_ac(f, "voltar")
	_ac(f, "voltar")
	_ac(f, "voltar")
	if f.pagina != "main":
		_falha("Back das telas de dentro não voltou pra Main (%s)" % f.pagina)
	DirAccess.remove_absolute(OFICINA)
	FE.escolha = {"evento": "", "pista": "", "classe": "", "voltas": 0, "veh": {}}
	f.opcao = 0


func _fim() -> bool:
	DirAccess.remove_absolute(OFICINA)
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
			_dentro(f)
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
