extends SceneTree
## Print do front-end (menu/frontend.gd). Uso:
##   godot --path . --resolution 960x540 -s res://tests/print/print_frontend.gd -- saida.png [ações] [t]
## ações = lista separada por vírgula (ok, voltar, esq, dir, cima, baixo) a
## partir do Press Start: "ok" = menu principal, "ok,ok" = Single Player,
## "ok,ok,ok" = Single Events, "ok,ok,ok,ok" = pré-corrida. t = segundos de tela.
## BOTOES=ps / xbox / pc fixa os ícones (sem: pelo aparelho, teclado sem controle).
var f
var q := 0


func _initialize() -> void:
	load("res://menu/botoes.gd").FIXO = OS.get_environment("BOTOES")
	f = load("res://menu/frontend.gd").new()
	root.add_child(f)


func _process(_d: float) -> bool:
	q += 1
	if q == 2:
		var a := OS.get_cmdline_user_args()
		if a.size() > 1 and a[1] != "":
			for ac in a[1].split(","):
				f.acao(ac)
				f.anim = -1.0
		if a.size() > 2:
			f.t = float(a[2])
	if q == 5:
		var a := OS.get_cmdline_user_args()
		root.get_viewport().get_texture().get_image().save_png(a[0] if a.size() > 0 else "frontend.png")
		quit()
		return true
	return false
