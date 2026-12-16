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
##   - pré-corrida = o vídeo do speedrun (atv4-dados/videos, 0:00): o
##     histórico na linha do título (os de antes à esquerda, o título
##     encostado na direita do ID_HISTORY), RACE OPTIONS com as linhas
##     VEHICLE e TIRES (nome + valor, setas na escolhida), o quadro da pista
##     (LAYER_PRE_RACE: nome, superfícies e tempo do Setup/
##     TireSurfaceWeather.xml, estrelas do pneu pelo TireBehaviour), a ficha
##     do veículo (0x1f5e90: potência, peso, curva e as barras pelas faixas
##     da classe em 0x847cd0), o pneu em 3D no ID_NEW_PINGURENDERER e a
##     barra START Start Game / X Select / Triângulo Back.
## NOSSO (até os save states do menu, o Matheus manda): só os itens que já
## funcionam fazem algo (os outros tocam o Back); a lista de baixo (cima /
## baixo) mostra as escolhas do item atual; a velocidade do texto da dica e
## da piscada; Training = treino livre; os sons são os do Menu_IG (o banco
## do front-end ainda não foi extraído); a Single Events só com pista,
## classe e voltas (sem RACE_MODE, TIME e DIRECTION).

const ARQ_FE := "res://data/fex_frontend.json"
const CENA_JOGO := "res://main.tscn"
const Main := preload("res://main.gd")
const Pecas := preload("res://carro/dados/pecas.gd")
const VehicleData := preload("res://carro/dados/vehicle_data.gd")
const TSW := "res://data/tire_surface_weather.xml"

## páginas: título, dica, itens (ordem do exe), página do Back
const PAGINAS := {
	"main": {"titulo": "MAIN_MENU", "dica": "TIPS_MAIN_MENU", "volta": "start",
		"itens": ["SINGLE_PLAYER", "MULTIPLAYER", "GARAGE", "TRACK_EDITOR", "OPTIONS"]},
	"single": {"titulo": "SINGLE_PLAYER", "dica": "TIPS_SINGLE_PLAYER", "volta": "main",
		"itens": ["STORY_MODE", "RINGS_OF_FIRE_EDITOR", "CLASSIC_MODE", "SINGLE_EVENTS", "TRAINING", "RECORDS"]},
	"eventos": {"titulo": "SINGLE_EVENTS", "dica": "TIPS_SINGLE_PLAYER", "volta": "single",
		"itens": ["TRACK_SELECT", "VEHICLE_TYPE", "LAPS"]},
	"pre": {"titulo": "PRE_RACE", "dica": "TIPS_SINGLE_PLAYER", "volta": "eventos",
		"itens": ["RACE_OPTIONS", "GARAGE", "STAGE_MAP", "START_RACE"]},    # STAGE_MAP só no P2P (o vídeo, Classic num circuito, não tem)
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
# ficha (0x1f5e90): faixas por classe (0x847cd0, RAM): potência, peso (t), curva (Understeer)
const FAIXAS := {"ATV": [0.05, 0.25, 0.07, 0.18, 10.0, 23.0], "Bike": [0.05, 0.25, 0.07, 0.18, 10.0, 23.0],
	"Buggy": [0.0, 3.8, 0.0, 2.4, 16.0, 27.0], "Truck": [0.0, 3.8, 0.0, 2.4, 16.0, 27.0]}
const HP := {"ATV": 264.0, "Bike": 264.0, "Buggy": 250.0, "Truck": 250.0}
const COR_BARRA := Color(0.99, 0.54, 0.02)        # o laranja das barras (vídeo)
const LINHAS_PRE := ["VEHICLE", "TIRES"]           # RACE OPTIONS (vídeo; AI_TYPE e AI_DIFFICULTY ficam pra depois)
# barra de botões da pré-corrida (vídeo, 4:3): [botão, texto, x do ícone, x do texto]
const BARRA_PRE := [["start_fe_button", "START_GAME", -0.266, -0.133], ["cross_button", "SELECT", 0.245, 0.370],
	["triangle_button", "BACK", 0.630, 0.758]]
const BOTAO_PRE := Vector2(0.10, 0.144)            # ícone (NDC, vídeo)
const BARRA_Y := -0.833                            # embaixo do ícone (NDC, vídeo)
const GAP_HIST := 0.055                            # entre os títulos de antes e o título (NDC, vídeo)
const BASE_HIST := true                            # título e os de antes alinhados por baixo (vídeo)

## a escolha fica entre as idas e voltas da corrida
static var escolha := {"pista": "", "classe": "", "voltas": 0, "veh": {}}
static var pagina_volta := ""      # voltando da corrida: a página onde estava

var titulos: Array = []           # o histórico (títulos das páginas de antes)
var linha := 0                    # a escolhida na lista de baixo
var lancado := ""                 # testes: "corrida" / "treino" quando sai pra cena do jogo
var foco_linhas := false          # pré-corrida: o foco nas linhas do RACE OPTIONS (VEHICLE / TIRES)
var linha_pre := 0
var _vp: SubViewport = null       # o pneu em 3D (ID_NEW_PINGURENDERER)
var _pneu_mi: MeshInstance3D = null
var _pneu_de := ""
static var _tsw := {}
var _memo := {}                   # pneus, ficha e pecas.json do veículo de agora (limpa a cada ação)


func _ready() -> void:
	arq = ARQ_FE
	escondidos = []
	quadro_seletor = "ID_TRANSITION_FRAME"
	if not montar():
		push_warning("front-end sem data/fex_frontend.json ou assets/ui (tools/fex_jogo.py): direto pro treino")
		get_tree().change_scene_to_file.call_deferred(CENA_JOGO)
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lay_static = lay.camadas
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
	_acertar_escolha()


# ------------------------------------------------------------------ fluxo
## abre uma página (Press Start = "start")
func ir(pag: String, som := true) -> void:
	pagina = pag
	opcoes = PAGINAS[pag].itens.duplicate() if PAGINAS.has(pag) else []
	opcao = 0
	if pag == "single":
		opcao = opcoes.find("SINGLE_EVENTS")      # NOSSO: cai no que funciona
	if pag == "pre" and not String(Main.catalogo().get(escolha.pista, {}).get("tipo", "")).begins_with("P2P"):
		opcoes.erase("STAGE_MAP")
	foco_linhas = pag == "pre"                   # o vídeo abre com o foco nas linhas
	linha_pre = 0
	opcao_apagada = foco_linhas
	anim = -1.0
	t = 0.0
	if som:
		tocar(SOM_ATIVA)
	queue_redraw()


func acao(a: String) -> void:
	_memo.clear()
	if a == "start":
		if pagina == "pre":
			lancar(true)                          # START: Start Game de qualquer lugar da pré-corrida
			return
		a = "ok"
	if pagina == "start":
		if a == "ok":
			titulos = []
			ir("main")
		return
	if pagina == "pre" and foco_linhas:
		_acao_linhas(a)
		queue_redraw()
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
		"RACE_OPTIONS":
			foco_linhas = true                    # X: entra nas linhas
			opcao_apagada = true
			tocar(SOM_ATIVA)
		_:
			tocar(SOM_TROCA)


## RACE OPTIONS com o foco nas linhas: cima / baixo escolhem a linha, os
## lados trocam o valor (as setas), X ou Triângulo voltam pra fileira
func _acao_linhas(a: String) -> void:
	match a:
		"cima", "baixo":
			var n := clampi(linha_pre + (-1 if a == "cima" else 1), 0, LINHAS_PRE.size() - 1)
			if n == linha_pre:
				tocar(SOM_PONTA)
				return
			linha_pre = n
			tocar(SOM_TROCA)
		"esq", "dir":
			if trocar_valor(LINHAS_PRE[linha_pre], -1 if a == "esq" else 1):
				tocar(SOM_TROCA)
			else:
				tocar(SOM_PONTA)
		"ok", "voltar":
			foco_linhas = false
			opcao_apagada = false
			tocar(SOM_PONTA if a == "voltar" else SOM_ATIVA)


## o veículo da escolha (main.frota_jogo) e a chave das peças dele (car.chave())
func veiculo() -> Dictionary:
	var f := frota_da(escolha.classe)
	return f[clampi(int(escolha.veh.get(escolha.classe, 0)), 0, f.size() - 1)] if not f.is_empty() else {}


static func chave_de(v: Dictionary) -> String:
	var d := String(v.get("dir", ""))
	if d.ends_with("truck_bonus"):
		return "LAZARUS"
	if d.get_file().begins_with("bike_bonus"):
		return d.get_file().to_upper()
	return String(v.get("id", ""))


## pneus da linha TIRES: [lista (catálogo da classe, ordem do jogo), o de agora, travado]
func pneus() -> Array:
	if not _memo.has("pneus"):
		_memo["pneus"] = _pneus()
	return _memo.pneus


func _pneus() -> Array:
	var v := veiculo()
	if v.is_empty():
		return [[], "", true]
	var fab := Pecas.fabrica(String(v.id))
	var atual := String(Pecas.salvas(chave_de(v)).get("Tire", fab.config.get("Tire", "")))
	if v.get("tune", {}).has("tire"):
		return [[v.tune.tire], String(v.tune.tire), true]   # o Sphinx speedrun: o pneu é o da referência
	var lista_p: Array = Pecas.opcoes(String(fab.classe)).slots.get("Tire", [])
	return [lista_p, atual, lista_p.size() < 2]


## lados numa linha: VEHICLE anda na frota da classe, TIRES nos pneus (salva
## na oficina como a aba Upgrade). Devolve se trocou
func trocar_valor(linha_k: String, d: int) -> bool:
	match linha_k:
		"VEHICLE":
			var n := frota_da(escolha.classe).size()
			if n < 2:
				return false
			escolha.veh[escolha.classe] = posmod(int(escolha.veh.get(escolha.classe, 0)) + d, n)
			_memo.clear()
			return true
		"TIRES":
			var p := pneus()
			if p[2] or p[0].is_empty():
				return false
			var i: int = posmod(maxi(p[0].find(p[1]), 0) + d, p[0].size())
			var v := veiculo()
			var esc := Pecas.salvas(chave_de(v)).duplicate()
			esc["Tire"] = p[0][i]
			Pecas.salvar(chave_de(v), esc)
			_memo.clear()
			return true
	return false


static func nome_pneu(k: String) -> String:
	var t := "_".join(Array(k.to_lower().split("_")).map(func(w): return w.capitalize()))
	return t


## ficha do veículo como a tela do jogo (0x1f5e90): {hp, lbs, curva, barras}
## com as peças salvas na oficina (o mesmo factory_tuning do carro)
static func ficha(v: Dictionary, classe: String) -> Dictionary:
	var t := VehicleData.factory_tuning("res://data/vehicles.xml", "res://data/upgrades.xml", String(v.id),
		Pecas.salvas(chave_de(v)))
	for k in v.get("tune", {}):
		t[k] = v.tune[k]
	var d = VehicleData.new()
	d.load_files(Main.dados(v))
	var fx: Array = FAIXAS.get(classe, FAIXAS.Buggy)
	var pw := clampf(d.tuned("Engine", "Drive_torque", float(t.engine)), fx[0], fx[1])
	var m := clampf(d.tuned("RigidBody", "Mass", float(t.mass)), fx[2], fx[3])
	var u := clampf(d.tuned("BasicSteering", "Understeer_coefficient", float(t.understeer)), fx[4], fx[5])
	var b_c := clampf(1.0 - (u - fx[4]) / (fx[5] - fx[4]), 0.05, 1.0)
	return {"hp": pw * float(HP.get(classe, 250.0)), "lbs": m * 2204.6, "curva": b_c * 10.0,
		"b_hp": clampf((pw - fx[0]) / (fx[1] - fx[0]), 0.05, 1.0),
		"b_lbs": clampf((m - fx[2]) / (fx[3] - fx[2]), 0.05, 1.0), "b_curva": b_c}


## o "%5.1f" / "%4.1f" do jogo corta (269.99997 aparece 269.9)
static func um_decimal(x: float) -> String:
	return "%.1f" % (floorf(x * 10.0 + 1e-4) / 10.0)


## Setup/TireSurfaceWeather.xml: {tracks: nível -> {evento -> atributos}, padrao,
## comportamento: tipo -> {pneu: nota}, superficie: nome -> [caixa, texto]}
static func tsw() -> Dictionary:
	if not _tsw.is_empty() or not FileAccess.file_exists(TSW):
		return _tsw
	var x := XMLParser.new()
	if x.open(TSW) != OK:
		return _tsw
	var out := {"tracks": {}, "padrao": {}, "comportamento": {}, "superficie": {}}
	var grupo := ""
	var nivel := ""
	var prof := 0                     # profundidade do elemento (Root = 0)
	while x.read() == OK:
		var tp := x.get_node_type()
		if tp == XMLParser.NODE_ELEMENT_END:
			prof -= 1
			if prof == 1:
				grupo = ""
			continue
		if tp != XMLParser.NODE_ELEMENT:
			continue
		var n := x.get_node_name()
		var at := {}
		for i in x.get_attribute_count():
			at[x.get_attribute_name(i)] = x.get_attribute_value(i)
		match prof:
			1:
				grupo = n
				if n == "DefaultTrackInfo":
					out.padrao = at
			2:
				if grupo == "Tracks":
					nivel = n
					out.tracks[n] = {}
				elif grupo == "TireBehaviour":
					out.comportamento[n] = at
				elif grupo == "Surface":
					out.superficie[n] = [at.get("mBedBox", n), at.get("mDescription", "")]
			3:
				if grupo == "Tracks" and nivel != "":
					out.tracks[nivel][n] = at
		if not x.is_empty():
			prof += 1
	_tsw = out
	return _tsw


## a pista no TireSurfaceWeather (pelo nível e o tipo do evento): Surface,
## Surface2, TireBehavior, Weather
static func info_pista(p: String) -> Dictionary:
	var c: Dictionary = Main.catalogo().get(p, {})
	var d := tsw()
	var ev: Dictionary = d.get("tracks", {}).get(String(c.get("nivel", "")), {})
	if ev.has(String(c.get("tipo", ""))):
		return ev[String(c.tipo)]
	return ev.values()[0] if not ev.is_empty() else d.get("padrao", {})


## nota do pneu na pista (1..10; TireBehaviour); estrelas = nota / 2
static func nota_pneu(p: String, pneu: String) -> int:
	var tb := String(info_pista(p).get("TireBehavior", "DIRT"))
	return int(tsw().get("comportamento", {}).get(tb, {}).get(pneu, "0"))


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
			KEY_ENTER, KEY_KP_ENTER:
				a = "ok"
			KEY_SPACE:
				a = "start"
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
			JOY_BUTTON_A:
				a = "ok"
			JOY_BUTTON_START:
				a = "start"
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
				if pagina == "pre":
					_linhas_pre(r, alfa)
				else:
					_lista(r, alfa)
			return
		"ID_TITLE_TEXT", "ID_TITLE_BG_TEXT":
			# o título encostado na direita do ID_HISTORY (vídeo: "pre race" acaba nele)
			var n := no.duplicate()
			n.mpStringName = String(PAGINAS.get(pagina, {}).get("titulo", ""))
			n.rect = _rect_direita(no, pai, _txt(n.mpStringName), 0.0)
			# por baixo junto com os de antes: sobe meia diferença de altura
			var old := _no_irmao(no, pai, "ID_OLD_TITLES_TEXT")
			if BASE_HIST and not old.is_empty():
				var dh: float = (float(no.get("mScale", 1.3)) - float(old.get("mScale", 0.5))) * LINHA[FONTES[clampi(int(no.get("mFont", 2)), 0, 2)]] / 240.0
				n.rect[1] = float(n.rect[1]) + dh * 0.5 / pai.size.y * 2.0
			super._desenha(n, pai, alfa, prof)
			return
		"ID_OLD_TITLES_TEXT", "ID_OLD_TITLES_BG_TEXT":
			# os de antes na mesma linha, à esquerda do título (vídeo)
			if titulos.is_empty():
				return
			var n := no.duplicate()
			n.mpStringName = "  ".join(titulos.map(func(k): return _txt(k)))
			n.mStringNameInTable = 0
			var tit := _no_irmao(no, pai, "ID_TITLE_TEXT")
			var w_t := _largura_no(tit, _txt(String(PAGINAS.get(pagina, {}).get("titulo", "")))) if not tit.is_empty() else 0.0
			n.rect = _rect_direita(no, pai, n.mpStringName, w_t + GAP_HIST)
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
			if pagina == "pre":
				_barra_pre(alfa)                      # na pré-corrida a faixa traz os botões (vídeo)
			else:
				_dica(no, pai, alfa)
			return
		"ID_PER_SCREEN_CONTENT":
			if pagina == "pre":
				_quadro_pre(filho(pai, no.get("rect", [-1, -1, 2, 2])), alfa)
			return
	if pagina == "pre" and prof >= 2 and _pre_no(no, pai, alfa, prof):
		return
	super._desenha(no, pai, alfa, prof)


## largura de um texto do nó (NDC da tela) e o rect dele (no pai) com o texto
## acabando na direita do pai, menos "antes"
func _largura_no(no: Dictionary, s: String) -> float:
	var fonte: String = FONTES[clampi(int(no.get("mFont", 1)), 0, 2)]
	if int(no.get("mFlags", 0)) & 16:
		s = s.to_upper()
	return _adv(s, fonte, float(no.get("mScale", 1.0)) * float(no.get("mAspect", 1.0))) / 320.0


func _rect_direita(no: Dictionary, pai: Rect2, s: String, antes: float) -> Array:
	var rc: Array = no.get("rect", [-1, -1, 2, 2]).duplicate()
	var w := _largura_no(no, s)
	var x_ndc := pai.end.x - antes - w
	rc[0] = (x_ndc - pai.position.x) / pai.size.x * 2.0 - 1.0
	return rc


static func _no_irmao(no: Dictionary, _pai: Rect2, nome: String) -> Dictionary:
	return _no(_no(_no(_lay_static.get("LAYER_HISTORY", {}), "ID_TRANSITION_FRAME"), "ID_HISTORY"), nome)


static var _lay_static := {}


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


# ------------------------------------------------------------------ pré-corrida
## linhas do RACE OPTIONS (ID_SETTING_0 e 1): nome + valor (VALUE_TEXT), o
## fundo new_selector em todas (a de fora mais apagada), a escolhida na cor
## da opção atual (vermelha) com as setas ID_ARROW_L/R em volta do valor
func _linhas_pre(r: Rect2, a: float) -> void:
	var tf := _no(lay.camadas.get("LAYER_SELECTOR", {}), quadro_seletor)
	var sel := _no(tf, "ID_SELECTOR")
	var rs := filho(filho(r, tf.get("rect", [-1, -1, 2, 2])), sel.get("rect", [-1, -1, 2, 2]))
	var cur := _no(sel, "ID_CURRENT_OPT_TEXT")
	var bg := _no(_no(sel, "ID_SETTING_0"), "ID_BG_SPRITE_0")
	var p := pneus()
	var v := veiculo()
	var vals := [String(v.get("name", "")), _txt(nome_pneu(String(p[1])))]
	var travado := [frota_da(escolha.classe).size() < 2, bool(p[2])]
	for j in LINHAS_PRE.size():
		var no := _no(sel, "ID_SETTING_%d" % j)
		if no.is_empty():
			continue
		var rl := filho(rs, no.rect)
		var esc := foco_linhas and j == linha_pre
		if not bg.is_empty():
			_sprite(bg, filho(rl, bg.rect), a * (1.0 if esc else 0.7))
		var c: Array = cur.get("mColour1", [0.5, 0.15, 0, 1]) if esc else no.get("mColour1", [0, 0, 0, 0.5])
		var cor := Color(c[0], c[1], c[2], c[3] * a)
		var fonte: String = FONTES[clampi(int(no.get("mFont", 1)), 0, 2)]
		var esc_t := float(no.get("mScale", 0.7))
		texto(_txt(LINHAS_PRE[j]).to_upper(), fonte, rl, esc_t, int(no.get("mJustify", 16)), cor, cor)
		var vt := _no(no, "VALUE_TEXT")
		if vt.is_empty():
			continue
		var rv := filho(rl, vt.rect)
		var esc_v := float(vt.get("mScale", 0.75)) * (1.4 if esc else 1.0)   # a escolhida maior (vídeo)
		var s_v := String(vals[j]).to_upper()
		texto(s_v, fonte, rv, esc_v, int(vt.get("mJustify", 16)), cor, cor)
		if esc and not travado[j]:
			_setas(sel, rs, rv, _adv(s_v, fonte, esc_v) / 320.0, a)


## as setas do seletor (4_bit_generics left_arrow / right_arrow) dos lados do valor
func _setas(sel: Dictionary, rs: Rect2, rv: Rect2, w: float, a: float) -> void:
	for k in ["ID_ARROW_L_SPRITE", "ID_ARROW_R_SPRITE"]:
		var s := _no(sel, k)
		if s.is_empty():
			continue
		var ra := filho(rs, s.rect)
		var x := rv.position.x - ra.size.x * 1.6 if k.ends_with("L_SPRITE") else rv.position.x + w + ra.size.x * 0.6
		var n := s.duplicate()
		n.mVisible = 1
		_sprite(n, Rect2(x, rv.get_center().y - ra.size.y * 0.5, ra.size.x, ra.size.y), a)


## o quadro da pré-corrida (LAYER_PRE_RACE: o nome da pista, superfícies,
## estrelas do pneu e a ficha) e o pneu em 3D
func _quadro_pre(r: Rect2, a: float) -> void:
	var lp: Dictionary = lay.camadas.get("LAYER_PRE_RACE", {})
	for k in ["ID_NEW_TRANSITIONFRAME_00", "ID_NEW_TRANSITIONFRAME_01", "ID_NEW_TRANSITIONFRAME_02"]:
		var f := _no(lp, k)
		if not f.is_empty():
			_desenha(f, r, a, 2)
	var pr := _no(lp, "ID_NEW_PINGURENDERER")
	if not pr.is_empty():
		_pneu_3d(_px(filho(r, pr.rect)))


## nós da LAYER_PRE_RACE preenchidos pelo código (cDOTrackInfo,
## cDOWeatherAndSurface, cDOTireBehaviour, cDOBargraph). Devolve se desenhou
func _pre_no(no: Dictionary, pai: Rect2, a: float, prof: int) -> bool:
	var nome := str(no.get("nome", ""))
	var inf := info_pista(escolha.pista)
	match nome:
		"ID_TRACK_NAME_STRING":
			var n := no.duplicate()
			var c: Dictionary = Main.catalogo().get(escolha.pista, {})
			n.mpStringName = _txt(String(c.get("nivel", ""))) if c.get("nivel", "") != "" else String(c.get("nome", ""))
			n.mStringNameInTable = 0
			super._desenha(n, pai, a, prof)
			return true
		"ID_SURFACE_A_SPRITE", "ID_SURFACE_B_SPRITE", "ID_SURFACE_A_STRING", "ID_SURFACE_B_STRING":
			var sup := String(inf.get("Surface" if "_A_" in nome else "Surface2", ""))
			var sd: Array = tsw().get("superficie", {}).get(sup, [])
			if sup == "" or sd.is_empty():
				return true                                   # sem a 2ª superfície: some
			var n := no.duplicate()
			if nome.ends_with("SPRITE"):
				_box(n, "weather_tyre", String(sd[0]))
			else:
				n.mpStringName = _txt(String(sd[1]))
				n.mStringNameInTable = 0
			super._desenha(n, pai, a, prof)
			return true
		"ID_TIRESTAR_1", "ID_TIRESTAR_2", "ID_TIRESTAR_3", "ID_TIRESTAR_4", "ID_TIRESTAR_5":
			var nota := nota_pneu(escolha.pista, String(pneus()[1]))
			var k := int(nome.right(1))
			var n := no.duplicate()
			_box(n, "tire_icons", "star_on" if nota >= 2 * k else ("half_star_on" if nota == 2 * k - 1 else "star_off"))
			if nota >= 2 * k - 1:
				# acesa em branco (vídeo); a apagada fica no cinza 0.59 do .fex
				for c in ["mColour", "mColourTL", "mColourTR", "mColourBL", "mColourBR"]:
					n[c] = [1.0, 1.0, 1.0, 1.0]
			super._desenha(n, pai, a, prof)
			return true
		"ID_POWER_BARGRAPH", "ID_WEIGHT_BARGRAPH", "ID_CORNERING_BARGRAPH":
			_barra_ficha(no, pai, a, prof)
			return true
	return false


## caixa de um atlas do ui.json no uv do nó (uv = [u0, v baixo, u1, v cima])
func _box(n: Dictionary, atlas: String, caixa: String) -> void:
	var b: Array = info.get("texturas", {}).get(atlas, {}).get("caixas", {}).get(caixa, [])
	if b.size() == 4:
		n.uv = [b[0], b[3], b[2], b[1]]
		n.BoxName = caixa


## cDOBargraph: a barra laranja do tamanho do gráfico x a fração (0x1f5e90:
## de 0.05 a 1) e o valor no ID_RIGHT_TITLE ("%5.1f" / "%4d" / "%4.1f")
func _barra_ficha(no: Dictionary, pai: Rect2, a: float, prof: int) -> void:
	var v := veiculo()
	if v.is_empty():
		return
	if not _memo.has("ficha"):
		_memo["ficha"] = ficha(v, escolha.classe)
	var fi: Dictionary = _memo.ficha
	var r := filho(pai, no.get("rect", [-1, -1, 2, 2]))
	var tipo := str(no.nome).trim_prefix("ID_").trim_suffix("_BARGRAPH")
	var fr: float = {"POWER": fi.b_hp, "WEIGHT": fi.b_lbs, "CORNERING": fi.b_curva}[tipo]
	var val: String = {"POWER": um_decimal(fi.hp), "WEIGHT": "%d" % int(fi.lbs), "CORNERING": um_decimal(fi.curva)}[tipo]
	var cor := COR_BARRA
	cor.a *= a
	if _medindo == null:
		draw_rect(_px(Rect2(r.position, Vector2(r.size.x * fr, r.size.y))), cor)
	for f in no.get("filhos", []):
		var n: Dictionary = f.duplicate()
		if str(f.get("nome", "")) == "ID_RIGHT_TITLE":
			n.mpStringName = val
		elif str(f.get("nome", "")) == "ID_LEFT_TITLE":
			continue
		super._desenha(n, r, a, prof + 1)


## a barra de botões da pré-corrida (vídeo): START Start Game, X Select,
## Triângulo Back, nos ícones do aparelho (menu/botoes.gd)
func _barra_pre(a: float) -> void:
	var tn := "new_buttons_4bit_en_GB"
	var tx: Texture2D = tex.get(tn)
	var cx: Dictionary = info.texturas.get(tn, {}).get("caixas", {})
	for item in BARRA_PRE:
		var x0: float = item[2]
		var ri := _px(Rect2(x0, BARRA_Y, BOTAO_PRE.x, BOTAO_PRE.y))
		if _medindo == null and not Botoes.desenhar(self, item[0], ri, a, tx, cx, {
				"FONT_SMALL": [tex.get("FONT_SMALL"), _fonte.get("FONT_SMALL", {})],
				"FONT_MEDIUM": [tex.get("FONT_MEDIUM"), _fonte.get("FONT_MEDIUM", {})]}) and tx:
			var caixa := "start_button" if item[0] == "start_fe_button" else String(item[0])
			var b: Array = cx.get(caixa, [0, 0, 1, 1])
			var ts := tx.get_size()
			draw_texture_rect_region(tx, ri, Rect2(b[0] * ts.x, b[1] * ts.y, (b[2] - b[0]) * ts.x, (b[3] - b[1]) * ts.y),
				Color(1, 1, 1, a))
		var s := _txt(item[1])
		texto(s, "FONT_MEDIUM", Rect2(item[3], BARRA_Y, 1.0, BOTAO_PRE.y), CONTINUE_ESC, 16,
			Color(1, 1, 1, a), Color(1, 1, 1, a))


## o pneu do veículo em 3D (cDOPinguRenderer), parado no ângulo do vídeo
func _pneu_3d(r: Rect2) -> void:
	var v := veiculo()
	if v.is_empty() or _medindo != null:
		return
	var pj := String(v.dir) + "/pecas.json"
	if not FileAccess.file_exists(pj):
		return
	if not _memo.has("pecas_j"):
		_memo["pecas_j"] = JSON.parse_string(FileAccess.get_file_as_string(pj))
	var pecas_j = _memo.pecas_j
	var pn: String = String(pneus()[1])
	var rel := String(pecas_j.get("pneus", {}).get(pn, {}).get("RearWheel", "")) if pecas_j is Dictionary else ""
	if rel == "":
		return
	var arq := (String(v.dir) + "/" + rel).simplify_path()
	if _vp == null:
		_vp = SubViewport.new()
		_vp.own_world_3d = true
		_vp.transparent_bg = true
		_vp.size = Vector2i(320, 320)
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(_vp)
		var cam := Camera3D.new()
		cam.fov = 30.0
		_vp.add_child(cam)
		cam.position = Vector3(0, 0, 4.0)
		var luz := DirectionalLight3D.new()
		luz.rotation_degrees = Vector3(-35, 30, 0)
		_vp.add_child(luz)
		var amb := WorldEnvironment.new()
		amb.environment = Environment.new()
		amb.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		amb.environment.ambient_light_color = Color(0.55, 0.55, 0.55)
		_vp.add_child(amb)
		_pneu_mi = MeshInstance3D.new()
		_vp.add_child(_pneu_mi)
	if _pneu_de != arq:
		_pneu_de = arq
		var m = load(arq) if ResourceLoader.exists(arq) else null
		_pneu_mi.mesh = m
		if m:
			# a roda no ângulo do vídeo: o eixo (a medida mais fina) virado pra
			# câmera e pra direita (lateral oca à direita, banda à esquerda),
			# do tamanho do quadro
			var bb: AABB = m.get_aabb()
			var ei := 0
			for k in 3:
				if bb.size[k] < bb.size[ei]:
					ei = k
			var eixo := Vector3.ZERO
			eixo[ei] = 1.0
			var alvo := Vector3(0.72, 0.12, 0.68).normalized()
			var q := Quaternion(eixo, alvo)
			var k_esc := 2.0 / maxf(maxf(bb.size.x, bb.size.y), bb.size.z)
			_pneu_mi.basis = Basis(q).scaled(Vector3.ONE * k_esc)
			_pneu_mi.position = -(_pneu_mi.basis * bb.get_center())
			# sem o aro (o vídeo mostra a roda oca: o quadro do jogo só tem o pneu)
			var some := StandardMaterial3D.new()
			some.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			some.albedo_color = Color(0, 0, 0, 0)
			for i in m.get_surface_count():
				var mt = m.surface_get_material(i)
				var tx = mt.albedo_texture if mt is BaseMaterial3D else null
				_pneu_mi.set_surface_override_material(i, some if tx and tx.resource_path.get_file().contains("ALLOY") else null)
	if _pneu_mi.mesh:
		var lado := minf(r.size.x, r.size.y)
		draw_texture_rect(_vp.get_texture(), Rect2(r.get_center() - Vector2(lado, lado) * 0.5, Vector2(lado, lado)), false)
