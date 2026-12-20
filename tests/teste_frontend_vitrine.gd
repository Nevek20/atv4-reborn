extends SceneTree
## Pré-corrida e Single Events: o render 3D (menu/vitrine.gd) e a foto da pista
## no fundo (frontend.gd _foto_passo), contra o exe e a RAM dos save states.
##  1) foto da pista: a rolagem vai e volta entre 0 e 2 (0x2e38b8, +0x11c = 1)
##     a até 0.05/s; o estado da RAM do 07 (s 1.8712 voltando, vel 0.05) anda
##     0.001 por quadro; as metades centradas em -s e 2 - s (RAM: 0.128);
##     entrando na Single Events a foto do nível aparece a 4/s; trocando de
##     evento some, troca e aparece; fora da Single Events / pré-corrida some;
##  2) GARAGE.xml: a cena PRE_RACE de cada classe com os keyframes Intro e
##     Default, AllowManualX; a tabela Vehicles (HeightAboveGround);
##  3) câmera: Intro -> Default em 1 s pelo seno, posição (R sen(pi P), H,
##     R cos(pi P)) espelhada, giro manual (0x3dad70: acelera, prende em 0.3,
##     solta a 0.5/s, 0.05 por quadro, dá a volta em +-1);
##  4) a pré-corrida: veículo na linha VEHICLE (o carro monta sem piloto, som
##     e efeitos, assenta e congela), pneu na TIRES (3D dos 2 lados sem o aro;
##     no modo fiel a foto do jogo);
##  5) tela larga (melhoria tela_larga, NOSSA) num 1280 x 720: a imagem de
##     tela inteira cobre a largura sem esticar, a caixa que encosta na borda
##     do 4:3 vai até a borda da tela, a do meio fica, o corte dos textos é a
##     tela toda; no modo fiel tudo no 4:3 (faixas pretas).
##  6) trocar de veículo (NOSSO): o pedido monta no quadro SEGUINTE (a tela
##     de carregamento aparece antes), o carro vira silhueta preta enquanto
##     assenta (como o jogo, 0x3d8188 bit 4) e volta ao normal; ir e voltar
##     num veículo já montado vem do cache, sem remontar;
##  7) piloto da garagem (0x3de5c0 / 0x3dedc0): a cena RIDER monta o piloto
##     em pé (os pés no chão), IDLE_LOOP em volta e o IDLE_CHECK_GLOVES na 5ª
##     volta; na cena GARAGE em RiderPos girado 2 pi RiderRot (0x3de228).
## Uso: godot --headless --path . -s res://tests/teste_frontend_vitrine.gd

const FE := preload("res://menu/frontend.gd")
const Vitrine := preload("res://menu/vitrine.gd")
const Melhorias := preload("res://melhorias.gd")

var f
var q := 0
var fase := 0
var t_fase := 0.0
var falhas := 0
var t_freeze := -1.0              # desde quando o carro da vitrine está congelado


func _initialize() -> void:
	FE.escolha = {"evento": "SUPERCROSS", "pista": "cl01", "classe": "ATV", "voltas": 3, "veh": {}}
	f = FE.new()
	root.add_child(f)


func confere(ok: bool, msg: String) -> void:
	if not ok:
		falhas += 1
		print("FALHA: " + msg)


func _rolagem() -> void:
	# do repouso: vai até a ponta 2 e volta pra 0, sem passar, a até 0.05
	var fo := {"s": 0.0, "vel": 0.0, "volta": false}
	var s_max := 0.0
	var vmax := 0.0
	var virou_em := -1.0
	var voltou_em := -1.0
	for i in 5000:                          # 100 s em quadros de 0.02
		var antes: bool = fo.volta
		FE.foto_rola(fo, 0.02)
		s_max = maxf(s_max, fo.s)
		vmax = maxf(vmax, fo.vel)
		confere(fo.s >= -0.01 and fo.s <= 2.01, "rolagem fora de 0..2: %.3f" % fo.s)
		if not antes and fo.volta and virou_em < 0.0:
			virou_em = (i + 1) * 0.02
		if antes and not fo.volta and voltou_em < 0.0:
			voltou_em = (i + 1) * 0.02
	print("rolagem: até %.3f, vel máx %.3f, vira em %.1f s e volta em %.1f s" % [s_max, vmax, virou_em, voltou_em])
	confere(absf(vmax - 0.05) < 1e-6, "velocidade máxima %.4f (mScrollSpeed 0.05)" % vmax)
	# vira freando a 0.05 da ponta (1.95 / 0.05): a ida leva ~39 s e a volta, ~38
	confere(s_max > 1.95 and s_max < 1.96 and virou_em > 38.5 and virou_em < 39.5,
		"vira em 1.95 depois de ~39 s: %.3f em %.1f s" % [s_max, virou_em])
	confere(voltou_em > 76.5 and voltou_em < 78.0, "ida e volta ~77 s: %.1f" % voltou_em)
	# o estado da RAM do save state 07 (CL_01): s 1.8712 voltando a 0.05
	var r := {"s": 1.8712, "vel": 0.05, "volta": true}
	FE.foto_rola(r, 0.02)
	confere(absf(r.s - 1.8702) < 1e-6 and r.volta, "um quadro da RAM do 07: s %.4f" % r.s)
	var c := FE.foto_centros(1.8721)
	confere(absf(c[1] - 0.1279) < 1e-6, "metade B centrada em 2 - s (RAM 0.1279): %.4f" % c[1])


func _garage() -> void:
	var cs := Vitrine.cenas()
	for cl in ["ATV", "Bike", "Buggy", "Truck"]:
		var c: Dictionary = cs.get("PRE_RACE/" + cl, {})
		confere(not c.is_empty(), "sem a cena PRE_RACE/" + cl)
		if c.is_empty():
			continue
		confere(c.kf.has("Intro") and c.kf.has("Default"), cl + ": sem Intro / Default")
		confere(bool(c.kf.Default.mx) and not bool(c.kf.Default.my), cl + ": Default gira só na horizontal")
		confere(absf(float(c.tempo) - 1.0) < 1e-6, cl + ": TransitionTime 1")
	var atv: Dictionary = cs.get("PRE_RACE/ATV", {})
	if not atv.is_empty():
		var d: Dictionary = atv.kf.Default
		confere(absf(d.h - 1.32) < 1e-4 and absf(d.ly - 0.5) < 1e-4 and absf(d.r - 3.594) < 1e-4
			and absf(d.p + 0.197) < 1e-3, "ATV Default (1.32, 0.5, 3.594, -0.197): %s" % d)
		confere(absf(float(atv.RenderPosX) - 0.494) < 1e-3 and absf(float(atv.RenderScaleX) - 0.6078) < 1e-3,
			"ATV RenderPos / RenderScale")
	confere(absf(float(Vitrine._veiculos.get("BUGGY_01", {}).get("HeightAboveGround", 0.0)) - 0.2328) < 1e-3,
		"Buggy_01 HeightAboveGround 0.2328")


func _camera() -> void:
	var v := Vitrine.new()
	root.add_child(v)
	v.cena = Vitrine.cenas()["PRE_RACE/ATV"]
	v._comecar_camera()
	confere(absf(v._cam.p - v.cena.kf.Intro.p) < 1e-6, "começa no Intro")
	# meio da transição: k = sen(0.5 pi/2)
	v._camera_passo(0.5)
	var k := sin(0.5 * PI * 0.5)
	var p_meio: float = v.cena.kf.Intro.p + (v.cena.kf.Default.p - v.cena.kf.Intro.p) * k
	v._camera_passo(0.0)
	confere(absf(v._cam.p - p_meio) < 1e-5, "transição pelo seno: %.4f x %.4f" % [v._cam.p, p_meio])
	v._camera_passo(0.6)
	confere(absf(v._cam.p - v.cena.kf.Default.p) < 1e-6, "acaba no Default")
	# posição: (R sen(pi P), H, R cos(pi P)) com x espelhado
	v._posicionar()
	var pp: float = v.cena.kf.Default.p * PI
	var r: float = v.cena.kf.Default.r
	var esperado := Vector3(-r * sin(pp), v.cena.kf.Default.h, r * cos(pp))
	confere(v.cam.position.distance_to(esperado) < 1e-4, "câmera em %s (esperado %s)" % [v.cam.position, esperado])
	# o olhar da RAM do save state 07 (ATV no meio da transição): pos
	# (-1.2998, 1.32, 3.3507) e a frente (0.3602, -0.0887, -0.9286) no frame
	# do jogo (o 0x3dab10 olha pra (0, 2 LookY, 0) sem o LookX)
	v._cam = {"h": 1.32, "lx": 0.0, "ly": 0.5, "r": 3.594, "p": -0.1178}
	v._resta = 0.0
	v._posicionar()
	var fr := -v.cam.global_transform.basis.z
	var fr_jogo := Vector3(-fr.x, fr.y, fr.z)
	confere(fr_jogo.distance_to(Vector3(0.3602, -0.0887, -0.9286)) < 2e-3 \
		and Vector3(-v.cam.position.x, v.cam.position.y, v.cam.position.z).distance_to(Vector3(-1.2998, 1.32, 3.3507)) < 2e-3,
		"olhar da RAM do 07: frente %s (RAM (0.3602, -0.0887, -0.9286))" % fr_jogo)
	# zoom 1 com a meia-largura 0.5 fixa (0x2e0c40 / 0x64eec8): 53.13° na horizontal
	confere(v.cam.keep_aspect == Camera3D.KEEP_WIDTH and absf(v.cam.fov - rad_to_deg(2.0 * atan(0.5))) < 1e-3,
		"FOV horizontal 53.13: %.2f" % v.cam.fov)
	var rr: Array = v.retangulo()
	confere(absf(rr[0] + 0.1138) < 1e-3 and absf(rr[1] + 0.9406) < 1e-3 and absf(rr[2] - 1.2156) < 1e-3
		and absf(rr[3] - 2.0) < 1e-6, "retângulo do render = RAM do 07 [-0.114, -0.941, 1.216, 2.0]: %s" % [rr])
	# giro manual: 1 s pra direita e solta
	var p0: float = v._cam.p
	v.giro = 1.0
	for i in 50:
		v.giro_quadro(0.02)
	confere(absf(v.vel_giro - 0.3) < 1e-6, "velocidade do giro presa em 0.3: %.3f" % v.vel_giro)
	var andou: float = v._cam.p - p0
	v.giro = 0.0
	var quadros := 0
	while v.vel_giro > 0.0 and quadros < 100:
		v.giro_quadro(0.02)
		quadros += 1
	print("giro: 1 s andou %.3f (meia-volta = 1), solta em %d quadros" % [andou, quadros])
	confere(andou > 0.6 and andou < 0.7, "1 s de giro ~0.645: %.3f" % andou)
	confere(quadros == 30, "solta a 0.5/s: 0.3 em 30 quadros (%d)" % quadros)
	v.giro = -1.0
	for i in 400:
		v.giro_quadro(0.02)
	confere(v._cam.p >= -1.0 and v._cam.p <= 1.0, "dá a volta em +-1: %.3f" % v._cam.p)
	v.queue_free()


## 16:9 (1280 x 720): o 4:3 do meio tem 960 de largura, 160 de cada lado
func _tela_larga() -> void:
	var antes: bool = f.tela_larga
	f._a = Rect2(160, 0, 960, 720)
	f._cheia = Rect2(0, 0, 1280, 720)
	var esq := Rect2(-1.0, 0.0, 0.8, 0.1)        # encosta na borda esquerda do 4:3
	var dir := Rect2(0.5, 0.0, 0.5, 0.1)         # na direita
	var meio := Rect2(-0.5, 0.0, 1.0, 0.1)       # no meio
	f.tela_larga = true
	var c: Rect2 = f._cobrir(f._a)
	confere(c.position.is_equal_approx(Vector2(0, -120)) and c.size.is_equal_approx(Vector2(1280, 960)),
		"tela larga: a imagem de tela inteira cobre a largura sem esticar (%s)" % c)
	var pe: Rect2 = f._estender(esq, f._px(esq))
	var pd: Rect2 = f._estender(dir, f._px(dir))
	var pm: Rect2 = f._estender(meio, f._px(meio))
	confere(is_equal_approx(pe.position.x, 0.0) and is_equal_approx(pe.end.x, 544.0),
		"tela larga: caixa na borda esquerda vai até a borda da tela (%s)" % pe)
	confere(is_equal_approx(pd.position.x, 880.0) and is_equal_approx(pd.end.x, 1280.0),
		"tela larga: caixa na borda direita vai até a borda da tela (%s)" % pd)
	confere(pm == f._px(meio), "tela larga: caixa do meio fica no lugar do jogo (%s)" % pm)
	confere(f._corte() == f._cheia, "tela larga: textos que correm cortam na borda da tela")
	f.tela_larga = false
	confere(f._cobrir(f._a) == f._a and f._estender(esq, f._px(esq)) == f._px(esq) and f._corte() == f._a,
		"modo fiel: tudo no 4:3")
	print("tela larga: capa %s, borda esquerda %s, direita %s" % [c, pe, pd])
	f.tela_larga = antes


## trocar de veículo: pedido -> montagem no quadro seguinte -> silhueta;
## e o cache (ir e voltar não remonta)
func _trocar() -> void:
	var cs := Vitrine.cenas()
	if cs.is_empty():
		return
	var frota: Array = FE.frota_da("Buggy")
	var com: Array = []
	for veh in frota:
		if DirAccess.dir_exists_absolute(String(veh.get("dir", ""))):
			com.append(veh)
	if com.size() < 2:
		print("trocar de veículo: SEM ASSETS (rode o tools/gerar_buggies.py)")
		return
	var v := Vitrine.new()
	root.add_child(v)
	v.veiculo(com[0], "Buggy", "PRE_RACE", "Default")
	confere(v.carregando and v.carro == null, "pedido: carrega no quadro seguinte (carregando=%s)" % v.carregando)
	v._process(0.016)
	confere(not v.carregando and v.carro != null, "o quadro seguinte monta o carro")
	v._process(0.016)
	confere(v._em_silhueta, "assentando: o veículo é a silhueta preta")
	var mi: MeshInstance3D = v.carro.find_children("*", "MeshInstance3D", true, false)[0]
	confere(mi.material_override != null, "silhueta: material preto por cima da malha")
	for i in 200:                                  # deixa assentar
		v._process(0.016)
		if v._assenta <= 0.0:
			break
	confere(not v._em_silhueta and mi.material_override == null, "assentou: volta ao normal")
	# outro veículo e de volta: o 1º vem do cache (sem montar de novo)
	var c0 = v.carro
	v.veiculo(com[1], "Buggy", "PRE_RACE", "Default")
	v._process(0.016)
	v.veiculo(com[0], "Buggy", "PRE_RACE", "Default")
	confere(v.carro == c0 and not v.carregando, "voltar num já montado vem do cache")
	print("trocar de veículo: %d no cache, volta sem remontar" % v._cache.size())
	v.queue_free()


func _piloto() -> void:
	if not FileAccess.file_exists("res://assets/piloto/piloto_menu.json"):
		print("piloto da garagem: SEM ASSETS (rode tools/piloto.py)")
		return
	var v := Vitrine.new()
	root.add_child(v)
	v.piloto_cena("RIDER", "Default", {})
	confere(v.modo == "piloto" and v.com_piloto and v.piloto != null, "a cena RIDER monta o piloto")
	if v.piloto == null:
		v.queue_free()
		return
	v._posicionar()
	var dl: float = v.piloto.dur_menu("IDLE_LOOP")
	var dg: float = v.piloto.dur_menu("IDLE_CHECK_GLOVES")
	confere(absf(dl - 5.6667) < 1e-3 and absf(dg - 6.0) < 1e-3, "durações IDLE_LOOP %.4f e GLOVES %.4f" % [dl, dg])
	# em pé na origem da cena: a ponta do pé no chão, a cabeça a ~1.7 m
	var sk: Skeleton3D = v.piloto.skel
	var pe := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("left_toe"))).origin
	var cab := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head"))).origin
	confere(pe.y > 0.0 and pe.y < 0.1 and cab.y > 1.6 and cab.y < 1.8,
		"piloto em pé: ponta do pé %.3f, cabeça %.3f" % [pe.y, cab.y])
	# 0x3dedc0: passou da duração = uma volta; a 5ª é o GLOVES, depois volta
	var seq: Array = []
	for i in 7:
		v._piloto_passo(v.piloto.dur_menu(v._pil_clipe) + 0.001)
		seq.append("G" if v._pil_clipe == "IDLE_CHECK_GLOVES" else "L")
	confere("".join(seq) == "LLLLGLL", "IDLE_LOOP x4, GLOVES na 5ª volta: %s" % "".join(seq))
	# cena GARAGE (veículo + piloto): RiderPos com o x espelhado, girado 2 pi RiderRot
	var gb: Dictionary = Vitrine.cenas().get("GARAGE/Buggy", {})
	if not gb.is_empty():
		v.cena = gb
		v.modo = "veiculo"
		v._centro = Vector3.ZERO
		v._posicionar()
		# 0x61e2a0: linhas (c, 0, -s), (0, 1, 0), (s, 0, c) = o giro padrão em y;
		# espelhado em x vira -th: o -z do modelo vai pra (sen th, 0, -cos th)
		var th := 2.0 * PI * float(gb.RiderRot)
		confere(v.piloto_no.position.distance_to(Vector3(2.336, -0.25, 1.1172)) < 1e-3
			and (v.piloto_no.basis * Vector3.FORWARD).distance_to(Vector3(sin(th), 0.0, -cos(th))) < 1e-4,
			"GARAGE/Buggy: piloto em %s" % v.piloto_no.position)
	print("piloto da garagem: %s, pé %.3f, cabeça %.3f" % ["".join(seq), pe.y, cab.y])
	v.queue_free()


func _process(dt: float) -> bool:
	q += 1
	t_fase += dt
	if q == 2:
		if f.lay.is_empty() or not FE.pistas().has("cl01"):
			print("teste_frontend_vitrine: FALHA (sem assets/ui ou sem o terreno da cl01: rode tools/fex_jogo.py)")
			quit()
			return true
		if not f.info.has("pistas") or not FileAccess.file_exists(Vitrine.GARAGE):
			print("teste_frontend_vitrine: FALHA (sem as fotos ou o data/garage.xml: rode tools/fex_jogo.py)")
			quit()
			return true
		_rolagem()
		_garage()
		_camera()
		_tela_larga()
		_trocar()
		_piloto()
		f.acao("ok")
		f.acao("ok")
		f.acao("ok")                               # Single Events (SUPERCROSS, cl01)
		fase = 1
		t_fase = 0.0
		return false
	match fase:
		1:
			if t_fase > 0.5:
				confere(f.foto.nivel == "CL_01" and f.foto.tex.size() == 2 and f.foto.alfa >= 1.0,
					"Single Events: a foto do CL_01 aparece (%s, alfa %.2f)" % [f.foto.nivel, f.foto.alfa])
				f.acao("cima")
				f.acao("dir")                          # RALLYCROSS: rx01
				fase = 2
				t_fase = 0.0
		2:
			if t_fase > 0.1 and t_fase < 0.2:
				confere(f.foto.nivel == "CL_01" and f.foto.alfa < 1.0, "trocando: a do CL_01 some primeiro")
			if t_fase > 1.0:
				confere(f.foto.nivel == "RX_01" and f.foto.alfa >= 1.0, "e aparece a do RX_01 (%s)" % f.foto.nivel)
				f.acao("ok")                           # pré-corrida (o 1º buggy do rx01)
				fase = 3
				t_fase = 0.0
		3:
			if t_fase > 0.1 and fase == 3 and f.vitrine:
				confere(f._vit_tem.begins_with("veiculo:"), "linha VEHICLE: o veículo (%s)" % f._vit_tem)
				fase = 4
		4:
			var v = f.vitrine
			# depois de congelar, espera a interpolação da física chegar na
			# pose final (o global_position do quadro ainda vem andando ~0.3
			# mm; sem isso a conta do centro erra por um quadro)
			if v and v.carro and v._assenta <= 0.0 and v.alfa >= 1.0 and v.carro.freeze and t_freeze < 0.0:
				t_freeze = t_fase
			if v and v.carro and t_freeze >= 0.0 and t_fase > t_freeze + 0.3:
				var c = v.carro
				confere(c.freeze and c.piloto == null and c.som == null, "carro da vitrine parado, sem piloto e sem som")
				confere(absf(v._centro.y - (c.model_root.global_position.y - v._hag)) < 1e-4,
					"origem da cena = origem do modelo - HAG (centro %.6f, modelo %.6f, hag %.4f, freeze %s, fis %s)" % [
					v._centro.y, c.model_root.global_position.y, v._hag, c.freeze, c.is_physics_processing()])
				print("vitrine: %s assentou com a origem %.3f m acima do chão" % [c.vehicle_name, c.model_root.global_position.y])
				f.acao("baixo")                        # TIRES
				fase = 5
				t_fase = 0.0
			elif t_fase > 8.0:
				confere(false, "o carro da vitrine não assentou")
				fase = 5
				t_fase = 0.0
		5:
			if t_fase > 0.3:
				var v = f.vitrine
				confere(f._vit_tem.begins_with("pneu:") and v.modo == "pneu" and v.pneu and v.pneu.mesh,
					"linha TIRES: o pneu 3D (%s)" % f._vit_tem)
				if v.pneu and v.pneu.mesh:
					var dois := true
					for i in v.pneu.mesh.get_surface_count():
						var m = v.pneu.get_surface_override_material(i)
						if m is BaseMaterial3D and m.albedo_color.a > 0.0 and m.cull_mode != BaseMaterial3D.CULL_DISABLED:
							dois = false
					confere(dois, "pneu dos 2 lados (a face de dentro aparece)")
				var tx: Texture2D = f._foto_pneu()
				confere(tx != null, "a foto do pneu do jogo existe (modo fiel)")
				f.acao("cima")                         # volta pro VEHICLE
				fase = 6
				t_fase = 0.0
		6:
			if t_fase > 0.3:
				confere(f._vit_tem.begins_with("veiculo:") and f.vitrine.modo == "veiculo" and f.vitrine.carro.visible,
					"volta pro veículo sem montar de novo")
				f.acao("voltar")
				f.acao("voltar")
				f.acao("voltar")                       # Single Player
				fase = 7
				t_fase = 0.0
		7:
			if t_fase > 0.2:
				confere(f.foto.nivel == "" and f.foto.alfa == 0.0, "fora da Single Events a foto some")
				print("teste_frontend_vitrine: %s" % ("ok" if falhas == 0 else "FALHA (%d)" % falhas))
				quit()
				return true
	if q > 3000:
		print("teste_frontend_vitrine: FALHA (tempo, fase %d)" % fase)
		quit()
		return true
	return false
