extends SceneTree
## Front-end (menu/frontend.gd) x a RAM dos save states do menu do Matheus
## (atv4-dados/savestates/menu, PAL em português; tests/ref/ref_menu_*.json
## pelo re/resultados_ram.py): cada texto da tela (título e histórico,
## opção atual, linhas e valores da Single Events, quadro da pista, botões,
## dica) com o canto de cima à esquerda a menos de 1.2 px (640 x 480).
## Ficam de fora: a sombra do título (anda), os recordes do perfil (o nosso
## ainda não tem), "Setting N" e textos de outras telas que sobraram na RAM.
## A dica corre numa linha inclinada: ela é medida parada no x da RAM.
## Ícones = os do PS2 (Botoes.FIXO "ps"; a tecla larga do teclado empurra
## os botões de antes pra esquerda).
## Uso: godot --headless --path . -s res://tests/teste_frontend_ram.gd

const FE := preload("res://menu/frontend.gd")
const Botoes := preload("res://menu/botoes.gd")
const LIMITE := 1.2
const CASOS := [["02_main_single", ["ok"]], ["04_single_events", ["ok", "ok"]],
	["06_se_modo", ["ok", "ok", "ok"]], ["07_se_pista", ["ok", "ok", "ok", "baixo"]],
	["09_se_veiculo", ["ok", "ok", "ok", "baixo", "baixo"]],
	["10_se_voltas", ["ok", "ok", "ok", "baixo", "baixo", "baixo"]],
	["10b_se_rallycross", ["ok", "ok", "ok", "cima", "dir"]]]
const FORA := ["A CARREGAR PERFIL", "8,5", "00:41.65", "2000", "14730"]

var f
var feito := false
var falhas := 0


func _initialize() -> void:
	FE.escolha = {"evento": "SUPERCROSS", "pista": "cl01", "classe": "ATV", "voltas": 3, "veh": {}}
	Botoes.FIXO = "ps"
	f = FE.new()
	root.add_child(f)


func _process(_d: float) -> bool:
	if feito:
		return true
	feito = true
	if f.lay.is_empty() or not FE.pistas().has("cl01") or not FE.pistas().has("rx01"):
		print("teste_frontend_ram: FALHA (sem assets/ui ou sem o terreno do rx01 / cl01: rode tools/fex_jogo.py)")
		quit()
		return true
	f.lingua = "pt"
	var pior := 0.0
	var n := 0
	for caso in CASOS:
		var arq := "res://tests/ref/ref_menu_%s.json" % caso[0]
		var ram = JSON.parse_string(FileAccess.get_file_as_string(arq))
		FE.escolha = {"evento": "SUPERCROSS", "pista": "cl01", "classe": "ATV", "voltas": 3, "veh": {}}
		f.ir("start", false)
		f.titulos = []
		for a in caso[1]:
			f.anim = -1.0
			f.acao(a)
			f.anim = -1.0
		# a dica parada no x da RAM (ela anda VEL_DICA por segundo da direita)
		f.t = 0.0
		for t in ram.textos:
			if String(t.txt).strip_edges().to_upper().begins_with("BEM-VINDO"):
				f.t = (1.0 - float(t.pos[0])) / FE.VEL_DICA
		var nossos: Array = f.medir()
		for t in ram.textos:
			var k := String(t.txt).strip_edges().to_upper()
			if k.length() < 2 or k.begins_with("SETTING") or k in FORA:
				continue
			if float(t.cor[0]) > 0.3 and float(t.cor[0]) < 0.33 and float(t.cor[1]) == 0.0:
				continue                              # a sombra do título (0.3176, 0, 0) anda
			var rx := (float(t.pos[0]) + 1.0) * 320.0
			var ry := (1.0 - float(t.pos[1])) * 240.0
			var melhor = null
			for m in nossos:
				if String(m.txt).strip_edges().to_upper() == k:
					var o: Vector2 = m.o
					if melhor == null or absf(o.x - rx) + absf(o.y - ry) < absf(melhor.x - rx) + absf(melhor.y - ry):
						melhor = o
			if melhor == null:
				falhas += 1
				print("FALHA %s: sem o texto \"%s\"" % [caso[0], k])
				continue
			var d := maxf(absf(melhor.x - rx), absf(melhor.y - ry))
			pior = maxf(pior, d)
			n += 1
			if d > LIMITE:
				falhas += 1
				print("FALHA %s: \"%s\" ram (%.1f, %.1f) nosso (%.1f, %.1f)" % [caso[0], k, rx, ry, melhor.x, melhor.y])
	print("textos conferidos: %d, pior %.2f px" % [n, pior])
	print("teste_frontend_ram: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
	quit()
	return true
