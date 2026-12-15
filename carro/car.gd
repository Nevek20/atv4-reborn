extends "res://carro/camadas/carro_dados.gd"
## Carro com a física lida dos XMLs do próprio jogo (data/vehicles).
##
## O modelo de direção do ATV Offroad Fury 4 é "arcade de dados": em vez de
## simular pneu, ele trabalha com acelerações. O que foi reproduzido aqui:
##   - suspensão (portada): curso e velocidade próprios por roda, mola que
##     também puxa esticada, batente que empurra o carro, anti-pitch
##   - motor (portado do executável): curva de torque x rpm, atrito do motor,
##     inércia, limitador em rampa
##   - câmbio (portado): AutoManual troca por velocidade, Manual com E/Q,
##     embreagem com 4 estados (aberta, engatando, abrindo, travada)
##   - pneus: elipse de atrito por eixo (força máxima lateral e longitudinal)
##   - direção: ângulo x velocidade, subesterço, aceleração de guinada limitada
##   - derrapagem: ângulo máximo de sideslip e taxas de aumento/redução
##   - no ar (portado): gravidade maior subindo/descendo, guinada, arfagem,
##     empurrão lateral virando e torque de arfagem constante
## Unidades do jogo: massa em toneladas, torque/força em kN, velocidades em mph
## e desacelerações em mph/s. Tudo é convertido pra SI ao carregar.
##
## Este arquivo é o _ready que monta tudo e o passo da física
## (_physics_process: comandos, rodas, pneus, motor, corpo, efeitos). As
## partes ficam em camadas por herança, por assunto (carro/camadas/; uma
## camada só chama as de baixo, o Godot recusa ao compilar). De baixo pra cima:
##   carro_base          constantes, variáveis de estado e ajudantes pequenos
##   carro_materiais     materiais do jogo, pintura da carroceria e do piloto
##   carro_rodas_visual  malha das rodas, aro redondo, giro das rodas por quadro
##   carro_cabine        piloto, volante, olho da primeira pessoa
##   carro_modelo        carroceria, peças do corpo, acessórios, cabine fechada
##   carro_efeitos       carga dos efeitos e do som, sujeira, vibração, _process
##   carro_motor         motor, câmbio, pedais e giro das rodas
##   carro_pneus         pneus, derrapagem, arrasto
##   carro_rodas         molas, contato com o chão, casco, batida, água
##   carro_atv           empinar, peso do piloto, Bicycling, manobras
##   carro_dados         leitura dos XMLs e do pecas.json, ponte com o C++
##   car.gd              este


func _ready() -> void:
	_t_carga = Time.get_ticks_msec()
	espelho = Node3D.new()
	espelho.name = "Espelho"
	espelho.scale = ESPELHO
	add_child(espelho)
	model_root = Node3D.new()
	espelho.add_child(model_root)
	_load_pecas()
	_load_model()                 # antes da física: define model_offset
	_marca("modelo")
	_load_physics()
	# manobras no ar do piloto: AirTricks do grupo ATV / Bike (o mesmo
	# controlador 0x1ab..., o nó de animação 0x191de8 e o gerente de
	# truques com o estado de cada um)
	if String(vehicle_id).begins_with("ATV"):
		manobras = Manobras.new("ATV")
	elif String(vehicle_id).begins_with("BIKE"):
		manobras = Manobras.new("Bike")
	# 0x2017a8: (veículo+0xa6c)+0x8c -> +0x18 = 1 no ATV e na moto (RAM dos
	# saves), 0 no buggy e no truck (0x205270, nunca caem)
	if String(vehicle_id).begins_with("ATV") or String(vehicle_id).begins_with("BIKE"):
		queda = Queda.new()
	_load_acessorios()            # depois da física: para-choque e barra de luz (BUMPER, LIGHTRIG)
	_load_piloto()                # depois da física: precisa do ponto ARSE
	_marca("física+piloto")
	_load_painel()
	_marca("painel")
	_load_motor_treme()
	_marca("motor_treme")
	_load_motor_anima()
	_marca("motor_anima")
	_load_luzes()
	_marca("luzes")
	_load_farol()
	_marca("farol")
	_load_som()
	_load_sfx()
	_load_fumaca()
	_load_poeira()
	_load_pedras()
	_load_lascas()
	_casco()
	_marca("som+fumaça+casco")
	contact_monitor = true            # batida: contatos do casco (_batida_passo)
	max_contacts_reported = 8
	for w in wheels:
		_make_wheel_mesh(w)
	_esferas_das_rodas()
	_marca("rodas")
	if suspension and not pecas.is_empty() and not points.is_empty():
		susp_vis = preload("res://carro/visual/suspension_visual.gd").new()
		espelho.add_child(susp_vis)
		var spare_mesh: Mesh = null
		if ResourceLoader.exists(wheel_rear_file):
			spare_mesh = load(wheel_rear_file) as Mesh
		susp_vis.build(self, points, points_rot, asset_dir, pecas.get("pecas", {}),
			pecas.get("rally", false), ESTEPES_NOSSOS.get(chave(), pecas.get("estepe", [])), spare_mesh)
		_load_suspensao_moto()    # moto: o amortecedor sai da carroceria (antes do motor que treme)
		acessorios_no_guidao()    # moto: barra de luz e protetor de mão giram com o guidão
	_abrir_paralama()             # NOSSO: depois das rodas e da suspensão (roda parada)
	_load_painel_moto()           # ATV: preso na malha do guidão (susp_vis)
	_load_acelerador()            # ATV: alavanca do polegar, também no guidão
	_load_comandos_moto()         # moto: manopla e manetes saem da malha do guidão (antes da sujeira)
	_load_sujeira()               # por último: precisa das rodas e das peças
	_load_brilho()
	_marca("suspensão+sujeira")



func reset_to(pos: Vector3, yaw: float) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	if poeira:
		poeira.cortar()             # teleporte: a poeira não liga o lugar antigo ao novo
	global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	reset_physics_interpolation()   # teleporte: não interpolar do lugar antigo
	pos_ant = pos
	n_reset += 1
	_v_antes = Vector3.ZERO         # o contato do lugar antigo não vira batida
	_w_antes = Vector3.ZERO
	_v_prev = Vector3.ZERO
	_w_prev = Vector3.ZERO
	air_time = 0.0                  # teleporte começa outro voo (Flip, Lean_back)
	air_lat_state = 0
	_preload_zerar()                # 0x20bc98 -> 0x213408
	_piloto_volta()                 # reposto: o piloto em cima de novo (0x183268)
	mola_moto.ok = false            # 0x1a8730
	if queda:
		queda.zerar()
	if manobras:
		manobras.zerar()            # 0x1ab530
	if manobra_anim:
		manobra_anim.abortar()      # 0x192160
	reset_drivetrain()



func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_M:
				manual = not manual
			KEY_E, KEY_PAGEUP:
				if manual and not largada_trava:     # 0xb38: sem troca
					if gear == -1:
						want_rev = false
						_start_shift(1)
					elif gear < gears.size() - 1:
						_start_shift(gear + 1)
			KEY_Q, KEY_PAGEDOWN:
				if manual and not largada_trava:
					if gear > 1:
						_start_shift(gear - 1)
					elif gear == 1:
						want_rev = true       # no jogo, abaixo da 1ª vem a ré
						_start_shift(-1)



## 0x241220: taxa do comando suavizado (direção e inclinação). Abrindo do
## mesmo lado, taxa de subida (com damp: x (1 - s²)); voltando pro centro,
## de descida; passando pro outro lado, a oposta.
static func _taxa_comando(s: float, cru: float, sobe: float, desce: float, oposta: float, damp: float) -> float:
	if (cru > s and cru > 0.0) or (cru < s and cru < 0.0):
		if s * cru >= 0.0:
			return sobe * (1.0 - s * s) if damp != 0.0 else sobe
		return oposta
	return desce



## 0x211f08 resistência angular (Angular_resistance_3d): no jogo vem no
## 0x20c278, LOGO DEPOIS de integrar o corpo e antes dos pneus e dos
## controles: o giro no frame do corpo x res x dt sai direto do giro, e a
## componente (do mundo) que trocaria de sinal vira 0. Empinando (0x700, do
## passo anterior) o X não entra. Aqui, no começo do passo = depois da
## integração do Godot. RAM (atv_mortal.p2s, puxando no ar): -51.33°/s =
## (w + 7) x 0.88; como torque somado no mesmo passo dava -58.3.
## Moto (BikeBalancing.Enable): no frame do chão (do passo anterior) no chão
## e até 0.051 s fora dele.
func _resistencia_angular(dt: float) -> void:
	var b := global_transform.basis
	if P.bb_on and air_time < 0.051:
		b = base_chao
	var w := angular_velocity
	var wl := b.transposed() * w
	var d := Vector3(0.0 if empinando else wl.x * P.ang_res.x * dt, wl.y * P.ang_res.y * dt,
		wl.z * P.ang_res.z * dt)
	var n := w - b * d
	for i in 3:
		if _sinal(n[i]) != _sinal(w[i]):
			n[i] = 0.0
	angular_velocity = n
	giro_local = global_transform.basis.transposed() * n



func _physics_process(dt: float) -> void:
	var _t := Time.get_ticks_usec() if perf_on else 0
	_resistencia_angular(dt)
	_batida_passo()
	# 0x2017a8 -> 0x201f30: a queda do piloto, logo depois da física do jogo.
	# Aqui = o passo anterior já integrado: |v| e contatos do casco depois do
	# passo do Godot, rodas e tempo no ar ainda do passo que deu a força (no
	# fim do passo a força da mola só entrava no seguinte e o quique do pouso
	# virava "bateu no ar")
	_queda_passo(dt)
	if piloto and piloto.moto:
		_mola_piloto_moto(dt)        # 0x1a8820 (o corpo do piloto balança)
	if perf_on: _t = _pf("batida", _t)
	# ---- comandos
	var thr_raw := 0.0
	var brk_raw := 0.0
	var st_raw := 0.0
	var emb_btn := 0.0
	var lean_raw := 0.0
	var bici_btn := false              # corpo+0x394 bit 0 (Bicycling)
	var mb_b := 0                      # manobras: Triangle 2, Circle 4 (0x397358)
	var mb_dir := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])   # cima, baixo, esq, dir
	if test_input != null:
		thr_raw = test_input.get("thr", 0.0)
		brk_raw = test_input.get("brk", 0.0)
		st_raw = test_input.get("steer", 0.0)
		lean_raw = test_input.get("lean", 0.0)
		emb_btn = test_input.get("emb", 1.0 if test_input.get("hb", false) else 0.0)
		bici_btn = test_input.get("bici", false)
		if test_input.get("tri", false):
			mb_b |= Manobras.TRI
		if test_input.get("cir", false):
			mb_b |= Manobras.CIR
		var dd = test_input.get("dirs", null)
		if dd != null:
			mb_dir = PackedFloat32Array(dd)
	else:
		# inclinar: no PS2 é o analógico esquerdo pra frente / pra trás. No
		# teclado (NOSSO, o Matheus escolheu): Shift levanta o bico (puxa,
		# -1), Ctrl abaixa (empurra, +1). As manobras vão pra mão direita
		if Input.is_physical_key_pressed(KEY_CTRL):
			lean_raw += 1.0
		if Input.is_physical_key_pressed(KEY_SHIFT):
			lean_raw -= 1.0
		# Bicycling: L1 no PS2 (o Matheus lembra; o contrário do R1 da
		# embreagem), LB no controle, Alt no teclado (NOSSO)
		bici_btn = Input.is_physical_key_pressed(KEY_ALT)
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			thr_raw = 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			brk_raw = 1.0
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			st_raw += 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			st_raw -= 1.0
		emb_btn = 1.0 if Input.is_physical_key_pressed(KEY_SPACE) else 0.0
		if Input.get_connected_joypads().size() > 0:
			thr_raw = maxf(thr_raw, Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT))
			brk_raw = maxf(brk_raw, Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT))
			var ax := -Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
			if absf(ax) > 0.12:
				st_raw = ax
			var ay := -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)   # pra cima = pra frente
			if absf(ay) > 0.12:
				lean_raw = ay
		# botão da embreagem / Clutch Turn no A do controle (no PS2 é o R1;
		# escolha do Matheus)
		if Input.is_joy_button_pressed(0, JOY_BUTTON_A):
			emb_btn = 1.0
		if Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER):
			bici_btn = true
		if manobras != null:
			mb_dir = _botoes_manobra(mb_dir)
			mb_b = _mb_b

	# manobras (0x158a18, antes do veículo andar; rodas no chão do passo
	# anterior): leitor de botões -> pedido -> controlador do piloto; pousou
	# no meio da manobra = queda (motivo 3)
	if manobras != null:
		var no_ar := grounded == 0
		manobra_pedido = manobras.ler(dt, no_ar, mb_b, mb_dir)
		if test_input != null and test_input.has("manobra"):
			# rival: a IA pede direto (0x350858 -> piloto+0x4c -> +0x30 do
			# controle); lido uma vez (o dicionário fica até o próximo passo da IA)
			manobra_pedido = int(test_input.manobra)
			test_input.erase("manobra")
		if manobras.passo(dt, manobra_pedido, no_ar, piloto_no_carro, contatos > 0):
			cair(Manobras.QUEDA_MANOBRA)

	# 0x158a18: piloto no chão (piloto+0x2b8 = 0) zera freio, acelerador,
	# direção e inclinação do controle
	if not piloto_no_carro:
		thr_raw = 0.0
		brk_raw = 0.0
		st_raw = 0.0
		lean_raw = 0.0
	if largada_presa:
		brk_raw = 0.0           # o freio do jogador não conta (engataria a ré)
		emb_btn = 1.0
	elif largada_trava:
		emb_btn = 0.0           # 0x202df0: com a 0xb38 o botão da embreagem não conta
	var b := global_transform.basis
	var up := b.y
	var fwd_body := b.z
	var v_body_f := linear_velocity.dot(fwd_body)
	var brk_botao := brk_raw            # o que o piloto aperta (comandos_moto)

	if not manual:
		_pedais_auto(dt, v_body_f, thr_raw, brk_raw)
		thr_raw = thr_cx
		brk_raw = brk_cx
	# manual (nosso): segurando freio parado engata a ré; na ré os pedais se invertem
	elif want_rev:
		if thr_raw > 0.1 and v_body_f > -0.5:
			want_rev = false
			if manual:
				_start_shift(1)
		else:
			var t := thr_raw
			thr_raw = brk_raw
			brk_raw = t
	elif brk_raw > 0.5 and thr_raw < 0.1 and absf(v_body_f) < 0.6 and not largada_trava:
		reverse_hold += dt
		if reverse_hold > 0.25:
			want_rev = true
			if manual:
				_start_shift(-1)
			reverse_hold = 0.0
	else:
		reverse_hold = 0.0
	thr_cx = thr_raw
	brk_cx = brk_raw
	freio_mao = 0.0 if want_rev else brk_botao
	# largada: o freio fica preso nas rodas DEPOIS da lógica dos pedais (que
	# engataria a ré com o freio parado); a embreagem aberta deixa acelerar
	if largada_presa:
		brk_raw = 1.0

	throttle = move_toward(throttle, thr_raw, dt * (P.thr_up if thr_raw > throttle else P.thr_down))
	brake_in = move_toward(brake_in, brk_raw, dt * (P.brk_up if brk_raw > brake_in else P.brk_down))
	emb_in = move_toward(emb_in, emb_btn, dt * (P.emb_up if emb_btn > emb_in else P.emb_down))
	# 0x241220: direção. Abrindo do mesmo lado sobe na taxa de subida, que com
	# damp_increase_rate vira (1 - s²) x taxa (o volante chega no fim devagar,
	# como tanh: 0.77 em 0.17 s, 0.95 em 0.3 s); voltando pro centro, taxa de
	# descida; passando pro outro lado, taxa oposta. (Normalised_rate_vs_speed
	# é 1 em todas as velocidades nos buggies.)
	# 0x20c0d0: carregando o PreLoad (1 e 2) a direção crua x Build_up_steer_scale
	# (1.0 em todos os ATVs do jogo)
	if pl_estado == 1 or pl_estado == 2:
		st_raw *= P.pl_dir
	steer = move_toward(steer, st_raw, dt * _taxa_comando(steer, st_raw, P.st_up, P.st_down, P.st_opp, P.st_damp))
	if direcao_direta:
		steer = st_raw          # rivais: a IA escreve o suavizado também (save state com rivais)
	steer_cx = st_raw
	# inclinação: mesma conta com InputRates/Pitch (4 em tudo no ATV)
	lean = move_toward(lean, lean_raw, dt * _taxa_comando(lean, lean_raw, P.pt_up, P.pt_down, P.pt_opp, P.pt_damp))
	if direcao_direta:
		lean = lean_raw
	lean_cx = lean_raw

	# ---- suspensão portada (0x248768 contato, 0x248a80 mola, 0x2484c8 roda)
	# Cada roda tem curso x e velocidade v próprios. A roda só "pega" no chão se
	# na posição atual dela ela encosta; aí o curso sobe até a superfície, a
	# velocidade vem do carro no ponto da roda e a força sai ao longo da normal
	# do chão, no ponto de fixação da roda.
	# Ordem do jogo no passo: integra (0x2484c8) -> contato -> mola -> pneus.
	# Assim o x que sobra no fim do passo (o da RAM, W+0xe8, e o desenhado) é
	# o do contato. Integrando no fim, como o remake fazia até out/2026, o x
	# guardado ficava f/m·dt² mais baixo (1 a 4 cm parado; tests/teste_curso.gd).
	# A física é a mesma: o ciclo de operações não muda.
	if perf_on: _t = _pf("comandos", _t)
	var space := get_world_3d().direct_space_state
	var com_w: Vector3
	var n_sum := Vector3.ZERO
	var rear_g := 0
	var h_sum := 0.0
	var corr := Vector3.ZERO                # correção de posição (batente), 0x23f6c0
	if cpp:
		var r: Array = cpp.rodas(dt, space, up)   # o mesmo de baixo, em C++
		com_w = r[0]
		n_sum = r[1]
		rear_g = r[2]
		h_sum = r[3]
		corr = r[4]
	else:
		_rodas_gd(dt, space, up)
		com_w = _r_com_w
		n_sum = _r_n_sum
		rear_g = _r_rear_g
		h_sum = _r_h_sum
		corr = _r_corr

	if perf_on: _t = _pf("rodas (raio, mola)", _t)
	if cpp:
		cpp.esferas(space, up)
	else:
		_passo_esferas_rodas(space, up)
	if perf_on: _t = _pf("esferas das rodas", _t)
	_material_medio()
	var ground_n := up if grounded == 0 else n_sum.normalized()
	n_chao = ground_n                       # a IA lê (velocidade-alvo, 0x214328)
	var fwd := (fwd_body - ground_n * fwd_body.dot(ground_n)).normalized()
	var left := ground_n.cross(fwd)
	base_chao = Basis(left, ground_n, fwd)  # frame do chão (0x400...; resistência angular da moto)
	var v := linear_velocity
	var v_f := v.dot(fwd)
	var spd := v.length()
	if grounded > 0:
		spd_ground = (v - ground_n * v.dot(ground_n)).length()   # no ar fica o último
	# 0x704 (0x20c278): aceleração pra frente no chão no passo da integração
	acel_frente = (v - _v_passo).dot(fwd) / dt
	_v_passo = v
	# 0x20cc90 -> 0x213438 PreLoad: na fase dos pneus, antes da gravidade.
	# Tempo no ar já deste passo (0x3d0), subida = frente do chão .y (0x404),
	# |v| (0xe0), vy (0x94) e a inclinação crua (0x374)
	if P.pl_on:
		_preload(dt, 0.0 if grounded > 0 else air_time + dt, lean_cx, fwd.y, spd, v.y, ground_n)

	# ---- motor e câmbio
	var driven_g := rear_g if REAR_DRIVE else grounded
	var drive: float                         # 0x20c558: embreagem > 0.1 abre
	if cpp:
		drive = cpp.drivetrain(dt, v_f, driven_g > 0, emb_in > 0.1)
		cpp.razao_patinada(v_f)
	else:
		drive = _drivetrain(dt, v_f, driven_g > 0, emb_in > 0.1)
		_razao_patinada(v_f)

	if perf_on: _t = _pf("motor e câmbio", _t)
	var f_fwd := 0.0                        # forças das rodas pra frente (0x5c8) + atrito interno
	if grounded > 0:
		air_time = 0.0
		air_lat_state = 0
		flip_tras = 0           # 0x20d568: roda no chão zera os Flips
		flip_frente = 0
		air_lat_scale = 1.0
		gravity_scale = pl_grav     # 0x20e160: x 0x6d8 do PreLoad (1 sem ele)
		# 0x20cdd8: com roda no chão, empinar / endo e as escalas (o 0x790
		# entra nos pneus logo depois)
		if P.bb_on and piloto_no_carro:
			_equilibrio_moto(v, fwd, left, ground_n, b, com_w)
		if P.we_on:
			_empinar(v, fwd, left, ground_n, b)
		else:
			empinando = false
		if cpp:
			f_fwd = cpp.pneus(dt, v, fwd, left, ground_n, com_w, h_sum / grounded, drive)
		else:
			f_fwd = _tires(dt, v, fwd, left, ground_n, com_w, h_sum / grounded, drive)
		# 0x20e160: no chão o jogo anula a parte da gravidade que puxa o carro
		# de lado num barranco, aplicada na altura do chão (vira rolagem)
		var g_side: float = mass * G * Vector3.DOWN.dot(left)
		apply_force(-left * g_side, com_w - ground_n * (h_sum / grounded) - global_position)
		# 0x2100a0 anti-pitch: passou de ~5° de arfagem em relação ao chão,
		# acelera de volta (cheio a ~10°)
		var s_p: float = -up.dot(fwd)
		if P.ap_acc != 0.0 and absf(s_p) > P.ap_th:
			var a_p: float = P.ap_acc
			if absf(s_p) < P.ap_max:
				a_p *= (absf(s_p) - P.ap_th) / (P.ap_max - P.ap_th)
			apply_torque(b.x * inertia.x * a_p * signf(s_p))
		# 0x20e160 peso do piloto: com TODAS as rodas no chão a gravidade vai
		# num ponto fora do CoM (pro lado da curva e pra onde ele inclina)
		if grounded == wheels.size() and (P.dwt_lat != 0.0 or P.dwt_long != 0.0):
			apply_torque(_peso_piloto(v, fwd, left, ground_n))
	else:
		empinando = false       # 0x20cdd8: sem roda no chão o 0x700 zera
		# no ar (0x20e160 gravidade, 0x2100a0 torque de arfagem, 0x2129c0 controles)
		air_time += dt
		gravity_scale = P.grav_up if v.dot(Vector3.UP) > 0.0 else P.grav_down
		# puxando pra trás depois de um tempo no ar a gravidade cai (0.8 no ATV)
		if air_time > P.lb_time and lean < 0.0:
			gravity_scale *= (P.lb_scale - 1.0) * absf(lean) + 1.0
		gravity_scale *= pl_grav    # PreLoad (0x6d8), por último como no 0x20e160
		apply_torque(b.x * P.air_pitch_torque)
		var wl := b.transposed() * angular_velocity
		# guinada: só depois de um tempo no ar, proporcional à direção
		if air_time > P.air_yaw_time and steer != 0.0:
			var tgt: float = steer * P.air_yaw_max
			var acc_y: float = steer * P.air_yaw_acc * dt
			if not (signf(wl.y) == signf(tgt) and absf(tgt) < absf(wl.y)):
				if (tgt > 0.0 and wl.y + acc_y > tgt) or (tgt < 0.0 and wl.y + acc_y < tgt):
					acc_y = tgt - wl.y
				apply_torque(b.y * inertia.y * acc_y / dt)
		# empurrão lateral: virando forte no ar, uma força de lado que some em 2 s
		if air_time > P.air_lat_time:
			if air_lat_state == 0:
				if absf(steer) >= P.air_lat_thr:
					air_lat_state = 1 if steer < 0.0 else 2
					air_lat_timer = P.air_lat_tail
			elif air_lat_timer > 0.0:
				air_lat_timer -= dt
				var old_state := air_lat_state
				if steer < 0.0:
					air_lat_state = 1
				elif steer > 0.0:
					air_lat_state = 2
				if old_state != air_lat_state:
					air_lat_scale *= P.air_lat_change
				apply_central_force(left * steer * P.air_lat_force * (air_lat_timer / P.air_lat_tail) * air_lat_scale)
		# Flip (0x2129c0): só no começo do voo. Pra trás: puxar tudo (<= -upper),
		# aliviar (>= -lower) e puxar de novo arma (3); pra frente igual. Armado,
		# a inclinação usa a aceleração do Flip. Desarma com o comando do outro
		# lado depois do tempo, ou com roda no chão. Lê a inclinação crua.
		if air_time < P.flip_time:
			if flip_tras == 0 and lean_cx <= -P.flip_hi:
				flip_tras = 1
			elif flip_tras == 1 and lean_cx >= -P.flip_lo:
				flip_tras = 2
			elif flip_tras == 2 and lean_cx <= -P.flip_hi:
				flip_tras = 3
			if flip_frente == 0 and lean_cx >= P.flip_hi:
				flip_frente = 1
			elif flip_frente == 1 and lean_cx <= P.flip_lo:
				flip_frente = 2
			elif flip_frente == 2 and lean_cx >= P.flip_hi:
				flip_frente = 3
		if flip_tras == 3 and lean_cx >= 0.0 and air_time >= P.flip_time:
			flip_tras = 0
		if flip_frente == 3 and lean_cx <= 0.0 and air_time >= P.flip_time:
			flip_frente = 0
		# arfagem (+ = bico pra baixo): freio cru manda; senão Flip armado ou a
		# inclinação. Sem acelerar (cru) e sem puxar, o bico desce devagar,
		# menos quanto mais se empurra (1 - inclinação crua).
		var tgt_p := 0.0
		var acc_p := 0.0
		var armado := flip_tras == 3 or flip_frente == 3
		if brk_cx > 0.0:
			tgt_p = P.air_brk_max
			acc_p = brk_cx * P.air_brk_acc * dt
		elif armado:
			tgt_p = lean * P.flip_max
			acc_p = lean * P.flip_acc * dt
		elif lean != 0.0:
			tgt_p = lean * P.air_lean_max
			acc_p = lean * P.air_lean_acc * dt
		if not armado and thr_cx == 0.0 and lean_cx >= 0.0:
			var k_nt := 1.0 - lean_cx
			if tgt_p < 0.0:
				tgt_p += P.air_nt_max
				acc_p += k_nt * P.air_nt_acc * dt
			else:
				tgt_p = maxf(tgt_p, P.air_nt_max)
				acc_p = maxf(acc_p, k_nt * P.air_nt_acc * dt)
		if acc_p != 0.0 and not (_sinal(wl.x) == _sinal(tgt_p) and absf(tgt_p) < absf(wl.x)):
			if tgt_p > 0.0 and wl.x > 0.0 and wl.x + acc_p > tgt_p:
				acc_p = tgt_p - wl.x
			elif tgt_p < 0.0 and wl.x < 0.0 and wl.x + acc_p < tgt_p:
				acc_p = tgt_p - wl.x
			apply_torque(b.x * inertia.x * acc_p / dt)
		# rolagem: de pé (cima.y > Cosine_upright...), deita pro lado da curva
		# até sen = direção x Sine_maximum_roll_angle. No nosso frame (x =
		# esquerda) a conta fica com a mesma cara: b.x.y = sen da esquerda pra cima
		if up.y > P.roll_cos:
			var t_roll: float = ((-steer * P.roll_sin - b.x.y) * P.roll_acc - P.roll_damp * wl.z) * inertia.z
			apply_torque(b.z * t_roll)

	# 0x214af8 Bicycling (no chão e no ar: ele mesmo olha o tempo fora do chão)
	if P.bi_torque > 0.0:
		_bicicleta(dt, v, fwd, left, ground_n, b, bici_btn)

	if perf_on: _t = _pf("pneus / no ar", _t)

	if cpp:
		cpp.agua_passo()
	else:
		_agua_passo()
	# 0x20e5e8: arrasto do ar + do chão, contra a velocidade
	var f_arr := 0.0
	if spd > 1e-6:
		f_arr = cpp.arrasto(spd, dt) if cpp else _arrasto(spd, dt)
		apply_central_force(-v / spd * f_arr)

	# 0x211e48: velocidade pra frente prevista no fim do passo = a de agora +
	# (forças pra frente) x dt / massa. Com ela o giro da roda no chão fica
	# v_ref x (1 + 0x610) / raio e o 0x600 do passo seguinte sai igual à 0x610.
	# Gravidade = corpo+0x710 (G x a escala DESTE passo, feita no 0x20e160);
	# o get_gravity() do Godot já vem com a escala e é a do passo anterior
	var f_arr_f: float = f_arr * v_f / spd if spd > 1e-6 else 0.0
	var a_f: float = (f_fwd - f_arr_f) / mass + G * gravity_scale * Vector3.DOWN.dot(fwd)
	v_ref = v_f + a_f * dt
	if cpp:
		cpp.giro_rodas(dt, v_f, rear_g)
	else:
		_giro_rodas(dt, v_f, rear_g)
	if perf_on: _t = _pf("água, arrasto, giro", _t)

	if corr != Vector3.ZERO:
		global_position += corr
	pos_ant = global_position
	# 0x20c278: de ré no chão, a velocidade para no limite do jogo
	if grounded > 0 and v_f < -P.rev_limit * MPH:
		linear_velocity -= fwd * (v_f + P.rev_limit * MPH)

	jit_acc += dt
	while jit_acc >= 1.0 / JIT_HZ:
		jit_acc -= 1.0 / JIT_HZ
		if cpp:
			cpp.tremida(1.0 / JIT_HZ, v.dot(left), v_f)
		else:
			_wheel_jitter()
			_vibracao(1.0 / JIT_HZ, v.dot(left), v_f)
		if perf_on: _t = _pf("ef: tremida e vibração", _t)
		_sujeira_passo()
		_roda_suja_passo(1.0 / JIT_HZ)
		if perf_on: _t = _pf("ef: sujeira", _t)
		# rival além do som 3D (150 m): não solta poeira nem pedrinha nova
		# (minúsculas na tela; as soltas continuam andando e somem). NOSSO,
		# só CPU. A poeira corta o grupo (voltando, não liga com a última)
		if poeira:
			if longe_som:
				poeira.cortar()
			else:
				poeira.passo(1.0 / JIT_HZ, v)
		if perf_on: _t = _pf("ef: poeira", _t)
		if pedras:
			pedras.passo(1.0 / JIT_HZ, v, not longe_som)
		if lascas:
			lascas.passo(1.0 / JIT_HZ)
		if perf_on: _t = _pf("ef: pedras e lascas", _t)
		if sfx and not longe_som:
			sfx.passo(1.0 / JIT_HZ, v.dot(left), v_f)
			sfx.batida_passo(1.0 / JIT_HZ, contato_som, _v_antes)
			if not rival_ia:
				_dor_passo()
		if perf_on: _t = _pf("ef: som", _t)
	if perf_on: _t = _pf("efeitos (tremida, sujeira, poeira, pedras, som)", _t)
	_update_visuals(dt, v_f)
	if perf_on: _t = _pf("visual (rodas, piloto, suspensão)", _t)
