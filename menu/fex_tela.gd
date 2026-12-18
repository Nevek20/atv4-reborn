extends Control
## Motor das telas do menu do jogo: lê as camadas de um .fex (tools/fex_jogo.py
## -> data/fex_*.json) e desenha quadro, sprite, texto e o seletor de opções
## (cDOMenuSelector) com as contas do exe. Quem usa:
##   - menu/resultados.gd: as telas de dentro da corrida (resultados, pausa,
##     Race again, confirmação), do PostRace / NewPause / Common.fex;
##   - menu/frontend.gd: as telas de fora da corrida (Menu Principal, Garagem),
##     do MainMenu / Garage / Frontend\Common.fex.
##
## Conta (conferida com a RAM do placar_final.p2s, 50 textos, e do
## 03_main_garage.p2s):
##   - quadro: rect (X, Y, W, H) em NDC (y pra cima, Y = embaixo); o filho
##     vive no NDC do pai: X = Xp + (x + 1) / 2 x Wp, W = w / 2 x Wp (o mesmo
##     em y). Tela 640 x 480 de referência num 4:3 da altura da janela.
##   - texto (cDOString): fonte do .fpj (0 FE_FontSmall, 1 FE_FontMedium,
##     2 FE_FontLarge), altura = linha da fonte (22 / 30 / 35 px) x mScale,
##     largura das letras e kerning como no HUD (menu/hud_jogo.gd glifos);
##     mJustify 17 = centrado no rect nos dois eixos; mFlags 16 = maiúsculas;
##     cor de cima mColour1, de baixo mColour2; mRotation em rad em volta do
##     canto de cima à esquerda do texto (os títulos: 0.05).
##   - sprite (cDOSprite): caixa U0..U1 x V1 (cima)..V0 (baixo) da textura,
##     cor em cada canto x mAlpha; mRotation em GRAUS em volta do mHotspot
##     (-1..1 no sprite, -1 -1 = canto de baixo à esquerda).
##   - cDOMovingSprite: anda mVelocityX por segundo até mEndXPos e volta.
##   - mJustify: 0x10 centra na altura, 0x01 na largura (17 = os dois; o
##     seletor usa 16: encostado à esquerda e centrado na altura).
##   - seletor (cDOMenuSelector, RAM do pause.p2s, finish_2.p2s e
##     03_main_garage.p2s): a opção atual no ID_CURRENT_OPT_TEXT (escala
##     mHighlightScale, encostada no ID_SELECTOR) e as outras numa linha só
##     no ID_NEXT_OPT_TEXT (mNormalScale), separadas por 3 espaços, começando
##     16 px (640 x 480) depois do avanço da atual. Cores: na corrida
##     mColour1/2 (parada) e mEndColour1/2 (de passagem); no frontend
##     mHighlightText* e mNormalText*.
##
## Quem herda pode mudar o que aparece e o que cada texto diz pelos ganchos
## _visivel, _desenha_antes, _desenha_depois e _texto_de.

const UI := "res://assets/ui/"
const HUD := "res://assets/hud/"
const FONTES := ["FONT_SMALL", "FONT_MEDIUM", "FONT_LARGE"]       # .fpj Font0..2
const LINHA := {"FONT_SMALL": 22.0, "FONT_MEDIUM": 30.0, "FONT_LARGE": 35.0}
const GAP_OPCAO := 16.0           # px entre a opção atual e as próximas (0.05 NDC, RAM e 0x2d20f0)
const SEP_OPCOES := "   "
# troca de opção (cDOMenuSelector: 0x2d23a8 começa, 0x2d2f40 a cada quadro,
# 0x2d75a0 / 0x2d77a0 / 0x2d7868 o texto andando): dura T_ANIM; a opção
# nova vai da escala e da cor de passagem pra de descanso, a antiga ao
# contrário, as duas a velocidade constante; a fileira das próximas anda em
# linha reta (0x2d29a0 / 0x2d30f0); 2 cópias da nova em escala 1.5 cruzam a
# faixa sumindo (0x2d3190 / 0x2d3808).
# Seta pra fora das pontas não anda; durante a troca, nada anda (0x2d1280)
const T_ANIM := 0.2537369         # DAT_00847230 (RAM)
const ESC_FANTASMA := 1.5         # DAT_00847240 (RAM)
const FANTASMAS := [[-4.0, 4.0, 1.0], [4.0, -4.0, 0.9]]   # +0x6e8 / +0x6fc: de, até, alfa (x do seletor)
# sons (banco Menu_IG, tools/sfx_jogo.py; SoundDatabase.xml): a pausa manda o
# evento do seletor (0x12) pro 0x4add68 -> 0x36b900: trocou de opção =
# IG_slide (Scroll); bateu na ponta = IG_cancel (Back, só fora da troca);
# a página ativa (abriu, ou voltou da confirmação) = IG_scrollVert
# (ScrollVert). Escolher e voltar pro jogo: sem som (vídeo do Matheus)
const SomJogo := preload("res://som/som_jogo.gd")
const Botoes := preload("res://menu/botoes.gd")   # ícones por aparelho (PS / Xbox / PC, NOSSO)
const SOM_TROCA := "Scroll"
const SOM_PONTA := "Back"
const SOM_ATIVA := "ScrollVert"
# textos da tabela do jogo (text/15205_en.txt), caso o ui.json seja de antes
const TEXTOS_EN := {"PAUSE_MENU": "PAUSE MENU", "Resume": "Resume", "Respot": "Respot", "RESTART": "Restart",
	"QUIT": "Quit", "Game_options": "Game options", "Photographer": "Photographer", "Race_again": "Race again",
	"EXIT": "Exit", "SELECT": "Select", "BACK": "Back", "CONTINUE": "Continue", "RACE_RESULTS": "Race Results",
	"YES": "Yes", "NO": "No", "MAIN_MENU": "MAIN MENU", "SINGLE_PLAYER": "SINGLE PLAYER",
	"MULTIPLAYER": "MULTIPLAYER", "GARAGE": "Garage", "TRACK_EDITOR": "TRACK EDITOR", "OPTIONS": "OPTIONS",
	"VEHICLE": "VEHICLE", "RIDER": "RIDER", "CHANGE_VEHICLE": "CHANGE VEHICLE", "UPGRADE": "UPGRADE",
	"TUNE_AND_SETUP": "TUNE & SETUP", "PAINT_SHOP": "PAINT SHOP", "LOGOS": "LOGOS",
	"CHANGE_RIDER": "CHANGE RIDER", "GEAR": "GEAR", "COST": "COST", "CREDITS": "Credits",
	"POWER_UNITS": "Power HP", "CORNERING": "Cornering", "WEIGHT_UNITS": "Weight lbs",
	"Vehicle_locked": "Vehicle locked", "TIPS_MAIN_MENU": "Welcome to ATV Offroad Fury 4"}

var lay := {}
var info := {}                    # ui.json: texturas, caixas, textos
var tex := {}                     # nome -> Texture2D
var _fonte := {}                  # fonte -> {código: [caixa (px na textura), largura]}
var _kern := {}
var lingua := "en"
var t := 0.0                      # tempo na tela (sprites que andam)
var pagina := ""                  # tela mostrada agora (quem herda decide os nomes)
var opcoes: Array = []            # chaves de texto das opções do seletor
var opcao := 0
var dono = null                   # quem recebe menu_acao(pagina, acao, opção)
var anim := -1.0                  # tempo da troca de opção (-1 parado)
var _de := 0                      # opção de antes da troca
var _recorte := false             # textos do seletor cortados no 4:3 (fora é tela que o PS2 não tem)
var _som = null                   # SomJogo dos sons do menu (toca com o jogo pausado)
var ultimo_som := ""              # testes
var _a := Rect2()                 # área 4:3 na tela
var _cheia := Rect2()             # a tela toda
var _medindo = null               # medir(): junta os textos em vez de desenhar
var sprites_medidos: Array = []   # medir(): [caixa, Rect2 em px] dos sprites desenhados (testes)


## carrega as camadas de um data/fex_*.json e os assets/ui (+ as fontes
## pequenas do HUD). false sem os assets
func montar_fex(arq: String) -> bool:
	if not FileAccess.file_exists(arq) or not FileAccess.file_exists(UI + "ui.json"):
		return false
	lay = JSON.parse_string(FileAccess.get_file_as_string(arq))
	info = JSON.parse_string(FileAccess.get_file_as_string(UI + "ui.json"))
	var hud: Dictionary = {}
	if FileAccess.file_exists(HUD + "hud.json"):
		hud = JSON.parse_string(FileAccess.get_file_as_string(HUD + "hud.json"))
	# FONT_SMALL / MEDIUM: as mesmas do HUD (assets/hud); FONT_LARGE e o resto: assets/ui
	for k in hud.get("texturas", {}):
		if String(k) in ["FONT_SMALL", "FONT_MEDIUM"]:
			info.texturas[k] = hud.texturas[k]
			info.texturas[k]["dir"] = HUD
	for k in info.texturas:
		var d: String = info.texturas[k].get("dir", UI)
		var p: String = d + String(info.texturas[k].png)
		if ResourceLoader.exists(p):
			tex[k] = load(p)
		elif FileAccess.file_exists(p):
			tex[k] = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(p)))
	_preparar_fontes()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	return not tex.is_empty()


# ------------------------------------------------------------------ ganchos
## a camada que a página mostra agora (quem herda devolve a sua)
func _camada_atual() -> Dictionary:
	return {}


## -1 = como está no .fex (mVisible), 0 = esconde, 1 = mostra
func _visivel(_no_: Dictionary, _nome: String, _prof: int) -> int:
	return -1


## desenhou no lugar do padrão (true pula o sprite / texto / filhos)
func _desenha_antes(_no_: Dictionary, _nome: String, _r: Rect2, _a2: float, _prof: int) -> bool:
	return false


## depois dos filhos: camadas penduradas, seletor, barra de botões
func _desenha_depois(_no_: Dictionary, _nome: String, _r: Rect2, _a2: float, _prof: int) -> void:
	pass


## o que o texto desse nó diz (s = o que veio do .fex, já pela tabela)
func _texto_de(_no_: Dictionary, _nome: String, s: String) -> String:
	return s


# ------------------------------------------------------------------ desenho
func _draw() -> void:
	if lay.is_empty() or size.y <= 0.0:
		return
	var w := size.y * 4.0 / 3.0
	_a = Rect2((size.x - w) * 0.5, 0.0, w, size.y)
	_cheia = Rect2(Vector2.ZERO, size)
	_desenha(_camada_atual(), Rect2(-1, -1, 2, 2))


## os textos como ficariam numa tela 640 x 480 (testes, contra a RAM):
## [{txt, letras: [Rect2 sem giro], rot}]
func medir() -> Array:
	_medindo = []
	sprites_medidos = []
	_a = Rect2(0, 0, 640, 480)
	_cheia = _a
	_desenha(_camada_atual(), Rect2(-1, -1, 2, 2))
	var m: Array = _medindo
	_medindo = null
	return m


## glifos como o HUD: largura arredondada, dígitos com a largura do maior
func _preparar_fontes() -> void:
	for fonte in FONTES:
		if not info.texturas.has(fonte):
			continue
		var tx: Dictionary = info.texturas[fonte]
		var w := float(tx.w)
		var h := float(tx.h)
		var g := {}
		var wdig := 0.0
		for k in tx.caixas:
			if not String(k).is_valid_int():
				continue
			var b: Array = tx.caixas[k]
			var cx := Rect2(b[0] * w, b[1] * h, (b[2] - b[0]) * w, (b[3] - b[1]) * h)
			var c := int(k)
			g[c] = [cx, roundf(cx.size.x)]
			if c >= 48 and c <= 57:
				wdig = maxf(wdig, roundf(cx.size.x))
		for c in range(48, 58):
			if g.has(c):
				var cx: Rect2 = g[c][0]
				g[c] = [Rect2(cx.get_center().x - wdig * 0.5, cx.position.y, wdig, cx.size.y), wdig]
		_fonte[fonte] = g
		_kern[fonte] = tx.get("kern", {})


func _txt(k: String) -> String:
	return String(info.get("textos", {}).get(lingua, {}).get(k, TEXTOS_EN.get(k, k)))


## anda uma opção (0x2d1280): não passa das pontas nem anda no meio da
## troca; devolve se andou
func mover(d: int) -> bool:
	var n := opcao + d
	if opcoes.is_empty() or anim >= 0.0:
		return false
	if n < 0 or n >= opcoes.size():
		tocar(SOM_PONTA)
		return false
	_de = opcao
	opcao = n
	anim = 0.0
	tocar(SOM_TROCA)
	queue_redraw()
	return true


## um som do banco Menu_IG (sem os sons extraídos, nada)
func tocar(nome: String) -> void:
	ultimo_som = nome
	if not is_inside_tree() or not SomJogo.existe("Menu_IG", nome):
		return
	if _som == null:
		_som = SomJogo.new()
		add_child(_som)
	_som.tocar("Menu_IG", nome)


func escolhida() -> String:
	return String(opcoes[opcao]) if opcao < opcoes.size() else ""


## "mm:ss.cc" (como a tela: 01:29.98); sem tempo (não chegou, ou sem volta
## fechada) em traços (NOSSO, pedido do Matheus; no jogo offline quem não
## chegou nem entra na tabela)
static func tempo(s: float) -> String:
	if s < 0.0:
		return "--:--.--"
	var c := mini(int(s * 100.0 + 0.5), 5999 * 100 + 99)
	return "%02d:%02d.%02d" % [c / 6000, (c / 100) % 60, c % 100]


func _process(dt: float) -> void:
	if visible:
		t += dt
		if anim >= 0.0:
			anim += dt
			if anim >= T_ANIM:
				anim = -1.0
		queue_redraw()


## NDC (y pra cima) -> pixel; larga = sprite que cobre a largura toda (NOSSO:
## estica na tela larga)
func _px(r: Rect2, larga := false) -> Rect2:
	var a := _cheia if larga and _cheia.size.x > _a.size.x else _a
	var x0 := a.position.x + (r.position.x + 1.0) * 0.5 * a.size.x
	var x1 := a.position.x + (r.end.x + 1.0) * 0.5 * a.size.x
	var y0 := a.position.y + (1.0 - r.end.y) * 0.5 * a.size.y
	var y1 := a.position.y + (1.0 - r.position.y) * 0.5 * a.size.y
	return Rect2(x0, y0, x1 - x0, y1 - y0)


static func filho(pai: Rect2, r: Array) -> Rect2:
	return Rect2(pai.position.x + (float(r[0]) + 1.0) * 0.5 * pai.size.x,
		pai.position.y + (float(r[1]) + 1.0) * 0.5 * pai.size.y,
		float(r[2]) * 0.5 * pai.size.x, float(r[3]) * 0.5 * pai.size.y)


## prof = profundidade (0 = a camada da página)
func _desenha(no: Dictionary, pai: Rect2, alfa := 1.0, prof := 0) -> void:
	var nome := str(no.get("nome", ""))
	var g := _visivel(no, nome, prof)
	if g == 0 or (g < 0 and int(no.get("mVisible", 1)) != 1):
		return
	var r := filho(pai, no.get("rect", [-1, -1, 2, 2]))
	var a := alfa * float(no.get("mAlpha", 1.0))
	if _desenha_antes(no, nome, r, a, prof):
		return
	match str(no.get("tipo", "quadro")):
		"sprite", "sprite_movel":
			_sprite(no, r, a)
		"texto":
			_texto_no(no, r, a)
		"ref":
			var ref: Array = no.get("ref", [])
			if ref.size() == 2 and lay.camadas.has(ref[1]):
				_desenha(lay.camadas[ref[1]], r, a, prof + 1)
	for f in no.get("filhos", []):
		_desenha(f, r, a, prof + 1)
	_desenha_depois(no, nome, r, a, prof)


static func _no(pai: Dictionary, nome: String) -> Dictionary:
	for f in pai.get("filhos", []):
		if str(f.get("nome", "")) == nome:
			return f
	return {}


## o nó com esse nome em qualquer profundidade, com o rect já acumulado:
## [nó, rect, alfa]. Vazio se não achar
static func _fundo(pai: Dictionary, nome: String, r: Rect2, a := 1.0) -> Array:
	for f in pai.get("filhos", []):
		var rf := filho(r, f.get("rect", [-1, -1, 2, 2]))
		var af := a * float(f.get("mAlpha", 1.0))
		if str(f.get("nome", "")) == nome:
			return [f, rf, af]
		var achado := _fundo(f, nome, rf, af)
		if not achado.is_empty():
			return achado
	return []


## LAYER_SELECTOR: a faixa (ID_SELECTOR_SPRITE), a opção atual e as outras.
## O ID_SELECTOR mora dentro de um quadro (ID_LAYER_FRAME na corrida,
## ID_TRANSITION_FRAME no frontend): acha em qualquer profundidade
func _seletor(r: Rect2, a: float) -> void:
	var achado := _fundo(lay.camadas.get("LAYER_SELECTOR", {}), "ID_SELECTOR", r, a)
	if achado.is_empty():
		return
	var sel: Dictionary = achado[0]
	var rs: Rect2 = achado[1]
	a = achado[2]
	var faixa := _no(sel, "ID_SELECTOR_SPRITE")
	if not faixa.is_empty():
		_sprite(faixa, filho(rs, faixa.rect), a * float(faixa.get("mAlpha", 1.0)))
	var cur := _no(sel, "ID_CURRENT_OPT_TEXT")
	var prox := _no(sel, "ID_NEXT_OPT_TEXT")
	if cur.is_empty():
		return
	var fonte: String = FONTES[clampi(int(cur.get("mFont", 1)), 0, 2)]
	var esc := float(cur.get("mScale", 1.4))            # +0x218
	var esc_p := float(prox.get("mScale", 0.8))         # +0x214 (a das próximas)
	var just := int(cur.get("mJustify", 16))
	# cores: de descanso (mColour, vermelho) e de passagem (mEndColour, a das próximas)
	var c_resto := [_cor(cur, "mColour1", a), _cor(cur, "mColour2", a)]
	var c_passa := [_cor(cur, "mEndColour1", a), _cor(cur, "mEndColour2", a)]
	var c_prox := [_cor(prox, "mColour1", a), _cor(prox, "mColour2", a)]
	var rc := filho(rs, cur.rect)
	var x0 := rc.position.x                             # canto esquerdo do seletor (NDC)
	var s := _opcao_txt(cur, escolhida())
	_recorte = true
	if anim < 0.0:
		texto(s, fonte, rc, esc, just, c_resto[0], c_resto[1])
		_fileira(prox, rs, x0 + (_adv(s, fonte, esc) + GAP_OPCAO) / 320.0, opcao + 1, c_prox, a)
		_recorte = false
		return
	var f := clampf(anim / T_ANIM, 0.0, 1.0)
	var s_v := _opcao_txt(cur, String(opcoes[_de]))
	var gap := GAP_OPCAO / 320.0
	var wn := _adv(s, fonte, esc) / 320.0                # nova grande
	var wv := _adv(s_v, fonte, esc) / 320.0              # antiga grande
	var x_n: float
	var x_v: float
	var x_f: float
	var de_f: int
	if opcao > _de:
		# pra direita: a nova sai de onde estava na fileira, a antiga sai pela
		# esquerda (mesma velocidade, para em -largura), a fileira encosta
		x_n = lerpf(x0 + wv + gap, x0, f)
		x_v = maxf(x0 - (wv + gap) * f, x0 - wv)
		x_f = lerpf(x0 + wv + gap + _adv(s, fonte, esc_p) / 320.0 + gap, x0 + wn + gap, f)
		de_f = opcao + 1
	else:
		# pra esquerda: a nova entra pela esquerda, a antiga vai pra fileira
		x_n = lerpf(x0 - (wn + gap), x0, f)
		x_v = lerpf(x0, x0 + wn + gap, f)
		x_f = lerpf(x0 + wv + gap, x0 + wn + gap + (_adv(s_v, fonte, esc_p) + _adv(SEP_OPCOES, fonte, esc_p)) / 320.0, f)
		de_f = _de + 1
	_fileira(prox, rs, x_f, de_f, c_prox, a)
	var rn := Rect2(x_n, rc.position.y, rc.size.x, rc.size.y)
	texto(s, fonte, rn, lerpf(esc_p, esc, f), just, c_passa[0].lerp(c_resto[0], f), c_passa[1].lerp(c_resto[1], f))
	var rv := Rect2(x_v, rc.position.y, rc.size.x, rc.size.y)
	texto(s_v, fonte, rv, lerpf(esc, esc_p, f), just, c_resto[0].lerp(c_passa[0], f), c_resto[1].lerp(c_passa[1], f))
	# os 2 fantasmas: cor de descanso, alfa (a - a f) x 127 / 128 (0x2d3808)
	for g in FANTASMAS:
		var xl: float = g[0] + (g[1] - g[0]) * f
		var al: float = (g[2] - g[2] * f) * 127.0 / 128.0
		var rg := Rect2(rs.position.x + (xl + 1.0) * 0.5 * rs.size.x, rc.position.y, rc.size.x, rc.size.y)
		var k1: Color = c_resto[0]
		var k2: Color = c_resto[1]
		k1.a = al * a
		k2.a = al * a
		texto(s, fonte, rg, ESC_FANTASMA, just, k1, k2)
	_recorte = false


## a fileira das próximas (ID_NEXT_OPT_TEXT): as opções depois de "de", numa
## linha só com 3 espaços, a partir de x (NDC)
func _fileira(prox: Dictionary, rs: Rect2, x: float, de: int, cores: Array, _a: float) -> void:
	if prox.is_empty() or de >= opcoes.size():
		return
	var resto := []
	for k in range(de, opcoes.size()):
		resto.append(_opcao_txt(prox, String(opcoes[k])))
	var rp := filho(rs, prox.rect)
	rp.position.x = x
	texto(SEP_OPCOES.join(resto), FONTES[clampi(int(prox.get("mFont", 1)), 0, 2)], rp, float(prox.get("mScale", 0.8)),
		int(prox.get("mJustify", 16)), cores[0], cores[1])


func _adv(s: String, fonte: String, esc: float) -> float:
	return glifos(s, fonte, esc)[1].x


static func _cor(no: Dictionary, k: String, a: float) -> Color:
	var c: Array = no.get(k, no.get("mColour1", [1, 1, 1, 1]))
	return Color(c[0], c[1], c[2], c[3] * a)


func _opcao_txt(no: Dictionary, k: String) -> String:
	var s := _txt(k)
	return s.to_upper() if int(no.get("mFlags", 0)) & 16 else s


func _sprite(no: Dictionary, r: Rect2, a: float) -> void:
	var tn := str(no.get("TexName", "")).replace("\\", "/").get_file()
	var tx: Texture2D = tex.get(tn)
	if tx == null and tn.to_lower() != "white":
		return                              # Init\White: só a cor
	if str(no.get("tipo")) == "sprite_movel":
		r = _movel(no, r)
	var uv: Array = no.get("uv", [0, 1, 1, 0])
	var larga := float(no.rect[2]) >= 1.99 if no.has("rect") else false
	var p := _px(r, larga)
	if _medindo != null:
		sprites_medidos.append([str(no.get("BoxName", "")), p])
		return
	var cs := []
	for k in ["mColourTL", "mColourTR", "mColourBR", "mColourBL"]:
		var c: Array = no.get(k, no.get("mColour", [1, 1, 1, 1]))
		cs.append(Color(c[0], c[1], c[2], c[3] * a))
	var pts := PackedVector2Array([p.position, Vector2(p.end.x, p.position.y), p.end, Vector2(p.position.x, p.end.y)])
	var rot := deg_to_rad(float(no.get("mRotation", 0.0)))
	if rot != 0.0:
		# em volta do hotspot (-1..1 no sprite, y pra cima); no NDC o ângulo
		# é anti-horário: na tela (y pra baixo) vira -rot
		var hx := float(no.get("mHotspotX", 0.0))
		var hy := float(no.get("mHotspotY", 0.0))
		var piv := Vector2(p.position.x + (hx + 1.0) * 0.5 * p.size.x, p.end.y - (hy + 1.0) * 0.5 * p.size.y)
		for i in 4:
			pts[i] = piv + (pts[i] - piv).rotated(-rot)
	var uvs: PackedVector2Array
	if tx:
		uvs = PackedVector2Array([Vector2(uv[0], uv[3]), Vector2(uv[2], uv[3]), Vector2(uv[2], uv[1]), Vector2(uv[0], uv[1])])
	draw_polygon(pts, PackedColorArray(cs), uvs, tx)


## cDOMovingSprite: anda mVelocityX (NDC por segundo) do X do layout até o
## mEndXPos e volta pro começo (mScrollStyle 2)
func _movel(no: Dictionary, r: Rect2) -> Rect2:
	var vx := float(no.get("mVelocityX", 0.0))
	if vx == 0.0 or int(no.get("mMoving", 0)) == 0:
		return r
	var x0 := float(no.rect[0])
	var fim := float(no.get("mEndXPos", x0))
	var dist := absf(fim - x0)
	if dist <= 0.0:
		return r
	var d := fposmod(absf(vx) * t, dist) * signf(vx)
	r.position.x += d * r.size.x / maxf(float(no.rect[2]), 1e-6)
	return r


# ------------------------------------------------------------------ textos
func _texto_no(no: Dictionary, r: Rect2, a: float) -> void:
	var nome := str(no.get("nome", ""))
	var s := str(no.get("mpStringName", ""))
	if int(no.get("mStringNameInTable", 0)) == 1:
		s = _txt(s)
	s = _texto_de(no, nome, s)
	if int(no.get("mFlags", 0)) & 16:
		s = s.to_upper()
	var fonte: String = FONTES[clampi(int(no.get("mFont", 1)), 0, 2)]
	var c1: Array = no.get("mColour1", [1, 1, 1, 1])
	var c2: Array = no.get("mColour2", c1)
	texto(s, fonte, r, float(no.get("mScale", 1.0)), int(no.get("mJustify", 17)),
		Color(c1[0], c1[1], c1[2], c1[3] * a), Color(c2[0], c2[1], c2[2], c2[3] * a),
		float(no.get("mRotation", 0.0)), float(no.get("mAspect", 1.0)))


## letras de um texto: [[retângulo na referência 640 x 480, caixa na textura], ...]
## e o tamanho (largura pelos avanços, altura da linha x escala)
## traco_digito: o "-" ocupa a célula de um dígito (centrado), como o "--:--:--"
## do HUD: o tempo em traços fica da largura de um tempo
func glifos(s: String, fonte: String, esc: float, aspecto := 1.0, traco_digito := false) -> Array:
	var g: Dictionary = _fonte.get(fonte, {})
	if g.is_empty():
		return [[], Vector2.ZERO]
	var kern: Dictionary = _kern.get(fonte, {})
	var cods := []
	for ch in s:
		var k := ch.unicode_at(0)
		cods.append(k if g.has(k) else 32)
	var x := 0.0
	var alt: float = LINHA[fonte] * esc
	var out := []
	for n in cods.size():
		var c: int = cods[n]
		var prox: int = cods[n + 1] if n + 1 < cods.size() else 0
		var wg: float = g[c][1] if g.has(c) else 0.0
		var cel := wg
		if traco_digito and c == 45 and g.has(48):
			cel = g[48][1]
			prox = 48 if prox == 45 else prox          # o kerning de dígito com dígito
		if c != 32 and g.has(c):
			out.append([Rect2(x + (cel - wg) * 0.5 * esc * aspecto, 0.0, wg * esc * aspecto, alt), g[c][0]])
		x += (cel - _kern_de(kern, 48 if traco_digito and c == 45 else c, prox)) * esc * aspecto
	return [out, Vector2(x, alt)]


static func _kern_de(kern: Dictionary, c: int, prox: int) -> float:
	if kern.is_empty():
		return 0.0
	var base: float = kern.base
	if c < 0x40 or prox < 0x40 or c - 0x40 >= 192 or prox - 0x40 >= 192:
		return base
	var linha: int = kern.mapa[c - 0x40]
	if linha == 0xff or linha >= kern.tabela.size():
		return base
	return base + float(kern.tabela[linha][prox - 0x40]) * float(kern.passo)


## texto no rect (NDC): justify 0x10 centra na altura, 0x01 na largura
## (17 = os dois); sem eles, no canto de cima à esquerda. Devolve o canto de
## cima à esquerda (NDC)
func texto(s: String, fonte: String, r: Rect2, esc: float, just: int, c1: Color, c2: Color,
		rot := 0.0, aspecto := 1.0) -> Vector2:
	var gl: Array = glifos(s, fonte, esc, aspecto, s == tempo(-1.0))
	var tam: Vector2 = gl[1]
	# tamanho na referência 640 x 480 -> NDC
	var w_ndc := tam.x / 320.0
	var h_ndc := tam.y / 240.0
	var topo := Vector2(r.position.x, r.end.y)
	if just & 16:
		topo.y = r.get_center().y + h_ndc * 0.5
	if just & 1:
		topo.x = r.get_center().x - w_ndc * 0.5
	_letras(gl[0], fonte, topo, c1, c2, rot, s)
	return topo


## desenha as letras a partir do canto de cima à esquerda (NDC), girando rot
## (rad, anti-horário no NDC) em volta dele
func _letras(ls: Array, fonte: String, topo: Vector2, c1: Color, c2: Color, rot := 0.0, s := "") -> void:
	var o := _px(Rect2(topo, Vector2.ZERO)).position
	var kx := _a.size.x / 640.0
	var ky := _a.size.y / 480.0
	if _medindo != null:
		var rs := []
		for l in ls:
			var q: Rect2 = l[0]
			rs.append(Rect2(o.x + q.position.x * kx, o.y, q.size.x * kx, q.size.y * ky))
		_medindo.append({"txt": s, "letras": rs, "rot": rot})
		return
	var tx: Texture2D = tex.get(fonte)
	if tx == null:
		return
	var ts := tx.get_size()
	for l in ls:
		var q: Rect2 = l[0]
		var src: Rect2 = l[1]
		if _recorte and rot == 0.0:
			# corta no 4:3 (o PS2 não tem tela fora dele; os textos do seletor
			# entram e saem por ali)
			var x_a := o.x + q.position.x * kx
			var x_b := o.x + q.end.x * kx
			var lim_a := maxf(x_a, _a.position.x)
			var lim_b := minf(x_b, _a.end.x)
			if lim_b <= lim_a:
				continue
			if lim_a > x_a or lim_b < x_b:
				var u0 := src.position.x + (lim_a - x_a) / (x_b - x_a) * src.size.x
				var u1 := src.position.x + (lim_b - x_a) / (x_b - x_a) * src.size.x
				q = Rect2((lim_a - o.x) / kx, q.position.y, (lim_b - lim_a) / kx, q.size.y)
				src = Rect2(u0, src.position.y, u1 - u0, src.size.y)
		var pts := PackedVector2Array([Vector2(q.position.x * kx, 0), Vector2(q.end.x * kx, 0),
			Vector2(q.end.x * kx, q.size.y * ky), Vector2(q.position.x * kx, q.size.y * ky)])
		for i in 4:
			pts[i] = o + pts[i].rotated(-rot)
		var uvs := PackedVector2Array([src.position / ts, Vector2(src.end.x, src.position.y) / ts, src.end / ts,
			Vector2(src.position.x, src.end.y) / ts])
		draw_polygon(pts, PackedColorArray([c1, c1, c2, c2]), uvs, tx)


