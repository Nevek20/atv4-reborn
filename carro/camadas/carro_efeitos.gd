extends "res://carro/camadas/carro_modelo.gd"
## Efeitos e som: carga (motor que treme e anima, luzes, farol, fumaça,
## poeira, pedras, lascas, painel, sujeira, sons), sujeira por passo, tremida
## das rodas, vibração e o visual por quadro (_process, _update_visuals).
## Camadas do car.gd, de baixo pra cima (uma só chama as de baixo): carro_base,
## carro_materiais, carro_rodas_visual, carro_cabine, carro_modelo,
## carro_efeitos, carro_motor, carro_pneus, carro_rodas, carro_atv,
## carro_dados, car.gd.



## depois da física (precisa dos pontos ARSE, rodas e EXHAUST)
func _load_motor_treme() -> void:
	if not (MOTOR_TREME and _tem("motor_treme")) or body_mi == null:
		return
	motor_treme = preload("res://carro/visual/motor_treme.gd").new()
	motor_treme.name = "MotorTreme"
	# trucks: só o escape
	# os pontos do jogo (escape_jogo): mover a boca da fumaça pro fim do cano
	# (ESCAPE_NOSSO, Renegade) aumentava o cofre e o escape virava motor
	# ATV: motor embaixo do banco (cofre_atv, virabrequim atravessado) e o
	# abafador é uma peça solta (Body/Exhaust)
	var atv: bool = pecas_corpo.has("Exhaust")
	var cofre: Array = motor_treme.cofre_atv(points) if atv and points.has("ARSE") else []
	if atv:
		motor_treme.eixo = Vector3(1, 0, 0)
	var ok: bool = motor_treme.separar(body_mi, points.merged(escape_jogo, true), vehicle_id,
		vehicle_id.begins_with("TRUCK"), cofre)
	if atv:
		if not ok:
			motor_treme.position = body_mi.position
		model_root.add_child(motor_treme)
		motor_treme.prender_escape(pecas_corpo["Exhaust"])
	elif ok:
		model_root.add_child(motor_treme)
	else:
		motor_treme.free()
		motor_treme = null


func _load_luzes() -> void:
	if not (LUZ_FREIO and _tem("luzes")) or body_mi == null:
		return
	luzes = preload("res://carro/visual/luzes.gd").new()
	luzes.name = "Luzes"
	if luzes.montar(self):
		add_child(luzes)
	else:
		luzes.free()
		luzes = null


func _load_farol() -> void:
	if not (FAROL and _tem("farol")) or body_mi == null:
		return
	farol = preload("res://carro/visual/farol.gd").new()
	farol.name = "Farol"
	if farol.montar(self):
		add_child(farol)
	else:
		farol.free()
		farol = null


func _load_motor_anima() -> void:
	if not (MOTOR_ANIMA and _tem("motor_anima")) or body_mi == null:
		return
	if vehicle_id.begins_with("TRUCK") and not (chave() in ANIMA_TRUCKS):
		return
	motor_anima = preload("res://carro/visual/motor_anima.gd").new()
	motor_anima.name = "MotorAnima"
	if motor_anima.montar(self):
		add_child(motor_anima)
	else:
		motor_anima.free()
		motor_anima = null


func _load_fumaca() -> void:
	if not (FUMACA and _tem("fumaca")):
		return
	fumaca = preload("res://efeitos/fumaca.gd").new()
	fumaca.name = "Fumaca"
	add_child(fumaca)
	if not fumaca.montar(self):
		fumaca.queue_free()
		fumaca = null


func _load_poeira() -> void:
	if not (POEIRA and _tem("poeira")):
		return
	poeira = preload("res://efeitos/poeira.gd").new()
	poeira.name = "Poeira"
	add_child(poeira)
	if not poeira.montar(self):
		poeira.queue_free()
		poeira = null


func _load_pedras() -> void:
	if not (PEDRAS and _tem("pedras")):
		return
	pedras = preload("res://efeitos/pedras.gd").new()
	pedras.name = "Pedras"
	add_child(pedras)
	if not pedras.montar(self):
		pedras.queue_free()
		pedras = null


func _load_lascas() -> void:
	if not (LASCAS and _tem("lascas")):
		return
	lascas = preload("res://efeitos/lascas.gd").new()
	lascas.name = "Lascas"
	add_child(lascas)
	if not lascas.montar(self):
		lascas.queue_free()
		lascas = null


func _load_painel() -> void:
	# moto com o relógio pintado na carenagem (painel.gd PINTADOS, a Phoenix):
	# melhoria própria (o painel dos buggies fica desligado na moto)
	var pintado: bool = chave() in preload("res://carro/visual/painel.gd").PINTADOS
	if not (PAINEL and _tem("relogios_pintados" if pintado else "painel")):
		return
	painel = preload("res://carro/visual/painel.gd").new()
	painel.name = "Painel"
	painel.position = model_offset
	model_root.add_child(painel)
	if not painel.montar(self):
		painel.queue_free()
		painel = null


## ATV e moto de trilha (PAINEL_MOTOS): painel de moto no guidão (NOSSO).
## Depois da suspensão visual (a malha do guidão que ele segue)
func _load_painel_moto() -> void:
	if not (piloto and (piloto.atv or (piloto.moto and chave() in PAINEL_MOTOS)) and _tem("painel_moto")):
		return
	painel_moto = preload("res://carro/visual/painel_moto.gd").new()
	painel_moto.name = "PainelMoto"
	if not painel_moto.montar(self):
		painel_moto.free()
		painel_moto = null


## moto: garfo no eixo de direção e amortecedor de trás na balança (NOSSO).
## Logo depois da suspensão visual: o amortecedor sai da malha da carroceria
func _load_suspensao_moto() -> void:
	if not (vehicle_id.begins_with("BIKE") and _tem("suspensao_moto")):
		return
	suspensao_moto = preload("res://carro/visual/suspensao_moto.gd").new()
	if not suspensao_moto.montar(self):
		suspensao_moto = null


## moto: manopla girando, manetes puxando e os pedais (NOSSO). Depois da
## suspensão visual (as peças saem da malha do guidão) e antes da sujeira
func _load_comandos_moto() -> void:
	if not (piloto and piloto.moto and _tem("comandos_moto")):
		return
	comandos_moto = preload("res://carro/visual/comandos_moto.gd").new()
	if not comandos_moto.montar(self):
		comandos_moto.free()
		comandos_moto = null


## piloto da moto nos comandos (comandos_moto): a mão direita gira com a
## manopla e os pés rolam na pedaleira com os pedais. Depois do pose_moto
func _comandos_piloto_moto(a_jogo: float) -> void:
	var t: Array = torcao_manopla(a_jogo)
	piloto.torcer_mao(0, t[0], t[1], t[2])
	var origem: Vector3 = banco() - piloto.root_pos      # frame do jogo -> esqueleto
	var pes: Array = comandos_moto.giro_pes()
	for k in 2:
		piloto.girar_pe(k, pes[k], comandos_moto.pivo_pe(k) + comandos_moto.desloc - origem)


## giro da mão direita com a manopla agora (comandos_moto): [eixo, centro,
## ângulo] no frame do esqueleto, com o guidão virado a_jogo (o mesmo giro
## do suspension_visual e do _alvos_maos_atv)
func torcao_manopla(a_jogo: float) -> Array:
	var hb: Dictionary = susp_vis.truck.Handlebar
	var g := Basis((hb.eixo as Vector3), a_jogo)
	var piv: Vector3 = hb.pivot
	var origem: Vector3 = banco() - piloto.root_pos
	return [g * comandos_moto.eixo_manopla(), piv + g * (comandos_moto.centro_manopla() - piv) - origem,
		comandos_moto.giro_mao()]


## ATV: alavanca do acelerador com o polegar empurrando (NOSSO). Depois da
## suspensão visual (a malha do guidão)
func _load_acelerador() -> void:
	if not (piloto and piloto.atv and _tem("acelerador_polegar")):
		return
	acelerador = preload("res://carro/visual/acelerador.gd").new()
	if not acelerador.montar(self):
		acelerador.free()
		acelerador = null


## brilho do sol na pintura (carro/visual/brilho.gd = a passada do 0x22ace8)
func _load_brilho() -> void:
	if OS.get_environment("BRILHO") == "0":      # diagnóstico: print sem o brilho
		return
	var amb := "res://data/pistas/%s/environment.xml" % preload("res://pista/terrain.gd").pista
	brilho = preload("res://carro/visual/brilho.gd").montar(_mats_pintura, amb)


func _load_sujeira() -> void:
	if not SUJEIRA or not _tem("sujeira"):
		return
	if OS.has_environment("SUJEIRA"):          # prints: nível fixo (e lama de terra nas rodas)
		sujeira_nivel = clampf(float(OS.get_environment("SUJEIRA")), 0.0, 1.0)
		if terrain and terrain.materials.size() > 0:
			roda_cor = Color(terrain.materials[0].get("DustColour", Color.BLACK), 0.8 * sujeira_nivel)
	sujeira = preload("res://carro/visual/sujeira.gd").new()
	if not sujeira.montar(self):
		sujeira = null
		return
	sujeira.atualizar(sujeira_nivel, roda_cor)


func _load_sfx() -> void:
	if not SOM_PNEU:
		return
	sfx = preload("res://som/sfx_carro.gd").new()
	sfx.name = "SomPneu"
	add_child(sfx)
	if not sfx.carregar(self):
		sfx.queue_free()
		sfx = null


func _load_som() -> void:
	if not (SOM_MOTOR and _tem("som_motor")):
		return
	var dir: String = som_pasta if som_pasta != "" else preload("res://som/motor_som.gd").pasta_do_carro(vehicle_id)
	if dir == "":
		return
	som = preload("res://som/motor_som.gd").new()
	som.name = "SomMotor"
	if som_3d:
		som.ancora = self
	som.jogo_corte = P.lim_on
	if som.carregar(dir):
		add_child(som)
	else:
		som.free()
		som = null


## rival passou do alcance do som 3D (ia.gd, longe_som): motor e pneus param
## na hora em vez de seguir tocando sem volume (CPU, NOSSO: no fim da 1ª
## volta eram ~40 tocadores 3D tocando à toa). Voltando, religam sozinhos
func calar_som() -> void:
	if som:
		som.calar()
	if sfx:
		sfx.calar()


func _process(delta: float) -> void:
	var _t := Time.get_ticks_usec() if perf_on else 0
	# CPU (NOSSO, nov/2026): rival além do som 3D (150 m) não atualiza os loops
	# do motor (não se ouve); a mais de 50 m da câmera (longe_vis, como o piloto
	# e a suspensão) motor tremendo, ventoinhas e ponteiros do painel param
	# (menores que um pixel). Luzes, farol, fumaça e sujeira continuam
	if som and not longe_som:
		som.atualizar(rpm, som_carga, delta)
	if perf_on: _t = _pf("q: som do motor", _t)
	if fumaca:
		fumaca.atualizar(som_carga, rpm)
	if motor_treme and not longe_vis:
		motor_treme.atualizar(rpm, som_carga, delta)
	if perf_on: _t = _pf("q: motor treme", _t)
	if fumaca:
		fumaca.seguir()             # depois do motor_treme: o cano já tremeu neste quadro
	if perf_on: _t = _pf("q: fumaça", _t)
	if motor_anima and not longe_vis:
		motor_anima.atualizar(delta, rpm)
	if perf_on: _t = _pf("q: motor anima", _t)
	if luzes:
		luzes.atualizar(delta, brake_in, gear == -1, preload("res://carro/visual/farol.gd").alvo())
	if farol:
		farol.atualizar(delta)
	if perf_on: _t = _pf("q: luzes e farol", _t)
	if sujeira:
		sujeira.atualizar(sujeira_nivel, roda_cor)
	if brilho:
		var cam := get_viewport().get_camera_3d()
		brilho.atualizar(sujeira_nivel, global_position.distance_to(cam.global_position) if cam else 0.0)
	if perf_on: _t = _pf("q: sujeira", _t)
	if painel and not longe_vis:
		painel.atualizar(delta)
	if painel_moto and not longe_vis:
		painel_moto.atualizar(delta)
	if perf_on: _t = _pf("q: painel", _t)


## 0x223e68 (do update do veículo 0x203930, um por quadro = 50 Hz no PAL):
## com roda no chão (corpo+0x8a8), piloto no carro e |v| no plano do chão
## (0x440) >= 0.5, o nível sobe min(|v|, 15)·k·5e-5, k = maior WheelDirtRate
## (até 1) dos materiais das rodas (veículo+0xa88; 0.2 até no asfalto, 0.3 na
## terra úmida). Não tem dt: o passo é fixo. Vai até 1 e só zera quando o carro
## reinicia (0x223db0); a água não limpa a carroceria no jogo, só a cor da
## roda (0x224418, não portada). Confere com 2 save states: tests/teste_derrapagem.gd.
func _sujeira_passo() -> void:
	if not SUJEIRA or grounded == 0 or spd_ground < 0.5 or terrain == null:
		return
	var k := 0.0
	for w in wheels:
		if w.mat >= 0:
			k = maxf(k, minf(terrain.taxa_sujeira(w.mat), 1.0))
	sujeira_nivel = clampf(sujeira_nivel + minf(spd_ground, 15.0) * k * 5e-5, 0.0, 1.0)


## 0x224418 + 0x2242d0 (do 0x203930, depois da sujeira): com roda no chão e
## material embaixo da FL (veículo+0xa88[0]), quando o material muda a cor
## parte da de agora pro DustColour dele (alfa = WheelDirtAlpha; com alfa 0
## só o alfa cai). t sobe giro da FL (W+0x48)·dt·0.002·WheelDirtRate
## suavizada (0.95/0.05), x 10·patinada da RL (0x604) se passar de 1. Na água
## (veículo+0xae8) o alvo é o registro DAT_007f4bf8+0x20 (AGUA_REG). Confere com a RAM: tests/teste_derrapagem.gd.
func _roda_suja_passo(dt: float) -> void:
	if not SUJEIRA or grounded == 0 or terrain == null:
		return
	var fl: Dictionary = wheels[0]
	# na água o alvo é o registro da água (material -2, como na RAM)
	var mid: int = -2 if agua != null else fl.mat
	if mid != -2 and (fl.mat < 0 or fl.mat >= terrain.materials.size()):
		return
	var p: float = fl.omega * dt * 0.002
	var pat := clampf(wheels[jit_order[1]].sr, 0.0, 1.0)
	if pat * 10.0 > 1.0:
		p *= pat * 10.0
	if mid != roda_mat:
		var m: Dictionary = AGUA_REG if mid == -2 else terrain.materials[mid]
		var alfa := float(m.get("WheelDirtAlpha", 0.0))
		var poeira: Color = m.get("DustColour", Color(0, 0, 0, 0))
		roda_mat = mid
		roda_t = 0.0
		roda_de = roda_cor
		roda_taxa_alvo = float(m.get("WheelDirtRate", 0.0))
		if roda_de.a < 1e-6:
			roda_de = Color(poeira, 0.0)
			roda_para = Color(poeira, alfa)
		elif alfa > 1e-6:
			roda_para = Color(poeira, alfa)
		else:
			roda_para.a = alfa
	roda_taxa = roda_taxa * 0.95 + roda_taxa_alvo * 0.05
	roda_t = clampf(roda_t + p * roda_taxa, 0.0, 1.0)
	roda_cor = roda_de.lerp(roda_para, roda_t)


## recomeço (0x223db0): carro e rodas limpos
func limpar_sujeira() -> void:
	sujeira_nivel = 0.0
	roda_de = Color(0, 0, 0, 0)
	roda_para = Color(0, 0, 0, 0)
	roda_cor = Color(0, 0, 0, 0)
	roda_mat = -1
	roda_t = 0.0
	roda_taxa = 0.0
	roda_taxa_alvo = 0.0


## 0x202760: sorteia a tremida das rodas no chão (FL, RL, FR; RR = RL)
func _wheel_jitter() -> void:
	for w in wheels:
		w.jit = 0.0
	jitter_chao = 0.0
	if jit_order.size() < 2:
		return
	var no_chao := 0
	for k in mini(3, jit_order.size()):          # o jogo pula a 4ª (0x202760; moto: as 2)
		var w: Dictionary = wheels[jit_order[k]]
		if not w.hit:
			continue
		var wj: float = terrain.wheel_jitter(w.mat, surface_jitter) if terrain else surface_jitter
		jitter_chao += wj
		no_chao += 1
		var amp := minf(wj * JIT_K * spd_ground, 1.0)
		jit_seed = (jit_seed * 31415821 + 1) & 0x3FFFFFFF
		w.jit = amp * (float(jit_seed) * 0.075 / 1073741824.0 - 0.0375)
	if jit_order.size() == 4:
		wheels[jit_order[3]].jit = wheels[jit_order[1]].jit
	if no_chao > 0:
		jitter_chao /= no_chao


## A cada passo do jogo (50 Hz): vibração do controle (0x202ab8), pouso
## (0x370df0) e taxa da suspensão do som (0x36fa28/0x370548) -> tremida do
## volante (melhoria nossa, VOLANTE_TREME)
func _vibracao(dt: float, v_l: float, v_f: float) -> void:
	var v := linear_velocity.length()       # corpo+0xe0
	vibracao = 0.0
	if grounded > 0:                        # corpo+0x8a8: rodas no chão
		var trava := false
		var pat := 0.0
		for w in wheels:
			if w.sr < -0.95:                    # 0x600: roda travada
				trava = true
			if w.omega > 3.14:                  # W+0x48: só roda girando
				pat = maxf(pat, clampf(w.sr, 0.0, 1.0))
		var base := 1.5 * absf(v_l)
		if v < 8.938889 and pat > 0.1:
			base += 15.0
		if trava:
			base += v * 0.33561218
		vibracao = base * randf_range(0.1, 0.9)
		if randf() < 0.1:
			vibracao += v * 0.25
		vibracao *= 0.07
	# pouso: o som conta o tempo com nenhuma roda no chão e toca ao voltar
	pouso = 0.0
	if grounded == 0:
		ar_som += dt
	else:
		if ar_som > 0.1:
			pouso = 0.5 + 0.5 * minf(1.0, ar_som)
		ar_som = 0.0
	# suspensão: por roda (FL, RL) s = clamp(curso x SuspensionScale, 0, 1) e
	# a taxa ds/dt (0 no ar); o dono filtra 0.4 x anterior + 0.1 x média
	var media := 0.0
	if jit_order.size() >= 2:
		for k in 2:
			var w: Dictionary = wheels[jit_order[k]]
			var d := 0.0
			if w.hit:
				var s := clampf(w.x * SUSP_ESCALA, 0.0, 1.0)
				d = (s - _susp_ant[k]) / dt
				_susp_ant[k] = s
			else:
				_susp_ant[k] = 0.0
			media += d * 0.5
	susp_taxa = clampf(0.4 * susp_taxa + 0.1 * media, -1.0, 1.0)
	var tranco := pouso
	if absf(v_f) >= SUSP_VEL:
		for k in 2:
			var lim: float = [SUSP_PEQUENA, SUSP_GRANDE][k]
			var acima := susp_taxa > lim
			if acima and not _susp_acima[k]:
				tranco = maxf(tranco, 0.4 if k == 0 else 1.0)
			_susp_acima[k] = acima
	else:
		_susp_acima = [false, false]
	if not (VOLANTE_TREME and _tem("volante_treme")):
		return
	pancada = maxf(pancada * exp(-dt / PANCADA_SOLTA), tranco)
	# alvo do giro: sorteio pela vibração, tranco com sinal sorteado, e a
	# diferença de curso das rodas da frente (uma batendo e a outra não)
	var terra := 0.0
	if jit_order.size() == 4:
		terra = (wheels[jit_order[0]].jit - wheels[jit_order[2]].jit) * TREME_TERRA
	_treme_alvo = deg_to_rad(TREME_GRAUS * vibracao * randf_range(-1.0, 1.0)
		+ TREME_PANCADA_GRAUS * pancada * (1.0 if randf() < 0.5 else -1.0) + terra)


## piloto caído (ATV e moto): no ragdoll os ossos vêm dos membros
## (ragdoll._process) e, parado, o Post_Crash; no nó do crash o clipe da
## queda, sem IK. Falso com o piloto em cima
func _pose_caido(dt: float) -> bool:
	if ragdoll:
		if not ragdoll.ligado:
			piloto.pose_queda(dt)
		piloto.rabo_passo(dt, ragdoll.membros[0].linear_velocity.length() if not ragdoll.membros.is_empty() else 0.0)
		return true
	if piloto_corpo:
		piloto.pose_queda(dt)
		piloto.rabo_passo(dt, piloto_corpo.linear_velocity.length())
		return true
	return false


func _update_visuals(dt: float, _v_f: float) -> void:
	# o visual fica no frame do jogo (espelho): rotação em y troca de sinal
	# (S Ry(a) S = Ry(-a)), em x não. a_jogo = ângulo das rodas no jogo
	var a_jogo: float = -direcao_vis() * P.vis_steer
	var fc = get("cpp")                           # física em C++ (car.gd): as rodas lá
	if fc:
		fc.visual_rodas(a_jogo)
	else:
		_visual_rodas_gd(a_jogo)
	if BORRAO_RODAS:
		for w in wheels:
			var mr = w.get("malha_roda")
			if mr:
				RodaBorrao.aplicar(mr, w.get("fantasmas", []), w.left,
					0.0 if longe_vis else RodaBorrao.giro(w.omega, dt))
	# direção suavizada do piloto (0x187060: s += min(1/dt, 30)·(direção - s)·dt):
	# é o que move os braços dele no jogo, então o volante anda junto
	if dt > 0.0:
		rider_s = clampf(rider_s + minf(1.0 / dt, 30.0) * (direcao_vis() - rider_s) * dt, -1.0, 1.0)
	if dt > 0.0:
		treme += (_treme_alvo - treme) * (1.0 - exp(-dt / TREME_SUAVE))
	if sw_pivot and VOLANTE_GIRA and _tem("volante_gira"):
		var giro := -rider_s * SW_TURNS
		if piloto and piloto.no_volante():
			giro = piloto.giro_volante(rider_s)
		sw_pivot.basis = Basis(SW_AXIS.normalized(), giro + treme)
	var _t := Time.get_ticks_usec() if perf_on else 0
	if piloto and piloto.atv:
		_estado_piloto_atv(dt)
		if manobra_anim:
			manobra_anim.passo(dt, manobras)
		if _pose_caido(dt):
			pass
		elif not longe_vis:
			var e := piloto_atv
			piloto.pose_atv(e.d, e.r, e.i, e.ar, e.vel, _alvos_maos_atv(),
				manobra_anim.pose() if manobra_anim else [])
			if luvas_olho != null:
				var sk_car: Transform3D = global_transform.affine_inverse() * piloto.skel.global_transform
				piloto.antebraco_fixo(sk_car.affine_inverse() * (luvas_olho as Transform3D), COTOVELO_LADO + COTOVELO_OLHA * maxf(luvas_olha, 0.0), COTOVELO_CIMA)
			piloto.rabo_passo(dt, linear_velocity.length())
	elif piloto and piloto.moto:
		_estado_piloto_moto(dt)
		if manobra_anim:
			manobra_anim.passo(dt, manobras)
		if _pose_caido(dt):
			pass
		elif not longe_vis:
			var mb: Array = manobra_anim.pose() if manobra_anim else []
			if comandos_moto:      # NOSSO: manopla, manetes e pedais (mão fora do guidão = solta)
				var fora := piloto_fora()
				comandos_moto.passo(dt, throttle, freio_mao, emb_in,
					0.0 if fora else (float(mb[7]) if mb.size() >= 9 else 1.0),
					0.0 if fora else (float(mb[8]) if mb.size() >= 9 else 1.0),
					gear, 0.0 if fora or mb.size() >= 9 else 1.0 - piloto_moto[7],
					shift_to != gear and shift_to >= 1 and gear >= 1)
			piloto.pose_moto(piloto_moto, _alvos_maos_atv(), mb)
			if comandos_moto:
				_comandos_piloto_moto(a_jogo)
			if luvas_olho != null:
				var sk_car: Transform3D = global_transform.affine_inverse() * piloto.skel.global_transform
				piloto.antebraco_fixo(sk_car.affine_inverse() * (luvas_olho as Transform3D), COTOVELO_LADO + COTOVELO_OLHA * maxf(luvas_olha, 0.0), COTOVELO_CIMA)
			piloto.rabo_passo(dt, linear_velocity.length())
	elif piloto and not longe_vis:
		piloto.pose(rider_s, treme if VOLANTE_GIRA else 0.0)
		piloto.rabo_passo(dt, linear_velocity.length())     # corpo+0xe0
	if perf_on: _t = _pf("vis: piloto (braços IK)", _t)
	if susp_vis and not longe_vis:
		susp_vis.update(a_jogo)
	# dedos da moto nas manetes (NOSSO): depois do guidão girar e da mão final
	if comandos_moto and piloto and not longe_vis and not piloto_fora() and not ragdoll and not piloto_corpo:
		comandos_moto.dedos(piloto)
	# polegar na alavanca do acelerador (NOSSO): depois do guidão girar; a
	# alavanca volta sozinha com a mão fora do guidão (manobra)
	if acelerador and piloto and not longe_vis:
		var mb: Array = manobra_anim.pose() if manobra_anim else []
		var na_mao: bool = not piloto_fora() and (mb.size() < 9 or float(mb[7]) >= 0.5)
		acelerador.passo(dt, throttle if na_mao else 0.0)
		if na_mao:
			var sk_inv: Transform3D = piloto.skel.global_transform.affine_inverse()
			piloto.polegar_em(sk_inv * acelerador.contato_global(), sk_inv * acelerador.polo_global())
	if perf_on: _t = _pf("vis: suspensão", _t)
