extends SceneTree
## Print das telas do menu de fora da corrida (menu/frontend.gd). Uso:
##   godot --path . --resolution 640x480 -s res://tests/print_menu.gd -- saida.png [tela] [opção] [língua]
## tela = principal (padrão), garagem, veiculo, piloto ou trocar; opção = em
## qual opção parar (número); língua = en (padrão) ou pt.
## BOTOES=ps / xbox / pc escolhe os ícones da barra (menu/botoes.gd).

var f
var q := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	f = load("res://menu/frontend.gd").new()
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(f)
	if OS.get_environment("BOTOES") != "":
		preload("res://menu/botoes.gd").FIXO = OS.get_environment("BOTOES")
	if not f.montar():
		print("print_menu: sem assets/ui (rode tools/fex_jogo.py)")
		quit(1)
		return
	if a.size() > 3:
		f.lingua = a[3]
	var tela: String = a[1] if a.size() > 1 else "principal"
	var caminho := {"principal": [], "garagem": ["principal"], "veiculo": ["principal", "garagem"],
		"piloto": ["principal", "garagem"], "trocar": ["principal", "garagem", "veiculo"]}
	f.abrir(tela, caminho.get(tela, []))
	if a.size() > 2:
		f.opcao = clampi(int(a[2]), 0, f.opcoes.size() - 1)
		f._3d()
	f.queue_redraw()


func _process(_d: float) -> bool:
	q += 1
	if q == 20:            # dá tempo do carro carregar e do 3D desenhar
		var a := OS.get_cmdline_user_args()
		root.get_viewport().get_texture().get_image().save_png(a[0] if a.size() > 0 else "menu.png")
		quit()
		return true
	return false
