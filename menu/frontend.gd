extends "res://menu/resultados.gd"
## Front-end do jogo (os menus antes da corrida), desenhado pelas camadas dos
## .fex do Frontend.fpj (data/fex_frontend.json, tools/fex_jogo.py) com o
## mesmo desenhista das telas da corrida (menu/resultados.gd).
##
## Do jogo:
##   - Press Start = LAYER_PRESS_START (Main.fex): fundo, splash e o texto
##     piscando entre mColour1 e mEndColour.
##   - toda página = LAYER_FIXED (Common.fex): fundo com as malhas andando,
##     título no LAYER_HISTORY (ID_TITLE_TEXT, os de antes no
##     ID_OLD_TITLES_TEXT), as opções no LAYER_SELECTOR (a atual grande e as
##     outras na fileira, a mesma conta da pausa), a lista no ID_SETTING_n
##     (fundo new_selector na escolhida) e a dica correndo no LAYER_TIPS.
##   - itens e ordem = as tabelas do exe: Main 0x551ea0, Single 0x551ee0,
##     SingleEvents 0x551f20, PreRace 0x551f60. Textos do jogo (en / pt).
## NOSSO (até os save states do menu, o Matheus manda): só os itens que já
## funcionam fazem algo (os outros tocam o Back); a lista de baixo (cima /
## baixo) mostra as escolhas do item atual; a velocidade do texto da dica e
## da piscada; Training = treino livre; os sons são os do Menu_IG (o banco
## do front-end ainda não foi extraído); a Single Events só com pista,
## classe e voltas (sem RACE_MODE, TIME e DIRECTION).

const ARQ_FE := "res://data/fex_frontend.json"
const CENA_JOGO := "res://main.tscn"
const Main := preload("res://main.gd")

## páginas: título, dica, itens (ordem do exe), página do Back
const PAGINAS := {
	"main": {"titulo": "MAIN_MENU", "dica": "TIPS_MAIN_MENU", "volta": "start",
		"itens": ["SINGLE_PLAYER", "MULTIPLAYER", "GARAGE", "TRACK_EDITOR", "OPTIONS"]},
	"single": {"titulo": "SINGLE_PLAYER", "dica": "TIPS_SINGLE_PLAYER", "volta": "main",
		"itens": ["STORY_MODE", "RINGS_OF_FIRE_EDITOR", "CLASSIC_MODE", "SINGLE_EVENTS", "TRAINING", "RECORDS"]},
	"eventos": {"titulo": "SINGLE_EVENTS", "dica": "TIPS_SINGLE_PLAYER", "volta": "single",
		"itens": ["TRACK_SELECT", "VEHICLE_TYPE", "LAPS"]},
	"pre": {"titulo": "PRE_RACE", "dica": "TIPS_SINGLE_PLAYER", "volta": "eventos",
		"itens": ["RACE_OPTIONS", "GARAGE", "STAGE_MAP", "START_RACE"]},
}
## dica por item (NOSSO: o jogo pode trocar por página; conferir no save)
const DICA_ITEM := {"SINGLE_PLAYER": "TIPS_SINGLE_PLAYER", "MULTIPLAYER": "TIPS_MULTIPLAYER", "GARAGE": "GARAGE_DESC",
	"TRACK_EDITOR": "TIPS_EDITIORS", "RINGS_OF_FIRE_EDITOR": "TIPS_EDITIORS", "TRAINING": "TIPS_TRAINING",
	"RECORDS": "TIPS_RECORDS"}
## o que já funciona (o resto toca o Back)
const ATIVOS := ["SINGLE_PLAYER", "SINGLE_EVENTS", "TRAINING", "TRACK_SELECT", "VEHICLE_TYPE", "LAPS",
	"RACE_OPTIONS", "START_RACE"]
const CLASSES := ["Buggy", "Truck", "ATV", "Bike"]
const VOLTAS_MAX := 9
const N_LINHAS := 11               # ID_SETTING_0..10: do 11 pra baixo fica embaixo da faixa da dica
const VEL_DICA := 0.25             # NDC por segundo (NOSSO)
const T_PISCA := 1.0               # s de uma piscada do Press START (NOSSO)

## a escolha fica entre as idas e voltas da corrida
static var escolha := {"pista": "", "classe": "", "voltas": 0, "veh": {}}
static var pagina_volta := ""      # voltando da corrida: a página onde estava

var titulos: Array = []           # o histórico (títulos das páginas de antes)
var linha := 0                    # a escolhida na lista de baixo
var lancado := ""                 # testes: "corrida" / "treino" quando sai pra cena do jogo


func _ready() -> void:
	arq = ARQ_FE
	quadro_seletor = "ID_TRANSITION_FRAME"
	if not montar():
		push_warning("front-end sem data/fex_frontend.json ou assets/ui (tools/fex_jogo.py): direto pro treino")
		get_tree().change_scene_to_file.call_deferred(CENA_JOGO)
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = true
	_acertar_escolha()
	if pagina_volta != "":
		var p := pagina_volta
		pagina_volta = ""
		titulos = ["MAIN_MENU", "SINGLE_PLAYER"] if p in ["eventos", "pre"] else []
		if p == "pre":
			titulos.append("SINGLE_EVENTS")
		ir(p, false)
	else:
		ir("start", false)


# ------------------------------------------------------------------ dados
## pistas com corrida e terreno gerado (as do jogo que já abrimos)
static func pistas() -> Array:
	var out := []
	var cat := Main.catalogo()
	for k in cat:
		if bool(cat[k].get("corrida", false)) and Main.tem_terreno(k):
			out.append(k)
	return out


static func classes_da(p: String) -> Array:
	var v: Array = Main.catalogo().get(p, {}).get("veiculos", [])
	return CLASSES.filter(func(c): return c in v)


static func frota_da(classe: String) -> Array:
	return {"Buggy": Main.VEHICLES, "Truck": Main.TRUCKS, "ATV": Main.ATVS, "Bike": Main.MOTOS}.get(classe, [])


## índice na main.frota_jogo()
static func indice_jogo(classe: String, i: int) -> int:
	var off := 0
	for c in CLASSES:
		if c == classe:
			return off + i
		off += frota_da(c).size()
	return i


## escolha válida pra pista (troca de pista acerta classe e voltas)
func _acertar_escolha() -> void:
	var ps := pistas()
	if ps.is_empty():
		return
	if not escolha.pista in ps:
		escolha.pista = "rx01" if "rx01" in ps else ps[0]
	var cs := classes_da(escolha.pista)
	if cs.is_empty():
		cs = ["Buggy"]
	if not escolha.classe in cs:
		escolha.classe = cs[0]
	if int(escolha.voltas) <= 0:
		escolha.voltas = int(Main.catalogo()[escolha.pista].get("voltas", 5))
	var n := frota_da(escolha.classe).size()
	escolha.veh[escolha.classe] = clampi(int(escolha.veh.get(escolha.classe, 0)), 0, maxi(n - 1, 0))


## a lista de baixo do item atual: [textos, escolhida, valores (VALUE_TEXT)]
func lista() -> Array:
	match escolhida():
		"TRACK_SELECT":
			var ps := pistas()
			var nomes := []
			for k in ps:
				var c: Dictionary = Main.catalogo()[k]
				nomes.append(_txt(String(c.get("nivel", ""))) if c.get("nivel", "") != "" else String(c.get("nome", k)))
			return [nomes, ps.find(escolha.pista), []]
		"VEHICLE_TYPE":
			var cs := classes_da(escolha.pista)
			return [cs.map(func(c): return _txt(c)), cs.find(escolha.classe), []]
		"LAPS":
			var ns := []
			for n in range(1, VOLTAS_MAX + 1):
				ns.append(str(n))
			return [ns, int(escolha.voltas) - 1, []]
		"RACE_OPTIONS":
			var f := frota_da(escolha.classe)
			return [f.map(func(v): return String(v.name)), int(escolha.veh.get(escolha.classe, 0)), []]
	return [[], -1, []]


## escolhe a linha i da lista do item atual
func escolher(i: int) -> void:
	match escolhida():
		"TRACK_SELECT":
			var ps := pistas()
			if i >= 0 and i < ps.size():
				escolha.pista = ps[i]
				escolha.voltas = 0
		"VEHICLE_TYPE":
			var cs := classes_da(escolha.pista)
			if i >= 0 and i < cs.size():
				escolha.classe = cs[i]
		"LAPS":
			escolha.voltas = clampi(i + 1, 1, VOLTAS_MAX)
		"RACE_OPTIONS":
			escolha.veh[escolha.classe] = i
	_acertar_escolha()


# ------------------------------------------------------------------ fluxo
## abre uma página (Press Start = "start")
func ir(pag: String, som := true) -> void:
	pagina = pag
	opcoes = PAGINAS[pag].itens.duplicate() if PAGINAS.has(pag) else []
	opcao = 0
	if pag == "single":
		opcao = opcoes.find("SINGLE_EVENTS")      # NOSSO: cai no que funciona
	anim = -1.0
	t = 0.0
	if som:
		tocar(SOM_ATIVA)
	queue_redraw()


func acao(a: String) -> void:
	if pagina == "start":
		if a == "ok":
			titulos = []
			ir("main")
		return
	match a:
		"esq":
			mover(-1)
		"dir":
			mover(1)
		"cima", "baixo":
			var l := lista()
			if l[0].is_empty():
				return
			var n: int = clampi(int(l[1]) + (-1 if a == "cima" else 1), 0, l[0].size() - 1)
			if n == int(l[1]):
				tocar(SOM_PONTA)
				return
			escolher(n)
			tocar(SOM_TROCA)
		"voltar":
			var v: String = PAGINAS[pagina].volta
			if not titulos.is_empty():
				titulos.pop_back()
			tocar(SOM_PONTA)
			ir(v, false)
		"ok":
			_ok(escolhida())
	queue_redraw()


func _ok(item: String) -> void:
	if not item in ATIVOS:
		tocar(SOM_PONTA)
		return
	match item:
		"SINGLE_PLAYER":
			_entrar("single")
		"SINGLE_EVENTS":
			_entrar("eventos")
		"TRACK_SELECT", "VEHICLE_TYPE", "LAPS":
			_entrar("pre")                       # X na Single Events: pré-corrida
		"TRAINING":
			lancar(false)
		"START_RACE":
			lancar(true)
		_:
			tocar(SOM_TROCA)


func _entrar(pag: String) -> void:
	titulos.append(PAGINAS[pagina].titulo)
	ir(pag)


## sai pra cena do jogo (main.tscn) com a escolha (main.gd do_menu)
func lancar(corrida: bool) -> void:
	_acertar_escolha()
	Main.pista_atual = escolha.pista
	Main.do_menu = {"veh": indice_jogo(escolha.classe, int(escolha.veh.get(escolha.classe, 0))),
		"corrida": corrida, "voltas": int(escolha.voltas)}
	pagina_volta = pagina
	lancado = "corrida" if corrida else "treino"
	tocar(SOM_ATIVA)
	if is_inside_tree():
		get_tree().change_scene_to_file.call_deferred(CENA_JOGO)


# ------------------------------------------------------------------ entrada
func _unhandled_input(ev: InputEvent) -> void:
	var a := ""
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.physical_keycode:
			KEY_LEFT, KEY_A:
				a = "esq"
			KEY_RIGHT, KEY_D:
				a = "dir"
			KEY_UP, KEY_W:
				a = "cima"
			KEY_DOWN, KEY_S:
				a = "baixo"
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				a = "ok"
			KEY_ESCAPE, KEY_BACKSPACE:
				a = "voltar"
				if pagina == "start" and ev.physical_keycode == KEY_ESCAPE:
					get_tree().quit()
					return
	elif ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_DPAD_LEFT:
				a = "esq"
			JOY_BUTTON_DPAD_RIGHT:
				a = "dir"
			JOY_BUTTON_DPAD_UP:
				a = "cima"
			JOY_BUTTON_DPAD_DOWN:
				a = "baixo"
			JOY_BUTTON_A, JOY_BUTTON_START:
				a = "ok"
			JOY_BUTTON_B, JOY_BUTTON_Y:
				a = "voltar"
	elif ev is InputEventJoypadMotion and ev.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var lado := 0 if absf(ev.axis_value) < 0.5 else int(signf(ev.axis_value))
		var k := 0 if ev.axis == JOY_AXIS_LEFT_X else 1
		if lado != _eixos[k] and lado != 0:
			a = (["esq", "dir"] if k == 0 else ["cima", "baixo"])[0 if lado < 0 else 1]
		_eixos[k] = lado
	if a == "":
		return
	get_viewport().set_input_as_handled()
	acao(a)


var _eixos := [0, 0]


# ------------------------------------------------------------------ desenho
func _draw() -> void:
	if lay.is_empty() or size.y <= 0.0:
		return
	var w := size.y * 4.0 / 3.0
	_a = Rect2((size.x - w) * 0.5, 0.0, w, size.y)
	_cheia = Rect2(Vector2.ZERO, size)
	draw_rect(_cheia, Color.BLACK)                  # fora do 4:3
	_desenha(lay.camadas.get("LAYER_PRESS_START" if pagina == "start" else "LAYER_FIXED", {}), Rect2(-1, -1, 2, 2))


func _desenha(no: Dictionary, pai: Rect2, alfa := 1.0, prof := 0) -> void:
	var nome := str(no.get("nome", ""))
	match nome:
		"ID_BUTTON_TEXT":
			# Press START piscando (mColour1 <-> mEndColour)
			var f := 0.5 - 0.5 * cos(t * TAU / T_PISCA)
			var n := no.duplicate()
			for k in ["mColour1", "mColour2"]:
				var c0: Array = no.get(k, [1, 1, 1, 1])
				var c1: Array = no.get(k.replace("mColour", "mEndColour"), c0)
				n[k] = [c0[0], c0[1], c0[2], lerpf(float(c0[3]), float(c1[3]), f)]
			super._desenha(n, pai, alfa, prof)
			return
		"REF_LAYER_SELECTOR":
			if not opcoes.is_empty():
				var r := filho(pai, no.get("rect", [-1, -1, 2, 2]))
				_seletor(r, alfa)
				_lista(r, alfa)
			return
		"ID_TITLE_TEXT", "ID_TITLE_BG_TEXT":
			var n := no.duplicate()
			n.mpStringName = String(PAGINAS.get(pagina, {}).get("titulo", ""))
			super._desenha(n, pai, alfa, prof)
			return
		"ID_OLD_TITLES_TEXT", "ID_OLD_TITLES_BG_TEXT":
			if titulos.is_empty():
				return
			var n := no.duplicate()
			n.mpStringName = " / ".join(titulos.map(func(k): return _txt(k)))
			n.mStringNameInTable = 0
			# acima do título (NOSSO: a posição do jogo sai do save state)
			var rc: Array = no.get("rect", [-1, -1, 2, 2]).duplicate()
			rc[1] = float(rc[1]) + 0.9
			n.rect = rc
			super._desenha(n, pai, alfa, prof)
			return
		"ID_NEW_SPRITE":
			if String(no.get("TexName", "")).ends_with("atv4_SplashScr"):
				# o logo fica em 4:3 (esticado na tela larga entortava; o fundo estica)
				var n := no.duplicate()
				n.rect = [-0.9999, -1, 1.9998, 2]
				super._desenha(n, pai, alfa, prof)
				return
		"ID_TIPS_TEXT":
			_dica(no, pai, alfa)
			return
		"ID_PER_SCREEN_CONTENT":
			if pagina == "pre" and lista()[0].is_empty():   # com a lista aberta ela fica por cima (NOSSO)
				_nome_pista(filho(pai, no.get("rect", [-1, -1, 2, 2])), alfa)
			return
	super._desenha(no, pai, alfa, prof)


## a dica correndo da direita pra esquerda pela faixa de baixo (4:3)
func _dica(no: Dictionary, pai: Rect2, a: float) -> void:
	var it := escolhida()
	var k: String = DICA_ITEM.get(it, PAGINAS.get(pagina, {}).get("dica", ""))
	var s := _txt(k)
	if s == "":
		return
	var r := filho(pai, no.get("rect", [-1, -1, 2, 2]))
	var fonte: String = FONTES[clampi(int(no.get("mFont", 1)), 0, 2)]
	var esc := float(no.get("mScale", 0.8))
	var w := _adv(s, fonte, esc) / 320.0
	var x := 1.0 - fposmod(t * VEL_DICA, 2.0 + w)
	var c: Array = no.get("mColour1", [0, 0, 0, 1])
	var cor := Color(c[0], c[1], c[2], c[3] * a)
	_recorte = true
	texto(s, fonte, Rect2(x, r.position.y, r.size.x, r.size.y), esc, int(no.get("mJustify", 16)), cor, cor)
	_recorte = false


## a lista de baixo (ID_SETTING_n do ID_SELECTOR): as escolhas do item atual,
## a escolhida com o fundo new_selector (ID_BG_SPRITE_0) e a cor de passagem
func _lista(r: Rect2, a: float) -> void:
	var l := lista()
	var itens: Array = l[0]
	if itens.is_empty():
		return
	var tf := _no(lay.camadas.get("LAYER_SELECTOR", {}), quadro_seletor)
	var sel := _no(tf, "ID_SELECTOR")
	var rs := filho(filho(r, tf.get("rect", [-1, -1, 2, 2])), sel.get("rect", [-1, -1, 2, 2]))
	var esc_i := int(l[1])
	var ini := clampi(esc_i - N_LINHAS + 1, 0, maxi(itens.size() - N_LINHAS, 0))
	for j in mini(N_LINHAS, itens.size() - ini):
		var i := ini + j
		var no := _no(sel, "ID_SETTING_%d" % j)
		if no.is_empty():
			continue
		var rl := filho(rs, no.rect)
		if i == esc_i:
			# o fundo new_selector da linha 0 (do 10 pra baixo o .fex traz o
			# Init\White apagado)
			var bg := _no(_no(sel, "ID_SETTING_0"), "ID_BG_SPRITE_0")
			if not bg.is_empty():
				_sprite(bg, filho(rl, bg.rect), a)
		var c: Array = no.get("mEndColour1" if i == esc_i else "mColour1", [0, 0, 0, 1])
		if i == esc_i:
			c = [0, 0, 0, 1.0]                   # NOSSO: preta cheia (a mEndColour varia por linha)
		var cor := Color(c[0], c[1], c[2], c[3] * a)
		var fonte: String = FONTES[clampi(int(no.get("mFont", 1)), 0, 2)]
		texto(String(itens[i]).to_upper(), fonte, rl, float(no.get("mScale", 0.7)), int(no.get("mJustify", 16)), cor, cor)
		var vals: Array = l[2]
		var vt := _no(no, "VALUE_TEXT")
		if i < vals.size() and not vt.is_empty() and String(vals[i]) != "":
			texto(String(vals[i]), fonte, filho(rl, vt.rect), float(vt.get("mScale", 0.75)), int(vt.get("mJustify", 16)), cor, cor)


## pré-corrida: o nome da pista no ID_TRACKNAME_FRAME (LAYER_PRE_RACE)
func _nome_pista(r: Rect2, a: float) -> void:
	var tf := _no(lay.camadas.get("LAYER_PRE_RACE", {}), "ID_NEW_TRANSITIONFRAME_02")
	if tf.is_empty():
		return
	var fr := _no(tf, "ID_TRACKNAME_FRAME")
	var rf := filho(filho(r, tf.get("rect", [-1, -1, 2, 2])), fr.get("rect", [-1, -1, 2, 2]))
	for f in fr.get("filhos", []):
		if String(f.get("nome", "")) == "ID_TRACK_NAME_STRING":
			var n: Dictionary = f.duplicate()
			var c: Dictionary = Main.catalogo().get(escolha.pista, {})
			n.mpStringName = _txt(String(c.get("nivel", ""))) if c.get("nivel", "") != "" else String(c.get("nome", ""))
			n.mStringNameInTable = 0
			super._desenha(n, rf, a, 2)
		else:
			super._desenha(f, rf, a, 2)
