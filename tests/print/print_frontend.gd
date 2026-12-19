extends SceneTree
## Print do front-end (menu/frontend.gd). Uso:
##   godot --path . --resolution 960x540 -s res://tests/print/print_frontend.gd -- saida.png [ações] [t]
## ações = lista separada por vírgula (ok, voltar, esq, dir, cima, baixo) a
## partir do Press Start: "ok" = menu principal, "ok,ok" = Single Player,
## "ok,ok,ok" = Single Events, "ok,ok,ok,ok" = pré-corrida. t = segundos de tela.
## BOTOES=ps / xbox / pc fixa os ícones (sem: pelo aparelho, teclado sem controle).
## ESPERA=s espera esse tempo antes do print (o veículo da pré-corrida assenta
## em ~1.2 s e aparece em 0.33 s; a foto da pista aparece em 0.25 s).
## GIRO=-1..1 segura o analógico direito (gira o veículo / pneu).
## Ação "classe=Buggy" (ou Truck, ATV, Bike) troca a classe escolhida na hora
## (a garagem mostra o 1º veículo dela; a GARAGE acerta a classe pela pista, então
## vem depois dela).
var f
var q := 0
var t0 := 0


func _initialize() -> void:
	load("res://menu/botoes.gd").FIXO = OS.get_environment("BOTOES")
	f = load("res://menu/frontend.gd").new()
	root.add_child(f)


func _process(_d: float) -> bool:
	q += 1
	var a := OS.get_cmdline_user_args()
	if q == 2:
		if a.size() > 1 and a[1] != "":
			for ac in a[1].split(","):
				if ac.begins_with("classe="):
					f.escolha.classe = ac.get_slice("=", 1)
					continue
				f.acao(ac)
				f.anim = -1.0
		if OS.has_environment("GIRO"):
			f._giro_eixo = float(OS.get_environment("GIRO"))
		t0 = Time.get_ticks_msec()
	var espera := float(OS.get_environment("ESPERA")) if OS.has_environment("ESPERA") else 0.0
	if q >= 5 and Time.get_ticks_msec() - t0 >= espera * 1000.0:
		if a.size() > 2:
			f.t = float(a[2])
		f.queue_redraw()
		if q < 1000000 and not f.has_meta("pronto"):
			f.set_meta("pronto", true)
			return false
		root.get_viewport().get_texture().get_image().save_png(a[0] if a.size() > 0 else "frontend.png")
		if OS.has_environment("VITRINE_PNG") and f.vitrine:      # o render 3D sozinho (depuração)
			f.vitrine.get_texture().get_image().save_png(OS.get_environment("VITRINE_PNG"))
			print("vitrine: size %s alfa %.2f assenta %.2f modo %s" % [f.vitrine.size, f.vitrine.alfa, f.vitrine._assenta, f.vitrine.modo])
		quit()
		return true
	return false
