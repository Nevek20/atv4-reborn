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
## Conferido com a RAM dos save states do menu do Matheus (PAL em português,
## atv4-dados/savestates/menu; teste_frontend_ram, < 1.2 px): histórico,
## opção atual, linhas da Single Events (tipos de evento na fileira; MODO
## DE CORRIDA, SELECCIONAR PISTA, TIPO DE VEÍCULO, VOLTAS com o valor 16 px
## depois do nome), quadro da pista (melhor volta, acrobacia, clima, piso) e
## a barra de botões (alinhada pela direita).
## NOSSO: os itens que ainda não existem tocam o Back; o fundo (no jogo é
## uma cena 3D); Training = treino livre; recordes em "--:--.--" e 0 (sem
## perfil); a velocidade da dica e da piscada; os sons do Menu_IG (o banco do
## front-end não foi extraído); a Single Events só com o modo CORRIDA.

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
	# Single Player na ordem da tela (save states 04 e 05; o RINGS_OF_FIRE_EDITOR
	# da tabela não aparece no perfil do Matheus)
	"single": {"titulo": "SINGLE_PLAYER", "dica": "TIPS_SINGLE_PLAYER", "volta": "main",
		"itens": ["SINGLE_EVENTS", "STORY_MODE", "CLASSIC_MODE", "TRAINING", "RECORDS"]},
	# Single Events: na fileira os tipos de evento (eventos()), embaixo as linhas
	"eventos": {"titulo": "SINGLE_EVENTS", "dica": "TIPS_SINGLE_PLAYER", "volta": "single", "itens": []},
	"pre": {"titulo": "PRE_RACE", "dica": "TIPS_SINGLE_PLAYER", "volta": "eventos",
		"itens": ["RACE_OPTIONS", "GARAGE", "STAGE_MAP", "START_RACE"]},    # STAGE_MAP só no P2P (o vídeo, Classic num circuito, não tem)
}
# linhas de cada página (nome + valor, setas na escolhida): Single Events =
# os save states 06 a 10, pré-corrida = o vídeo
const LINHAS := {"eventos": ["RACE_MODE", "TRACK_SELECT", "VEHICLE_TYPE", "LAPS"], "pre": ["VEHICLE", "TIRES"]}
# tipos de evento na ordem da fileira (save states 06 e 10b: SUPERCROSS,
# RALLYCROSS, NACIONAL, FREESTYLE, CIRCUITO, P2P, PATROCÍNIO...); o resto depois
const ORDEM_EVENTOS := ["SUPERCROSS", "RALLYCROSS", "NATIONAL", "FREESTYLE", "CIRCUIT", "P2P", "SPONSOR",
	"HEAD2HEAD", "HILLCLIMB", "TREASURE"]
const VOLTAS_PADRAO := 3          # VOLTAS 3 nos save states 06 e 10b
const HIST_DY := 0.0104           # o histórico 2.5 px acima do centro do rect (RAM dos save states 02 e 04)
const DICA_DY := -0.0203          # a dica 4.9 px abaixo do rect (RAM do save state 02)
const ESC_LINHA := 0.75           # nome e valor das linhas (RAM do 06; o .fex diz 0.69 / 0.7)
const ESC_LINHA_SEL := 0.9        # o valor da linha escolhida (RAM do 06 e 07)
# barra de botões por página (o 02 só tem o Selec.; o vídeo da pré-corrida tem o Start)
const BARRA_FE := {"main": ["cross_button"], "single": ["cross_button", "triangle_button"],
	"eventos": ["cross_button", "triangle_button"], "pre": ["start_fe_button", "cross_button", "triangle_button"]}
const TEXTO_BOTAO := {"start_fe_button": "START_GAME", "cross_button": "SELECT", "triangle_button": "BACK"}
## o que já funciona (o resto toca o Back)
const ATIVOS := ["SINGLE_PLAYER", "SINGLE_EVENTS", "TRAINING", "RACE_OPTIONS", "START_RACE"]
const CLASSES := ["Buggy", "Truck", "ATV", "Bike"]
const VOLTAS_MAX := 9
const VEL_DICA := 0.25             # NDC por segundo (NOSSO)
const T_PISCA := 1.0               # s de uma piscada do Press START (NOSSO)
# ficha (0x1f5e90): faixas por classe (0x847cd0, RAM): potência, peso (t), curva (Understeer)
const FAIXAS := {"ATV": [0.05, 0.25, 0.07, 0.18, 10.0, 23.0], "Bike": [0.05, 0.25, 0.07, 0.18, 10.0, 23.0],
	"Buggy": [0.0, 3.8, 0.0, 2.4, 16.0, 27.0], "Truck": [0.0, 3.8, 0.0, 2.4, 16.0, 27.0]}
const HP := {"ATV": 264.0, "Bike": 264.0, "Buggy": 250.0, "Truck": 250.0}
const COR_BARRA := Color(0.99, 0.54, 0.02)        # o laranja das barras (vídeo)
# barra de botões: o texto de cada vaga acaba no x da vaga (RAM dos save
# states 02, 04 e 06: "Selec." até 0.4845, "Voltar" e o "Selec." sozinho do
# 02 até 0.8694; a 1ª vaga pelo vídeo), o ícone 0.1297 antes do texto
# (vídeo), y do texto 0.7033 pra baixo (RAM)
const VAGAS_BARRA := [0.0754, 0.4845, 0.8694]
const ICONE_ANTES := 0.1297
const BARRA_TOPO := -0.7033
const BOTAO_PRE := Vector2(0.104, 0.144)           # ícone (NDC, vídeo sem a borda cortada)

## a escolha fica entre as idas e voltas da corrida
static var escolha := {"evento": "", "pista": "", "classe": "", "voltas": 0, "veh": {}}
static var pagina_volta := ""      # voltando da corrida: a página onde estava

var titulos: Array = []           # o histórico (títulos das páginas de antes)
var lancado := ""                 # testes: "corrida" / "treino" quando sai pra cena do jogo
var foco_linhas := false          # o foco nas linhas da página (Single Events, pré-corrida)
var linha_sel := 0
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


## tipo de evento da fileira (NATIONAL_LIGHT / _HEAVY = NATIONAL, HILLCLIMB_*)
static func grupo_de(tipo: String) -> String:
	for g in ORDEM_EVENTOS:
		if tipo == g or tipo.begins_with(g + "_"):
			return g
	return tipo


## tipos de evento com pista aberta, na ordem da fileira do jogo
static func eventos() -> Array:
	var gs := {}
	for k in pistas():
		gs[grupo_de(String(Main.catalogo()[k].get("tipo", "")))] = true
	var out := ORDEM_EVENTOS.filter(func(g): return gs.has(g))
	for g in gs:
		if not g in out:
			out.append(g)
	return out


## pistas do tipo de evento, uma por nível (o NAT_01 leve e o pesado são uma linha só)
static func pistas_do(ev: String) -> Array:
	var out := []
	var niveis := {}
	for k in pistas():
		var c: Dictionary = Main.catalogo()[k]
		if grupo_de(String(c.get("tipo", ""))) != ev or niveis.has(c.get("nivel", k)):
			continue
		niveis[c.get("nivel", k)] = true
		out.append(k)
	return out


## as entradas do catálogo do mesmo nível e evento (a leve e a pesada)
static func irmas(p: String) -> Array:
	var c: Dictionary = Main.catalogo().get(p, {})
	var g := grupo_de(String(c.get("tipo", "")))
	return pistas().filter(func(k): return Main.catalogo()[k].get("nivel", k) == c.get("nivel", p) \
		and grupo_de(String(Main.catalogo()[k].get("tipo", ""))) == g)


## classes do nível no evento (juntando a leve e a pesada)
static func classes_da(p: String) -> Array:
	var v := []
	for k in irmas(p):
		v += Main.catalogo()[k].get("veiculos", [])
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


## nome da pista (texto do jogo pelo nível)
func nome_da(p: String) -> String:
	var c: Dictionary = Main.catalogo().get(p, {})
	return _txt(String(c.get("nivel", ""))) if c.get("nivel", "") != "" else String(c.get("nome", p))


## escolha válida: evento com pista aberta, pista do evento, classe da pista
## (a entrada leve ou pesada do nível que tem a classe), voltas
func _acertar_escolha() -> void:
	for k in ["evento", "pista", "classe"]:
		if not escolha.has(k):
			escolha[k] = ""
	var evs := eventos()
	if evs.is_empty():
		return
	if not escolha.evento in evs:
		var c: Dictionary = Main.catalogo().get(escolha.pista, {})
		var g := grupo_de(String(c.get("tipo", "")))
		escolha.evento = g if g in evs else evs[0]
	var ps := pistas_do(escolha.evento)
	var ir_p: Array = irmas(escolha.pista) if escolha.pista in pistas() else []
	if ir_p.is_empty() or grupo_de(String(Main.catalogo()[escolha.pista].get("tipo", ""))) != escolha.evento:
		escolha.pista = ps[0]
	var cs := classes_da(escolha.pista)
	if cs.is_empty():
		cs = ["Buggy"]
	if not escolha.classe in cs:
		escolha.classe = cs[0]
	for k in irmas(escolha.pista):
		if escolha.classe in Main.catalogo()[k].get("veiculos", []):
			escolha.pista = k
			break
	if int(escolha.voltas) <= 0:
		escolha.voltas = VOLTAS_PADRAO
	var n := frota_da(escolha.classe).size()
	escolha.veh[escolha.classe] = clampi(int(escolha.veh.get(escolha.classe, 0)), 0, maxi(n - 1, 0))


# ------------------------------------------------------------------ fluxo
## abre uma página (Press Start = "start")
func ir(pag: String, som := true) -> void:
	pagina = pag
	opcoes = PAGINAS[pag].itens.duplicate() if PAGINAS.has(pag) else []
	opcao = 0
	if pag == "eventos":
		opcoes = eventos()
		opcao = maxi(opcoes.find(escolha.evento), 0)
	if pag == "pre" and not String(Main.catalogo().get(escolha.pista, {}).get("tipo", "")).begins_with("P2P"):
		opcoes.erase("STAGE_MAP")
	foco_linhas = LINHAS.has(pag)                # abre com o foco nas linhas (vídeo; save state 06)
	linha_sel = 0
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
	if LINHAS.has(pagina) and foco_linhas:
		_acao_linhas(a)
		queue_redraw()
		return
	match a:
		"esq", "dir":
			if mover(-1 if a == "esq" else 1) and pagina == "eventos":
				escolha.evento = escolhida()          # outro tipo de evento: a 1ª pista dele
				_acertar_escolha()
		"baixo":
			if LINHAS.has(pagina):
				foco_linhas = true                    # desce da fileira pras linhas
				opcao_apagada = true
				linha_sel = 0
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
	if pagina == "eventos":
		_entrar("pre")                           # X na Single Events: pré-corrida (o Matheus: em todas)
		return
	if not item in ATIVOS:
		tocar(SOM_PONTA)
		return
	match item:
		"SINGLE_PLAYER":
			_entrar("single")
		"SINGLE_EVENTS":
			_entrar("eventos")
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


## foco nas linhas: cima / baixo escolhem a linha (cima na 1ª volta pra
## fileira), os lados trocam o valor (as setas). X na Single Events vai pra
## pré-corrida; na pré-corrida X e Triângulo voltam pra fileira; Triângulo
## na Single Events volta a página
func _acao_linhas(a: String) -> void:
	var ls: Array = LINHAS[pagina]
	match a:
		"cima", "baixo":
			if a == "cima" and linha_sel == 0:
				foco_linhas = false
				opcao_apagada = false
				tocar(SOM_TROCA)
				return
			var n := clampi(linha_sel + (-1 if a == "cima" else 1), 0, ls.size() - 1)
			if n == linha_sel:
				tocar(SOM_PONTA)
				return
			linha_sel = n
			tocar(SOM_TROCA)
		"esq", "dir":
			if trocar_valor(ls[linha_sel], -1 if a == "esq" else 1):
				tocar(SOM_TROCA)
			else:
				tocar(SOM_PONTA)
		"ok":
			if pagina == "eventos":
				_entrar("pre")
				return
			foco_linhas = false
			opcao_apagada = false
			tocar(SOM_ATIVA)
		"voltar":
			if pagina == "eventos":
				if not titulos.is_empty():
					titulos.pop_back()
				tocar(SOM_PONTA)
				ir(PAGINAS[pagina].volta, false)
				return
			foco_linhas = false
			opcao_apagada = false
			tocar(SOM_PONTA)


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
		"RACE_MODE":
			return false                          # só CORRIDA por enquanto (Time Trial e o resto: depois)
		"TRACK_SELECT":
			var ps := pistas_do(escolha.evento)
			if ps.size() < 2:
				return false
			var i := posmod(maxi(ps.find(_nivel_em(ps)), 0) + d, ps.size())
			escolha.pista = ps[i]
			_acertar_escolha()
			_memo.clear()
			return true
		"VEHICLE_TYPE":
			var cs := classes_da(escolha.pista)
			if cs.size() < 2:
				return false
			escolha.classe = cs[posmod(maxi(cs.find(escolha.classe), 0) + d, cs.size())]
			_acertar_escolha()
			_memo.clear()
			return true
		"LAPS":
			escolha.voltas = posmod(int(escolha.voltas) - 1 + d, VOLTAS_MAX) + 1
			return true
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


## a pista da lista do evento que é o nível da escolha (a leve ou a pesada)
func _nivel_em(ps: Array) -> String:
	for k in irmas(escolha.pista):
		if k in ps:
			return k
	return escolha.pista


## valor de uma linha (texto)
func valor(linha_k: String) -> String:
	match linha_k:
		"RACE_MODE":
			return _txt("RACE")
		"TRACK_SELECT":
			return nome_da(escolha.pista)
		"VEHICLE_TYPE":
			return _txt(String(escolha.classe))
		"LAPS":
			return str(int(escolha.voltas))
		"VEHICLE":
			return String(veiculo().get("name", ""))
		"TIRES":
			return _txt(nome_pneu(String(pneus()[1])))
	return ""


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
	var out := {"tracks": {}, "padrao": {}, "comportamento": {}, "superficie": {}, "tempo": {}}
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
				elif grupo == "Weather":
					out.tempo[n] = [at.get("mBedBox", n), at.get("mDescription", "")]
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


## os textos como ficariam na tela 640 x 480 (testes, contra a RAM)
func medir() -> Array:
	_medindo = []
	sprites_medidos = []
	_a = Rect2(0, 0, 640, 480)
	_cheia = _a
	_desenha(lay.camadas.get("LAYER_PRESS_START" if pagina == "start" else "LAYER_FIXED", {}), Rect2(-1, -1, 2, 2))
	var m: Array = _medindo
	_medindo = null
	return m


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
				if LINHAS.has(pagina):
					_linhas(r, alfa)
			return
		"ID_TITLE_TEXT", "ID_TITLE_BG_TEXT":
			var n := no.duplicate()
			n.mpStringName = String(PAGINAS.get(pagina, {}).get("titulo", ""))
			n.rect = _rect_hist(no, pai, _hist_x(pai)[1])
			super._desenha(n, pai, alfa, prof)
			return
		"ID_OLD_TITLES_TEXT", "ID_OLD_TITLES_BG_TEXT":
			# os de antes na mesma linha, à esquerda do título (vídeo)
			if titulos.is_empty():
				return
			var n := no.duplicate()
			n.mpStringName = _hist_texto()
			n.mStringNameInTable = 0
			n.rect = _rect_hist(no, pai, _hist_x(pai)[0])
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
			# a dica (por página) embaixo dos botões; na pré-corrida só os botões (vídeo)
			if pagina != "pre":
				_dica(no, pai, alfa)
			_barra_botoes(alfa)
			return
		"ID_PER_SCREEN_CONTENT":
			var r := filho(pai, no.get("rect", [-1, -1, 2, 2]))
			if pagina == "pre":
				_quadro_pre(r, alfa)
			elif pagina == "eventos":
				var f := _no(lay.camadas.get("LAYER_SINGLE_EVENTS", {}), "ID_NEW_TRANSITIONFRAME_03")
				if not f.is_empty():
					_desenha(f, r, alfa, 2)
			return
	if pagina in ["pre", "eventos"] and prof >= 2 and _pre_no(no, pai, alfa, prof):
		return
	super._desenha(no, pai, alfa, prof)


## largura de um texto do nó (NDC da tela) e o rect dele (no pai) com o texto
## acabando na direita do pai, menos "antes"
func _largura_no(no: Dictionary, s: String) -> float:
	var fonte: String = FONTES[clampi(int(no.get("mFont", 1)), 0, 2)]
	if int(no.get("mFlags", 0)) & 16:
		s = s.to_upper()
	return _adv(s, fonte, float(no.get("mScale", 1.0)) * float(no.get("mAspect", 1.0))) / 320.0


func _rect_em(no: Dictionary, pai: Rect2, x_ndc: float) -> Array:
	var rc: Array = no.get("rect", [-1, -1, 2, 2]).duplicate()
	rc[0] = (x_ndc - pai.position.x) / pai.size.x * 2.0 - 1.0
	return rc


## o histórico (RAM dos save states 04 e 06): os títulos de antes numa
## string só, cada um com 2 espaços depois ("MENU PRINCIPAL  "), escala 0.5;
## o título começa depois do ÚLTIMO deles, contado da esquerda do
## ID_HISTORY (os mais velhos saem pela esquerda da tela). A linha toda é
## girada mRotation em volta da esquerda do ID_HISTORY: quem anda dx pra
## direita sobe tan(rot) x dx (o título do 04 a +0.464 sobe 0.034)
func _hist_texto() -> String:
	return "".join(titulos.map(func(k): return _txt(k) + "  "))


func _hist_x(pai: Rect2) -> Array:
	var old := _no_irmao({}, pai, "ID_OLD_TITLES_TEXT")
	if titulos.is_empty():
		return [pai.position.x, pai.position.x]
	var x_t := pai.position.x + _largura_no(old, _txt(titulos[-1]) + "  ")
	return [x_t - _largura_no(old, _hist_texto()), x_t]


func _rect_hist(no: Dictionary, pai: Rect2, x_ndc: float) -> Array:
	var rc := _rect_em(no, pai, x_ndc)
	var dy := tan(float(no.get("mRotation", 0.0))) * (x_ndc - pai.position.x) * 320.0 / 240.0 + HIST_DY
	rc[1] = float(rc[1]) + dy / pai.size.y * 2.0
	return rc


static func _no_irmao(no: Dictionary, _pai: Rect2, nome: String) -> Dictionary:
	return _no(_no(_no(_lay_static.get("LAYER_HISTORY", {}), "ID_TRANSITION_FRAME"), "ID_HISTORY"), nome)


static var _lay_static := {}


## a dica correndo da direita pra esquerda pela faixa de baixo (4:3)
func _dica(no: Dictionary, pai: Rect2, a: float) -> void:
	var s := _txt(String(PAGINAS.get(pagina, {}).get("dica", "")))   # por página (save states 04 e 05)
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
	texto(s, fonte, Rect2(x, r.position.y + DICA_DY, r.size.x, r.size.y), esc, int(no.get("mJustify", 16)), cor, cor,
		float(no.get("mRotation", 0.0)))
	_recorte = false


# ------------------------------------------------------------------ pré-corrida
## linhas do RACE OPTIONS (ID_SETTING_0 e 1): nome + valor (VALUE_TEXT), o
## fundo new_selector em todas (a de fora mais apagada), a escolhida na cor
## da opção atual (vermelha) com as setas ID_ARROW_L/R em volta do valor
func _linhas(r: Rect2, a: float) -> void:
	var tf := _no(lay.camadas.get("LAYER_SELECTOR", {}), quadro_seletor)
	var sel := _no(tf, "ID_SELECTOR")
	var rs := filho(filho(r, tf.get("rect", [-1, -1, 2, 2])), sel.get("rect", [-1, -1, 2, 2]))
	var cur := _no(sel, "ID_CURRENT_OPT_TEXT")
	var bg := _no(_no(sel, "ID_SETTING_0"), "ID_BG_SPRITE_0")
	var seta := _no(sel, "ID_ARROW_L_SPRITE")
	var w_seta := filho(rs, seta.rect).size.x if not seta.is_empty() else 0.0
	var ls: Array = LINHAS[pagina]
	for j in ls.size():
		var no := _no(sel, "ID_SETTING_%d" % j)
		if no.is_empty():
			continue
		var rl := filho(rs, no.rect)
		var esc := foco_linhas and j == linha_sel
		if not bg.is_empty():
			_sprite(bg, filho(rl, bg.rect), a * (1.0 if esc else 0.7))
		var c: Array = cur.get("mColour1", [0.5, 0.15, 0, 1]) if esc else no.get("mColour1", [0, 0, 0, 0.5])
		var cor := Color(c[0], c[1], c[2], c[3] * a)
		var fonte: String = FONTES[clampi(int(no.get("mFont", 1)), 0, 2)]
		var s_l := _txt(ls[j]).to_upper()
		texto(s_l, fonte, rl, ESC_LINHA, 16, cor, cor)
		# o valor (" X ", com os espaços) 16 px depois do nome; a escolhida
		# em 0.9 depois da seta (RAM dos save states 06 e 07)
		var x := rl.position.x + _adv(s_l, fonte, ESC_LINHA) / 320.0 + GAP_OPCAO / 320.0
		if esc and not seta.is_empty():
			_seta(seta, Rect2(x, rl.position.y, w_seta, rl.size.y), a)
			x += w_seta
		var s_v := " " + valor(ls[j]).to_upper() + " "
		var e_v := ESC_LINHA_SEL if esc else ESC_LINHA
		texto(s_v, fonte, Rect2(x, rl.position.y, rl.size.x, rl.size.y), e_v, 16, cor, cor)
		if esc:
			var sd := _no(sel, "ID_ARROW_R_SPRITE")
			if not sd.is_empty():
				_seta(sd, Rect2(x + _adv(s_v, fonte, e_v) / 320.0, rl.position.y, w_seta, rl.size.y), a)


## uma seta (4_bit_generics left_arrow / right_arrow) centrada na altura da linha
func _seta(s: Dictionary, r: Rect2, a: float) -> void:
	var n := s.duplicate()
	n.mVisible = 1
	var h := r.size.y * 0.55
	_sprite(n, Rect2(r.position.x, r.get_center().y - h * 0.5, r.size.x, h), a)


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
		"ID_WEATHER_SPRITE", "ID_WEATHER_STRING":
			# Single Events: o clima da pista (Weather do TireSurfaceWeather)
			var w := String(inf.get("Weather", ""))
			var wd: Array = tsw().get("tempo", {}).get(w, [])
			if wd.is_empty():
				return true
			var n := no.duplicate()
			if nome.ends_with("SPRITE"):
				_box(n, "weather_tyre", String(wd[0]))
			else:
				n.mpStringName = _txt(String(wd[1]))
				n.mStringNameInTable = 0
				for k in ["mFont", "mScale", "mJustify", "mFlags"]:
					if not n.has(k):
						n[k] = {"mFont": 1, "mScale": 0.8, "mJustify": 16, "mFlags": 16}[k]
				n.mColour1 = n.get("mColour1", [1, 1, 1, 1])
			super._desenha(n, pai, a, prof)
			return true
		"ID_BEST_LAP_TIME", "ID_BEST_STUNT_SCORE":
			# recordes (NOSSO: ainda sem perfil; o jogo mostra os do perfil)
			var n := no.duplicate()
			n.mpStringName = "--:--.--" if nome == "ID_BEST_LAP_TIME" else "0"
			super._desenha(n, pai, a, prof)
			return true
		"ID_LOCKED_POSITION":
			return true                                   # pista aberta: sem o cadeado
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
				for k in ["mFont", "mScale", "mJustify", "mFlags"]:
					if not n.has(k):
						n[k] = {"mFont": 1, "mScale": 0.7, "mJustify": 16, "mFlags": 16}[k]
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


## a barra de botões da página (vídeo e save states): os botões encostados
## na direita (Main só o X Selec.; Single Player e Single Events X e
## Triângulo; pré-corrida START, X e Triângulo), nos ícones do aparelho
## (menu/botoes.gd)
func _barra_botoes(a: float) -> void:
	var tn := "new_buttons_4bit_en_GB"
	var tx: Texture2D = tex.get(tn)
	var cx: Dictionary = info.texturas.get(tn, {}).get("caixas", {})
	var bs: Array = BARRA_FE.get(pagina, [])
	var h_txt := LINHA.FONT_MEDIUM * CONTINUE_ESC / 240.0
	var y_c := BARRA_TOPO - h_txt * 0.5
	for k in bs.size():
		var s_b := _txt(String(TEXTO_BOTAO.get(bs[k], "")))
		var x_t: float = float(VAGAS_BARRA[VAGAS_BARRA.size() - bs.size() + k]) - _adv(s_b, "FONT_MEDIUM", CONTINUE_ESC) / 320.0
		var item := [bs[k]]
		var ri := _px(Rect2(x_t - ICONE_ANTES, y_c - BOTAO_PRE.y * 0.5, BOTAO_PRE.x, BOTAO_PRE.y))
		if _medindo == null and not Botoes.desenhar(self, item[0], ri, a, tx, cx, {
				"FONT_SMALL": [tex.get("FONT_SMALL"), _fonte.get("FONT_SMALL", {})],
				"FONT_MEDIUM": [tex.get("FONT_MEDIUM"), _fonte.get("FONT_MEDIUM", {})]}) and tx:
			var caixa := "start_button" if item[0] == "start_fe_button" else String(item[0])
			var b: Array = cx.get(caixa, [0, 0, 1, 1])
			var ts := tx.get_size()
			draw_texture_rect_region(tx, ri, Rect2(b[0] * ts.x, b[1] * ts.y, (b[2] - b[0]) * ts.x, (b[3] - b[1]) * ts.y),
				Color(1, 1, 1, a))
		texto(s_b, "FONT_MEDIUM", Rect2(x_t, y_c - h_txt * 0.5, 1.0, h_txt), CONTINUE_ESC, 16,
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
