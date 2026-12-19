extends SceneTree
## Menu de fora da corrida (menu/frontend.gd) contra a RAM dos save states do
## Matheus (re/resultados_ram.py):
##  1. Menu Principal na Garagem (03_main_garage, tests/ref_menu.json): o
##     título e a sombra, a opção atual, a fileira das outras e o "Selec." da
##     barra, no canto de cima à esquerda de cada texto (NDC) e letra a letra
##     na tela 640 x 480;
##  2. título pequeno do histórico (04_single_events, ref_menu_hist.json): o
##     da tela de trás em 0.5 e o da de agora em 1.3, mais à direita e mais
##     alto (a faixa é torta);
##  3. a dica da faixa de baixo centrada (02_main_single, ref_menu_dica.json);
##  4. a barra: 1 botão no Menu Principal, 2 depois dele;
##  5. as linhas de ajuste (09_se_veiculo, ref_menu_linhas.json): rótulo,
##     valor 16 px depois dele, a linha escolhida maior e com as setas;
##  6. o caminho Garagem -> Veículo -> Trocar de Veículo, o veículo escolhido
##     pros lados na linha e a volta (salva no perfil);
##  7. a ficha dos veículos: o Renegade de fábrica tem 441 HP e 1.2 t (a
##     mesma conta do jogo: Drive_torque x 250 e Mass x 2204 lbs).
## Uso: godot --headless --path . -s res://tests/teste_menu.gd

var falhas := 0


func _falha(m: String) -> void:
	falhas += 1
	print("FALHA: ", m)


func _initialize() -> void:
	var f = load("res://menu/frontend.gd").new()
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(f)
	if not f.montar():
		print("teste_menu: ok (sem assets/ui: rode tools/fex_jogo.py; pulado)")
		quit()
		return
	f.lingua = "pt"                      # os save states são da versão PAL em português
	_layout(f)
	_linhas(f)
	_historico(f)
	_dica(f)
	_barra(f)
	_caminho(f)
	_fichas(f)
	f.free()
	print("teste_menu: %s" % ("ok" if falhas == 0 else "%d falhas" % falhas))
	quit(1 if falhas else 0)


## acha o texto medido pelo que ele diz; com perto (canto em px) escolhe o
## mais próximo (o título e a sombra dele dizem a mesma coisa)
static func _acha(ms: Array, txt: String, usados: Dictionary, perto := Vector2.INF):
	var achado = null
	var k_achado := -1
	var d_melhor := INF
	for k in ms.size():
		if usados.has(k) or String(ms[k].txt).to_lower() != txt.to_lower() or (ms[k].letras as Array).is_empty():
			continue
		var d: float = 0.0 if perto == Vector2.INF else (ms[k].letras[0].position - perto).length()
		if d < d_melhor:
			d_melhor = d
			achado = ms[k]
			k_achado = k
		if perto == Vector2.INF:
			break
	if k_achado >= 0:
		usados[k_achado] = true
	return achado


## 1. Menu Principal com a Garagem escolhida (03_main_garage)
func _layout(f) -> void:
	f.abrir("principal", [])
	f.opcao = 2                          # Garagem (a 3ª: Um Jogador, Multijogadores, Garagem)
	var ms: Array = f.medir()
	_contra_ram(ms, "res://tests/ref_menu.json", "03_main_garage", "layout do Menu Principal")


## compara os textos medidos com os da RAM (canto da 1ª letra, fim da última
## e a altura; nos girados, os 4 cantos da 1ª letra)
func _contra_ram(ms: Array, arq: String, de: String, oque: String) -> void:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(arq))
	var usados := {}
	var pior := 0.0
	var n := 0
	for e in ref.textos:
		var m = _acha(ms, String(e.txt), usados, Vector2((float(e.pos[0]) + 1.0) * 320.0,
			(1.0 - float(e.pos[1])) * 240.0))
		if m == null:
			_falha("sem o texto '%s' na tela" % e.txt)
			continue
		var ls: Array = m.letras
		if ls.is_empty():
			continue
		if e.has("x"):                   # texto reto: 1ª e última letra
			var larg: float = ls[-1].end.x - ls[0].position.x
			var erros := [absf(ls[0].position.x - float(e.x[0][0])),
				maxf(absf(ls[-1].end.x - float(e.x[-1][1])) - 0.0026 * larg, 0.0),
				absf(ls[0].position.y - float(e.y[0])), absf(ls[0].end.y - float(e.y[1]))]
			var p: float = erros.max()
			pior = maxf(pior, p)
			n += 1
			if p > 0.5:
				print("  %-16s nosso x %.2f..%.2f y %.2f..%.2f  RAM x %.2f..%.2f y %.2f..%.2f" % [e.txt,
					ls[0].position.x, ls[-1].end.x, ls[0].position.y, ls[0].end.y,
					e.x[0][0], e.x[-1][1], e.y[0], e.y[1]])
		else:                            # título girado: os 4 cantos da 1ª letra
			var l: Rect2 = ls[0]
			var rot: float = m.rot
			var cantos := [Vector2(l.position.x, l.end.y), l.position, l.end, Vector2(l.end.x, l.position.y)]
			var o := l.position
			var p2 := 0.0
			for c in 4:
				var v: Vector2 = o + (cantos[c] - o).rotated(-rot)
				var r: Array = e.letra0[c]
				p2 = maxf(p2, (v - Vector2(float(r[0]), float(r[1]))).length())
			if p2 > 0.5:
				print("  título '%s' (x %.4f): canto 0 nosso (%.2f, %.2f), RAM (%.2f, %.2f), pior %.2f px" % [
					e.txt, e.pos[0], o.x, o.y, float(e.letra0[1][0]), float(e.letra0[1][1]), p2])
			pior = maxf(pior, p2)
			n += 1
	print("  textos x RAM (%s): %d conferidos, pior %.3f px" % [de, n, pior])
	if pior > 0.5 or n < ref.textos.size():
		_falha(oque)


## 5. as linhas de ajuste: as 4 do 09_se_veiculo (a 3ª escolhida), com os
## mesmos textos. A tela é outra, mas as linhas são as mesmas do LAYER_SELECTOR
func _linhas(f) -> void:
	f.abrir("trocar", ["principal", "garagem", "veiculo"])
	f.ajustes = [
		{"rotulo": "MODO DE CORRIDA", "valores": ["CORRIDA"], "i": 0},
		{"rotulo": "SELECCIONAR PISTA", "valores": ["Coyote Fields"], "i": 0},
		{"rotulo": "TIPO DE VEÍCULO", "valores": ["ATV"], "i": 0},
		{"rotulo": "Voltas", "valores": ["3"], "i": 0},
	]
	f.foco = 3                       # a 3ª linha é a escolhida no save state
	_contra_ram(f.medir(), "res://tests/ref_menu_linhas.json", "09_se_veiculo", "linhas de ajuste")


## 2. o título pequeno da tela de trás (04_single_events: Menu Principal ->
## Um Jogador). Aqui o caminho é outro, mas a conta do LAYER_HISTORY é a mesma
func _historico(f) -> void:
	# o caminho do save state é Menu Principal -> Um Jogador; aqui o título da
	# 2ª tela vira o mesmo pra conferir a conta do LAYER_HISTORY
	f.TELAS["garagem"]["titulo"] = "SINGLE_PLAYER"
	f.abrir("garagem", ["principal"])
	var ms: Array = f.medir()
	f.TELAS["garagem"]["titulo"] = "GARAGE"
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/ref_menu_hist.json"))
	var alvo := {"UM JOGADOR": [-0.4510, 0.8969, 1.3], "MENU PRINCIPAL  ": [-0.9150, 0.8045, 0.5]}
	var pior := 0.0
	for s in alvo:
		var d0: Array = alvo[s]
		var m = _acha(ms, s, {}, Vector2((float(d0[0]) + 1.0) * 320.0, (1.0 - float(d0[1])) * 240.0))
		if m == null or (m.letras as Array).is_empty():
			_falha("sem '%s' no histórico" % s)
			continue
		var l: Rect2 = m.letras[0]
		# canto de cima à esquerda em NDC (o que a RAM guarda no +0x30)
		var x: float = l.position.x / 320.0 - 1.0
		var y: float = 1.0 - l.position.y / 240.0
		var d: Array = alvo[s]
		var ex: float = absf(x - float(d[0])) * 320.0
		var ey: float = absf(y - float(d[1])) * 240.0
		if maxf(ex, ey) > 1.0:
			print("  '%s': nosso (%.4f, %.4f), RAM (%.4f, %.4f) -> %.2f px em x, %.2f em y" % [s, x, y, d[0], d[1],
				ex, ey])
		pior = maxf(pior, maxf(ex, ey))
	print("  histórico x RAM (04_single_events): pior %.2f px" % pior)
	if pior > 1.0:
		_falha("título do histórico")
	var _r = ref


## 3. a dica da faixa de baixo (02_main_single: centrada)
func _dica(f) -> void:
	f.abrir("principal", [])
	var ms: Array = f.medir()
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/ref_menu_dica.json"))
	var ram = null
	for e in ref.textos:
		if String(e.txt).begins_with("Bem-vindo"):
			ram = e
	var nosso = null
	for m in ms:
		if String(m.txt).begins_with("Bem-vindo"):
			nosso = m
	if ram == null or nosso == null:
		_falha("sem a dica (nossa: %s)" % (nosso != null))
		return
	# a dica do jogo anda pela faixa (cDOTips, mScrollSpeed): no save state ela
	# está no meio do passeio, então só a altura dá pra comparar. A nossa fica
	# parada e centrada (NOSSO)
	var ls: Array = nosso.letras
	var y_ram: float = (1.0 - float(ram.pos[1])) * 240.0
	var dy: float = ls[0].position.y - y_ram
	var meio: float = (ls[0].position.x + ls[-1].end.x) * 0.5
	print("  dica: centrada em x %.1f (tela 320), altura %.2f px do que a RAM mostra" % [meio, dy])
	if absf(meio - 320.0) > 2.0:
		_falha("a dica não está centrada")
	if absf(dy) > 6.0:
		_falha("a dica está %.1f px fora em y" % dy)


## 4. a barra de baixo: X Selec. sozinho no Menu Principal, com △ Voltar depois
func _barra(f) -> void:
	f.abrir("principal", [])
	var ms: Array = f.medir()
	var um = _acha(ms, "Selec.", {})
	f.abrir("garagem", ["principal"])
	var ms2: Array = f.medir()
	var dois = _acha(ms2, "Selec.", {})
	var volta = _acha(ms2, "Voltar", {})
	if um == null or dois == null or volta == null:
		_falha("barra: faltou botão (%s, %s, %s)" % [um != null, dois != null, volta != null])
		return
	var ok := absf(um.letras[0].position.x - 544.92) < 0.5 and absf(dois.letras[0].position.x - 421.72) < 0.5 \
		and absf(volta.letras[0].position.x - 550.55) < 0.5
	print("  barra: 1 botão em x %.2f (RAM 544.92), 2 em %.2f e %.2f (421.72, 550.55)" % [
		um.letras[0].position.x, dois.letras[0].position.x, volta.letras[0].position.x])
	if not ok:
		_falha("posição dos botões da barra")


## 5. o caminho da garagem e a escolha do veículo
func _caminho(f) -> void:
	f.abrir("principal", [])
	f.opcao = f.opcoes.find("GARAGE")
	f.escolher()
	if f.pagina != "garagem" or f.historico != ["principal"]:
		_falha("Garagem não abriu (%s %s)" % [f.pagina, f.historico])
	f.opcao = f.opcoes.find("VEHICLE")
	f.escolher()
	if f.pagina != "veiculo":
		_falha("Veículo não abriu (%s)" % f.pagina)
	f.opcao = f.opcoes.find("CHANGE_VEHICLE")
	f.escolher()
	var n_frota: int = 0 if f.ajustes.is_empty() else (f.ajustes[0].valores as Array).size()
	if f.pagina != "trocar" or n_frota < 20 or f.foco != 1:
		_falha("Trocar de Veículo não abriu com a linha do veículo (%s, %d veículos, foco %d)" % [f.pagina,
			n_frota, f.foco])
		return
	# o veículo anda pros lados na linha (como o modo de corrida do jogo)
	var antes: String = f.veiculo_na_tela()
	if not f.andar(1) or f.veiculo_na_tela() == antes:
		_falha("a seta da direita não trocou o veículo")
	if f.andar(-1) and f.andar(-1):
		_falha("a linha passou da ponta da esquerda")
	f.andar(1)
	var id: String = f.veiculo_na_tela()
	f.escolher()
	if f.pagina != "veiculo":
		_falha("depois de escolher o veículo não voltou (%s)" % f.pagina)
	if String(preload("res://menu/perfil.gd").carregar().veiculo) != id:
		_falha("o veículo escolhido não foi pro perfil")
	print("  caminho: Garagem -> Veículo -> Trocar (%d veículos), escolheu %s" % [n_frota, id])
	f.voltar()
	f.voltar()
	if f.pagina != "principal" or not f.historico.is_empty():
		_falha("a volta não chegou no Menu Principal (%s)" % f.pagina)
	# devolve o perfil pro Renegade (o teste não deve mudar o jogo de quem roda)
	preload("res://menu/perfil.gd").salvar({"veiculo": "BUGGY_10"})


## 6. a ficha de cada veículo (a conta do jogo)
func _fichas(f) -> void:
	var b: Dictionary = f.veiculos.barras("BUGGY_10")
	var hp := float(String(b.power[1]).to_int())
	var lbs := float(String(b.weight[1]).to_int())
	var kg := float(String(f.veiculos.barras("BUGGY_10", true).weight[1]).to_int())
	print("  Renegade de fábrica: %d HP, %d lbs, %d kg" % [hp, lbs, kg])
	if absf(hp - 441.0) > 1.0:
		_falha("o Renegade devia ter 441 HP (Drive_torque x 250), deu %.0f" % hp)
	if absf(kg - 1200.0) > 1.0:
		_falha("o Renegade devia ter 1200 kg (save state), deu %.0f" % kg)
	if absf(lbs - kg * 2.204) > 2.0:
		_falha("lbs e kg não batem (%.0f x %.0f)" % [lbs, kg])
	if not f.veiculos.trancado("BUGGY_10"):
		_falha("o Renegade é LOCKED no vehicles.xml")
