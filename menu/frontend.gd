extends "res://menu/fex_tela.gd"
## O menu de fora da corrida, desenhado pelas camadas do jogo
## (data/fex_menu.json, tools/fex_jogo.py). Toda tela é a mesma moldura, o
## LAYER_FIXED do Frontend\Common.fex, com (nesta ordem) o fundo, o
## ID_NEW_PINGURENDERER (o veículo 3D), o título LAYER_HISTORY, o
## ID_PER_SCREEN_CONTENT (a camada da tela), o LAYER_SELECTOR (a fileira de
## opções), o LAYER_TIPS (a faixa de baixo) e o LAYER_BUTTON_DPAD (os botões).
##
## As telas e as opções de cada uma são as do exe (as classes cMainMenuState
## 0x5bc688, cGarageMainState 0x5c0010 e 0x5c0268, cVehicleMainState 0x5bd9d0
## e cRiderMainState 0x5c0190, que carregam "Frontend\Garage.fex" em 0x1190e0):
##   Menu Principal: Um Jogador, Multijogadores, Garagem, Editor de Pistas,
##                   Opções (as 2 últimas pelas chaves Track_Editor e Options,
##                   que são o que a RAM do 03_main_garage mostra escrito)
##   Garagem:        Veículo (cVehicleMainState), Piloto (cRiderMainState)
##   Veículo:        Trocar de Veículo, Actualizar, Afinar & Definição,
##                   Pintura, Logos
##   Piloto:         Mudar Piloto, Roupa, Pintura, Logos
##   Trocar:         o veículo numa LINHA DE AJUSTE (cDOSelectorSetting),
##                   escolhido pros lados com as setas, como o "modo de
##                   corrida" do Single Events (o Matheus corrigiu, dez/2026)
## Conferido com a RAM dos save states do Matheus (tests/ref_menu*.json,
## re/resultados_ram.py): 03_main_garage (título, opção atual, as outras e a
## barra), 04_single_events (o título pequeno do histórico) e 02_main_single
## (a dica). O desenho em si está no menu/fex_tela.gd.
##
## O que ainda não existe vira opção que não faz nada (como Game options na
## pausa): Multijogadores, Editor de Pistas, Opções, Actualizar, Afinar,
## Pintura, Logos, Mudar Piloto e Roupa. NOSSO: "Um Jogador" entra direto no
## treino livre (main.tscn) enquanto não tem Single Events, e o veículo
## escolhido no Trocar de Veículo fica no perfil (menu/perfil.gd).

const ARQ := "res://data/fex_menu.json"
const JOGO := "res://main.tscn"
const Main := preload("res://main.gd")
const Perfil := preload("res://menu/perfil.gd")
const Garagem3D := preload("res://menu/garagem_3d.gd")
const Veiculos := preload("res://menu/garagem_veiculos.gd")

# telas: camada do .fex, título (chave da tabela de textos), dica da faixa de
# baixo, opções (chaves) e a cena 3D (GARAGE.xml) de cada uma
var TELAS := {
	"principal": {"camada": "LAYER_MAIN_MENU", "titulo": "MAIN_MENU", "dica": "TIPS_MAIN_MENU",
		"opcoes": ["SINGLE_PLAYER", "MULTIPLAYER", "GARAGE", "Track_Editor", "Options"]},
	"garagem": {"camada": "LAYER_GARAGE_MAIN", "titulo": "GARAGE", "dica": "GARAGE_DESC",
		"opcoes": ["VEHICLE", "RIDER"], "cena": "GARAGE", "quadro": {"VEHICLE": "Vehicle", "RIDER": "Rider"},
		"silhueta": "GarageMain"},
	"veiculo": {"camada": "LAYER_VEHICLE_MAIN", "titulo": "VEHICLE",
		"opcoes": ["CHANGE_VEHICLE", "UPGRADE", "TUNE_AND_SETUP", "PAINT_SHOP", "LOGOS"],
		"cena": "VEHICLE", "quadro": {}, "silhueta": "GarageMain", "barras": true},
	"piloto": {"camada": "LAYER_RIDER_MAIN", "titulo": "RIDER",
		"opcoes": ["CHANGE_RIDER", "GEAR", "PAINT_SHOP", "LOGOS"],
		"cena": "GARAGE", "quadro": {}, "quadro_fixo": "Rider", "silhueta": "GarageMain"},
	"trocar": {"camada": "LAYER_CHANGE_VEHICLE", "titulo": "CHANGE_VEHICLE", "frota": true, "opcoes": [],
		"linhas": ["VEHICLE"], "cena": "VEHICLE", "quadro_fixo": "ChangeVehicle",
		"silhueta": "GarageChangeVehicle", "barras": true},
}
# pra onde cada opção leva (o resto ainda não existe)
const VAI := {"GARAGE": "garagem", "VEHICLE": "veiculo", "RIDER": "piloto", "CHANGE_VEHICLE": "trocar"}
# título: a sombra (ID_TITLE_BG_TEXT) anda 0.00723 x a escala pra direita
# (RAM: 0.0094 no título 1.3 do 03_main_garage, 0.0035 no 0.5 do 04)
const SOMBRA_TITULO := 0.00723
# o jogo põe o título 2.5 px (0.0104 NDC) mais alto que a conta direta do
# rect do .fex: bate no 03_main_garage, no 04_single_events (o pequeno fica
# exato) e no 09_se_veiculo. O porquê (o ID_TRANSITION_FRAME do LAYER_HISTORY?)
# ainda não foi achado
const SOBE_TITULO := 0.010417
const TITULO_ESC := 1.3           # ID_TITLE_TEXT mScale
const HIST_ESC := 0.5             # ID_OLD_TITLES_TEXT mScale
# o título grande começa logo depois do histórico, que leva 2 espaços no fim
# (na RAM do 04 o texto pequeno é "MENU PRINCIPAL  ", com os 2 espaços)
const SEP_HIST := "  "
# barra de baixo (RAM: 1 botão no 03, 2 no 04 e no 09): texto em y -0.7033,
# escala 0.8, x pela quantidade de botões; o ícone acaba onde o texto começa
# linha de ajuste (cDOSelectorSetting, RAM do 09_se_veiculo e do 04): o
# rótulo começa no canto do ID_SETTING_N em mNormalScale (0.75) e o valor
# vem 16 px depois do avanço dele (o mesmo GAP_OPCAO do seletor), já com o
# rótulo em maiúsculas. Na linha escolhida o valor vai pra mHighlightScale
# (0.9), tudo fica na cor de destaque e a seta da esquerda (left_arrow,
# 12.8 px) entra entre o rótulo e o valor
const SEP_VALOR := " "            # o valor da RAM vem " assim ", com espaço dos 2 lados
const BARRA_Y := -0.7033
const BARRA_ESC := 0.8
const BARRA_X := [[0.7030], [0.3180, 0.7205]]
const BOTAO_W := 0.15
const BOTAO_Y := -0.908333
const BOTAO_H := 0.233333
# o que o código do jogo liga e desliga nessas camadas
const ESCONDIDOS := ["ID_LOADING_STRING", "ID_LOADINGCOGS", "ID_LOADING_PULSE", "ID_LOADING_SILHOUETTE",
	"ID_BG_MOVIE", "ID_TRACKSELECT", "ID_NEW_VANILLAINFOBOX", "ID_TEST_COMPOSITOR"]

var historico: Array = []         # telas por onde passou (o título pequeno)
var ajustes: Array = []           # linhas da tela: [{rotulo, valores, i}]
var foco := 0                     # 0 = a fileira de opções, 1..n = a linha n - 1
var escolha := {}                 # tela -> opção em que parou
var cena3d = null                 # garagem_3d.gd (null sem os assets do carro)
var perfil := {}
var veiculos = null               # garagem_veiculos.gd: frota, preço, barras
var _3d_rect := Rect2()
var _na_pagina := false           # desenhando a camada da tela (dentro do ID_PER_SCREEN_CONTENT)


## a cena do menu (menu/menu.tscn, a primeira do jogo) monta sozinha; nos
## testes quem cria chama montar()
func _ready() -> void:
	if lay.is_empty():
		montar()


func montar() -> bool:
	if not lay.is_empty():
		return true
	if not montar_fex(ARQ):
		return false
	perfil = Perfil.carregar()
	veiculos = Veiculos.new()
	veiculos.carregar()
	cena3d = Garagem3D.new()
	if cena3d.montar():
		add_child(cena3d)
	else:
		cena3d.free()
		cena3d = null
	abrir("principal", [])
	visible = true
	return true


## abre uma tela (hist = as telas de trás, pro título pequeno)
func abrir(tela: String, hist: Array) -> void:
	if not TELAS.has(tela):
		return
	pagina = tela
	historico = hist.duplicate()
	opcoes = _opcoes_de(tela)
	opcao = clampi(int(escolha.get(tela, 0)), 0, maxi(opcoes.size() - 1, 0))
	ajustes = _linhas_de(tela)
	foco = 0 if not opcoes.is_empty() else 1
	anim = -1.0
	t = 0.0
	_3d()
	tocar(SOM_ATIVA)
	queue_redraw()


## as opções da fileira de cima
func _opcoes_de(tela: String) -> Array:
	return (TELAS[tela].get("opcoes", []) as Array).duplicate()


## as linhas de ajuste da tela (cDOSelectorSetting): rótulo + valores
func _linhas_de(tela: String) -> Array:
	var d: Dictionary = TELAS[tela]
	var out := []
	for r in d.get("linhas", []):
		if d.get("frota", false):
			out.append({"rotulo": r, "valores": veiculos.ids(),
				"i": maxi(veiculos.ids().find(String(perfil.veiculo)), 0)})
		else:
			out.append({"rotulo": r, "valores": [], "i": 0})
	return out


## o valor em que a linha k está (chave de texto ou "")
func valor_de(k: int) -> String:
	if k < 0 or k >= ajustes.size():
		return ""
	var l: Dictionary = ajustes[k]
	var v: Array = l.valores
	return String(v[l.i]) if l.i >= 0 and l.i < v.size() else ""


## o veículo que a tela está mostrando (o da linha, ou o do perfil)
func veiculo_na_tela() -> String:
	if TELAS[pagina].get("frota", false) and not ajustes.is_empty():
		return valor_de(0)
	return String(perfil.veiculo)


func escolhida() -> String:
	return String(opcoes[opcao]) if opcao >= 0 and opcao < opcoes.size() else ""


## põe o carro e a câmera da tela de agora
func _3d() -> void:
	if cena3d == null:
		return
	var d: Dictionary = TELAS[pagina]
	# sem veículo na tela (Menu Principal), o mundo 3D para de desenhar
	cena3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS if d.has("cena") else SubViewport.UPDATE_DISABLED
	if not d.has("cena"):
		return
	cena3d.mostrar(veiculos.indice(veiculo_na_tela()))
	if d.has("cena"):
		var q := String(d.get("quadro_fixo", "Default"))
		if d.has("quadro") and d.quadro.has(escolhida()):
			q = String(d.quadro[escolhida()])
		cena3d.tela(String(d.cena), q)


# ------------------------------------------------------------------ ganchos
func _camada_atual() -> Dictionary:
	return lay.camadas.get("LAYER_FIXED", {})


func _visivel(no: Dictionary, nome: String, _prof: int) -> int:
	if nome in ESCONDIDOS:
		return 0
	if _na_pagina and nome.begins_with("REF_LAYER_"):
		# a camada da tela repete o fundo e as dicas da moldura (o jogo
		# desenha cada camada uma vez só): quem manda é o LAYER_FIXED
		return 0
	if nome == "ID_SELECTOR":
		return 0                        # a fileira de opções é desenhada no _seletor
	if nome in ["ID_TITLE_TEXT", "ID_TITLE_BG_TEXT", "ID_OLD_TITLES_TEXT", "ID_OLD_TITLES_BG_TEXT",
			"ID_PREV_TITLE_TEXT", "ID_PREV_TITLE_BG_TEXT"]:
		return 0                        # os títulos são desenhados no _titulos
	if nome == "ID_PER_SCREEN_CONTENT":
		return 1
	if nome in ["ID_COST_FRAME", "ID_CREDITS_FRAME"]:
		return 1 if pagina == "trocar" else 0
	if nome in ["ID_STATUS_STRING", "ID_STATUS_STRING_BACKGROUND_SPRITE", "ID_STATUS_SPRITE_SMALL",
			"ID_STATUS_SPRITE_LARGE", "ID_LOCK_SPRITE"]:
		return 1 if pagina == "trocar" and veiculos.trancado(veiculo_na_tela()) else 0
	if no.is_empty():
		return 0
	return -1


func _desenha_antes(no: Dictionary, nome: String, r: Rect2, a: float, _prof: int) -> bool:
	if nome.ends_with("BARGRAPH"):
		_barra_valor(no, nome, r, a)    # a barra em si; os rótulos são os filhos
	elif nome == "ID_TIPS_TEXT":
		# a dica fica centrada na faixa: é o que o cDSAspectModifier do .fex
		# faz (mJustify 17 no Strategies) e o que a RAM mostra (02_main_single)
		# NOSSO: a nossa fica parada e centrada na tela; a do jogo passeia pela
		# faixa (cDOTips, mScrollSpeed), então não dá pra copiar o x da RAM
		var s := _txt(str(TELAS[pagina].get("dica", "")))
		texto(s, FONTES[clampi(int(no.get("mFont", 1)), 0, 2)], Rect2(-1.0, r.position.y, 2.0, r.size.y),
			float(no.get("mScale", 0.8)), 17, _cor(no, "mColour1", a), _cor(no, "mColour2", a))
		return true
	return false


func _desenha_depois(no: Dictionary, nome: String, r: Rect2, a: float, prof: int) -> void:
	match nome:
		"ID_NEW_PINGURENDERER":
			_3d_rect = r
			_tela3d(r, a)
		"ID_PER_SCREEN_CONTENT":
			var c: Dictionary = lay.camadas.get(str(TELAS[pagina].camada), {})
			if not c.is_empty():
				_na_pagina = true
				_desenha(c, r, a, prof + 1)
				_na_pagina = false
		"ID_HISTORY":
			_titulos(no, r, a)
		"REF_LAYER_SELECTOR":
			if not opcoes.is_empty():
				_seletor(r, a)
			if not ajustes.is_empty():
				_linhas(r, a)
		"ID_FIXED_LAYER_BUTTON_FRAME":
			_barra(r, a)


func _texto_de(_no_: Dictionary, nome: String, s: String) -> String:
	match nome:
		"ID_TIPS_TEXT":
			return _txt(String(TELAS[pagina].get("dica", "")))
		"ID_COST_AMOUNT":
			return str(veiculos.preco(veiculo_na_tela()))
		"ID_CREDITS_AMOUNT":
			return str(int(perfil.get("creditos", 0)))
		"ID_STATUS_STRING":
			return _txt("Vehicle_locked")
		"ID_LEFT_TITLE", "ID_RIGHT_TITLE":
			return ""                    # o valor da barra vem no _barra_valor
	return s


# ------------------------------------------------------------------ título
## LAYER_HISTORY: os títulos das telas de trás pequenos (escala 0.5) e o da
## tela de agora grande (1.3), um atrás do outro na faixa torta (0.05 rad),
## cada um com a sombra escura atrás. Com a faixa torta, quem está mais à
## direita fica mais alto: o canto de cada título anda pela faixa
func _titulos(no: Dictionary, r: Rect2, a: float) -> void:
	var tit := _no(no, "ID_TITLE_TEXT")
	var fundo := _no(no, "ID_TITLE_BG_TEXT")
	if tit.is_empty():
		return
	var fonte: String = FONTES[clampi(int(tit.get("mFont", 2)), 0, 2)]
	var rot := float(tit.get("mRotation", 0.05))
	var rt := filho(r, tit.get("rect", [-1, -1, 2, 2]))
	var x := rt.position.x
	var velho := _no(no, "ID_OLD_TITLES_TEXT")
	if not historico.is_empty() and not velho.is_empty():
		# NOSSO: só a última (com as 3 da garagem o título grande sairia da
		# tela; a RAM do 09, com 2 telas atrás, não mostra título pequeno)
		var s_h := _txt(str(TELAS[historico[-1]].titulo)) + SEP_HIST
		var rh := filho(r, velho.get("rect", [-1, -1, 2, 2]))
		_titulo_um(s_h, fonte, rh, x, HIST_ESC, rot, _cor(velho, "mColour1", a),
			_cor(_no(no, "ID_OLD_TITLES_BG_TEXT"), "mColour1", a * float(velho.get("mAlpha", 1.0))))
		x += _adv(s_h, fonte, HIST_ESC) / 320.0
	var s := _txt(String(TELAS[pagina].titulo))
	if int(tit.get("mFlags", 0)) & 16:
		s = s.to_upper()
	_titulo_um(s, fonte, rt, x, TITULO_ESC, rot, _cor(tit, "mColour1", a), _cor(fundo, "mColour1", a))


## um título na faixa: o canto começa em x (NDC) e sobe pelo giro da faixa
func _titulo_um(s: String, fonte: String, r: Rect2, x: float, esc: float, rot: float, c: Color,
		c_fundo: Color) -> void:
	var dx := x - r.position.x
	var topo := Vector2(x, r.get_center().y + LINHA[fonte] * esc / 480.0 + SOBE_TITULO)
	topo.y += dx * 320.0 * sin(rot) / 240.0      # a faixa torta levanta quem anda pra direita
	var gl: Array = glifos(s, fonte, esc)
	_letras(gl[0], fonte, topo + Vector2(SOMBRA_TITULO * esc, 0.0), c_fundo, c_fundo, rot, s)
	_letras(gl[0], fonte, topo, c, c, rot, s)


# ------------------------------------------------------------------ linhas
## as linhas de ajuste (cDOSelectorSetting: ID_SETTING_0..15 do LAYER_SELECTOR).
## Cada uma é o rótulo no canto do ID_SETTING_N (escala mNormalScale) e o
## valor 16 px depois do avanço dele; na linha escolhida o valor cresce pra
## mHighlightScale, as duas ficam na cor de destaque e as setas aparecem em
## volta do valor (a da esquerda empurra o valor). Conferido com a RAM do
## 09_se_veiculo (4 linhas, a 3ª escolhida)
func _linhas(r: Rect2, a: float) -> void:
	var achado := _fundo(lay.camadas.get("LAYER_SELECTOR", {}), "ID_SELECTOR", r, a)
	if achado.is_empty():
		return
	var sel: Dictionary = achado[0]
	var rs: Rect2 = achado[1]
	a = achado[2]
	var esq := _no(sel, "ID_ARROW_L_SPRITE")
	var dir := _no(sel, "ID_ARROW_R_SPRITE")
	for k in ajustes.size():
		var no := _no(sel, "ID_SETTING_%d" % k)
		if no.is_empty():
			continue
		var l: Dictionary = ajustes[k]
		var ativa := foco == k + 1
		var fonte: String = FONTES[clampi(int(no.get("mFont", 1)), 0, 2)]
		var esc := float(no.get("mNormalScale", 0.75))
		var esc_v: float = float(no.get("mHighlightScale", 0.9)) if ativa else esc
		var c1 := _cor(no, "mHighlightTextTop" if ativa else "mNormalTextTop", a)
		var c2 := _cor(no, "mHighlightTextBottom" if ativa else "mNormalTextBottom", a)
		var rn := filho(rs, no.get("rect", [-1, -1, 2, 2]))
		var rot := _opcao_txt(no, String(l.rotulo))
		texto(rot, fonte, rn, esc, int(no.get("mJustify", 16)), c1, c2)
		# o valor: 16 px depois do rótulo e, na linha escolhida, depois da seta
		var larg_seta := 0.0
		if not esq.is_empty():
			larg_seta = float(esq.rect[2]) * 0.5 * rs.size.x
		var x := rn.position.x + (_adv(rot, fonte, esc) + GAP_OPCAO) / 320.0
		if ativa:
			x += larg_seta
		var val := SEP_VALOR + _opcao_txt(no, valor_de(k)) + SEP_VALOR
		var rv := Rect2(x, rn.position.y, rn.size.x, rn.size.y)
		texto(val, fonte, rv, esc_v, int(no.get("mJustify", 16)), c1, c2)
		if not ativa or _medindo != null:
			continue
		# as setas (left_arrow / right_arrow do 4_bit_generics), na cor da linha
		var w := _adv(val, fonte, esc_v) / 320.0
		var alt := float(esq.rect[3]) * 0.5 * rs.size.y
		var y := rn.get_center().y - alt * 0.5
		_seta(esq, Rect2(x - larg_seta, y, larg_seta, alt), c1)
		_seta(dir, Rect2(x + w, y, larg_seta, alt), c1)


func _seta(no: Dictionary, r: Rect2, c: Color) -> void:
	if no.is_empty():
		return
	var n := no.duplicate()
	n["mColourTL"] = [c.r, c.g, c.b, c.a]
	n["mColourTR"] = n.mColourTL
	n["mColourBL"] = n.mColourTL
	n["mColourBR"] = n.mColourTL
	n["rect"] = [-1, -1, 2, 2]
	_sprite(n, r, 1.0)


# ------------------------------------------------------------------ barras
## cDOBargraph (POWER, CORNERING, WEIGHT): a barra vai da esquerda até o
## valor, na cor mBarColour, e o número aparece no ID_RIGHT_TITLE
func _barra_valor(no: Dictionary, nome: String, r: Rect2, a: float) -> void:
	if _medindo != null:
		return
	var v := 0.0
	var txt := ""
	if TELAS[pagina].get("barras", false):
		var d: Dictionary = veiculos.barras(veiculo_na_tela(), lingua == "pt")
		var k := nome.trim_prefix("ID_").trim_suffix("_BARGRAPH").to_lower()
		v = float(d.get(k, [0.0, ""])[0])
		txt = String(d.get(k, [0.0, ""])[1])
	var c: Array = no.get("mBarColour", [1, 0.549, 0, 1])
	var p := _px(Rect2(r.position, Vector2(r.size.x * clampf(v, 0.0, 1.0), r.size.y)))
	draw_rect(p, Color(c[0], c[1], c[2], c[3] * a))
	var dir := _no(no, "ID_RIGHT_TITLE")
	if txt != "" and not dir.is_empty():
		var rd := filho(r, dir.get("rect", [1, -1, 0, 2]))
		texto(txt, FONTES[clampi(int(dir.get("mFont", 1)), 0, 2)], rd, float(dir.get("mScale", 0.8)),
			int(dir.get("mJustify", 16)), _cor(dir, "mColour1", a), _cor(dir, "mColour2", a))


# ------------------------------------------------------------------ 3D
## o veículo 3D na caixa do ID_NEW_PINGURENDERER (a silhueta do GARAGE.xml
## diz onde ele fica em cada tela)
func _tela3d(r: Rect2, a: float) -> void:
	if cena3d == null or _medindo != null or not TELAS[pagina].has("cena"):
		return                           # o Menu Principal não mostra veículo
	var s := str(TELAS[pagina].get("silhueta", ""))
	var cx: Rect2 = cena3d.caixa(s)
	if cx.size.x > 0.0:
		r = Rect2(cx.position.x, cx.position.y, cx.size.x, cx.size.y)
	var p := _px(r)
	# a janelinha 3D é do tamanho que aparece na tela, senão o carro estica
	var tam := Vector2i(maxi(int(p.size.x), 64), maxi(int(p.size.y), 64))
	if cena3d.size != tam:
		cena3d.size = tam
	var tx: Texture2D = cena3d.get_texture()
	if tx:
		# o ID_NEW_PINGURENDERER vem com mAlpha 0 no .fex: quem acende é o
		# código do jogo, que é quem põe o veículo lá
		draw_texture_rect(tx, p, false, Color(1, 1, 1, 1))


# ------------------------------------------------------------------ barra de botões
## os botões de baixo: X Selec. sempre, e △ Voltar quando dá pra voltar
func _barra(_r: Rect2, a: float) -> void:
	var itens := [["cross_button", "SELECT"]]
	if not historico.is_empty():
		itens.append(["triangle_button", "BACK"])
	var xs: Array = BARRA_X[mini(itens.size(), BARRA_X.size()) - 1]
	var tn := "new_buttons_4bit_en_GB"
	var tx: Texture2D = tex.get(tn)
	for i in itens.size():
		var x0: float = xs[i]
		var item: Array = itens[i]
		if _medindo == null and Botoes.desenhar(self, item[0], _px(Rect2(x0 - BOTAO_W, BOTAO_Y, BOTAO_W, BOTAO_H)),
				a, tx, info.texturas.get(tn, {}).get("caixas", {}), {
					"FONT_SMALL": [tex.get("FONT_SMALL"), _fonte.get("FONT_SMALL", {})],
					"FONT_MEDIUM": [tex.get("FONT_MEDIUM"), _fonte.get("FONT_MEDIUM", {})]}):
			pass
		elif tx and _medindo == null:
			var b: Array = info.texturas[tn].caixas.get(item[0], [0, 0, 1, 1])
			var p := _px(Rect2(x0 - BOTAO_W, BOTAO_Y, BOTAO_W, BOTAO_H))
			var ts := tx.get_size()
			draw_texture_rect_region(tx, p, Rect2(b[0] * ts.x, b[1] * ts.y, (b[2] - b[0]) * ts.x,
				(b[3] - b[1]) * ts.y), Color(1, 1, 1, a))
		var s := _txt(String(item[1]))
		var gl: Array = glifos(s, "FONT_MEDIUM", BARRA_ESC)
		_letras(gl[0], "FONT_MEDIUM", Vector2(x0, BARRA_Y), Color(1, 1, 1, a), Color(1, 1, 1, a), 0.0, s)


# ------------------------------------------------------------------ teclas
func _unhandled_input(ev: InputEvent) -> void:
	if not visible:
		return
	var d := 0                       # pros lados: anda na opção ou no valor
	var dv := 0                      # pra cima e pra baixo: troca o foco
	var ok := false
	var volta := false
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_LEFT:
				d = -1
			KEY_RIGHT:
				d = 1
			KEY_UP:
				dv = -1
			KEY_DOWN:
				dv = 1
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				ok = true
			KEY_ESCAPE, KEY_BACKSPACE:
				volta = true
	elif ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_DPAD_LEFT:
				d = -1
			JOY_BUTTON_DPAD_RIGHT:
				d = 1
			JOY_BUTTON_DPAD_UP:
				dv = -1
			JOY_BUTTON_DPAD_DOWN:
				dv = 1
			JOY_BUTTON_A:
				ok = true
			JOY_BUTTON_B, JOY_BUTTON_Y:
				volta = true
	elif ev is InputEventJoypadMotion and ev.axis == JOY_AXIS_LEFT_X:
		var v: float = ev.axis_value
		if absf(v) > 0.6 and _eixo == 0:
			_eixo = signi(v)
			d = _eixo
		elif absf(v) < 0.3:
			_eixo = 0
	if dv != 0:
		mover_foco(dv)
		get_viewport().set_input_as_handled()
	elif d != 0:
		if andar(d):
			_3d()
		get_viewport().set_input_as_handled()
	elif ok:
		escolher()
		get_viewport().set_input_as_handled()
	elif volta:
		voltar()
		get_viewport().set_input_as_handled()


var _eixo := 0


## pros lados: anda na fileira de opções ou no valor da linha em foco.
## Devolve se andou
func andar(d: int) -> bool:
	if foco == 0:
		return mover(d)
	var l: Dictionary = ajustes[foco - 1]
	var v: Array = l.valores
	var novo: int = clampi(int(l.i) + d, 0, maxi(v.size() - 1, 0))
	if novo == int(l.i):
		tocar(SOM_PONTA)             # bateu na ponta, como no seletor
		return false
	l.i = novo
	tocar(SOM_TROCA)
	queue_redraw()
	return true


## pra cima e pra baixo: troca o foco entre a fileira de opções e as linhas
func mover_foco(d: int) -> bool:
	if ajustes.is_empty():
		return false                 # tela sem linha de ajuste: cima e baixo não fazem nada
	var ini := 0 if not opcoes.is_empty() else 1
	var novo := clampi(foco + d, ini, ajustes.size())
	if novo == foco:
		tocar(SOM_PONTA)
		return false
	foco = novo
	tocar(SOM_TROCA)
	queue_redraw()
	return true


## X: entra na opção (ou fica com o veículo da linha)
func escolher() -> void:
	escolha[pagina] = opcao
	var op := escolhida()
	if TELAS[pagina].get("frota", false):
		var id := veiculo_na_tela()
		perfil["veiculo"] = id
		Perfil.salvar({"veiculo": id})
		voltar()
		return
	if pagina == "principal" and op == "SINGLE_PLAYER":
		comecar_jogo()
		return
	if VAI.has(op):
		abrir(String(VAI[op]), historico + [pagina])


## △ / Esc: volta pra tela de trás (no Menu Principal não faz nada)
func voltar() -> void:
	if historico.is_empty():
		return
	var h: Array = historico.duplicate()
	var p: String = h.pop_back()
	abrir(p, h)
	tocar(SOM_PONTA)


## NOSSO: Um Jogador entra no treino livre; o teste põe um dono no lugar
func comecar_jogo() -> void:
	if dono and dono.has_method("menu_acao"):
		dono.menu_acao(pagina, "jogo", escolhida())
		return
	get_tree().change_scene_to_file(JOGO)
