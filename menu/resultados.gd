extends "res://menu/fex_tela.gd"
## Telas do menu da corrida, desenhadas pelas camadas do jogo
## (data/fex_resultados.json, tools/fex_jogo.py), uma por vez (pagina):
##   - "resultados": tela de resultados (cSRResultsPage, tipo de evento 0):
##     LAYER_RESULTS do PostRace.fex;
##   - "pausa": menu de pausa (LAYER_PAUSE_MENU do NewPause.fex; opções do
##     0x462190, barra Select / Back do 0x457b00);
##   - "de_novo": Race again (LAYER_FINISHED_RACE do PostRace.fex, 0x4cd270:
##     Restart / Exit), depois do Continue dos resultados.
## Em todas: o título LAYER_FAKE_HISTORY (Common.fex, que traz o fundo
## LAYER_PAUSE_BACKGROUND do NewPause.fex) no ID_FAKE_HISTORY_FRAME, a
## fileira de opções LAYER_SELECTOR no ID_SELECTOR_FRAME e a barra
## LAYER_IG_BUTTON_BAR. Records e Race Finished (cRecordsPage,
## cRaceFinishedPage) ainda não portadas.
##
## O desenho (quadro, sprite, texto, seletor) e a conta de cada um estão no
## menu/fex_tela.gd, que as telas de fora da corrida (menu/frontend.gd) também
## usam; aqui ficam só as regras destas telas.
## Preenchido pelo código do jogo (RAM): uma linha por corredor (posição,
## nome, tempo total e melhor volta "mm:ss.cc", Stunt Score), a do jogador
## com o Player_N_Highlight; o título "Race Results"; a barra com o botão
## START (new_buttons_4bit_en_GB start_button) e "Continue".
## NOSSO: os sprites que cobrem a largura toda esticam na tela larga (o
## resto fica no 4:3 do meio); Enter / A = Continue volta pro treino livre.

const ARQ := "res://data/fex_resultados.json"
const NOME_JOGADOR := "PLAYER"    # o nome do perfil (NOSSO: ainda sem perfil)
# barra de baixo (RAM do placar_final.p2s): o botão START no
# ID_BUTTON_BAR_FRAME ([0.59446, -2.8, 0.16552, 5.6] nele) e o texto do lado
# (canto de cima à esquerda, escala 0.8)
const CONTINUE_POS := Vector2(0.6887, -0.7417)
const CONTINUE_ESC := 0.8
# botão da barra: o ícone (new_buttons_4bit_en_GB) acaba onde o texto começa,
# do tamanho do START_RECT (0.15 x 0.2333 NDC, embaixo em -0.9083)
const BOTAO_W := 0.15
const BOTAO_Y := -0.908333
const BOTAO_H := 0.233333
# por página: [caixa do ícone, texto, x do texto (RAM)]
const BARRA := {
	"resultados": [["start_button", "CONTINUE", 0.6887]],
	"pausa": [["cross_button", "SELECT", 0.3787], ["triangle_button", "BACK", 0.7762]],
	"confirma": [["cross_button", "SELECT", 0.3787], ["triangle_button", "BACK", 0.7762]],
	"de_novo": [["cross_button", "CONTINUE", 0.6887]],
}
const CAMADA := {"resultados": "LAYER_RESULTS", "pausa": "LAYER_PAUSE_MENU", "de_novo": "LAYER_FINISHED_RACE",
	"confirma": "LAYER_CONFIRM"}
const TITULO := {"resultados": "RACE_RESULTS", "pausa": "PAUSE_MENU", "de_novo": "Race_again"}
# quadros que o código do jogo esconde nessas telas (erro de disco; na Race
# again do Rallycross: próxima pista, pneus e piso)
const ESCONDIDOS := ["ID_DISK_ERROR_MSG_FRAME", "ID_NEXT_TRACK", "ID_NEW_TIREBEHAVIOUR", "ID_NEW_WEATHERANDSURFACE"]

var linhas: Array = []            # [{pos, nome, total, melhor, score, jogador}]
# confirmação da pausa (LAYER_CONFIRM; 0x4add68 -> 0x4b0308): o título e a
# pergunta da opção, YES / NO (começa no NO, vídeo do Matheus)
var confirma := {"op": "", "titulo": "", "pergunta": "", "sim": false}


func montar() -> bool:
	pagina = "resultados"
	return montar_fex(ARQ)


# ------------------------------------------------------------------ ganchos
func _camada_atual() -> Dictionary:
	return lay.camadas.get(CAMADA.get(pagina, "LAYER_RESULTS"), {})


func _visivel(no: Dictionary, nome: String, prof: int) -> int:
	if nome.ends_with("_Highlight"):
		return 1 if _linha(nome) != null and _linha(nome).jogador else 0   # a linha do jogador
	if nome in ["ID_SCROLL_UP", "ID_SCROLL_DOWN"]:
		return 1 if linhas.size() > 8 else 0                               # só com mais de 8
	if nome == "ID_FAKE_HISTORY_FRAME":
		return 1
	if nome.begins_with("ID_PLAYER_"):
		return 1 if int(nome.trim_prefix("ID_PLAYER_")) <= linhas.size() else 0
	if nome in ESCONDIDOS:
		return 0
	if prof == 1 and pagina == "confirma" and nome in ["REF_LAYER_PAUSE_BACKGROUND", "REF_LAYER_FAKE_HISTORY"]:
		# a LAYER_CONFIRM traz os 2 visíveis E o ID_FAKE_HISTORY_FRAME: só
		# um fundo (o do título, como nas outras telas; dentro dele o
		# REF_LAYER_PAUSE_BACKGROUND fica, é o fundo de todas)
		return 0
	if no.is_empty():
		return 0
	return -1


func _desenha_antes(_no_: Dictionary, nome: String, _r: Rect2, a: float, _prof: int) -> bool:
	if pagina == "confirma" and nome == "ID_SELECTOR_SPRITE":
		# NOSSO (o Matheus): a faixa da confirmação é outro sprite, 2.7 px
		# (640) à esquerda e 0.8 px mais alta que a da pausa; no jogo ela
		# pula igual (vídeo: 7 px em 1080p), aqui fica no lugar da da pausa
		var fp := _faixa_pausa()
		if not fp.is_empty():
			_sprite(fp[0], fp[1], a)
			return true
	return false


func _desenha_depois(_no_: Dictionary, nome: String, r: Rect2, a: float, prof: int) -> void:
	if nome == "ID_FAKE_HISTORY_FRAME" and lay.camadas.has("LAYER_FAKE_HISTORY"):
		_desenha(lay.camadas.LAYER_FAKE_HISTORY, r, a, prof + 1)
	elif nome == "ID_SELECTOR_FRAME" and not opcoes.is_empty():
		_seletor(r, a)
	elif nome == "ID_BUTTON_BAR_FRAME":
		_barra(r, a)


func _texto_de(_no_: Dictionary, nome: String, s: String) -> String:
	var ln = _linha(nome)
	if ln != null:
		if nome.ends_with("_Position"):
			return str(ln.pos)
		if nome.ends_with("_Name"):
			return ln.nome
		if nome.ends_with("_Total_Time"):
			return tempo(ln.total)
		if nome.ends_with("_Best_Lap"):
			return tempo(ln.melhor)
		if nome.ends_with("_Stunt_Score"):
			return str(ln.score)
	elif nome.begins_with("ID_FAKEHIST_TITLE_STRING"):
		return _txt(String(confirma.titulo) if pagina == "confirma" else TITULO.get(pagina, "RACE_RESULTS"))
	elif nome == "ID_YES_NO":
		return _txt("YES" if confirma.sim else "NO")
	elif nome == "ID_PROMPT_STRING":
		return _txt(String(confirma.pergunta))
	return s


# ------------------------------------------------------------------ dados
# ------------------------------------------------------------------ dados
## monta as linhas a partir da classificação (pista/ia.gd classificacao()):
## [{nome, fim, jogador, score, melhor}]
func mostrar(cl: Array) -> void:
	pagina = "resultados"
	opcoes = []
	linhas_de(cl)
	t = 0.0
	visible = true
	queue_redraw()


## tela com seletor (pausa, de_novo): opções = chaves de texto
func abrir_menu(pag: String, ops: Array) -> void:
	pagina = pag
	opcoes = ops.duplicate()
	opcao = 0
	anim = -1.0
	t = 0.0
	visible = true
	tocar(SOM_ATIVA)
	queue_redraw()


## "ARE YOU SURE?" de uma opção da pausa (Restart: RESTART / SURE_RESTART,
## Quit: QUIT / SURE_QUIT, pelos números de texto do 0x4add68)
func abrir_confirma(op: String, titulo: String, pergunta: String) -> void:
	confirma = {"op": op, "titulo": titulo, "pergunta": pergunta, "sim": false}
	pagina = "confirma"
	anim = -1.0
	queue_redraw()


## NO / Back na confirmação: volta pra pausa na mesma opção (a página ativa
## de novo: IG_scrollVert, vídeo)
func voltar_pausa() -> void:
	pagina = "pausa"
	anim = -1.0
	tocar(SOM_ATIVA)
	queue_redraw()


## setas / X (ok) / B, triângulo ou Esc (voltar); Start na pausa volta pro jogo
func _unhandled_input(ev: InputEvent) -> void:
	if not visible or opcoes.is_empty():
		return
	var acao := ""
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.physical_keycode:
			KEY_LEFT:
				acao = "esq"
			KEY_RIGHT:
				acao = "dir"
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				acao = "ok"
			KEY_ESCAPE, KEY_BACKSPACE:
				acao = "voltar"
	elif ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_DPAD_LEFT:
				acao = "esq"
			JOY_BUTTON_DPAD_RIGHT:
				acao = "dir"
			JOY_BUTTON_A:
				acao = "ok"
			JOY_BUTTON_B, JOY_BUTTON_Y, JOY_BUTTON_START:
				acao = "voltar"             # B (o Matheus) e Y (a posição do Triângulo)
	elif ev is InputEventJoypadMotion and ev.axis == JOY_AXIS_LEFT_X:
		var lado := 0 if absf(ev.axis_value) < 0.5 else int(signf(ev.axis_value))
		if lado != _eixo and lado != 0:
			acao = "esq" if lado < 0 else "dir"
		_eixo = lado
	if acao == "":
		return
	get_viewport().set_input_as_handled()
	if pagina == "confirma":
		if acao == "esq" or acao == "dir":
			confirma.sim = not confirma.sim       # o YES / NO (evento 1: IG_scrollHoriz)
			tocar(SOM_TROCA)
			queue_redraw()
		elif dono:
			dono.menu_acao(pagina, acao, String(confirma.op))
		return
	if acao == "esq":
		mover(-1)
	elif acao == "dir":
		mover(1)
	elif dono:
		dono.menu_acao(pagina, acao, escolhida())


var _eixo := 0


## troca as linhas sem recomeçar a tela (os quadriculados seguem andando)
func linhas_de(cl: Array) -> void:
	linhas.clear()
	for i in cl.size():
		var e: Dictionary = cl[i]
		linhas.append({"pos": i + 1, "nome": NOME_JOGADOR if e.get("jogador", false) else String(e.nome),
			"total": float(e.get("fim", -1.0)), "melhor": float(e.get("melhor", -1.0)),
			"score": int(e.get("score", 0)), "jogador": bool(e.get("jogador", false))})
	queue_redraw()


func esconder() -> void:
	visible = false


## a faixa do seletor da pausa: [nó, rect em NDC] (LAYER_SELECTOR no
## ID_SELECTOR_FRAME, que cobre a tela)
func _faixa_pausa() -> Array:
	var lf := _no(lay.camadas.get("LAYER_SELECTOR", {}), "ID_LAYER_FRAME")
	var sel := _no(lf, "ID_SELECTOR")
	var faixa := _no(sel, "ID_SELECTOR_SPRITE")
	if faixa.is_empty():
		return []
	var rs := filho(filho(Rect2(-1, -1, 2, 2), lf.get("rect", [-1, -1, 2, 2])), sel.get("rect", [-1, -1, 2, 2]))
	return [faixa, filho(rs, faixa.rect)]


func _linha(nome: String):
	var p := nome.split("_")
	if p.size() < 2 or not p[1].is_valid_int():
		return null
	var k := int(p[1]) - 1
	return linhas[k] if k >= 0 and k < linhas.size() else null


# ------------------------------------------------------------------ barra
## barra de baixo (o código do jogo põe os botões no ID_BUTTON_BAR_FRAME):
## ícone + texto por página (RAM: START + Continue nos resultados, X Select +
## triângulo Back na pausa, X Continue na Race again)
func _barra(_r: Rect2, a: float) -> void:
	var tn := "new_buttons_4bit_en_GB"
	var tx: Texture2D = tex.get(tn)
	for item in BARRA.get(pagina, []):
		var x0: float = item[2]
		# Xbox e PC: ícone NOSSO no lugar do do PS2 (menu/botoes.gd)
		if _medindo == null and Botoes.desenhar(self, item[0], _px(Rect2(x0 - BOTAO_W, BOTAO_Y, BOTAO_W, BOTAO_H)), a,
				tx, info.texturas.get(tn, {}).get("caixas", {}), {
					"FONT_SMALL": [tex.get("FONT_SMALL"), _fonte.get("FONT_SMALL", {})],
					"FONT_MEDIUM": [tex.get("FONT_MEDIUM"), _fonte.get("FONT_MEDIUM", {})]}):
			pass
		elif tx and _medindo == null:
			var b: Array = info.texturas[tn].caixas.get(item[0], [0, 0, 1, 1])
			var p := _px(Rect2(x0 - BOTAO_W, BOTAO_Y, BOTAO_W, BOTAO_H))
			var ts := tx.get_size()
			draw_texture_rect_region(tx, p, Rect2(b[0] * ts.x, b[1] * ts.y, (b[2] - b[0]) * ts.x, (b[3] - b[1]) * ts.y),
				Color(1, 1, 1, a))
		var s := _txt(item[1])
		var gl: Array = glifos(s, "FONT_MEDIUM", CONTINUE_ESC)
		_letras(gl[0], "FONT_MEDIUM", Vector2(x0, CONTINUE_POS.y), Color(1, 1, 1, a), Color(1, 1, 1, a), 0.0, s)
